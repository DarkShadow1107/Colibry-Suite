import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'glass_container.dart';

class AirQualityCard extends StatelessWidget {
  const AirQualityCard({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final theme = context.watch<ThemeSettings>().colors;

    if (provider.airQualityState == LoadingState.idle) {
      return const SizedBox.shrink();
    }

    if (provider.airQualityState == LoadingState.loading) {
      return const GlassContainer(
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }

    if (provider.airQualityState == LoadingState.error &&
        provider.airQualityData.isEmpty) {
      return GlassContainer(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Expanded(child: Text('Air quality is unavailable.')),
            TextButton(
              onPressed: () => provider.fetchAirQuality(force: true),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (provider.airQualityData.isEmpty) return const SizedBox.shrink();

    final aqi = (provider.airQualityData['european_aqi'] ?? 0).toInt();
    final aqiColor = _aqiColor(aqi, theme);
    final pm25 = provider.airQualityData['pm2_5'];
    final pm10 = provider.airQualityData['pm10'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'AIR QUALITY',
            style: ZenithTextStyles.labelSmall(context).copyWith(
              color: theme.secondary,
            ),
          ),
        ),
        GlassContainer(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: aqiColor.withAlpha(40),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: aqiColor.withAlpha(120),
                        width: 1.2,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        '$aqi',
                        style: ZenithTextStyles.titleMedium(context).copyWith(
                          color: aqiColor,
                          fontSize: 26,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          provider.aqiLabel,
                          style: ZenithTextStyles.titleSmall(context).copyWith(
                            color: aqiColor,
                          ),
                        ),
                        Text(
                          'European AQI',
                          style: ZenithTextStyles.bodySmall(context),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _PollutantCard(
                      icon: LucideIcons.circleDot,
                      name: 'PM2.5',
                      value: pm25,
                      unit: 'μg/m³',
                      threshold: 25,
                      theme: theme,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _PollutantCard(
                      icon: LucideIcons.circle,
                      name: 'PM10',
                      value: pm10,
                      unit: 'μg/m³',
                      threshold: 50,
                      theme: theme,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _miniPollutant(
                    context,
                    LucideIcons.flame,
                    'CO',
                    provider.airQualityData['carbon_monoxide'],
                  ),
                  _miniPollutant(
                    context,
                    LucideIcons.cloudRain,
                    'NO₂',
                    provider.airQualityData['nitrogen_dioxide'],
                  ),
                  _miniPollutant(
                    context,
                    LucideIcons.wind,
                    'SO₂',
                    provider.airQualityData['sulphur_dioxide'],
                  ),
                  _miniPollutant(
                    context,
                    LucideIcons.layers,
                    'O₃',
                    provider.airQualityData['ozone'],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _miniPollutant(
      BuildContext context, IconData icon, String label, double? value) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 14, color: GlassColors.textMuted),
          const SizedBox(height: 4),
          Text(
            value != null ? value.toStringAsFixed(1) : '--',
            style: ZenithTextStyles.bodyMedium(context).copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          Text(
            label,
            style: ZenithTextStyles.bodySmall(context).copyWith(fontSize: 9),
          ),
        ],
      ),
    );
  }

  Color _aqiColor(int level, ZenithThemeColors theme) {
    if (level <= 20) return const Color(0xFF00FF88);
    if (level <= 40) return const Color(0xFFFFFF00);
    if (level <= 60) return const Color(0xFFFFA500);
    if (level <= 80) return const Color(0xFFFF4500);
    return const Color(0xFFFF007F);
  }
}

class _PollutantCard extends StatelessWidget {
  final IconData icon;
  final String name;
  final double? value;
  final String unit;
  final double threshold;
  final ZenithThemeColors theme;

  const _PollutantCard({
    required this.icon,
    required this.name,
    required this.value,
    required this.unit,
    required this.threshold,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final v = value ?? 0;
    final fraction = (v / (threshold * 2)).clamp(0.0, 1.0);
    final status = v <= threshold * 0.5
        ? 'Good'
        : v <= threshold
            ? 'Moderate'
            : 'High';
    final color = v <= threshold * 0.5
        ? const Color(0xFF00FF88)
        : v <= threshold
            ? const Color(0xFFFFA500)
            : const Color(0xFFFF4500);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withAlpha(60), width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 14, color: color),
                  const SizedBox(width: 4),
                  Text(
                    name,
                    style: ZenithTextStyles.bodyMedium(context).copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: color,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withAlpha(40),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  status,
                  style: ZenithTextStyles.bodySmall(context).copyWith(
                    fontSize: 9,
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            v.toStringAsFixed(1),
            style: ZenithTextStyles.titleSmall(context).copyWith(
              color: GlassColors.textPrimary,
              fontSize: 20,
            ),
          ),
          Text(
            unit,
            style: ZenithTextStyles.bodySmall(context).copyWith(
              fontSize: 10,
              color: GlassColors.textMuted,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 4,
              backgroundColor: GlassColors.glassWhite,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}
