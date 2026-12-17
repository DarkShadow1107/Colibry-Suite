package com.colibry.weather

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Bundle
import android.graphics.Color
import android.os.Build
import android.util.SizeF
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale

data class WidgetStyle(
    val cityIndex: Int,
    val alpha: Int,
    val scheme: Int,
    val showLocation: Boolean = true,
    val showCondition: Boolean = true,
    val showClock: Boolean = false,
    val clockSide: Int = 0,
    val temperatureUnit: String = "",
    val windUnit: String = "",
    val clockFormat: Int = 0,
    val hiddenMetrics: Int = 0,
    val cityKey: String = "",
)

internal enum class WidgetMetric(val label: String, val viewId: Int) {
    FEELS("Feels like", R.id.widget_feels),
    HUMIDITY("Humidity", R.id.widget_humidity),
    WIND("Wind", R.id.widget_wind),
    PRESSURE("Pressure", R.id.widget_pressure),
    UV("UV index", R.id.widget_uv);

    val bit: Int get() = 1 shl ordinal
}

object WidgetPreferences {
    private const val PREFIX = "widget_"
    private const val CITY = "city"
    private const val ALPHA = "alpha"
    private const val SCHEME = "scheme"
    private const val SHOW_LOCATION = "show_location"
    private const val SHOW_CONDITION = "show_condition"
    private const val SHOW_CLOCK = "show_clock"
    private const val CLOCK_SIDE = "clock_side"

    internal fun pinLegacyCities(context: Context, prefs: SharedPreferences) {
        val manager = AppWidgetManager.getInstance(context)
        val editor = prefs.edit()
        manager.getInstalledProvidersForPackage(context.packageName, null).forEach { info ->
            manager.getAppWidgetIds(info.provider).forEach widget@{ id ->
                val style = read(context, id)
                if (style.cityIndex < 0 || style.cityKey.isNotEmpty()) return@widget
                val location = WidgetForecasts.location(prefs, style.cityIndex, "") ?: return@widget
                val key = WidgetForecasts.key(location) ?: return@widget
                editor.putString("${PREFIX}${id}_city_key", key)
            }
        }
        editor.apply()
    }

    fun read(context: Context, id: Int): WidgetStyle {
        val prefs = context.getSharedPreferences(MainActivity.PREFS, Context.MODE_PRIVATE)
        return WidgetStyle(
            cityIndex = prefs.getInt("$PREFIX${id}_$CITY", -1),
            alpha = prefs.getInt("$PREFIX${id}_$ALPHA", 92),
            scheme = prefs.getInt("$PREFIX${id}_$SCHEME", 0),
            showLocation = prefs.getBoolean("$PREFIX${id}_$SHOW_LOCATION", true),
            showCondition = prefs.getBoolean("$PREFIX${id}_$SHOW_CONDITION", true),
            showClock = prefs.getBoolean("$PREFIX${id}_$SHOW_CLOCK", false),
            clockSide = prefs.getInt("$PREFIX${id}_$CLOCK_SIDE", 0).coerceIn(0, 1),
            temperatureUnit = prefs.getString("${PREFIX}${id}_temperature_unit", "").orEmpty(),
            windUnit = prefs.getString("${PREFIX}${id}_wind_unit", "").orEmpty(),
            clockFormat = prefs.getInt("${PREFIX}${id}_clock_format", 0),
            hiddenMetrics = prefs.getInt("${PREFIX}${id}_hidden_metrics", 0),
            cityKey = prefs.getString("${PREFIX}${id}_city_key", "").orEmpty(),
        )
    }

    fun save(context: Context, id: Int, style: WidgetStyle) {
        context.getSharedPreferences(MainActivity.PREFS, Context.MODE_PRIVATE).edit()
            .putInt("$PREFIX${id}_$CITY", style.cityIndex)
            .putInt("$PREFIX${id}_$ALPHA", style.alpha)
            .putInt("$PREFIX${id}_$SCHEME", style.scheme)
            .putBoolean("$PREFIX${id}_$SHOW_LOCATION", style.showLocation)
            .putBoolean("$PREFIX${id}_$SHOW_CONDITION", style.showCondition)
            .putBoolean("$PREFIX${id}_$SHOW_CLOCK", style.showClock)
            .putInt("$PREFIX${id}_$CLOCK_SIDE", style.clockSide.coerceIn(0, 1))
            .putString("${PREFIX}${id}_temperature_unit", style.temperatureUnit)
            .putString("${PREFIX}${id}_wind_unit", style.windUnit)
            .putInt("${PREFIX}${id}_clock_format", style.clockFormat)
            .putInt("${PREFIX}${id}_hidden_metrics", style.hiddenMetrics)
            .putString("${PREFIX}${id}_city_key", style.cityKey)
            .apply()
    }

