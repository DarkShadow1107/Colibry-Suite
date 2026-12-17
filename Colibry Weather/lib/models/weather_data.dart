class WeatherData {
  final double temperature;
  final double feelsLike;
  final int humidity;
  final double windSpeed;
  final int windDirection;
  final double pressure;
  final double uvIndex;
  final double visibility;
  final int weatherCode;
  final String weatherDescription;
  final double? precipitation;
  final int? cloudCover;
  final double? dewPoint;
  final DateTime timestamp;
  final bool isDay;
  final int utcOffsetSeconds;
  final String? timeZone;

  WeatherData({
    required this.temperature,
    required this.feelsLike,
    required this.humidity,
    required this.windSpeed,
    required this.windDirection,
    required this.pressure,
    required this.uvIndex,
    required this.visibility,
    required this.weatherCode,
    required this.weatherDescription,
    this.precipitation,
    this.cloudCover,
    this.dewPoint,
    required this.timestamp,
    required this.isDay,
    this.utcOffsetSeconds = 0,
    this.timeZone,
  });

  /// Calculates the current local time at the weather location as a pure wall-clock DateTime
  DateTime get localTime {
    final nowUtc =
        DateTime.now().toUtc().add(Duration(seconds: utcOffsetSeconds));
    return DateTime.utc(nowUtc.year, nowUtc.month, nowUtc.day, nowUtc.hour,
        nowUtc.minute, nowUtc.second);
  }

  factory WeatherData.fromJson(Map<String, dynamic> json,
      {DateTime? timestamp}) {
    final current = json['current'] ?? json;
    final currentWeather = current['current_weather'] ?? {};
    final hourly = json['hourly'] ?? {};
    final utcOffset = (json['utc_offset_seconds'] ?? 0) as int;

    List<dynamic> list(dynamic v) => v is List ? v : const [];

    final weatherCode = (currentWeather['weathercode'] ??
        current['weather_code'] ??
        current['weathercode'] ??
        0) as int;
    final isDay = (currentWeather['is_day'] ?? current['is_day'] ?? 1) == 1;

    return WeatherData(
      temperature:
          (currentWeather['temperature'] ?? current['temperature_2m'] ?? 0)
              .toDouble(),
      feelsLike: (current['apparent_temperature'] ??
              currentWeather['apparent_temperature'] ??
              currentWeather['temperature'] ??
              current['temperature_2m'] ??
              0)
          .toDouble(),
      humidity: (current['relative_humidity_2m'] ??
          current['relativehumidity_2m'] ??
          list(hourly['relative_humidity_2m']).lastOrNull ??
          0) as int,
      windSpeed: (currentWeather['windspeed'] ?? current['wind_speed_10m'] ?? 0)
          .toDouble(),
      windDirection: (currentWeather['winddirection'] ??
          current['wind_direction_10m'] ??
          0) as int,
      pressure: (current['pressure_msl'] ??
              currentWeather['pressure_msl'] ??
              current['surface_pressure'] ??
              0)
          .toDouble(),
      uvIndex: (current['uv_index'] ?? list(hourly['uv_index']).lastOrNull ?? 0)
          .toDouble(),
      visibility: (current['visibility'] ??
              list(hourly['visibility']).lastOrNull ??
              10000)
          .toDouble(),
      weatherCode: weatherCode,
      weatherDescription: _weatherCodeToString(weatherCode),
      precipitation:
          (current['precipitation'] ?? list(hourly['precipitation']).lastOrNull)
              ?.toDouble(),
      cloudCover:
          (current['cloud_cover'] ?? list(hourly['cloud_cover']).lastOrNull)
              ?.toInt(),
      dewPoint:
          (current['dew_point_2m'] ?? list(hourly['dew_point_2m']).lastOrNull)
              ?.toDouble(),
      timestamp: timestamp ?? DateTime.now(),
      isDay: isDay,
      utcOffsetSeconds: utcOffset,
      timeZone: json['timezone'] as String?,
    );
  }

  static String _weatherCodeToString(int code) {
    switch (code) {
      case 0:
        return 'Clear sky';
      case 1:
        return 'Mainly clear';
      case 2:
        return 'Partly cloudy';
      case 3:
        return 'Overcast';
      case 45:
      case 48:
        return 'Foggy';
      case 51:
        return 'Light drizzle';
      case 53:
        return 'Moderate drizzle';
      case 55:
        return 'Dense drizzle';
      case 56:
        return 'Light freezing drizzle';
      case 57:
        return 'Dense freezing drizzle';
      case 61:
        return 'Slight rain';
      case 63:
        return 'Moderate rain';
      case 65:
        return 'Heavy rain';
      case 66:
        return 'Light freezing rain';
      case 67:
        return 'Heavy freezing rain';
      case 71:
        return 'Slight snowfall';
      case 73:
        return 'Moderate snowfall';
      case 75:
        return 'Heavy snowfall';
      case 77:
        return 'Snow grains';
      case 80:
        return 'Slight rain showers';
      case 81:
        return 'Moderate rain showers';
      case 82:
        return 'Violent rain showers';
      case 85:
        return 'Slight snow showers';
      case 86:
        return 'Heavy snow showers';
      case 95:
        return 'Thunderstorm';
      case 96:
        return 'Thunderstorm with slight hail';
      case 99:
        return 'Thunderstorm with heavy hail';
      default:
        return 'Unknown';
    }
  }
}
