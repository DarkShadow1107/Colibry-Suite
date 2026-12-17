import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../models/weather_data.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'glass_container.dart';

class WeatherDetailGrid extends StatelessWidget {
  const WeatherDetailGrid({super.key});

  @override
  Widget build(BuildContext context) {
    final weather = context.watch<WeatherProvider>().currentWeather;
    final provider = context.watch<WeatherProvider>();
    final theme = context.watch<ThemeSettings>().colors;

    if (weather == null) return const SizedBox.shrink();

    // Compute pressure trend direction by comparing with nearest hour
    final pressureTrend = _getPressureTrend(provider, weather);
    final pressureTrendIcon = pressureTrend > 0
        ? LucideIcons.trendingUp
        : pressureTrend < 0
            ? LucideIcons.trendingDown
            : LucideIcons.minus;
    final pressureTrendColor = pressureTrend > 0
        ? const Color(0xFFFF8A65)
        : pressureTrend < 0
            ? const Color(0xFF64B5F6)
            : GlassColors.textMuted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'DETAILS',
            style: ZenithTextStyles.labelSmall(context)
                .copyWith(color: theme.secondary),
          ),
        ),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.0,
          children: [
            _DetailTile(
              icon: LucideIcons.wind,
              label: 'WIND',
              value: provider.displayWindSpeed.toStringAsFixed(1),
              subtitle:
                  '${provider.displayWindUnit} ${provider.getWindDirection(weather.windDirection)}',
              color: theme.primary,
            ),
            _DetailTile(
              icon: LucideIcons.droplets,
              label: 'HUMIDITY',
              value: '${weather.humidity}%',
              subtitle: weather.dewPoint != null
                  ? 'Dew ${weather.dewPoint!.toStringAsFixed(1)}°'
                  : '',
              color: theme.secondary,
            ),
            _DetailTile(
              icon: LucideIcons.gauge,
              label: 'PRESSURE',
              value: provider.displayPressure.toStringAsFixed(0),
              subtitle: provider.displayPressureUnit,
              color: theme.tertiary,
              trailing:
                  Icon(pressureTrendIcon, size: 12, color: pressureTrendColor),
            ),
            _DetailTile(
              icon: LucideIcons.eye,
              label: 'VISIBILITY',
              value: (weather.visibility / 1000).toStringAsFixed(1),
              subtitle: 'km',
              color: theme.primary,
            ),
            _DetailTile(
              icon: LucideIcons.thermometer,
              label: 'FEELS LIKE',
              value:
                  '${provider.displayFeelsLike.toStringAsFixed(0)}${provider.displayTempUnit}',
              subtitle: _feelsLikeDiff(weather, provider),
              color: theme.secondary,
            ),
            _DetailTile(
              icon: LucideIcons.cloud,
              label: 'CLOUD COVER',
              value:
                  weather.cloudCover != null ? '${weather.cloudCover}%' : '--',
              subtitle: '',
              color: theme.tertiary,
            ),
          ],
        ),
      ],
    );
  }

  double _getPressureTrend(WeatherProvider provider, WeatherData weather) {
    if (provider.hourlyForecast.length < 2) return 0;
    final now = weather.localTime;
    var currentIdx = 0;
    var closestDistance =
        now.difference(provider.hourlyForecast.first.time).abs();
    for (var i = 1; i < provider.hourlyForecast.length; i++) {
      final distance = now.difference(provider.hourlyForecast[i].time).abs();
      if (distance < closestDistance) {
        currentIdx = i;
        closestDistance = distance;
      }
    }
    if (currentIdx >= provider.hourlyForecast.length - 1) {
      return 0;
    }
    final currentPressure =
        provider.hourlyForecast[currentIdx].pressure ?? weather.pressure;
    final nextPressure = provider.hourlyForecast[currentIdx + 1].pressure;
    if (nextPressure == null) return 0;
    final delta = nextPressure - currentPressure;
    return delta.abs() < 0.5 ? 0 : delta;
  }

  String _feelsLikeDiff(WeatherData weather, WeatherProvider provider) {
    final diff = provider.temperatureUnit == 'fahrenheit'
        ? (weather.feelsLike - weather.temperature) * 9 / 5
        : weather.feelsLike - weather.temperature;
    if (diff.abs() < 0.5) return 'Similar';
    if (diff > 0) {
      return '+${diff.toStringAsFixed(1)}${provider.displayTempUnit} warmer';
    }
    return '${diff.toStringAsFixed(1)}${provider.displayTempUnit} cooler';
  }
}

class _DetailTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final Color color;
  final Widget? trailing;

  const _DetailTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.color,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      padding: const EdgeInsets.all(12),
      borderRadius: BorderRadius.circular(18),
      blurSigma: 12,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: color),
              if (trailing != null) ...[
                const SizedBox(width: 4),
                trailing!,
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: ZenithTextStyles.bodyMedium(context).copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle.isNotEmpty ? subtitle : label,
            style: ZenithTextStyles.bodySmall(context).copyWith(
              fontSize: 10,
              color: subtitle.isNotEmpty ? GlassColors.textMuted : color,
            ),
          ),
        ],
      ),
    );
  }
}