    fun remove(context: Context, ids: IntArray) {
        val editor = context.getSharedPreferences(MainActivity.PREFS, Context.MODE_PRIVATE).edit()
        ids.forEach { id ->
            val prefix = "$PREFIX${id}_"
            editor.remove("$prefix$CITY")
                .remove("$prefix$ALPHA")
                .remove("$prefix$SCHEME")
                .remove("$prefix$SHOW_LOCATION")
                .remove("$prefix$SHOW_CONDITION")
                .remove("$prefix$SHOW_CLOCK")
                .remove("$prefix$CLOCK_SIDE")
                .remove("${prefix}temperature_unit")
                .remove("${prefix}wind_unit")
                .remove("${prefix}clock_format")
                .remove("${prefix}hidden_metrics")
                .remove("${prefix}city_key")
        }
        editor.apply()
    }
}

data class WidgetSnapshot(
    val city: String,
    val country: String,
    val temperature: Double,
    val feelsLike: Double,
    val humidity: Int,
    val windSpeed: Double,
    val pressure: Double,
    val uvIndex: Double,
    val code: Int,
    val condition: String,
    val isDay: Boolean,
    val utcOffsetSeconds: Int,
    val hourly: JSONArray,
    val daily: JSONArray,
    val temperatureUnit: String,
    val windUnit: String,
    val timeZone: String,
) {
    companion object {
        fun read(context: Context, cityIndex: Int, cityKey: String = ""): WidgetSnapshot? {
            val prefs = context.getSharedPreferences(MainActivity.PREFS, Context.MODE_PRIVATE)
            return try {
                val location = WidgetForecasts.location(prefs, cityIndex, cityKey) ?: return null
                val weather = WidgetForecasts.weather(prefs, location) ?: return null
                WidgetSnapshot(
                    city = location.optString("name", "Weather"),
                    country = location.optString("country", "").takeUnless { it == "null" }.orEmpty(),
                    temperature = weather.optDouble("temperature", 0.0),
                    feelsLike = weather.optDouble("feelsLike", 0.0),
                    humidity = weather.optInt("humidity", 0),
                    windSpeed = weather.optDouble("windSpeed", 0.0),
                    pressure = weather.optDouble("pressure", 0.0),
                    uvIndex = weather.optDouble("uvIndex", 0.0),
                    code = weather.optInt("weatherCode", 0),
                    condition = weather.optString("weatherDescription", "Unknown"),
                    isDay = weather.optBoolean("isDay", true),
                    utcOffsetSeconds = weather.optInt("utcOffsetSeconds", 0),
                    hourly = weather.optJSONArray("hourly")
                        ?: JSONArray(weather.optString("hourly", "[]")),
                    daily = weather.optJSONArray("daily")
                        ?: JSONArray(weather.optString("daily", "[]")),
                    temperatureUnit = prefs.getString(MainActivity.KEY_TEMPERATURE_UNIT, "celsius") ?: "celsius",
                    windUnit = prefs.getString(MainActivity.KEY_WIND_UNIT, "kmh") ?: "kmh",
                    timeZone = weather.optString("timeZone"),
                )
            } catch (_: Exception) {
                null
            }
        }
    }

    fun temp(value: Double = temperature): String {
        val converted = if (temperatureUnit == "fahrenheit") value * 9 / 5 + 32 else value
        val unit = if (temperatureUnit == "fahrenheit") "°F" else "°C"
        return String.format(Locale.US, "%.0f%s", converted, unit)
    }

    fun wind(value: Double = windSpeed): String {
        val converted = if (windUnit == "mph") value * 0.621371 else value
        val unit = if (windUnit == "mph") "mph" else "km/h"
        return String.format(Locale.US, "%.0f %s", converted, unit)
    }

    fun clockTimeZone(): String {
        if (timeZone.isNotBlank()) return timeZone
        val minutes = utcOffsetSeconds.coerceIn(-64_800, 64_800) / 60
        val absolute = kotlin.math.abs(minutes)
        return String.format(Locale.US, "GMT%s%02d:%02d",
            if (minutes < 0) "-" else "+", absolute / 60, absolute % 60)
    }

    fun icon(weatherCode: Int = code, day: Boolean = isDay): String = when (weatherCode) {
        0 -> if (day) "☀" else "☾"
        1, 2, 3 -> "☁"
        45, 48 -> "≋"
        in 51..67, in 80..82 -> "☂"
        in 71..77, in 85..86 -> "❄"
        else -> "⚡"
    }
}

