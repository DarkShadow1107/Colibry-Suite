class HourlyForecast {
  final DateTime time;
  final double temperature;
  final int? precipitationProbability;
  final double? precipitation;
  final int weatherCode;
  final int? humidity;
  final double? windSpeed;
  final double? uvIndex;
  final double? pressure;

  HourlyForecast({
    required this.time,
    required this.temperature,
    this.precipitationProbability,
    this.precipitation,
    required this.weatherCode,
    this.humidity,
    this.windSpeed,
    this.uvIndex,
    this.pressure,
  });

  factory HourlyForecast.fromJson(Map<String, dynamic> data, int index) {
    final hourly = data['hourly'] ?? data;
    if (hourly.isEmpty) {
      return HourlyForecast(
        time: DateTime.now().add(Duration(hours: index)),
        temperature: 0,
        weatherCode: 0,
      );
    }

    return HourlyForecast(
      time: _indexedTime(hourly['time'], index) ?? DateTime.now().toUtc(),
      temperature: _getDouble(hourly['temperature_2m'], index) ?? 0.0,
      precipitationProbability:
          _getInt(hourly['precipitation_probability'], index),
      precipitation: _getDouble(hourly['precipitation'], index),
      weatherCode:
          _getInt(hourly['weather_code'] ?? hourly['weathercode'], index) ?? 0,
      humidity: _getInt(hourly['relative_humidity_2m'], index),
      windSpeed: _getDouble(hourly['wind_speed_10m'], index),
      uvIndex: _getDouble(hourly['uv_index'], index),
      pressure: _getDouble(hourly['pressure_msl'], index),
    );
  }

  static DateTime? _indexedTime(dynamic values, int index) {
    if (values is! List || index < 0 || index >= values.length) return null;
    final value = values[index];
    return value == null ? null : _parseLocalIso(value.toString());
  }

  static DateTime _parseLocalIso(String? str) {
    if (str == null || str.isEmpty) return DateTime.now().toUtc();
    final dt = DateTime.tryParse(str);
    if (dt == null) return DateTime.now().toUtc();
    return DateTime.utc(
        dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second);
  }

  static double? _getDouble(dynamic list, int index) {
    if (list == null || list is! List || index >= list.length) return null;
    final val = list[index];
    if (val == null) return null;
    return (val is num) ? val.toDouble() : double.tryParse(val.toString());
  }

  static int? _getInt(dynamic list, int index) {
    if (list == null || list is! List || index >= list.length) return null;
    final val = list[index];
    if (val == null) return null;
    return (val is num) ? val.round() : int.tryParse(val.toString());
  }
}

class DailyForecast {
  final DateTime date;
  final double maxTemp;
  final double minTemp;
  final int? precipitationProbability;
  final double? precipitationSum;
  final int weatherCode;
  final DateTime? sunrise;
  final DateTime? sunset;
  final double? uvIndexMax;
  final double? windSpeedMax;

  DailyForecast({
    required this.date,
    required this.maxTemp,
    required this.minTemp,
    this.precipitationProbability,
    this.precipitationSum,
    required this.weatherCode,
    this.sunrise,
    this.sunset,
    this.uvIndexMax,
    this.windSpeedMax,
  });

  factory DailyForecast.fromJson(Map<String, dynamic> json, int index) {
    final daily = json['daily'] ?? json;
    if (daily.isEmpty) {
      return DailyForecast(
        date: DateTime.now().toUtc().add(Duration(days: index)),
        maxTemp: 0,
        minTemp: 0,
        weatherCode: 0,
      );
    }

    return DailyForecast(
      date: HourlyForecast._indexedTime(daily['time'], index) ?? DateTime.now(),
      maxTemp:
          _getValue(daily['temperature_2m_max'], index, 'temperature_2m_max'),
      minTemp:
          _getValue(daily['temperature_2m_min'], index, 'temperature_2m_min'),
      precipitationProbability: _getIntValue(
          daily['precipitation_probability_max'] ??
              daily['precipitation_probability_mean'],
          index),
      precipitationSum: _getOptionalValue(daily['precipitation_sum'], index),
      weatherCode:
          _getIntValue(daily['weather_code'] ?? daily['weathercode'], index) ??
              0,
      sunrise: HourlyForecast._indexedTime(daily['sunrise'], index),
      sunset: HourlyForecast._indexedTime(daily['sunset'], index),
      uvIndexMax: _getValue(daily['uv_index_max'], index, 'uv_index_max'),
      windSpeedMax: _getValue(
          daily['wind_speed_10m_max'] ?? daily['wind_speed_10m'],
          index,
          'wind_speed_10m_max'),
    );
  }

  static double _getOptionalValue(dynamic list, int index) {
    if (list == null || list is! List || index >= list.length) return 0;
    final val = list[index];
    if (val == null) return 0;
    return (val is num) ? val.toDouble() : double.tryParse(val.toString()) ?? 0;
  }

  static double _getValue(dynamic list, int index, String key) {
    if (list == null || list is! List || index >= list.length) return 0;
    final val = list[index];
    if (val == null) return 0;
    return (val is num) ? val.toDouble() : double.tryParse(val.toString()) ?? 0;
  }

  static int? _getIntValue(dynamic list, int index) {
    if (list == null || list is! List || index >= list.length) return null;
    final val = list[index];
    if (val == null) return null;
    return (val is num) ? val.round() : int.tryParse(val.toString());
  }
}
