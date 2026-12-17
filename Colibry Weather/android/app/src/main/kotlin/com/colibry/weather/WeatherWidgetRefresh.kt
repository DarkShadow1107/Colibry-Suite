package com.colibry.weather

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Handler
import android.os.Looper
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.net.URL
import java.util.concurrent.Executors
import java.util.concurrent.Future
import javax.net.ssl.HttpsURLConnection

internal object WidgetForecasts {
    const val BACKGROUND = "background_forecasts"

    fun key(location: JSONObject?): String? {
        val latitude = location?.optDouble("latitude") ?: return null
        val longitude = location.optDouble("longitude")
        if (latitude !in -90.0..90.0 || longitude !in -180.0..180.0) return null
        return "$latitude,$longitude"
    }

    fun location(prefs: SharedPreferences, index: Int, cityKey: String): JSONObject? {
        val saved = runCatching { JSONArray(prefs.getString(MainActivity.KEY_LOCATIONS, "[]")) }
            .getOrElse { JSONArray() }
        if (index < 0) {
            return saved.optJSONObject(prefs.getInt(MainActivity.KEY_SELECTED_CITY, -1))
                ?: objectFrom(prefs, MainActivity.KEY_LOCATION)
        }
        if (cityKey.isNotEmpty()) {
            return (0 until saved.length()).asSequence().mapNotNull(saved::optJSONObject)
                .firstOrNull { key(it) == cityKey }
        }
        return saved.optJSONObject(index)
            ?: if (!prefs.contains(MainActivity.KEY_LOCATIONS)) {
                objectFrom(prefs, MainActivity.KEY_SNAPSHOTS)?.optJSONObject(index.toString())
                    ?.optJSONObject("location")
            } else null
    }

    fun freshest(prefs: SharedPreferences, location: JSONObject): Pair<Long, JSONObject>? {
        val key = key(location) ?: return null
        val candidates = mutableListOf<Pair<Long, JSONObject>>()
        val cached = objectFrom(prefs, BACKGROUND)?.optJSONObject(key)
        if (cached != null) {
            cached.optJSONObject("weather")?.let { candidates.add(cached.optLong("fetchedAt") to it) }
        }
        if (key(objectFrom(prefs, MainActivity.KEY_LOCATION)) == key) {
            objectFrom(prefs, MainActivity.KEY_WEATHER)?.let {
                candidates.add(prefs.getLong(MainActivity.KEY_FETCHED_AT, 0L) to it)
            }
        }
        val snapshots = objectFrom(prefs, MainActivity.KEY_SNAPSHOTS)
        if (snapshots != null) {
            snapshots.keys().forEach { index ->
                val record = snapshots.optJSONObject(index) ?: return@forEach
                if (key(record.optJSONObject("location")) == key) {
                    record.optJSONObject("weather")?.let { candidates.add(record.optLong("fetchedAt") to it) }
                }
            }
        }
        return candidates.maxByOrNull { it.first }
    }

    fun weather(prefs: SharedPreferences, location: JSONObject): JSONObject? = freshest(prefs, location)?.second

    private fun objectFrom(prefs: SharedPreferences, key: String): JSONObject? =
        prefs.getString(key, null)?.let { runCatching { JSONObject(it) }.getOrNull() }
}

/** One network job for all installed forecast widgets. Android batches its wakeups. */
class WeatherWidgetRefresh : JobService() {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var activeJob: JobParameters? = null
    private var work: Future<*>? = null