abstract class BaseWeatherWidgetProvider : AppWidgetProvider() {
    protected abstract val layout: Int
    protected open val styleTextIds: IntArray = intArrayOf(R.id.widget_icon, R.id.widget_temperature)
    protected open val secondaryTextIds: IntArray = intArrayOf()
    protected open val locationViewId: Int? = R.id.widget_location
    protected open val conditionViewId: Int? = R.id.widget_condition
    protected open val clockTextIds: IntArray = intArrayOf()
    protected open val clockPanelIds: IntArray = intArrayOf()
    protected open val forceClock = false

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val snapshots = HashMap<Pair<Int, String>, WidgetSnapshot?>()
        ids.forEach { update(context, manager, it, snapshots) }
        WeatherWidgetRefresh.syncSchedule(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context, manager: AppWidgetManager, appWidgetId: Int, newOptions: Bundle,
    ) {
        update(context, manager, appWidgetId, mutableMapOf(), newOptions)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == MainActivity.ACTION_UPDATE_WIDGETS) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, javaClass))
            val snapshots = HashMap<Pair<Int, String>, WidgetSnapshot?>()
            ids.forEach { update(context, manager, it, snapshots) }
        }
    }

    override fun onDeleted(context: Context, ids: IntArray) {
        super.onDeleted(context, ids)
        WidgetPreferences.remove(context, ids)
        WeatherWidgetRefresh.syncSchedule(context, ids)
    }

    private fun update(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        snapshots: MutableMap<Pair<Int, String>, WidgetSnapshot?>,
        options: Bundle = manager.getAppWidgetOptions(id),
    ) {
        val style = WidgetPreferences.read(context, id)
        val key = style.cityIndex to style.cityKey
        val snapshot = if (snapshots.containsKey(key)) {
            snapshots[key]
        } else {
            WidgetSnapshot.read(context, style.cityIndex, style.cityKey).also {
                snapshots[key] = it
            }
        }
        val launch = PendingIntent.getActivity(
            context,
            id,
            context.packageManager.getLaunchIntentForPackage(context.packageName)
                ?: Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        fun atWidth(width: Int) = render(context, style, snapshot, width).apply {
            setOnClickPendingIntent(R.id.widget_root, launch)
            if (layout == R.layout.widget_current) {
                val configure = Intent(context, WidgetConfigActivity::class.java).apply {
                    action = "com.colibry.weather.EDIT_WIDGET"
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
                }
                setOnClickPendingIntent(R.id.widget_edit, PendingIntent.getActivity(
                    context, id, configure, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            }
        }
        @Suppress("DEPRECATION")
        val sizes = if (Build.VERSION.SDK_INT >= 31) {
            options.getParcelableArrayList<SizeF>(AppWidgetManager.OPTION_APPWIDGET_SIZES)
                ?.distinct()?.take(16).orEmpty()
        } else emptyList()
        val views = if (Build.VERSION.SDK_INT >= 31 && sizes.isNotEmpty()) {
            RemoteViews(sizes.associateWith { atWidth(it.width.toInt()) })
        } else {
            atWidth(options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH))
        }
        manager.updateAppWidget(id, views)
    }

    protected abstract fun bind(context: Context, views: RemoteViews, snapshot: WidgetSnapshot?)

    internal fun render(context: Context, style: WidgetStyle, snapshot: WidgetSnapshot?, widthDp: Int): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        val display = snapshot?.let {
            it.copy(
                temperatureUnit = style.temperatureUnit.ifEmpty { it.temperatureUnit },
                windUnit = style.windUnit.ifEmpty { it.windUnit },
            )
        }
        bind(context, views, display)
        applyStyle(views, style, display)
        fitWidth(views, widthDp)
        return views
    }

    protected open fun fitWidth(views: RemoteViews, widthDp: Int) {
        if (widthDp in 1..179 && R.id.widget_temperature in styleTextIds) {
            views.setTextViewTextSize(R.id.widget_temperature, TypedValue.COMPLEX_UNIT_SP, 16f)
        }
    }

    private fun applyStyle(views: RemoteViews, style: WidgetStyle, snapshot: WidgetSnapshot?) {
        val accents = intArrayOf(
            Color.rgb(0, 229, 255),
            Color.rgb(180, 120, 255),
            Color.rgb(255, 184, 77),
            Color.rgb(220, 226, 238),
            Color.rgb(76, 190, 255),
            Color.rgb(255, 132, 183),
        )
        val backgrounds = intArrayOf(
            R.drawable.widget_background,
            R.drawable.widget_background_violet,
            R.drawable.widget_background_amber,
            R.drawable.widget_background_mono,
            R.drawable.widget_background_ocean,
            R.drawable.widget_background_rose,
        )
        val index = style.scheme.coerceIn(0, accents.lastIndex)
        val secondary = Color.rgb(214, 220, 232)
        views.setInt(R.id.widget_background_layer, "setBackgroundResource", backgrounds[index])
        views.setFloat(R.id.widget_background_layer, "setAlpha", style.alpha.coerceIn(20, 100) / 100f)
        styleTextIds.forEach { views.setTextColor(it, if (it == R.id.widget_temperature) Color.WHITE else accents[index]) }
        locationViewId?.let {
            views.setTextColor(it, secondary)
            views.setViewVisibility(it, if (style.showLocation) android.view.View.VISIBLE else android.view.View.GONE)
        }
        conditionViewId?.let {
            views.setTextColor(it, secondary)
            views.setViewVisibility(it, if (style.showCondition) android.view.View.VISIBLE else android.view.View.GONE)
        }
        secondaryTextIds.forEach { views.setTextColor(it, secondary) }
        WidgetMetric.entries.filter { it.viewId in secondaryTextIds }.forEach { metric ->
            views.setViewVisibility(metric.viewId, if (style.hiddenMetrics and metric.bit != 0) android.view.View.GONE else android.view.View.VISIBLE)
        }
        val showClock = snapshot != null && (style.showClock || forceClock)
        clockTextIds.forEach { id ->
            val format = if (style.clockFormat == 1) "h:mm a" else "HH:mm"
            views.setCharSequence(id, "setFormat12Hour", format)
            views.setCharSequence(id, "setFormat24Hour", format)
            views.setString(id, "setTimeZone", snapshot?.clockTimeZone())
            views.setViewVisibility(id, if (showClock) android.view.View.VISIBLE else android.view.View.GONE)
        }
        if (clockPanelIds.size >= 2) {
            views.setViewVisibility(
                clockPanelIds[0],
                if (showClock && style.clockSide == 0) android.view.View.VISIBLE else android.view.View.GONE,
            )
            views.setViewVisibility(
                clockPanelIds[1],
                if (showClock && style.clockSide == 1) android.view.View.VISIBLE else android.view.View.GONE,
            )
        }
    }

    protected fun setCommon(views: RemoteViews, snapshot: WidgetSnapshot?) {
        if (snapshot == null) {
            views.setTextViewText(R.id.widget_location, "Open Weather to sync")
            views.setTextViewText(R.id.widget_condition, "No weather snapshot yet")
            views.setTextViewText(R.id.widget_temperature, "—")
            views.setTextViewText(R.id.widget_icon, "☁")
            return
        }
        views.setTextViewText(R.id.widget_location, if (snapshot.country.isBlank()) snapshot.city else "${snapshot.city}, ${snapshot.country}")
        views.setTextViewText(R.id.widget_condition, snapshot.condition)
        views.setTextViewText(R.id.widget_temperature, snapshot.temp())
        views.setTextViewText(R.id.widget_icon, snapshot.icon())
    }
}

