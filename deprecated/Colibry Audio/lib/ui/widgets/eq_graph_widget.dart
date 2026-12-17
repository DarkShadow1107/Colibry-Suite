import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class EqGraphWidget extends StatefulWidget {
  final List<double> gains;
  final Color color;
  final bool showAxisLabels;
  final double height;

  const EqGraphWidget({
    super.key,
    required this.gains,
    required this.color,
    this.showAxisLabels = true,
    this.height = 96,
  });

  @override
  State<EqGraphWidget> createState() => _EqGraphWidgetState();
}

class _EqGraphWidgetState extends State<EqGraphWidget> with SingleTickerProviderStateMixin {
  List<double> _previousGains = [];
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _previousGains = List<double>.from(widget.gains);
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 280))
      ..addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(covariant EqGraphWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_listsEqual(oldWidget.gains, widget.gains)) {
      _previousGains = List<double>.from(oldWidget.gains);
      _ctrl
        ..reset()
        ..forward();
    }
  }

  bool _listsEqual(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if ((a[i] - b[i]).abs() > 0.001) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Curves.easeOutCubic.transform(_ctrl.value);
    final interpolated = List<double>.generate(widget.gains.length, (i) {
      if (i >= _previousGains.length) return widget.gains[i];
      return _previousGains[i] + (widget.gains[i] - _previousGains[i]) * t;
    });
    return SizedBox(
      height: widget.height,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _EqGraphPainter(
            gains: interpolated,
            lineColor: widget.color,
            animationValue: t,
            showAxisLabels: widget.showAxisLabels,
          ),
        ),
      ),
    );
  }
}

class _EqGraphPainter extends CustomPainter {
  final List<double> gains;
  final Color lineColor;
  final double animationValue;
  final bool showAxisLabels;