    override fun onStartJob(params: JobParameters): Boolean {
        val prefs = getSharedPreferences(MainActivity.PREFS, Context.MODE_PRIVATE)
        val locations = forecastIds(this).mapNotNull { id ->
            val style = WidgetPreferences.read(this, id)
            WidgetForecasts.location(prefs, style.cityIndex, style.cityKey)
        }.mapNotNull { location -> WidgetForecasts.key(location)?.let { it to location } }.toMap()
        if (locations.isEmpty()) return false

        activeJob = params
        work = worker.submit {
            val updates = JSONObject()
            val startedAt = System.currentTimeMillis()
            val saved = runCatching { JSONObject(prefs.getString(WidgetForecasts.BACKGROUND, "{}")) }
                .getOrElse { JSONObject() }
            for ((key, location) in locations) {
                if (Thread.currentThread().isInterrupted) return@submit
                val cached = saved.optJSONObject(key)
                cached?.let { updates.put(key, it) }
                val fetchedAt = WidgetForecasts.freshest(prefs, location)?.first ?: 0
                if (startedAt - fetchedAt in 0L until FRESH_MILLIS) continue
                val weather = runCatching { fetch(location) }.getOrNull() ?: continue
                updates.put(key, JSONObject().put("fetchedAt", startedAt).put("weather", weather))
            }
            main.post {
                if (activeJob !== params) return@post
                activeJob = null
                work = null
                if (forecastIds(this).isNotEmpty() && updates.toString() != prefs.getString(WidgetForecasts.BACKGROUND, "{}")) {
                    prefs.edit().putString(WidgetForecasts.BACKGROUND, updates.toString()).apply()
                    sendBroadcast(Intent(MainActivity.ACTION_UPDATE_WIDGETS).setPackage(packageName))
                }
                jobFinished(params, false)
            }
        }
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean {
        if (activeJob === params) {
            activeJob = null
            work?.cancel(true)
            work = null
        }
        return false
    }

    override fun onDestroy() {
        activeJob = null
        worker.shutdownNow()
        super.onDestroy()
    }

    private fun fetch(location: JSONObject): JSONObject {
        val uri = Uri.parse("https://api.open-meteo.com/v1/forecast").buildUpon()
            .appendQueryParameter("latitude", location.getDouble("latitude").toString())
            .appendQueryParameter("longitude", location.getDouble("longitude").toString())
            .appendQueryParameter("current", "temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,pressure_msl,uv_index,weather_code,is_day")
            .appendQueryParameter("hourly", "temperature_2m")
            .appendQueryParameter("daily", "temperature_2m_min,temperature_2m_max,weather_code")
            .appendQueryParameter("timezone", "auto")
            .appendQueryParameter("forecast_days", "6")
            .build()
        val connection = URL(uri.toString()).openConnection() as HttpsURLConnection
        val data = try {
            connection.connectTimeout = 8_000
            connection.readTimeout = 8_000
            connection.instanceFollowRedirects = false
            check(connection.responseCode == 200) { "Forecast unavailable" }
            connection.inputStream.use { input ->
                val bytes = ByteArrayOutputStream()
                val buffer = ByteArray(4096)
                while (!Thread.currentThread().isInterrupted) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    check(bytes.size() + count <= 64 * 1024) { "Forecast response too large" }
                    bytes.write(buffer, 0, count)
                }
                JSONObject(bytes.toString("UTF-8"))
            }
        } finally {
            connection.disconnect()
        }
        val current = data.getJSONObject("current")
        val code = current.getInt("weather_code")
        val hourly = data.getJSONObject("hourly")
        val hours = hourly.getJSONArray("time")
        val firstHour = current.getString("time").take(13)
        val upcoming = JSONArray()
        for (i in 0 until hours.length()) {
            if (hours.getString(i).take(13) < firstHour) continue
            upcoming.put(JSONObject().put("time", hours.getString(i))
                .put("temperature", hourly.getJSONArray("temperature_2m").getDouble(i)))
            if (upcoming.length() == 6) break
        }
        val daily = data.getJSONObject("daily")
        val days = daily.getJSONArray("time")
        val outlook = JSONArray()
        for (i in 0 until minOf(6, days.length())) {
            outlook.put(JSONObject().put("date", days.getString(i))
                .put("minTemp", daily.getJSONArray("temperature_2m_min").getDouble(i))
                .put("maxTemp", daily.getJSONArray("temperature_2m_max").getDouble(i))
                .put("weatherCode", daily.getJSONArray("weather_code").getInt(i)))
        }
        return JSONObject()
            .put("temperature", current.getDouble("temperature_2m"))
            .put("feelsLike", current.getDouble("apparent_temperature"))
            .put("humidity", current.getInt("relative_humidity_2m"))
            .put("windSpeed", current.getDouble("wind_speed_10m"))
            .put("pressure", current.getDouble("pressure_msl"))
            .put("uvIndex", current.optDouble("uv_index", 0.0))
            .put("weatherCode", code)
            .put("weatherDescription", condition(code))
            .put("isDay", current.getInt("is_day") == 1)
            .put("utcOffsetSeconds", data.getInt("utc_offset_seconds"))
            .put("timeZone", data.optString("timezone"))
            .put("hourly", upcoming)
            .put("daily", outlook)
    }

    private fun condition(code: Int): String = when (code) {
        0 -> "Clear sky"
        1 -> "Mainly clear"
        2 -> "Partly cloudy"
        3 -> "Overcast"
        45, 48 -> "Fog"
        in 51..57 -> "Drizzle"
        in 61..67, in 80..82 -> "Rain"
        in 71..77, 85, 86 -> "Snow"
        in 95..99 -> "Thunderstorm"
        else -> "Unknown"
    }

    companion object {
        private const val JOB_ID = 601
        private const val FRESH_MILLIS = 45L * 60 * 1000
        private val providers = listOf(
            CurrentWeatherWidgetProvider::class.java, DetailsWeatherWidgetProvider::class.java,
            HourlyWeatherWidgetProvider::class.java, DailyWeatherWidgetProvider::class.java,
            DailyClockWeatherWidgetProvider::class.java, MetricsWeatherWidgetProvider::class.java,
        )

        private fun forecastIds(context: Context): List<Int> {
            val manager = AppWidgetManager.getInstance(context)
            return providers.flatMap { manager.getAppWidgetIds(ComponentName(context, it)).asList() }
        }

        fun syncSchedule(context: Context, removed: IntArray = intArrayOf()) {
            val scheduler = context.getSystemService(JobScheduler::class.java) ?: return
            if (forecastIds(context).none { it !in removed }) {
                scheduler.cancel(JOB_ID)
                return
            }
            if (scheduler.getPendingJob(JOB_ID) != null) return
            scheduler.schedule(JobInfo.Builder(JOB_ID, ComponentName(context, WeatherWidgetRefresh::class.java))
                .setPeriodic(60L * 60 * 1000)
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setPersisted(true)
                .build())
        }
    }
}
