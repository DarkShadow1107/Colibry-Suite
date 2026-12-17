import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/text_styles.dart';
import 'glass_container.dart';

class UvIndexCard extends StatelessWidget {
  const UvIndexCard({super.key});

  @override
  Widget build(BuildContext context) {
    final weather = context.watch<WeatherProvider>().currentWeather;
    final theme = context.watch<ThemeSettings>().colors;

    if (weather == null) return const SizedBox.shrink();

    final uv = weather.uvIndex;
    final level = _level(uv);
    final safety = _safety(uv);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'UV INDEX',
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
                      color: level.color.withAlpha(40),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: level.color.withAlpha(120),
                        width: 1.2,
                      ),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            uv.toStringAsFixed(1),
                            style:
                                ZenithTextStyles.titleMedium(context).copyWith(
                              color: level.color,
                              fontSize: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          level.label,
                          style: ZenithTextStyles.titleSmall(context).copyWith(
                            color: level.color,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Peak today',
                          style: ZenithTextStyles.bodySmall(context),
                        ),
                        const SizedBox(height: 6),
                        _gradientBar(context, uv, level),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: level.color.withAlpha(20),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: level.color.withAlpha(40),
                    width: 1.0,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      safety.icon,
                      size: 16,
                      color: level.color,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            safety.title,
                            style:
                                ZenithTextStyles.bodyMedium(context).copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: level.color,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            safety.body,
                            style: ZenithTextStyles.bodySmall(context)
                                .copyWith(fontSize: 11, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _gradientBar(BuildContext context, double uv, _UvLevel level) {
    final fraction = (uv / 11.0).clamp(0.0, 1.0);
    return SizedBox(
      height: 6,
      child: LayoutBuilder(
        builder: (context, c) {
          return Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF00FF88),
                      Color(0xFFFFFF00),
                      Color(0xFFFFA500),
                      Color(0xFFFF4500),
                      Color(0xFF8B00FF),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: (c.maxWidth * fraction).clamp(0.0, c.maxWidth - 6),
                top: -3,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: level.color, width: 2),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  _UvLevel _level(double uv) {
    if (uv <= 2) return const _UvLevel('Low', Color(0xFF00FF88), 1);
    if (uv <= 5) return const _UvLevel('Moderate', Color(0xFFFFFF00), 2);
    if (uv <= 7) return const _UvLevel('High', Color(0xFFFFA500), 3);
    if (uv <= 10) return const _UvLevel('Very High', Color(0xFFFF4500), 4);
    return const _UvLevel('Extreme', Color(0xFF8B00FF), 5);
  }

  _SafetyRec _safety(double uv) {
    if (uv <= 2) {
      return const _SafetyRec(
        LucideIcons.shieldCheck,
        'Safe',
        'Low risk. No protection needed. Enjoy outdoor activities.',
      );
    }
    if (uv <= 5) {
      return const _SafetyRec(
        LucideIcons.sun,
        'Caution',
        'Wear sunscreen SPF 30+, sunglasses. Limit sun exposure 11am-3pm.',
      );
    }
    if (uv <= 7) {
      return const _SafetyRec(
        LucideIcons.alertTriangle,
        'Protection needed',
        'SPF 30+ sunscreen, hat, sunglasses. Seek shade during midday hours.',
      );
    }
    if (uv <= 10) {
      return const _SafetyRec(
        LucideIcons.alertOctagon,
        'Extra protection',
        'SPF 50+ sunscreen, long sleeves, hat. Avoid sun between 10am-4pm.',
      );
    }
    return const _SafetyRec(
      LucideIcons.skull,
      'Extreme danger',
      'Avoid sun exposure. SPF 50+, full coverage. Stay indoors 10am-4pm.',
    );
  }
}

class _UvLevel {
  final String label;
  final Color color;
  final int index;
  const _UvLevel(this.label, this.color, this.index);
}

class _SafetyRec {
  final IconData icon;
  final String title;
  final String body;
  const _SafetyRec(this.icon, this.title, this.body);
}
