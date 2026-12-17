import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/forecast_data.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../../utils/weather_icon_helper.dart';
import 'daily_detail_sheet.dart';

class DailyForecastTile extends StatelessWidget {
  const DailyForecastTile({super.key});

  static void _showDailyDetail(
      BuildContext context, DailyForecast day, List<HourlyForecast> hourlies) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DailyDetailSheet(forecast: day, hourlies: hourlies),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final theme = context.watch<ThemeSettings>().colors;
    final daily = provider.dailyForecast;

    if (daily.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            '7-DAY FORECAST',
            style: ZenithTextStyles.labelSmall(context)
                .copyWith(color: theme.secondary),
          ),
        ),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: daily.length,
          separatorBuilder: (_, __) => const SizedBox(height: 2),
          itemBuilder: (context, index) {
            final day = daily[index];
            return GestureDetector(
              onTap: () =>
                  _showDailyDetail(context, day, provider.hourlyForecast),
              child: _DailyItem(forecast: day, provider: provider),
            );
          },
        ),
      ],
    );
  }
}

class _DailyItem extends StatelessWidget {
  final DailyForecast forecast;
  final WeatherProvider provider;

  const _DailyItem({required this.forecast, required this.provider});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().colors;
    final now = provider.currentWeather?.localTime ?? DateTime.now().toUtc();
    final isToday = forecast.date.year == now.year &&
        forecast.date.month == now.month &&
        forecast.date.day == now.day;

    String dayLabel;
    if (isToday) {
      dayLabel = 'Today';
    } else {
      dayLabel = DateFormat('EEE').format(forecast.date);
    }

    final icon = WeatherIconHelper.getIcon(forecast.weatherCode, true);

    double maxTemp = forecast.maxTemp;
    double minTemp = forecast.minTemp;
    if (provider.temperatureUnit == 'fahrenheit') {
      maxTemp = (maxTemp * 9 / 5) + 32;
      minTemp = (minTemp * 9 / 5) + 32;
    }

    final tempRange = forecast.maxTemp - forecast.minTemp;
    final nowTemp = provider.currentWeather?.temperature ??
        (forecast.maxTemp + forecast.minTemp) / 2;
    double progress = tempRange > 0
        ? ((nowTemp - forecast.minTemp) / tempRange).clamp(0.0, 1.0)
        : 0.5;

    final hasPrecip = (forecast.precipitationSum ?? 0) > 0;

    final progressGradient = theme.gradientPrimaryToSecondary();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isToday ? GlassColors.glassWhiteSelected : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: isToday
            ? Border.all(color: theme.primary.withAlpha(60), width: 1.0)
            : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: Text(
              dayLabel,
              style: ZenithTextStyles.bodyMedium(context).copyWith(
                fontWeight: FontWeight.w600,
                color: isToday ? theme.primary : GlassColors.textPrimary,
              ),
            ),
          ),
          Icon(icon, size: 20, color: theme.secondary),
          const SizedBox(width: 8),
          if (forecast.precipitationProbability != null &&
              forecast.precipitationProbability! > 0)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(LucideIcons.droplet,
                    size: 12, color: GlassColors.accentAqua),
                const SizedBox(width: 2),
                Text(
                  '${forecast.precipitationProbability}%',
                  style: ZenithTextStyles.bodySmall(context).copyWith(
                    fontSize: 11,
                    color: GlassColors.accentAqua,
                  ),
                ),
                const SizedBox(width: 8),
              ],
            )
          else
            const SizedBox(width: 32),
          Expanded(
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: GlassColors.glassWhite,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: progress,
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      gradient: progressGradient,
                      color: progressGradient == null ? theme.primary : null,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 36,
            child: Text(
              '${minTemp.toStringAsFixed(0)}°',
              style: ZenithTextStyles.bodySmall(context),
              textAlign: TextAlign.right,
            ),
          ),
          const SizedBox(width: 4),
          SizedBox(
            width: 36,
            child: Text(
              '${maxTemp.toStringAsFixed(0)}°',
              style: ZenithTextStyles.bodyMedium(context).copyWith(
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.right,
            ),
          ),
          if (hasPrecip) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: GlassColors.accentAqua.withAlpha(30),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${forecast.precipitationSum!.toStringAsFixed(1)}mm',
                style: ZenithTextStyles.bodySmall(context).copyWith(
                  fontSize: 9,
                  color: GlassColors.accentAqua,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
