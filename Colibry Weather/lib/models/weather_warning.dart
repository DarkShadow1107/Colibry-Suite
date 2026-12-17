import 'weather_data.dart';

enum WarningSeverity { advisory, watch, warning, severe }

class WeatherWarning {
  final String title;
  final String description;
  final WarningSeverity severity;
  final String iconName;

  const WeatherWarning({
    required this.title,
    required this.description,
    required this.severity,
    required this.iconName,
  });

  String get severityLabel => switch (severity) {
        WarningSeverity.advisory => 'ADVISORY',
        WarningSeverity.watch => 'WATCH',
        WarningSeverity.warning => 'WARNING',
        WarningSeverity.severe => 'SEVERE',
      };
}

List<WeatherWarning> deriveWarnings(WeatherData weather) {
  final list = <WeatherWarning>[];

  // Thunderstorm
  if (weather.weatherCode >= 95) {
    list.add(WeatherWarning(
      title: 'Thunderstorm Warning',
      description: weather.weatherCode >= 96
          ? 'Severe thunderstorm with hail. Seek shelter indoors immediately.'
          : 'Thunderstorm in the area. Stay indoors and avoid open areas.',
      severity: WarningSeverity.severe,
      iconName: 'cloudLightning',
    ));
  }

  // Heat
  if (weather.temperature > 35) {
    list.add(const WeatherWarning(
      title: 'Heat Warning',
      description: 'Very high temperatures. Stay hydrated, avoid sun exposure.',
      severity: WarningSeverity.warning,
      iconName: 'thermometer',
    ));
  } else if (weather.temperature > 30) {
    list.add(const WeatherWarning(
      title: 'Hot Conditions',
      description: 'Warm temperatures expected. Drink plenty of water.',
      severity: WarningSeverity.watch,
      iconName: 'thermometer',
    ));
  }

  // Cold
  if (weather.temperature < -5) {
    list.add(const WeatherWarning(
      title: 'Cold Weather Warning',
      description:
          'Very cold conditions. Dress in layers and cover exposed skin.',
      severity: WarningSeverity.warning,
      iconName: 'snowflake',
    ));
  } else if (weather.temperature < 0) {
    list.add(const WeatherWarning(
      title: 'Freezing Conditions',
      description: 'Temperatures below freezing. Watch for ice on surfaces.',
      severity: WarningSeverity.watch,
      iconName: 'snowflake',
    ));
  }

  // Rain
  if (weather.precipitation != null && weather.precipitation! > 10) {
    list.add(const WeatherWarning(
      title: 'Heavy Rainfall',
      description:
          'Significant rainfall expected. Be cautious of localized flooding.',
      severity: WarningSeverity.warning,
      iconName: 'cloudRain',
    ));
  } else if (weather.precipitation != null && weather.precipitation! > 5) {
    list.add(const WeatherWarning(
      title: 'Moderate Rain',
      description:
          'Rain expected. Carry an umbrella and allow extra travel time.',
      severity: WarningSeverity.advisory,
      iconName: 'cloudRain',
    ));
  }

  // High wind
  if (weather.windSpeed > 60) {
    list.add(const WeatherWarning(
      title: 'High Wind Warning',
      description: 'Damaging winds expected. Secure loose outdoor items.',
      severity: WarningSeverity.warning,
      iconName: 'wind',
    ));
  } else if (weather.windSpeed > 40) {
    list.add(const WeatherWarning(
      title: 'Wind Advisory',
      description: 'Strong winds may affect travel. Hold onto loose objects.',
      severity: WarningSeverity.watch,
      iconName: 'wind',
    ));
  }

  // Fog
  if (weather.weatherCode >= 45 && weather.weatherCode <= 48) {
    list.add(const WeatherWarning(
      title: 'Dense Fog Advisory',
      description:
          'Low visibility from fog. Use low-beam headlights and reduce speed.',
      severity: WarningSeverity.warning,
      iconName: 'cloudFog',
    ));
  }

  // High UV
  if (weather.uvIndex > 7) {
    list.add(WeatherWarning(
      title: 'High UV Index',
      description: weather.uvIndex > 10
          ? 'Extreme UV. Avoid sun exposure 10AM-4PM. Use SPF 50+.'
          : 'Very high UV. Wear SPF 30+, sunglasses, and a hat.',
      severity: weather.uvIndex > 10
          ? WarningSeverity.severe
          : WarningSeverity.warning,
      iconName: 'sun',
    ));
  }

  // High humidity + heat
  if (weather.temperature > 28 && weather.humidity > 80) {
    list.add(const WeatherWarning(
      title: 'High Humidity',
      description:
          'Sticky conditions with high humidity. Feels hotter than actual temperature.',
      severity: WarningSeverity.advisory,
      iconName: 'thermometer',
    ));
  }

  // Low visibility
  if (weather.visibility < 1000) {
    list.add(const WeatherWarning(
      title: 'Low Visibility',
      description:
          'Visibility under 1 km. Drive with caution and use fog lights.',
      severity: WarningSeverity.warning,
      iconName: 'cloudFog',
    ));
  } else if (weather.visibility < 5000) {
    list.add(const WeatherWarning(
      title: 'Reduced Visibility',
      description: 'Limited visibility. Be extra cautious while driving.',
      severity: WarningSeverity.advisory,
      iconName: 'cloudFog',
    ));
  }

  // Snow
  if (weather.weatherCode >= 71 && weather.weatherCode <= 77) {
    list.add(WeatherWarning(
      title: 'Snowfall',
      description: weather.weatherCode >= 75
          ? 'Heavy snowfall expected. Avoid travel if possible.'
          : 'Snow in the area. Drive carefully and allow extra time.',
      severity: weather.weatherCode >= 75
          ? WarningSeverity.warning
          : WarningSeverity.watch,
      iconName: 'snowflake',
    ));
  }

  // Storm (ready for thunderstorm, not active yet)
  if (weather.weatherCode >= 80 && weather.weatherCode <= 82) {
    list.add(WeatherWarning(
      title: 'Rain Showers',
      description: weather.weatherCode >= 82
          ? 'Violent rain showers. Seek shelter and avoid flooding areas.'
          : 'Rain showers expected. Carry an umbrella.',
      severity: weather.weatherCode >= 82
          ? WarningSeverity.warning
          : WarningSeverity.advisory,
      iconName: 'cloudRain',
    ));
  }

  // Pressure drop (storm approaching)
  if (weather.pressure < 1000) {
    list.add(const WeatherWarning(
      title: 'Low Pressure System',
      description: 'Low atmospheric pressure. Stormy conditions may develop.',
      severity: WarningSeverity.advisory,
      iconName: 'wind',
    ));
  }

  return list;
}
