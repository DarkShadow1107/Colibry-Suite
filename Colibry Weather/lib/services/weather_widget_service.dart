import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/location_data.dart';
import '../models/weather_data.dart';
import '../models/forecast_data.dart';

/// Publishes the latest snapshot to the Android home-screen widgets.
///
/// The channel is intentionally best-effort: widgets must never make the
/// weather screen fail when the app is running on a non-Android platform.
class WeatherWidgetService {
  static const _channel = MethodChannel('zenith.weather/widgets');

  Future<void> publish({
    required int cityIndex,
    required WeatherData weather,
    required LocationData location,
    required String temperatureUnit,
    required String windSpeedUnit,
    required List<HourlyForecast> hourly,
    required List<DailyForecast> daily,
    required DateTime fetchedAt,
  }) async {
    final local = weather.localTime;
    final currentHour =
        DateTime.utc(local.year, local.month, local.day, local.hour);
    final today = DateTime.utc(local.year, local.month, local.day);
    try {
      await _channel.invokeMethod<void>('publishWeather', {
        'cityIndex': cityIndex,
        'fetchedAt': fetchedAt.millisecondsSinceEpoch,
        'weather': jsonEncode({
          'temperature': weather.temperature,
          'feelsLike': weather.feelsLike,
          'humidity': weather.humidity,
          'windSpeed': weather.windSpeed,
          'windDirection': weather.windDirection,
          'pressure': weather.pressure,
          'uvIndex': weather.uvIndex,
          'weatherCode': weather.weatherCode,
          'weatherDescription': weather.weatherDescription,
          'isDay': weather.isDay,
          'utcOffsetSeconds': weather.utcOffsetSeconds,
          'timeZone': weather.timeZone ?? '',
          'hourly': hourly
              .where((item) => !item.time.isBefore(currentHour))
              .take(6)
              .map((item) => {
                    'time': item.time.toIso8601String(),
                    'temperature': item.temperature,
                  })
              .toList(),
          'daily': daily
              .where((item) => !item.date.isBefore(today))
              .take(6)
              .map((item) => {
                    'date': item.date.toIso8601String().substring(0, 10),
                    'minTemp': item.minTemp,
                    'maxTemp': item.maxTemp,
                    'weatherCode': item.weatherCode,
                  })
              .toList(),
        }),
        'location': jsonEncode(location.toJson()),
        'temperatureUnit': temperatureUnit,
        'windSpeedUnit': windSpeedUnit,
      });
    } on MissingPluginException {
      // Widgets are Android-only; this is expected on other platforms.
    } on PlatformException {
      // Widget updates are non-critical and should not interrupt refreshes.
    }
  }

  Future<void> publishLocations(
    List<LocationData> locations, {
    required int selectedIndex,
  }) async {
    try {
      await _channel.invokeMethod<void>('publishLocations', {
        'locations':
            jsonEncode(locations.map((location) => location.toJson()).toList()),
        'selectedIndex': selectedIndex,
      });
    } on MissingPluginException {
      // Widgets are Android-only; this is expected on other platforms.
    } on PlatformException {
      // Widget updates are non-critical and should not interrupt refreshes.
    }
  }
}
