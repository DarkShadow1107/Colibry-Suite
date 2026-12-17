import 'dart:math';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'glass_container.dart';

class WindCompass extends StatelessWidget {
  const WindCompass({super.key});

  @override
  Widget build(BuildContext context) {
    final weather = context.watch<WeatherProvider>().currentWeather;
    final provider = context.watch<WeatherProvider>();
    final theme = context.watch<ThemeSettings>().colors;

    if (weather == null) return const SizedBox.shrink();

    final deg = weather.windDirection;
    final speed = provider.displayWindSpeed;
    final unit = provider.displayWindUnit;
    final dirLabel = provider.getWindDirection(deg);
    final beaufort = _beaufort(speed);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'WIND',
            style: ZenithTextStyles.labelSmall(context).copyWith(
              color: theme.secondary,
            ),
          ),
        ),
        GlassContainer(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: CustomPaint(
                    painter: _CompassPainter(
                      angleDeg: deg.toDouble(),
                      primary: theme.primary,
                      secondary: theme.secondary,
                      tickColor: GlassColors.glassBorder,
                      labelColor: GlassColors.textMuted,
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            dirLabel,
                            style:
                                ZenithTextStyles.titleSmall(context).copyWith(
                              color: theme.secondary,
                              fontSize: 22,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${deg.toStringAsFixed(0)}°',
                            style: ZenithTextStyles.bodySmall(context).copyWith(
                              fontSize: 10,
                              color: GlassColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(LucideIcons.wind,
                            size: 14, color: GlassColors.textMuted),
                        const SizedBox(width: 4),
                        Text(
                          '${speed.toStringAsFixed(1)} $unit',
                          style: ZenithTextStyles.bodyMedium(context).copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      beaufort.label,
                      style: ZenithTextStyles.bodySmall(context).copyWith(
                        color: beaufort.color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _windHint(context, 'Direction', dirLabel),
                    const SizedBox(height: 4),
                    _windHint(context, 'Pressure',
                        '${provider.displayPressure.toStringAsFixed(0)} ${provider.displayPressureUnit}'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _windHint(BuildContext context, String label, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: ZenithTextStyles.bodySmall(context).copyWith(
            color: GlassColors.textMuted,
            fontSize: 11,
          ),
        ),
        Text(
          value,
          style: ZenithTextStyles.bodySmall(context).copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 11,
          ),
        ),
      ],
    );
  }

  _Beaufort _beaufort(double kmh) {
    if (kmh < 1) return const _Beaufort('Calm', Color(0xFF00FFE0));
    if (kmh < 6) return const _Beaufort('Light air', Color(0xFF00FFE0));
    if (kmh < 12) return const _Beaufort('Light breeze', Color(0xFF00FF88));
    if (kmh < 20) return const _Beaufort('Gentle breeze', Color(0xFF80FF00));
    if (kmh < 29) return const _Beaufort('Moderate breeze', Color(0xFFFFFF00));
    if (kmh < 39) return const _Beaufort('Fresh breeze', Color(0xFFFFA500));
    if (kmh < 50) return const _Beaufort('Strong breeze', Color(0xFFFF4500));
    if (kmh < 62) return const _Beaufort('Near gale', Color(0xFFFF007F));
    if (kmh < 75) return const _Beaufort('Gale', Color(0xFFFF007F));
    if (kmh < 89) return const _Beaufort('Strong gale', Color(0xFFFF007F));
    if (kmh < 103) return const _Beaufort('Storm', Color(0xFFFF007F));
    if (kmh < 118) return const _Beaufort('Violent storm', Color(0xFFFF007F));
    return const _Beaufort('Hurricane', Color(0xFFFF007F));
  }
}

class _Beaufort {
  final String label;
  final Color color;
  const _Beaufort(this.label, this.color);
}

class _CompassPainter extends CustomPainter {
  final double angleDeg;
  final Color primary;
  final Color secondary;
  final Color tickColor;
  final Color labelColor;

  _CompassPainter({
    required this.angleDeg,
    required this.primary,
    required this.secondary,
    required this.tickColor,
    required this.labelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2 - 4;

    final ringPaint = Paint()
      ..color = tickColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(center, radius, ringPaint);
    canvas.drawCircle(center, radius * 0.6, ringPaint..strokeWidth = 0.5);

    final cardinals = ['N', 'E', 'S', 'W'];
    for (int i = 0; i < 4; i++) {
      final isMajor = i.isEven;
      final tickStart = isMajor ? radius - 8 : radius - 4;
      final angle = (i * 90 - 90) * pi / 180;
      final start = Offset(
        center.dx + cos(angle) * tickStart,
        center.dy + sin(angle) * tickStart,
      );
      final end = Offset(
        center.dx + cos(angle) * radius,
        center.dy + sin(angle) * radius,
      );
      final paint = Paint()
        ..color = tickColor
        ..strokeWidth = isMajor ? 1.5 : 0.7;
      canvas.drawLine(start, end, paint);
    }

    for (int i = 0; i < 12; i++) {
      if (i % 3 == 0) continue;
      final angle = (i * 30 - 90) * pi / 180;
      final start = Offset(
        center.dx + cos(angle) * (radius - 3),
        center.dy + sin(angle) * (radius - 3),
      );
      final end = Offset(
        center.dx + cos(angle) * radius,
        center.dy + sin(angle) * radius,
      );
      final paint = Paint()
        ..color = tickColor.withAlpha(120)
        ..strokeWidth = 0.5;
      canvas.drawLine(start, end, paint);
    }

    for (int i = 0; i < 4; i++) {
      final angle = (i * 90 - 90) * pi / 180;
      final labelRadius = radius + 12;
      final pos = Offset(
        center.dx + cos(angle) * labelRadius - 6,
        center.dy + sin(angle) * labelRadius - 6,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: cardinals[i],
          style: TextStyle(
            color: i == 0 ? primary : labelColor,
            fontSize: i == 0 ? 13 : 10,
            fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos);
    }

    final windAngle = (angleDeg - 90) * pi / 180;
    final needleLength = radius - 14;
    final tip = Offset(
      center.dx + cos(windAngle) * needleLength,
      center.dy + sin(windAngle) * needleLength,
    );
    final tailLength = needleLength * 0.4;
    final tail = Offset(
      center.dx - cos(windAngle) * tailLength,
      center.dy - sin(windAngle) * tailLength,
    );

    final needlePaint = Paint()
      ..color = primary
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(tail, tip, needlePaint);

    final tailPaint = Paint()
      ..color = secondary.withAlpha(140)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(tail, center, tailPaint);

    final hubPaint = Paint()..color = primary;
    canvas.drawCircle(center, 4, hubPaint);
    final innerHub = Paint()..color = Colors.white.withAlpha(60);
    canvas.drawCircle(center, 1.5, innerHub);
  }

  @override
  bool shouldRepaint(covariant _CompassPainter old) =>
      old.angleDeg != angleDeg ||
      old.primary != primary ||
      old.secondary != secondary;
}
