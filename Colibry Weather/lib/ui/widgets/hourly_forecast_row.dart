import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../models/forecast_data.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../../utils/weather_icon_helper.dart';
import 'hourly_detail_sheet.dart';

class HourlyForecastRow extends StatelessWidget {
  const HourlyForecastRow({super.key});

  static void _showHourlyDetail(BuildContext context, HourlyForecast hour) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => HourlyDetailSheet(forecast: hour),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final theme = context.watch<ThemeSettings>().colors;
    final hourly = provider.hourlyForecast;
    final locationLocalTime =
        provider.currentWeather?.localTime ?? DateTime.now();

    final visible = hourly
        .where((h) => h.time
            .isAfter(locationLocalTime.subtract(const Duration(hours: 1))))
        .toList();

    if (visible.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'HOURLY FORECAST',
            style: ZenithTextStyles.labelSmall(context)
                .copyWith(color: theme.secondary),
          ),
        ),
        SizedBox(
          height: 96,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: visible.length.clamp(0, 24),
            separatorBuilder: (_, __) => const SizedBox(width: 4),
            itemBuilder: (context, index) {
              final hour = visible[index];
              return GestureDetector(
                onTap: () => _showHourlyDetail(context, hour),
                child: _HourlyItem(
                  forecast: hour,
                  provider: provider,
                  locationLocalTime: locationLocalTime,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _HourlyItem extends StatelessWidget {
  final HourlyForecast forecast;
  final WeatherProvider provider;
  final DateTime locationLocalTime;

  const _HourlyItem({
    required this.forecast,
    required this.provider,
    required this.locationLocalTime,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().colors;
    final isNow = forecast.time.hour == locationLocalTime.hour &&
        forecast.time.day == locationLocalTime.day;

    String timeLabel;
    if (isNow) {
      timeLabel = 'Now';
    } else if (forecast.time.hour == 0) {
      timeLabel = '12AM';
    } else if (forecast.time.hour < 12) {
      timeLabel = '${forecast.time.hour}AM';
    } else if (forecast.time.hour == 12) {
      timeLabel = '12PM';
    } else {
      timeLabel = '${forecast.time.hour - 12}PM';
    }

    double tempCelsius = forecast.temperature;
    double displayTemp;
    if (provider.temperatureUnit == 'fahrenheit') {
      displayTemp = (tempCelsius * 9 / 5) + 32;
    } else {
      displayTemp = tempCelsius;
    }

    final icon = WeatherIconHelper.getIcon(forecast.weatherCode, true);

    return Container(
      width: 60,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: isNow ? GlassColors.glassWhiteSelected : GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isNow ? theme.primary.withAlpha(80) : GlassColors.glassBorder,
          width: 1.0,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            timeLabel,
            style: ZenithTextStyles.bodySmall(context).copyWith(
              fontSize: 11,
              color: isNow ? theme.primary : GlassColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Icon(icon,
              size: 20,
              color: isNow ? theme.primary : GlassColors.textSecondary),
          const SizedBox(height: 4),
          Text(
            '${displayTemp.toStringAsFixed(0)}°',
            style: ZenithTextStyles.bodyMedium(context).copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isNow ? theme.primary : GlassColors.textPrimary,
            ),
          ),
          if (forecast.precipitationProbability != null &&
              forecast.precipitationProbability! > 0) ...[
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(LucideIcons.droplet,
                    size: 8, color: GlassColors.accentAqua),
                const SizedBox(width: 2),
                Text(
                  '${forecast.precipitationProbability}%',
                  style: ZenithTextStyles.bodySmall(context).copyWith(
                    fontSize: 9,
                    color: GlassColors.accentAqua,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