  static const double _maxGain = 12.0;
  static const List<int> _refFreqs = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];
  static const List<double> _refDbLines = [-12, -6, 0, 6, 12];
  static const double _minFreq = 32.0;
  static const double _maxFreq = 16000.0;

  _EqGraphPainter({
    required this.gains,
    required this.lineColor,
    required this.animationValue,
    required this.showAxisLabels,
  });

  double _xForFreq(double f, double left, double width) {
    if (f <= _minFreq) return left;
    if (f >= _maxFreq) return left + width;
    final lo = math.log(_minFreq) / math.ln10;
    final hi = math.log(_maxFreq) / math.ln10;
    return left + (math.log(f) / math.ln10 - lo) / (hi - lo) * width;
  }

  String _freqLabel(int f) {
    if (f >= 1000) {
      final v = f / 1000;
      return v == v.roundToDouble() ? '${v.toInt()}k' : '${v.toStringAsFixed(1)}k';
    }
    return '$f';
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (gains.isEmpty) return;

    const double labelGutter = 22.0; // left axis labels
    const double xAxisLabelHeight = 14.0; // bottom labels

    final plotLeft = labelGutter;
    final plotTop = 6.0;
    final plotBottom = size.height - (showAxisLabels ? xAxisLabelHeight : 4.0);
    final plotWidth = size.width - plotLeft - 4.0;
    final plotHeight = plotBottom - plotTop;
    if (plotWidth <= 0 || plotHeight <= 0) return;
    final centerY = plotTop + plotHeight / 2;

    // ---- Y axis labels ----
    if (showAxisLabels) {
      final yTextStyle = TextStyle(
        fontSize: 8.5,
        color: GlassColors.textMuted.withValues(alpha: 0.7),
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
      );
      for (final db in _refDbLines) {
        final y = centerY - (db / _maxGain) * (plotHeight / 2);
        final tp = TextPainter(
          text: TextSpan(text: db == 0 ? '0' : '${db > 0 ? '+' : ''}$db', style: yTextStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(plotLeft - tp.width - 4, y - tp.height / 2));
      }
    }

    // ---- X axis labels ----
    if (showAxisLabels) {
      final xTextStyle = TextStyle(
        fontSize: 8.5,
        color: GlassColors.textMuted.withValues(alpha: 0.7),
        fontWeight: FontWeight.w500,
      );
      for (final f in _refFreqs) {
        final x = _xForFreq(f.toDouble(), plotLeft, plotWidth);
        final label = _freqLabel(f);
        final tp = TextPainter(
          text: TextSpan(text: label, style: xTextStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x - tp.width / 2, plotBottom + 2));
      }
    }

    // ---- Grid lines ----
    final gridPaint = Paint()
      ..color = GlassColors.glassBorder.withValues(alpha: 0.45)
      ..strokeWidth = 0.7
      ..style = PaintingStyle.stroke;
    // 0 dB center line
    canvas.drawLine(Offset(plotLeft, centerY), Offset(plotLeft + plotWidth, centerY), gridPaint);

    // ±6 dB reference lines
    final refPaint = Paint()
      ..color = GlassColors.glassBorder.withValues(alpha: 0.18)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(plotLeft, centerY - plotHeight * 0.25), Offset(plotLeft + plotWidth, centerY - plotHeight * 0.25), refPaint);
    canvas.drawLine(Offset(plotLeft, centerY + plotHeight * 0.25), Offset(plotLeft + plotWidth, centerY + plotHeight * 0.25), refPaint);

    // Vertical frequency guides
    for (final f in _refFreqs) {
      final x = _xForFreq(f.toDouble(), plotLeft, plotWidth);
      canvas.drawLine(Offset(x, plotTop), Offset(x, plotBottom), refPaint);
    }

    if (gains.length < 2) return;

    // ---- Build smooth curve in log-frequency space ----
    final points = <Offset>[];
    for (int i = 0; i < gains.length; i++) {
      final f = _interpFreq(i, gains.length);
      final g = gains[i].clamp(-_maxGain, _maxGain);
      final x = _xForFreq(f, plotLeft, plotWidth);
      final y = centerY - (g / _maxGain) * (plotHeight / 2);
      points.add(Offset(x, y));
    }

    final path = Path()..moveTo(points[0].dx, points[0].dy);
    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i == 0 ? i : i - 1];
      final p1 = points[i];
      final p2 = points[i + 1];
      final p3 = points[i + 2 >= points.length ? i + 1 : i + 2];
      final cp1 = Offset(p1.dx + (p2.dx - p0.dx) / 6, p1.dy + (p2.dy - p0.dy) / 6);
      final cp2 = Offset(p2.dx - (p3.dx - p1.dx) / 6, p2.dy - (p3.dy - p1.dy) / 6);
      path.cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, p2.dx, p2.dy);
    }

    // Fill area between curve and zero line
    final fillPath = Path.from(path)
      ..lineTo(points.last.dx, centerY)
      ..lineTo(points.first.dx, centerY)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.28 * (0.4 + 0.6 * animationValue)),
          lineColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(plotLeft, plotTop, plotWidth, plotHeight));
    canvas.drawPath(fillPath, fillPaint);

    // Glow under stroke
    final glowPaint = Paint()
      ..color = lineColor.withValues(alpha: 0.35)
      ..strokeWidth = 6.0
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);
    canvas.drawPath(path, glowPaint);

    // Sharp line
    final linePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, linePaint);

    // Dots at each band
    final dotPaint = Paint()..color = lineColor;
    final dotRing = Paint()
      ..color = GlassColors.textPrimary
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    for (final pt in points) {
      canvas.drawCircle(pt, 3.0, dotPaint);
      canvas.drawCircle(pt, 3.0, dotRing);
    }
  }

  /// Log-spaced frequency for band index [i] of [count], normalised to ref range.
  double _interpFreq(int i, int count) {
    if (count <= 1) return _minFreq;
    final t = i / (count - 1);
    final lo = math.log(_minFreq) / math.ln10;
    final hi = math.log(_maxFreq) / math.ln10;
    return math.pow(10, lo + (hi - lo) * t).toDouble();
  }

  @override
  bool shouldRepaint(covariant _EqGraphPainter old) =>
      old.gains != gains ||
      old.lineColor != lineColor ||
      old.animationValue != animationValue ||
      old.showAxisLabels != showAxisLabels;
}

/// Small value readout used underneath the graph to show numeric info.
class EqGraphReadout extends StatelessWidget {
  final String text;
  final Color color;
  const EqGraphReadout({super.key, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text('FREQUENCY (Hz)', style: GlassTextStyles.labelSmall.copyWith(fontSize: 8, letterSpacing: 1.2)),
        Text(text.toUpperCase(), style: GlassTextStyles.labelSmall.copyWith(fontSize: 8, letterSpacing: 1.2, color: color)),
      ],
    );
  }
}