class CurrentWeatherWidgetProvider : BaseWeatherWidgetProvider() {
    override val layout = R.layout.widget_current
    override fun fitWidth(views: RemoteViews, widthDp: Int) {
        views.setTextViewTextSize(R.id.widget_temperature, TypedValue.COMPLEX_UNIT_SP,
            if (widthDp in 1..179) 26f else 36f)
    }
    override fun bind(context: Context, views: RemoteViews, snapshot: WidgetSnapshot?) {
        setCommon(views, snapshot)
    }
}

class DetailsWeatherWidgetProvider : BaseWeatherWidgetProvider() {
    override val layout = R.layout.widget_details
    override val secondaryTextIds = intArrayOf(R.id.widget_feels, R.id.widget_humidity, R.id.widget_wind, R.id.widget_pressure)
    override fun bind(context: Context, views: RemoteViews, snapshot: WidgetSnapshot?) {
        setCommon(views, snapshot)
        if (snapshot != null) {
            views.setTextViewText(R.id.widget_feels, "Feels ${snapshot.temp(snapshot.feelsLike)}")
            views.setTextViewText(R.id.widget_humidity, "Humidity ${snapshot.humidity}%")
            views.setTextViewText(R.id.widget_wind, "Wind ${snapshot.wind()}")
            views.setTextViewText(R.id.widget_pressure, "Pressure ${snapshot.pressure.toInt()} hPa")
        } else {
            secondaryTextIds.forEach { views.setTextViewText(it, "—") }
        }
    }
}

