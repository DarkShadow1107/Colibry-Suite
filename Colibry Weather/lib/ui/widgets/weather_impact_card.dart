import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../models/weather_data.dart';
import '../../models/forecast_data.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/text_styles.dart';
import 'glass_container.dart';

class WeatherImpactCard extends StatelessWidget {
  const WeatherImpactCard({super.key});

  @override
  Widget build(BuildContext context) {
    final weather = context.select<WeatherProvider, WeatherData?>(
      (provider) => provider.currentWeather,
    );
    final hourly = context.select<WeatherProvider, List<HourlyForecast>>(
      (provider) => provider.hourlyForecast,
    );
    final theme = context.watch<ThemeSettings>().colors;

    if (weather == null) return const SizedBox.shrink();

    final impacts = _getImpacts(weather, hourly);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'TODAY\'S IMPACT',
            style: ZenithTextStyles.labelSmall(context)
                .copyWith(color: theme.secondary),
          ),
        ),
        if (impacts.isEmpty)
          GlassContainer(
            padding: const EdgeInsets.all(16),
            borderRadius: BorderRadius.circular(16),
            blurSigma: 10,
            child: Row(
              children: [
                Icon(LucideIcons.sun, size: 20, color: theme.secondary),
                const SizedBox(width: 12),
                const Text('Good weather conditions',
                    style: TextStyle(color: Colors.white70, fontSize: 14)),
              ],
            ),
          )
        else
          ...impacts.map((impact) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _ImpactTile(impact: impact, theme: theme),
              )),
      ],
    );
  }

  List<_WeatherImpact> _getImpacts(
    WeatherData weather,
    List<HourlyForecast> hourly,
  ) {
    final list = <_WeatherImpact>[];

    // UV alert
    if (weather.uvIndex > 3) {
      list.add(_WeatherImpact(
        icon: LucideIcons.sun,
        title: weather.uvIndex > 7 ? 'Extreme UV' : 'High UV',
        description: weather.uvIndex > 7
            ? 'Stay indoors between 10AM-4PM. Use SPF 50+ sunscreen.'
            : 'Use SPF 30+ sunscreen. Wear sunglasses and a hat.',
        severity:
            weather.uvIndex > 7 ? _ImpactSeverity.high : _ImpactSeverity.medium,
      ));
    }

    // Rain alert
    if (weather.precipitation != null && weather.precipitation! > 0) {
      final firstRain = hourly.indexWhere((h) =>
          h.precipitationProbability != null &&
          h.precipitationProbability! > 30);
      final timeStr =
          firstRain >= 0 ? _timeString(hourly[firstRain].time) : 'today';
      list.add(_WeatherImpact(
        icon: LucideIcons.umbrella,
        title: 'Rain expected $timeStr',
        description: weather.precipitation! > 5
            ? 'Heavy rain — carry an umbrella and wear waterproof shoes.'
            : 'Light rain — a compact umbrella is recommended.',
        severity: weather.precipitation! > 5
            ? _ImpactSeverity.high
            : _ImpactSeverity.medium,
      ));
    }

    // Heat alert
    if (weather.temperature > 35) {
      list.add(const _WeatherImpact(
        icon: LucideIcons.thermometer,
        title: 'Extreme heat',
        description:
            'Stay hydrated. Avoid strenuous outdoor activity. Seek shade or AC.',
        severity: _ImpactSeverity.high,
      ));
    } else if (weather.temperature > 30) {
      list.add(const _WeatherImpact(
        icon: LucideIcons.thermometer,
        title: 'Hot day',
        description:
            'Drink plenty of water. Wear light, loose clothing. Limit sun exposure.',
        severity: _ImpactSeverity.medium,
      ));
    }

    // Cold alert
    if (weather.temperature < 0) {
      list.add(const _WeatherImpact(
        icon: LucideIcons.snowflake,
        title: 'Freezing temperatures',
        description:
            'Dress in layers. Watch for icy surfaces. Cover exposed skin.',
        severity: _ImpactSeverity.high,
      ));
    } else if (weather.temperature < 5) {
      list.add(const _WeatherImpact(
        icon: LucideIcons.snowflake,
        title: 'Chilly day',
        description: 'Bring a warm jacket. Keep extremities covered.',
        severity: _ImpactSeverity.low,
      ));
    }

    // Wind alert
    if (weather.windSpeed > 50) {
      list.add(const _WeatherImpact(
        icon: LucideIcons.wind,
        title: 'Strong winds',
        description:
            'Secure loose outdoor items. Cycling/walking may be difficult.',
        severity: _ImpactSeverity.high,
      ));
    } else if (weather.windSpeed > 30) {
      list.add(const _WeatherImpact(
        icon: LucideIcons.wind,
        title: 'Windy conditions',
        description:
            'Wind chill makes it feel colder. Hold onto hats and light items.',
        severity: _ImpactSeverity.low,
      ));
    }

    // Storm alert
    if (weather.weatherCode >= 95) {
      list.add(const _WeatherImpact(
        icon: LucideIcons.cloudLightning,
        title: 'Thunderstorm warning',
        description:
            'Seek shelter indoors. Avoid open areas and tall objects. Unplug electronics.',
        severity: _ImpactSeverity.high,
      ));
    }

    // Snow / ice
    if (weather.weatherCode >= 71 && weather.weatherCode <= 77) {
      list.add(const _WeatherImpact(
        icon: LucideIcons.cloudSnow,
        title: 'Snowfall expected',
        description:
            'Allow extra travel time. Wear boots with grip. Check road conditions.',
        severity: _ImpactSeverity.high,
      ));
    }

    // Fog
    if (weather.weatherCode >= 45 && weather.weatherCode <= 48) {
      list.add(const _WeatherImpact(
        icon: LucideIcons.cloudFog,
        title: 'Reduced visibility',
        description:
            'Low visibility from fog. Use low-beam headlights. Reduce speed while driving.',
        severity: _ImpactSeverity.high,
      ));
    }

    return list;
  }

  String _timeString(DateTime dt) {
    final now = DateTime.now();
    if (dt.day == now.day && dt.hour == now.hour) return 'now';
    if (dt.day == now.day) {
      if (dt.hour < 12) return 'at ${dt.hour}AM';
      return dt.hour == 12 ? 'at 12PM' : 'at ${dt.hour - 12}PM';
    }
    return 'tomorrow';
  }
}

