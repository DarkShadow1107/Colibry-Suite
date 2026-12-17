import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/theme_settings.dart';
import '../../ui/theme/app_theme.dart';

class AnalogClockWidget extends StatelessWidget {
  final DateTime time;
  final double size;

  const AnalogClockWidget({
    super.key,
    required this.time,
    this.size = 260,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _AnalogClockPainter(
          time: time,
          theme: theme,
        ),
        size: Size(size, size),
      ),
    );
  }
}

class _AnalogClockPainter extends CustomPainter {
  final DateTime time;
  final ZenithThemeColors theme;

  _AnalogClockPainter({required this.time, required this.theme});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;

    final bgPaint = Paint()
      ..color = const Color(0x15FFFFFF)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius, bgPaint);

    final borderPaint = Paint()
      ..color = const Color(0x20FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, radius, borderPaint);

    _drawTickMarks(canvas, center, radius, size);

    _drawNumbers(canvas, center, radius);

    final hours = time.hour % 12;
    final minutes = time.minute;
    final seconds = time.second;
    final millis = time.millisecond;

    final secondAngle = (seconds + millis / 1000.0) * (pi / 30.0) - pi / 2;
    _drawHand(canvas, center, secondAngle, radius * 0.78, 1.5, theme.tertiary);

    final minuteAngle = (minutes + seconds / 60.0) * (pi / 30.0) - pi / 2;
    _drawHand(canvas, center, minuteAngle, radius * 0.68, 3.0, theme.secondary);

    final hourAngle = (hours + minutes / 60.0) * (pi / 6.0) - pi / 2;
    _drawHand(canvas, center, hourAngle, radius * 0.5, 4.5, theme.primary);

    final centerDot = Paint()..color = Colors.white;
    canvas.drawCircle(center, 5, centerDot);
    canvas.drawCircle(center, 3, Paint()..color = theme.primary);
  }

  void _drawTickMarks(Canvas canvas, Offset center, double radius, Size size) {
    for (int i = 0; i < 60; i++) {
      final angle = i * (pi / 30.0) - pi / 2;
      final isHour = i % 5 == 0;
      final outerRadius = radius - (isHour ? 12 : 6);
      final innerRadius = radius - (isHour ? 22 : 16);
      final paint = Paint()
        ..color = isHour ? const Color(0xCCFFFFFF) : const Color(0x40FFFFFF)
        ..strokeWidth = isHour ? 2.0 : 1.0
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      final outer = Offset(center.dx + cos(angle) * outerRadius,
          center.dy + sin(angle) * outerRadius);
      final inner = Offset(center.dx + cos(angle) * innerRadius,
          center.dy + sin(angle) * innerRadius);
      canvas.drawLine(inner, outer, paint);
    }
  }

  void _drawNumbers(Canvas canvas, Offset center, double radius) {
    for (int i = 1; i <= 12; i++) {
      final angle = i * (pi / 6.0) - pi / 2;
      final textRadius = radius - 38;
      final x = center.dx + cos(angle) * textRadius;
      final y = center.dy + sin(angle) * textRadius;

      TextSpan span = TextSpan(
        text: i.toString(),
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.8),
          fontSize: 15,
          fontWeight: FontWeight.w600,
          fontFamily: 'Outfit',
        ),
      );
      TextPainter tp =
          TextPainter(text: span, textDirection: TextDirection.ltr);
      tp.layout();
      tp.paint(canvas, Offset(x - tp.width / 2, y - tp.height / 2));
    }
  }

  void _drawHand(Canvas canvas, Offset center, double angle, double length,
      double width, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);

    final end = Offset(
        center.dx + cos(angle) * length, center.dy + sin(angle) * length);
    canvas.drawLine(center, end, paint);
  }

  @override
  bool shouldRepaint(covariant _AnalogClockPainter oldDelegate) {
    return time != oldDelegate.time || theme != oldDelegate.theme;
  }
}
