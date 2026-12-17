import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../models/forecast_data.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../../utils/weather_icon_helper.dart';
import 'glass_container.dart';

class HourlyDetailSheet extends StatelessWidget {
  final HourlyForecast forecast;

  const HourlyDetailSheet({super.key, required this.forecast});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final theme = context.watch<ThemeSettings>().colors;

    final timeStr = DateFormat('EEEE, MMM d · h:mm a').format(forecast.time);

    double temp = forecast.temperature;
    if (provider.temperatureUnit == 'fahrenheit') {
      temp = (temp * 9 / 5) + 32;
    }

    double wind = forecast.windSpeed ?? 0;
    if (provider.windSpeedUnit == 'mph') {
      wind = wind * 0.621371;
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      decoration: const BoxDecoration(
        color: GlassColors.backgroundCard,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                timeStr,
                style: ZenithTextStyles.bodySmall(context)
                    .copyWith(color: GlassColors.textMuted),
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: Column(
                children: [
                  Icon(
                    WeatherIconHelper.getIcon(forecast.weatherCode, true),
                    size: 48,
                    color: theme.secondary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${temp.toStringAsFixed(1)}${provider.displayTempUnit}',
                    style: const TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.w700,
                        color: Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 3.5,
              children: [
                _miniTile(context, theme, LucideIcons.droplets, 'Humidity',
                    '${forecast.humidity ?? '--'}%'),
                _miniTile(context, theme, LucideIcons.wind, 'Wind',
                    '${wind.toStringAsFixed(1)} ${provider.displayWindUnit}'),
                if (forecast.precipitationProbability != null)
                  _miniTile(context, theme, LucideIcons.cloudRain, 'Rain',
                      '${forecast.precipitationProbability}%')
                else
                  _miniTile(context, theme, LucideIcons.cloud, 'Cloud Cover',
                      '${forecast.precipitation ?? '--'}'),
                _miniTile(context, theme, LucideIcons.sun, 'UV Index',
                    forecast.uvIndex?.toStringAsFixed(1) ?? '--'),
              ],
            ),
            const SizedBox(height: 16),
            _buildHourlyNeighbors(context, provider, theme),
          ],
        ),
      ),
    );
  }

  Widget _miniTile(BuildContext context, ZenithThemeColors theme, IconData icon,
      String label, String value) {
    return GlassContainer(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      borderRadius: BorderRadius.circular(12),
      blurSigma: 10,
      child: Row(
        children: [
          Icon(icon, size: 14, color: theme.primary),
          const SizedBox(width: 8),
          Text(label,
              style:
                  ZenithTextStyles.bodySmall(context).copyWith(fontSize: 11)),
          const Spacer(),
          Text(value,
              style: ZenithTextStyles.bodySmall(context)
                  .copyWith(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildHourlyNeighbors(
      BuildContext context, WeatherProvider provider, ZenithThemeColors theme) {
    final allHours = provider.hourlyForecast;
    final idx = allHours.indexWhere((h) =>
        h.time.hour == forecast.time.hour && h.time.day == forecast.time.day);
    if (idx < 0) return const SizedBox.shrink();

    final start = (idx - 3).clamp(0, allHours.length - 6);
    final neighbors =
        allHours.sublist(start, (start + 6).clamp(0, allHours.length));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('AROUND THIS TIME',
            style: ZenithTextStyles.labelSmall(context)
                .copyWith(color: theme.secondary)),
        const SizedBox(height: 8),
        SizedBox(
          height: 60,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: neighbors.length,
            separatorBuilder: (_, __) => const SizedBox(width: 4),
            itemBuilder: (ctx, i) {
              final h = neighbors[i];
              double t = h.temperature;
              if (provider.temperatureUnit == 'fahrenheit')
                t = (t * 9 / 5) + 32;
              final isCenter = h.time.hour == forecast.time.hour;
              return Container(
                width: 48,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: isCenter
                      ? GlassColors.glassWhiteSelected
                      : GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(10),
                  border: isCenter
                      ? Border.all(color: theme.primary.withAlpha(80))
                      : null,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      h.time.hour == 0
                          ? '12AM'
                          : h.time.hour < 12
                              ? '${h.time.hour}AM'
                              : h.time.hour == 12
                                  ? '12PM'
                                  : '${h.time.hour - 12}PM',
                      style: TextStyle(
                          fontSize: 9,
                          color:
                              isCenter ? theme.primary : GlassColors.textMuted),
                    ),
                    Icon(WeatherIconHelper.getIcon(h.weatherCode, true),
                        size: 14,
                        color: isCenter
                            ? theme.primary
                            : GlassColors.textSecondary),
                    Text('${t.toStringAsFixed(0)}°',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isCenter ? theme.primary : Colors.white)),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