enum _ImpactSeverity { low, medium, high }

class _WeatherImpact {
  final IconData icon;
  final String title;
  final String description;
  final _ImpactSeverity severity;

  const _WeatherImpact({
    required this.icon,
    required this.title,
    required this.description,
    required this.severity,
  });
}

class _ImpactTile extends StatelessWidget {
  final _WeatherImpact impact;
  final ZenithThemeColors theme;

  const _ImpactTile({required this.impact, required this.theme});

  @override
  Widget build(BuildContext context) {
    final color = switch (impact.severity) {
      _ImpactSeverity.high => const Color(0xFFFF5252),
      _ImpactSeverity.medium => const Color(0xFFFFD740),
      _ImpactSeverity.low => theme.secondary,
    };

    return GlassContainer(
      padding: const EdgeInsets.all(14),
      borderRadius: BorderRadius.circular(16),
      blurSigma: 10,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withAlpha(40),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(impact.icon, size: 18, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      impact.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: color.withAlpha(30),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        impact.severity == _ImpactSeverity.high
                            ? 'ALERT'
                            : impact.severity == _ImpactSeverity.medium
                                ? 'CAUTION'
                                : 'INFO',
                        style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w700,
                            color: color,
                            letterSpacing: 0.8),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  impact.description,
                  style: const TextStyle(
                      fontSize: 12, color: Colors.white70, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
