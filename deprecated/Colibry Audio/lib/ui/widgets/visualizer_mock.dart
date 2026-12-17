import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../engine/audio_controller.dart';
import '../theme/colors.dart';

class VisualizerMock extends StatelessWidget {
  const VisualizerMock({super.key});

  @override
  Widget build(BuildContext context) {
    final audioController = context.watch<AudioController>();
    final fftData = audioController.eqFftData;
    final activeTheme = audioController.currentEffectiveTheme;
    final bool isVisActive = audioController.detectedIsPlaying;

    return RepaintBoundary(
      child: CustomPaint(
        painter: VisualizerWavePainter(
          fftData: fftData,
          isActive: isVisActive,
          theme: activeTheme,
        ),
        child: Container(),
      ),
    );
  }
}

class VisualizerWavePainter extends CustomPainter {
  final List<double> fftData;
  final bool isActive;
  final ZenithThemeColors theme;

  // Track peak values to draw floating peak-hold indicators
  static List<double> _peaks = [];

  VisualizerWavePainter({
    required this.fftData,
    required this.isActive,
    required this.theme,
  }) {
    if (_peaks.length != fftData.length) {
      _peaks = List.filled(fftData.length, 0.0);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final int count = fftData.length;
    if (count == 0) return;

    final double width = size.width;
    final double height = size.height;

    // 1. Draw Thin background bars representing bins
    final double spacing = 3.0;
    final double totalSpacing = spacing * (count - 1);
    final double barWidth = max(1.5, (width - totalSpacing) / count);

    final bgGradient = theme.isNothing
        ? null
        : LinearGradient(
            colors: [
              theme.primary.withValues(alpha: 0.12),
              theme.secondary.withValues(alpha: 0.15),
              theme.tertiary.withValues(alpha: 0.15),
            ],
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
          );
    final Paint bgBarPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = theme.isNothing ? theme.secondary.withValues(alpha: 0.18) : Colors.transparent
      ..shader = bgGradient?.createShader(Offset.zero & size);

    final List<Offset> points = [];

    for (int i = 0; i < count; i++) {
      double fftValue = fftData[i];
      // Scale fftValue (0.0 to 1.2) to screen height
      double val = (fftValue / 1.2) * height;
      
      // Ambient noise/floor when visualizer is active but no signal, or standby
      double minVal = isActive ? 3.0 : 1.0;
      double barHeight = max(minVal, val);
      if (barHeight > height) barHeight = height;

      // Update peak hold indicators
      if (barHeight > _peaks[i]) {
        _peaks[i] = barHeight;
      } else {
        // Fall by 1.6 pixels per frame for snappy decay
        _peaks[i] = max(minVal, _peaks[i] - 1.6);
      }

      final double barX = i * (barWidth + spacing);
      final double barY = height - barHeight;

      // Draw background bar
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(barX, barY, barWidth, barHeight),
          const Radius.circular(1.0),
        ),
        bgBarPaint,
      );

      // Save point for drawing the smooth wave curve
      // Use centered X coordinate of the bar
      double pointX = barX + (barWidth / 2);
      points.add(Offset(pointX, barY));
    }

    // 2. Construct smooth wave path connecting points
    if (points.isNotEmpty) {
      final Path wavePath = Path();
      wavePath.moveTo(0, height);
      wavePath.lineTo(0, points[0].dy);

      for (int i = 0; i < count - 1; i++) {
        final p0 = points[i];
        final p1 = points[i + 1];
        final xc = (p0.dx + p1.dx) / 2;
        final yc = (p0.dy + p1.dy) / 2;
        wavePath.quadraticBezierTo(p0.dx, p0.dy, xc, yc);
      }
      wavePath.lineTo(width, points[count - 1].dy);

      // Create closed path for the gradient fill
      final Path fillPath = Path.from(wavePath);
      fillPath.lineTo(width, height);
      fillPath.lineTo(0, height);
      fillPath.close();

      // 3. Draw gradient fill under the wave
      final fillGradient = theme.isNothing
          ? null
          : LinearGradient(
              colors: [
                theme.primary.withValues(alpha: 0.0),
                theme.secondary.withValues(alpha: 0.18),
                theme.tertiary.withValues(alpha: 0.35),
              ],
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
            );

      final Paint fillPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = theme.isNothing ? theme.secondary.withValues(alpha: 0.18) : Colors.transparent
        ..shader = fillGradient?.createShader(Offset.zero & size);

      canvas.drawPath(fillPath, fillPaint);

      // 4. Draw glowing neon wave outline
      final strokeGradient = theme.isNothing
          ? null
          : LinearGradient(
              colors: [
                theme.primary,
                theme.secondary,
                theme.tertiary,
              ],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            );

      // Draw shadow/glow first
      final Paint glowPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0
        ..strokeCap = StrokeCap.round
        ..color = theme.secondary.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6.0);

      canvas.drawPath(wavePath, glowPaint);

      // Draw sharp foreground line
      final Paint strokePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = theme.isNothing ? theme.secondary : Colors.transparent
        ..shader = strokeGradient?.createShader(Offset.zero & size);

      canvas.drawPath(wavePath, strokePaint);

      // 5. Draw glowing peak dots floating above the wave
      if (isActive) {
        final Paint peakPaint = Paint()..style = PaintingStyle.fill;
        for (int i = 0; i < count; i++) {
          double val = (fftData[i] / 1.2) * height;
          if (_peaks[i] > val + 4.0) {
            peakPaint.color = theme.tertiary.withValues(alpha: 0.75);
            final double peakX = i * (barWidth + spacing) + (barWidth / 2);
            final double peakY = height - _peaks[i];
            canvas.drawCircle(Offset(peakX, peakY), 1.6, peakPaint);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant VisualizerWavePainter oldDelegate) {
    return true;
  }
}

