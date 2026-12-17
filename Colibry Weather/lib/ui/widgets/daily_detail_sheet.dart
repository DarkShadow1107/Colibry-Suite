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

class DailyDetailSheet extends StatelessWidget {
  final DailyForecast forecast;
  final List<HourlyForecast> hourlies;

  const DailyDetailSheet({
    super.key,
    required this.forecast,
    required this.hourlies,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final theme = context.watch<ThemeSettings>().colors;

    final dateStr = DateFormat('EEEE, MMMM d').format(forecast.date);

    double maxT = forecast.maxTemp;
    double minT = forecast.minTemp;
    if (provider.temperatureUnit == 'fahrenheit') {
      maxT = (maxT * 9 / 5) + 32;
      minT = (minT * 9 / 5) + 32;
    }

    double wind = forecast.windSpeedMax ?? 0;
    if (provider.windSpeedUnit == 'mph') {
      wind = wind * 0.621371;
    }

    final dayHourlies = hourlies
        .where((h) =>
            h.time.year == forecast.date.year &&
            h.time.month == forecast.date.month &&
            h.time.day == forecast.date.day)
        .toList();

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
                dateStr,
                style: ZenithTextStyles.bodyMedium(context)
                    .copyWith(color: GlassColors.textMuted),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(WeatherIconHelper.getIcon(forecast.weatherCode, true),
                      size: 40, color: theme.secondary),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'H ${maxT.toStringAsFixed(0)}°  L ${minT.toStringAsFixed(0)}°',
                        style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: Colors.white),
                      ),
                      Text(
                        'Feels like H ${maxT.toStringAsFixed(0)}° / L ${minT.toStringAsFixed(0)}°',
                        style: const TextStyle(
                            fontSize: 13, color: GlassColors.textMuted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                _statPill(context, theme, LucideIcons.wind,
                    '${wind.toStringAsFixed(1)} ${provider.displayWindUnit}'),
                const SizedBox(width: 8),
                if (forecast.precipitationProbability != null)
                  _statPill(context, theme, LucideIcons.droplets,
                      '${forecast.precipitationProbability}%'),
                const SizedBox(width: 8),
                if (forecast.uvIndexMax != null)
                  _statPill(context, theme, LucideIcons.sun,
                      'UV ${forecast.uvIndexMax!.toStringAsFixed(1)}'),
              ],
            ),
            if (dayHourlies.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('HOURLY BREAKDOWN',
                  style: ZenithTextStyles.labelSmall(context)
                      .copyWith(color: theme.secondary)),
              const SizedBox(height: 8),
              SizedBox(
                height: 80,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: dayHourlies.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 4),
                  itemBuilder: (ctx, i) {
                    final h = dayHourlies[i];
                    double t = h.temperature;
                    if (provider.temperatureUnit == 'fahrenheit')
                      t = (t * 9 / 5) + 32;
                    return Container(
                      width: 52,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: GlassColors.glassWhite,
                        borderRadius: BorderRadius.circular(10),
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
                            style: const TextStyle(
                                fontSize: 9, color: GlassColors.textMuted),
                          ),
                          Icon(WeatherIconHelper.getIcon(h.weatherCode, true),
                              size: 14, color: GlassColors.textSecondary),
                          Text('${t.toStringAsFixed(0)}°',
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 16),
            _buildSummary(context, provider, theme),
          ],
        ),
      ),
    );
  }

  Widget _statPill(BuildContext context, ZenithThemeColors theme, IconData icon,
      String text) {
    return GlassContainer(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      borderRadius: BorderRadius.circular(10),
      blurSigma: 8,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: theme.primary),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 11, color: Colors.white)),
        ],
      ),
    );
  }

  Widget _buildSummary(
      BuildContext context, WeatherProvider provider, ZenithThemeColors theme) {
    return GlassContainer(
      padding: const EdgeInsets.all(14),
      borderRadius: BorderRadius.circular(16),
      blurSigma: 10,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('DAILY SUMMARY',
              style: TextStyle(
                  fontSize: 11,
                  color: theme.secondary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1)),
          const SizedBox(height: 8),
          Text(
            _summaryText(),
            style: const TextStyle(
                fontSize: 13, color: GlassColors.textSecondary, height: 1.4),
          ),
        ],
      ),
    );
  }

  String _summaryText() {
    final parts = <String>[];
    if (forecast.precipitationProbability != null &&
        forecast.precipitationProbability! > 30) {
      parts.add(
          '${forecast.precipitationProbability}% chance of precipitation (${forecast.precipitationSum?.toStringAsFixed(1) ?? '--'}mm)');
    }
    if (forecast.uvIndexMax != null && forecast.uvIndexMax! > 5) {
      parts.add(
          'UV index ${forecast.uvIndexMax!.toStringAsFixed(1)} — high sun protection needed');
    }
    if (forecast.windSpeedMax != null && forecast.windSpeedMax! > 30) {
      parts.add(
          'Wind gusts up to ${forecast.windSpeedMax!.toStringAsFixed(0)} km/h');
    }
    if (parts.isEmpty) {
      parts.add('A quiet weather day');
    }
    return parts.join(' • ');
  }
}
