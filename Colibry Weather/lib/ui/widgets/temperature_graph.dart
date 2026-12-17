import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'glass_container.dart';

class TemperatureGraph extends StatelessWidget {
  const TemperatureGraph({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final theme = context.watch<ThemeSettings>().colors;
    final daily = provider.dailyForecast;

    if (daily.length < 2) return const SizedBox.shrink();

    final isFahrenheit = provider.temperatureUnit == 'fahrenheit';
    final unit = isFahrenheit ? '°F' : '°C';

    double conv(double c) => isFahrenheit ? (c * 9 / 5) + 32 : c;

    final maxVals = daily.map((d) => conv(d.maxTemp)).toList();
    final minVals = daily.map((d) => conv(d.minTemp)).toList();
    final allTemps = [...maxVals, ...minVals];
    final minY = allTemps.reduce(min);
    final maxY = allTemps.reduce(max);
    final pad = (maxY - minY).abs() * 0.15 + 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '7-DAY TEMPERATURE',
                style: ZenithTextStyles.labelSmall(context).copyWith(
                  color: theme.secondary,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _legendDot(theme.tertiary),
                  const SizedBox(width: 4),
                  Text(
                    'High',
                    style: ZenithTextStyles.bodySmall(context).copyWith(
                      fontSize: 10,
                      color: GlassColors.textMuted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _legendDot(theme.primary),
                  const SizedBox(width: 4),
                  Text(
                    'Low',
                    style: ZenithTextStyles.bodySmall(context).copyWith(
                      fontSize: 10,
                      color: GlassColors.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        GlassContainer(
          padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
          child: SizedBox(
            height: 140,
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: _TempGraphPainter(
                  maxs: maxVals,
                  mins: minVals,
                  dates: daily.map((day) => day.date).toList(),
                  minY: minY - pad,
                  maxY: maxY + pad,
                  highColor: theme.tertiary,
                  lowColor: theme.primary,
                  fillHigh: theme.tertiary,
                  fillLow: theme.primary,
                  labelColor: GlassColors.textMuted,
                  gridColor: GlassColors.glassBorder,
                  unit: unit,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _legendDot(Color color) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}

class _TempGraphPainter extends CustomPainter {
  final List<double> maxs;
  final List<double> mins;
  final List<DateTime> dates;
  final double minY;
  final double maxY;
  final Color highColor;
  final Color lowColor;
  final Color fillHigh;
  final Color fillLow;
  final Color labelColor;
  final Color gridColor;
  final String unit;

  _TempGraphPainter({
    required this.maxs,
    required this.mins,
    required this.dates,
    required this.minY,
    required this.maxY,
    required this.highColor,
    required this.lowColor,
    required this.fillHigh,
    required this.fillLow,
    required this.labelColor,
    required this.gridColor,
    required this.unit,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (maxs.isEmpty || mins.isEmpty) return;
    const leftPad = 30.0;
    const topPad = 8.0;
    const bottomPad = 22.0;
    final chartW = size.width - leftPad;
    final chartH = size.height - topPad - bottomPad;

    final yRange = (maxY - minY).abs();
    double yPos(double v) {
      final f = (v - minY) / yRange;
      return topPad + chartH * (1 - f);
    }

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.5;
    for (int i = 0; i <= 3; i++) {
      final y = topPad + chartH * (i / 3);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(size.width, y),
        gridPaint,
      );
    }

    for (int i = 0; i <= 3; i++) {
      final v = minY + yRange * (i / 3);
      final tp = TextPainter(
        text: TextSpan(
          text: '${v.toStringAsFixed(0)}$unit',
          style: TextStyle(color: labelColor, fontSize: 9),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, topPad + chartH * (1 - i / 3) - 5));
    }

    void drawSeries(List<double> vals, Color color, Color fillColor) {
      if (vals.isEmpty) return;
      final n = vals.length;
      final stepX = chartW / (n - 1);
      final path = Path();
      final fillPath = Path();
      for (int i = 0; i < n; i++) {
        final x = leftPad + i * stepX;
        final y = yPos(vals[i]);
        if (i == 0) {
          path.moveTo(x, y);
          fillPath.moveTo(x, topPad + chartH);
          fillPath.lineTo(x, y);
        } else {
          path.lineTo(x, y);
          fillPath.lineTo(x, y);
        }
      }
      fillPath.lineTo(leftPad + (n - 1) * stepX, topPad + chartH);
      fillPath.close();

      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            fillColor.withAlpha(70),
            fillColor.withAlpha(0),
          ],
        ).createShader(Rect.fromLTWH(0, topPad, size.width, chartH));
      canvas.drawPath(fillPath, fillPaint);

      final strokePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, strokePaint);

      final dotPaint = Paint()..color = color;
      final ringPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      for (int i = 0; i < n; i++) {
        final x = leftPad + i * stepX;
        final y = yPos(vals[i]);
        canvas.drawCircle(Offset(x, y), 2.5, dotPaint);
        canvas.drawCircle(Offset(x, y), 2.5, ringPaint);
      }
    }

    drawSeries(maxs, highColor, fillHigh);
    drawSeries(mins, lowColor, fillLow);

    final stepX = chartW / (maxs.length - 1);
    for (int i = 0; i < maxs.length; i++) {
      final x = leftPad + i * stepX;
      final date = i < dates.length ? dates[i] : dates.last;
      final label =
          i == 0 ? 'Today' : DateFormat('EEE').format(date).substring(0, 3);
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(color: labelColor, fontSize: 9),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x - tp.width / 2, topPad + chartH + 4));
    }
  }

  @override
  bool shouldRepaint(covariant _TempGraphPainter old) =>
      old.maxs != maxs ||
      old.mins != mins ||
      old.minY != minY ||
      old.maxY != maxY ||
      old.highColor != highColor ||
      old.lowColor != lowColor;
}
