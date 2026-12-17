import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../models/app_settings.dart';
import '../services/spectrum_engine.dart';
import '../theme/zenith_colors.dart';

class SpectrumTimeline extends StatefulWidget {
  const SpectrumTimeline({
    super.key,
    required this.engine,
    required this.progress,
    required this.onSeek,
    required this.style,
    this.height = 168,
    this.activeColor = GlassColors.accentCyan,
    this.inactiveColor = GlassColors.accentPurple,
    this.accentColor = GlassColors.accentPink,
    this.compact = false,
  });

  final SpectrumEngine engine;
  final double progress;
  final ValueChanged<double> onSeek;
  final SpectrumStyle style;
  final double height;
  final Color activeColor;
  final Color inactiveColor;
  final Color accentColor;
  final bool compact;

  @override
  State<SpectrumTimeline> createState() => _SpectrumTimelineState();
}

class _SpectrumTimelineState extends State<SpectrumTimeline>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  double _localProgress = 0;
  bool _dragging = false;
  double? _pendingSeek;
  Timer? _seekTimer;

  @override
  void initState() {
    super.initState();
    _localProgress = widget.progress.clamp(0.0, 1.0);
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void didUpdateWidget(covariant SpectrumTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dragging) {
      _localProgress = widget.progress.clamp(0.0, 1.0);
    }
  }

  void _onTick(Duration elapsed) {
    final dtMicros = (elapsed - _lastTick).inMicroseconds;
    _lastTick = elapsed;
    if (dtMicros <= 0) return;
    final dt = dtMicros / 1e6;
    if (widget.engine.needsAnimation) widget.engine.tick(dt);
  }

  @override
  void dispose() {
    _seekTimer?.cancel();
    _ticker.dispose();
    super.dispose();
  }

  void _updateLocalProgress(Offset local, double width) {
    final ratio = (local.dx / width).clamp(0.0, 1.0);
    setState(() {
      _localProgress = ratio;
    });
    _pendingSeek = ratio;
  }

  void _scheduleSeek({bool immediate = false}) {
    if (_pendingSeek == null) return;
    if (immediate) {
      _seekTimer?.cancel();
      _seekTimer = null;
      final ratio = _pendingSeek;
      _pendingSeek = null;
      if (ratio != null) widget.onSeek(ratio);
      return;
    }
    _seekTimer ??= Timer(const Duration(milliseconds: 60), () {
      _seekTimer = null;
      _scheduleSeek(immediate: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final engine = widget.engine;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) {
            _dragging = true;
            _updateLocalProgress(details.localPosition, width);
          },
          onTapUp: (details) {
            _updateLocalProgress(details.localPosition, width);
            _dragging = false;
            _scheduleSeek(immediate: true);
          },
          onTapCancel: () {
            _dragging = false;
            _scheduleSeek(immediate: true);
          },
          onHorizontalDragStart: (details) {
            _dragging = true;
            _updateLocalProgress(details.localPosition, width);
          },
          onHorizontalDragUpdate: (details) {
            _updateLocalProgress(details.localPosition, width);
            _scheduleSeek();
          },
          onHorizontalDragEnd: (_) {
            _dragging = false;
            _scheduleSeek(immediate: true);
          },
          child: AnimatedBuilder(
            animation: engine,
            builder: (context, _) {
              return CustomPaint(
                size: Size(width, widget.height),
                painter: _SpectrumPainter(
                  amplitudes: engine.amplitudes,
                  baseLevels: engine.baseLevels,
                  progress: _localProgress,
                  style: widget.style,
                  activeColor: widget.activeColor,
                  inactiveColor: widget.inactiveColor,
                  accentColor: widget.accentColor,
                  active: true,
                  compact: widget.compact,
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _SpectrumPainter extends CustomPainter {
  _SpectrumPainter({
    required this.amplitudes,
    required this.baseLevels,
    required this.progress,
    required this.style,
    required this.activeColor,
    required this.inactiveColor,
    required this.accentColor,
    required this.active,
    required this.compact,
  });

  final List<double> amplitudes;
  final List<double> baseLevels;
  final double progress;
  final SpectrumStyle style;
  final Color activeColor;
  final Color inactiveColor;
  final Color accentColor;
  final bool active;
  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final playheadX = progress.clamp(0.0, 1.0) * size.width;

    final trackPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0x22FFFFFF), Color(0x10FFFFFF)],
      ).createShader(Offset.zero & size);
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, size.height - 6, size.width, 6),
      const Radius.circular(8),
    );
    canvas.drawRRect(trackRect, trackPaint);

    final playedRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, size.height - 6, playheadX, 6),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      playedRect,
      Paint()
        ..shader = LinearGradient(
          colors: [activeColor, accentColor],
        ).createShader(Rect.fromLTWH(0, 0, playheadX, size.height)),
    );

    _paintBaseGuides(canvas, size);

    switch (style) {
      case SpectrumStyle.bars:
        _paintBars(canvas, size, playheadX);
        break;
      case SpectrumStyle.mirror:
        _paintMirror(canvas, size, playheadX);
        break;
      case SpectrumStyle.wave:
        _paintWave(canvas, size, playheadX);
        break;
      case SpectrumStyle.dots:
        _paintDots(canvas, size, playheadX);
        break;
      case SpectrumStyle.particles:
        _paintParticles(canvas, size, playheadX);
        break;
    }

    if (!compact) {
      final playheadPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [accentColor.withValues(alpha: 0.9), Colors.transparent],
        ).createShader(Rect.fromLTWH(0, 0, 4, size.height));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(playheadX - 1.5, 4, 3, size.height - 8),
          const Radius.circular(8),
        ),
        playheadPaint,
      );
      canvas.drawCircle(Offset(playheadX, 10), 6, Paint()..color = accentColor);
      canvas.drawCircle(
        Offset(playheadX, 10),
        3,
        Paint()..color = Colors.white,
      );
    }
  }

  void _paintBaseGuides(Canvas canvas, Size size) {
    if (baseLevels.isEmpty) return;
    final barCount = baseLevels.length;
    final gap = compact ? 4.0 : 6.0;
    final totalGap = gap * (barCount - 1);
    final barWidth = math.max(1.5, (size.width - totalGap) / barCount);
    final baselineY = size.height - 8;
    final maxHeight = size.height - (compact ? 16 : 22);
    final paint = Paint();
    for (int i = 0; i < barCount; i++) {
      final base = baseLevels[i].clamp(0.0, 1.0);
      final x = i * (barWidth + gap);
      final h = math.max(2.0, base * maxHeight * 0.35);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, baselineY - h, barWidth, h),
        const Radius.circular(6),
      );
      paint.shader = null;
      paint.color = Colors.white.withValues(alpha: 0.05);
      canvas.drawRRect(rect, paint);
    }
  }

  void _paintBars(Canvas canvas, Size size, double playheadX) {
    if (amplitudes.isEmpty) return;
    final barCount = amplitudes.length;
    final gap = compact ? 4.0 : 6.0;
    final totalGap = gap * (barCount - 1);
    final barWidth = math.max(2.0, (size.width - totalGap) / barCount);
    final baselineY = size.height - 8;
    final maxHeight = size.height - (compact ? 16 : 22);

    final barPaint = Paint();
    for (int i = 0; i < barCount; i++) {
      final amp = amplitudes[i].clamp(0.0, 1.0);
      final x = i * (barWidth + gap);
      final centerX = x + barWidth / 2;
      final isPlayed = centerX <= playheadX;
      final color = isPlayed ? activeColor : inactiveColor;
      barPaint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: isPlayed ? 1.0 : 0.55),
          color.withValues(alpha: isPlayed ? 0.35 : 0.15),
        ],
      ).createShader(Rect.fromLTWH(x, 0, barWidth, maxHeight));
      final height = math.max(2.0, amp * maxHeight);
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, baselineY - height, barWidth, height),
        const Radius.circular(6),
      );
      canvas.drawRRect(rrect, barPaint);
      if (isPlayed) {
        canvas.drawRRect(
          rrect.inflate(1.6),
          Paint()
            ..color = color.withValues(alpha: 0.20)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
    }
  }

  void _paintMirror(Canvas canvas, Size size, double playheadX) {
    if (amplitudes.isEmpty) return;
    final barCount = amplitudes.length;
    final gap = 3.0;
    final totalGap = gap * (barCount - 1);
    final barWidth = math.max(1.5, (size.width - totalGap) / barCount);
    final centerY = size.height / 2;
    final maxHeight = (size.height / 2) - 12;

    final paint = Paint();
    for (int i = 0; i < barCount; i++) {
      final amp = amplitudes[i].clamp(0.0, 1.0);
      final x = i * (barWidth + gap);
      final centerX = x + barWidth / 2;
      final isPlayed = centerX <= playheadX;
      final color = isPlayed ? activeColor : inactiveColor;
      paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: isPlayed ? 0.95 : 0.55),
          color.withValues(alpha: 0.05),
        ],
      ).createShader(Rect.fromLTWH(x, 0, barWidth, maxHeight));
      final height = math.max(2.0, amp * maxHeight);
      final topRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, centerY - height, barWidth, height),
        const Radius.circular(6),
      );
      final bottomRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, centerY, barWidth, height),
        const Radius.circular(6),
      );
      canvas.drawRRect(topRect, paint);
      canvas.drawRRect(bottomRect, paint);
    }
  }

  void _paintWave(Canvas canvas, Size size, double playheadX) {
    if (amplitudes.isEmpty) return;
    final centerY = size.height / 2;
    final maxAmp = (size.height / 2) - 10;
    final barCount = amplitudes.length;
    final gap = 2.0;
    final totalGap = gap * (barCount - 1);
    final barWidth = math.max(1.0, (size.width - totalGap) / barCount);

    final paint = Paint();
    final mirrorPaint = Paint();
    for (int i = 0; i < barCount; i++) {
      final amp = amplitudes[i].clamp(0.0, 1.0);
      final x = i * (barWidth + gap);
      final centerX = x + barWidth / 2;
      final isPlayed = centerX <= playheadX;
      final color = isPlayed ? activeColor : inactiveColor;
      paint.shader = LinearGradient(
        colors: [
          color.withValues(alpha: isPlayed ? 0.95 : 0.5),
          color.withValues(alpha: 0.1),
        ],
      ).createShader(Rect.fromLTWH(x, 0, barWidth, maxAmp));
      mirrorPaint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.1),
          color.withValues(alpha: isPlayed ? 0.95 : 0.5),
        ],
      ).createShader(Rect.fromLTWH(x, 0, barWidth, maxAmp));
      final height = math.max(1.5, amp * maxAmp);
      final topPath = Path()
        ..moveTo(x, centerY)
        ..lineTo(x + barWidth / 2, centerY - height)
        ..lineTo(x + barWidth, centerY)
        ..close();
      final bottomPath = Path()
        ..moveTo(x, centerY)
        ..lineTo(x + barWidth / 2, centerY + height)
        ..lineTo(x + barWidth, centerY)
        ..close();
      canvas.drawPath(topPath, paint);
      canvas.drawPath(bottomPath, mirrorPaint);
    }
  }

  void _paintDots(Canvas canvas, Size size, double playheadX) {
    if (amplitudes.isEmpty) return;
    final barCount = amplitudes.length;
    final gap = 6.0;
    final totalGap = gap * (barCount - 1);
    final barWidth = math.max(2.0, (size.width - totalGap) / barCount);
    final baselineY = size.height - 8;
    final maxHeight = size.height - 18;

    final paint = Paint();
    for (int i = 0; i < barCount; i++) {
      final amp = amplitudes[i].clamp(0.0, 1.0);
      final x = i * (barWidth + gap);
      final centerX = x + barWidth / 2;
      final isPlayed = centerX <= playheadX;
      final color = isPlayed ? activeColor : inactiveColor;
      paint.shader =
          RadialGradient(
            colors: [
              color.withValues(alpha: isPlayed ? 1.0 : 0.6),
              color.withValues(alpha: 0.0),
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(centerX, baselineY - amp * maxHeight),
              radius: math.max(2.0, barWidth * 0.9),
            ),
          );
      final radius = math.max(1.5, barWidth * 0.6);
      canvas.drawCircle(
        Offset(centerX, baselineY - amp * maxHeight),
        radius,
        paint,
      );
    }
  }

  void _paintParticles(Canvas canvas, Size size, double playheadX) {
    if (amplitudes.isEmpty) return;
    final barCount = amplitudes.length;
    final gap = 4.0;
    final totalGap = gap * (barCount - 1);
    final barWidth = math.max(2.0, (size.width - totalGap) / barCount);
    final baselineY = size.height - 8;
    final maxHeight = size.height - 18;

    final mainPaint = Paint();
    final glowPaint = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    for (int i = 0; i < barCount; i++) {
      final amp = amplitudes[i].clamp(0.0, 1.0);
      final x = i * (barWidth + gap);
      final centerX = x + barWidth / 2;
      final isPlayed = centerX <= playheadX;
      final color = isPlayed ? activeColor : inactiveColor;
      // Stem
      final stemHeight = math.max(2.0, amp * maxHeight);
      mainPaint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: isPlayed ? 0.85 : 0.45),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(x, 0, barWidth, maxHeight));
      final stemRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, baselineY - stemHeight, barWidth, stemHeight),
        const Radius.circular(6),
      );
      canvas.drawRRect(stemRect, mainPaint);

      // Bright particle at the top
      final particleY = baselineY - stemHeight;
      final particleR = math.max(2.0, barWidth * 0.6 + amp * 1.5);
      glowPaint.shader =
          RadialGradient(
            colors: [
              Color.lerp(
                Colors.white,
                color,
                isPlayed ? 0.0 : 0.3,
              )!.withValues(alpha: 1.0),
              color.withValues(alpha: 0.0),
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(centerX, particleY),
              radius: particleR * 2,
            ),
          );
      canvas.drawCircle(Offset(centerX, particleY), particleR * 2, glowPaint);
      mainPaint.shader = null;
      mainPaint.color = color.withValues(alpha: isPlayed ? 1.0 : 0.7);
      canvas.drawCircle(Offset(centerX, particleY), particleR, mainPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpectrumPainter old) {
    return old.amplitudes != amplitudes ||
        old.baseLevels != baseLevels ||
        old.progress != progress ||
        old.style != style ||
        old.activeColor != activeColor ||
        old.inactiveColor != inactiveColor ||
        old.accentColor != accentColor ||
        old.compact != compact;
  }
}
