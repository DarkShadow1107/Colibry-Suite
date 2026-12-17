import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../../models/sky_cycle.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'glass_container.dart';

class SunriseSunsetCard extends StatelessWidget {
  const SunriseSunsetCard({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final theme = context.watch<ThemeSettings>().colors;
    final daily = provider.dailyForecast;

    if (daily.isEmpty) return const SizedBox.shrink();

    final today = daily.first;
    if (today.sunrise == null || today.sunset == null)
      return const SizedBox.shrink();

    final weather = provider.currentWeather;
    final location = provider.currentLocation;
    final moonTimes = weather == null || location == null
        ? const MoonTimes()
        : SkyEvents.moonTimes(
            localDate: weather.localTime,
            utcOffsetSeconds: weather.utcOffsetSeconds,
            latitude: location.latitude,
            longitude: location.longitude,
          );

    final sunriseTime = DateFormat('hh:mm a').format(today.sunrise!);
    final sunsetTime = DateFormat('hh:mm a').format(today.sunset!);

    final locationLocalTime =
        provider.currentWeather?.localTime ?? DateTime.now().toUtc();
    final isSunUp = locationLocalTime.isAfter(today.sunrise!) &&
        locationLocalTime.isBefore(today.sunset!);

    final goldenHour = today.sunset?.subtract(const Duration(hours: 1));
    final goldenHourTime =
        goldenHour != null ? DateFormat('hh:mm a').format(goldenHour) : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'SUNRISE & SUNSET',
            style: ZenithTextStyles.labelSmall(context)
                .copyWith(color: theme.secondary),
          ),
        ),
        GlassContainer(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _sunItem(
                    context,
                    LucideIcons.sunrise,
                    'Sunrise',
                    sunriseTime,
                    theme.primary,
                  ),
                  Container(
                    width: 60,
                    height: 40,
                    decoration: BoxDecoration(
                      color: GlassColors.glassWhite,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Icon(
                      isSunUp ? LucideIcons.sun : LucideIcons.moon,
                      color: isSunUp ? theme.secondary : theme.primary,
                      size: 20,
                    ),
                  ),
                  _sunItem(
                    context,
                    LucideIcons.sunset,
                    'Sunset',
                    sunsetTime,
                    theme.tertiary,
                  ),
                ],
              ),
              if (goldenHourTime != null) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(LucideIcons.sun,
                        size: 14, color: GlassColors.accentOrange),
                    const SizedBox(width: 6),
                    Text(
                      'Golden Hour: $goldenHourTime',
                      style: ZenithTextStyles.bodySmall(context).copyWith(
                        color: GlassColors.accentOrange,
                      ),
                    ),
                  ],
                ),
              ],
              if (moonTimes.rise != null || moonTimes.set != null) ...[
                const SizedBox(height: 16),
                Divider(color: theme.secondary.withAlpha(35), height: 1),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    if (moonTimes.rise != null)
                      _sunItem(
                        context,
                        LucideIcons.moon,
                        'Moonrise',
                        DateFormat('hh:mm a').format(moonTimes.rise!),
                        theme.secondary,
                      ),
                    if (moonTimes.set != null)
                      _sunItem(
                        context,
                        LucideIcons.moon,
                        'Moonset',
                        DateFormat('hh:mm a').format(moonTimes.set!),
                        theme.primary,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Moonrise and moonset are calculated for this location.',
                  style: ZenithTextStyles.bodySmall(context).copyWith(
                    color: theme.secondary.withAlpha(150),
                    fontSize: 10,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _sunItem(
    BuildContext context,
    IconData icon,
    String label,
    String time,
    Color color,
  ) {
    return Column(
      children: [
        Icon(icon, size: 28, color: color),
        const SizedBox(height: 4),
        Text(
          time,
          style: ZenithTextStyles.bodyMedium(context).copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: color,
          ),
        ),
        Text(
          label,
          style: ZenithTextStyles.bodySmall(context).copyWith(fontSize: 11),
        ),
      ],
    );
  }
}