class HourlyWeatherWidgetProvider : BaseWeatherWidgetProvider() {
    override val layout = R.layout.widget_hourly
    override val clockTextIds = intArrayOf(R.id.widget_clock)
    override val secondaryTextIds = HOUR_IDS
    override fun bind(context: Context, views: RemoteViews, snapshot: WidgetSnapshot?) {
        setCommon(views, snapshot)
        if (snapshot != null) {
            for (i in 0..5) {
                val value = if (i < snapshot.hourly.length()) snapshot.hourly.optJSONObject(i) else null
                views.setTextViewText(hourId(i), value?.optString("time")?.let(::formatHour) ?: "—")
                views.setTextViewText(tempId(i), value?.let { snapshot.temp(it.optDouble("temperature", 0.0)) } ?: "—")
            }
        } else {
            for (i in 0..5) {
                views.setTextViewText(hourId(i), "—")
                views.setTextViewText(tempId(i), "—")
            }
        }
    }
    private fun hourId(i: Int) = HOUR_IDS[i]
    private fun tempId(i: Int) = HOUR_TEMP_IDS[i]

    private fun formatHour(value: String): String {
        val start = value.indexOf('T') + 1
        return if (start > 0 && value.length >= start + 5) value.substring(start, start + 5) else value
    }
}

private val DAILY_IDS = intArrayOf(R.id.day_0, R.id.day_1, R.id.day_2, R.id.day_3, R.id.day_4, R.id.day_5)
private val DAILY_ICON_IDS = intArrayOf(R.id.day_icon_0, R.id.day_icon_1, R.id.day_icon_2, R.id.day_icon_3, R.id.day_icon_4, R.id.day_icon_5)
private val DAILY_HIGH_IDS = intArrayOf(R.id.day_high_0, R.id.day_high_1, R.id.day_high_2, R.id.day_high_3, R.id.day_high_4, R.id.day_high_5)
private val DAILY_LOW_IDS = intArrayOf(R.id.day_low_0, R.id.day_low_1, R.id.day_low_2, R.id.day_low_3, R.id.day_low_4, R.id.day_low_5)
private val HOUR_IDS = intArrayOf(R.id.hour_0, R.id.hour_1, R.id.hour_2, R.id.hour_3, R.id.hour_4, R.id.hour_5)
private val HOUR_TEMP_IDS = intArrayOf(R.id.hour_temp_0, R.id.hour_temp_1, R.id.hour_temp_2, R.id.hour_temp_3, R.id.hour_temp_4, R.id.hour_temp_5)

abstract class BaseDailyWeatherWidgetProvider : BaseWeatherWidgetProvider() {
    override val secondaryTextIds = DAILY_IDS + DAILY_LOW_IDS
    protected open val clockCityIds: IntArray = intArrayOf()
    protected open val compactWidth = 220

