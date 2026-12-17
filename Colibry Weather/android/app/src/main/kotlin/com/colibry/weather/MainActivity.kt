package com.colibry.weather

import android.content.Intent
import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method != "publishWeather" && call.method != "publishLocations") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }

                if (call.method == "publishLocations") {
                    val locations = call.argument<String>("locations")
                    if (locations == null) {
                        result.error("INVALID_LOCATIONS", "Locations are required", null)
                        return@setMethodCallHandler
                    }
                    val selectedIndex = call.argument<Int>("selectedIndex") ?: 0
                    val preferences = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                    if (preferences.getString(KEY_LOCATIONS, null) != locations) {
                        WidgetPreferences.pinLegacyCities(this, preferences)
                    }
                    val changed = preferences.getString(KEY_LOCATIONS, null) != locations ||
                        preferences.getInt(KEY_SELECTED_CITY, -1) != selectedIndex
                    preferences.edit()
                        .putString(KEY_LOCATIONS, locations)
                        .putInt(KEY_SELECTED_CITY, selectedIndex)
                        .apply()
                    if (changed) sendBroadcast(Intent(ACTION_UPDATE_WIDGETS).setPackage(packageName))
                    WeatherWidgetRefresh.syncSchedule(this)
                    result.success(null)
                    return@setMethodCallHandler
                }

                val weather = call.argument<String>("weather")
                val location = call.argument<String>("location")
                if (weather == null || location == null) {
                    result.error("INVALID_SNAPSHOT", "Weather and location are required", null)
                    return@setMethodCallHandler
                }

                val cityIndex = call.argument<Int>("cityIndex") ?: 0
                val fetchedAt = (call.argument<Number>("fetchedAt"))?.toLong() ?: 0L
                val prefs = getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                val snapshots = JSONObject(prefs.getString(KEY_SNAPSHOTS, "{}") ?: "{}")
                val oldRecord = snapshots.optJSONObject(cityIndex.toString())
                val oldWeather = oldRecord?.optJSONObject("weather")?.toString()
                val oldLocation = oldRecord?.optJSONObject("location")?.toString()
                val nextTemperatureUnit = call.argument<String>("temperatureUnit") ?: "celsius"
                val nextWindUnit = call.argument<String>("windSpeedUnit") ?: "kmh"
                val unitsChanged = prefs.getString(KEY_TEMPERATURE_UNIT, "celsius") != nextTemperatureUnit ||
                    prefs.getString(KEY_WIND_UNIT, "kmh") != nextWindUnit
                val snapshotChanged = oldWeather != weather || oldLocation != location || unitsChanged
                snapshots.put(cityIndex.toString(), JSONObject()
                    .put("weather", JSONObject(weather))
                    .put("location", JSONObject(location))
                    .put("fetchedAt", fetchedAt))

                prefs.edit()
                    .putString(KEY_WEATHER, weather)
                    .putString(KEY_LOCATION, location)
                    .putLong(KEY_FETCHED_AT, fetchedAt)
                    .putString(KEY_SNAPSHOTS, snapshots.toString())
                    .putString(KEY_TEMPERATURE_UNIT, nextTemperatureUnit)
                    .putString(KEY_WIND_UNIT, nextWindUnit)
                    .apply()

                if (snapshotChanged) {
                    sendBroadcast(Intent(ACTION_UPDATE_WIDGETS).setPackage(packageName))
                }
                result.success(null)
            }
    }

    companion object {
        const val CHANNEL = "zenith.weather/widgets"
        const val PREFS = "zenith_weather_widgets"
        const val KEY_WEATHER = "latest_weather"
        const val KEY_LOCATION = "latest_location"
        const val KEY_LOCATIONS = "saved_locations"
        const val KEY_SELECTED_CITY = "selected_city"
        const val KEY_FETCHED_AT = "latest_fetched_at"
        const val KEY_SNAPSHOTS = "city_snapshots"
        const val KEY_TEMPERATURE_UNIT = "temperature_unit"
        const val KEY_WIND_UNIT = "wind_speed_unit"
        const val ACTION_UPDATE_WIDGETS = "com.colibry.weather.UPDATE_WIDGETS"
    }
}
