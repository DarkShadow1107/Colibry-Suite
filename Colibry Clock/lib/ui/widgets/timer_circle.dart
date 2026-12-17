import 'dart:math';
import 'package:flutter/material.dart';
import '../../providers/timer_provider.dart';
import '../theme/colors.dart';

class TimerCircle extends StatelessWidget {
  final RunningTimer timer;

  const TimerCircle({super.key, required this.timer});

  @override
  Widget build(BuildContext context) {
    const size = 200.0;
    const strokeWidth = 10.0;
    final progressColor = timer.isCompleted
        ? GlassColors.accentMint
        : timer.isRunning
            ? GlassColors.accentAqua
            : GlassColors.textMuted;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(size, size),
            painter: _TimerProgressPainter(
              progress: timer.progress,
              strokeWidth: strokeWidth,
              backgroundColor: const Color(0x15FFFFFF),
              progressColor: progressColor,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                timer.formattedRemaining,
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: timer.isCompleted
                      ? GlassColors.accentMint
                      : GlassColors.textPrimary,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                timer.isCompleted
                    ? 'Done!'
                    : timer.isRunning
                        ? 'Running'
                        : 'Paused',
                style: TextStyle(
                  fontSize: 12,
                  color: timer.isCompleted
                      ? GlassColors.accentMint
                      : GlassColors.textMuted,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimerProgressPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color backgroundColor;
  final Color progressColor;

  _TimerProgressPainter({
    required this.progress,
    required this.strokeWidth,
    required this.backgroundColor,
    required this.progressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final bgPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, bgPaint);

    if (progress > 0) {
      final progressPaint = Paint()
        ..color = progressColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -pi / 2,
        progress * 2 * pi,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TimerProgressPainter oldDelegate) {
    return progress != oldDelegate.progress ||
        progressColor != oldDelegate.progressColor;
  }
}