    override fun fitWidth(views: RemoteViews, widthDp: Int) {
        super.fitWidth(views, widthDp)
        val compact = widthDp in 1..compactWidth
        val size = if (compact) 7f else 9f
        (DAILY_IDS + DAILY_LOW_IDS + DAILY_HIGH_IDS).forEach {
            views.setTextViewTextSize(it, TypedValue.COMPLEX_UNIT_SP, size)
        }
        views.setViewVisibility(R.id.widget_high, if (compact) View.GONE else View.VISIBLE)
        views.setViewVisibility(R.id.widget_low, if (compact) View.GONE else View.VISIBLE)
    }

    override fun bind(context: Context, views: RemoteViews, snapshot: WidgetSnapshot?) {
        setCommon(views, snapshot)
        val today = snapshot?.daily?.optJSONObject(0)
        views.setTextViewText(R.id.widget_high, today?.let { "▲ ${snapshot.temp(it.optDouble("maxTemp", 0.0))}" } ?: "—")
        views.setTextViewText(R.id.widget_low, today?.let { "▼ ${snapshot.temp(it.optDouble("minTemp", 0.0))}" } ?: "—")
        for (i in DAILY_IDS.indices) {
            val value = snapshot?.daily?.optJSONObject(i)
            views.setTextViewText(DAILY_IDS[i], value?.optString("date")?.let(::formatDay) ?: "—")
            views.setTextViewText(DAILY_ICON_IDS[i], value?.let { snapshot.icon(it.optInt("weatherCode", 0), true) } ?: "·")
            views.setTextViewText(DAILY_HIGH_IDS[i], value?.let { snapshot.temp(it.optDouble("maxTemp", 0.0)) } ?: "—")
            views.setTextViewText(DAILY_LOW_IDS[i], value?.let { snapshot.temp(it.optDouble("minTemp", 0.0)) } ?: "—")
        }
        clockCityIds.forEach { views.setTextViewText(it, snapshot?.city ?: "Your city") }
    }

    private fun formatDay(value: String): String = try {
        java.time.LocalDate.parse(value.take(10)).dayOfWeek.name.take(3)
    } catch (_: Exception) {
        value.take(3).uppercase(Locale.US)
    }
}

class DailyWeatherWidgetProvider : BaseDailyWeatherWidgetProvider() {
    override val layout = R.layout.widget_daily
}

class DailyClockWeatherWidgetProvider : BaseDailyWeatherWidgetProvider() {
    override val layout = R.layout.widget_daily_clock
    override val secondaryTextIds = DAILY_IDS + DAILY_LOW_IDS + intArrayOf(R.id.widget_clock_city_left, R.id.widget_clock_city_right)
    override val clockPanelIds = intArrayOf(R.id.widget_clock_panel_left, R.id.widget_clock_panel_right)
    override val clockTextIds = intArrayOf(R.id.widget_clock_left, R.id.widget_clock_right)
    override val clockCityIds = intArrayOf(R.id.widget_clock_city_left, R.id.widget_clock_city_right)
    override val forceClock = true
    override val compactWidth = 360

    override fun fitWidth(views: RemoteViews, widthDp: Int) {
        super.fitWidth(views, widthDp)
        val size = if (widthDp in 1..compactWidth) 19f else 30f
        clockTextIds.forEach { views.setTextViewTextSize(it, TypedValue.COMPLEX_UNIT_SP, size) }
    }
}

class MetricsWeatherWidgetProvider : BaseWeatherWidgetProvider() {
    override val layout = R.layout.widget_metrics
    override val secondaryTextIds = intArrayOf(R.id.widget_humidity, R.id.widget_wind, R.id.widget_pressure, R.id.widget_uv)
    override fun bind(context: Context, views: RemoteViews, snapshot: WidgetSnapshot?) {
        setCommon(views, snapshot)
        if (snapshot != null) {
            views.setTextViewText(R.id.widget_humidity, "${snapshot.humidity}% humidity")
            views.setTextViewText(R.id.widget_wind, snapshot.wind())
            views.setTextViewText(R.id.widget_pressure, "${snapshot.pressure.toInt()} hPa")
            views.setTextViewText(R.id.widget_uv, "UV ${String.format(Locale.US, "%.1f", snapshot.uvIndex)}")
        } else {
            secondaryTextIds.forEach { views.setTextViewText(it, "—") }
        }
    }
}
