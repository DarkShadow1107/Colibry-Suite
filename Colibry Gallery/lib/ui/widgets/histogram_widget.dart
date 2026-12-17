import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../models/exif_metadata.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

/// Visualises a 256-bin histogram in R / G / B / W channels with clipping
/// indicators on the right (highlights) and left (shadows).
class HistogramView extends StatelessWidget {
  final HistogramData data;
  final double height;
  final bool showChannels;
  final bool showClipping;

  const HistogramView({
    super.key,
    required this.data,
    this.height = 140,
    this.showChannels = true,
    this.showClipping = true,
  });

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            'No histogram available',
            style: GlassTextStyles.bodySmall.copyWith(
              color: GlassColors.textMuted,
            ),
          ),
        ),
      );
    }
    return SizedBox(
      height: height,
      child: CustomPaint(
        painter: _HistogramPainter(
          data: data,
          showChannels: showChannels,
          showClipping: showClipping,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _HistogramPainter extends CustomPainter {
  final HistogramData data;
  final bool showChannels;
  final bool showClipping;

  _HistogramPainter({
    required this.data,
    required this.showChannels,
    required this.showClipping,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.maxValue <= 0 || data.red.isEmpty) return;

    final maxV = data.maxValue.toDouble();
    final bw = size.width / 256.0;
    final rRect = Rect.fromLTWH(0, 0, size.width, size.height);

    // R / G / B in additive blend, like Photoshop.
    if (showChannels) {
      _drawChannel(
        canvas,
        rRect,
        data.red,
        maxV,
        bw,
        const Color(0x88FF3B30),
        blendMode: BlendMode.screen,
      );
      _drawChannel(
        canvas,
        rRect,
        data.green,
        maxV,
        bw,
        const Color(0x8834C759),
        blendMode: BlendMode.screen,
      );
      _drawChannel(
        canvas,
        rRect,
        data.blue,
        maxV,
        bw,
        const Color(0x880070FF),
        blendMode: BlendMode.screen,
      );
    }

    // White (luminance) channel on top as a stroke
    _drawChannel(
      canvas,
      rRect,
      data.white,
      maxV,
      bw,
      const Color(0xCCFFFFFF),
      stroke: true,
    );

    if (showClipping) {
      _drawClippingMarkers(canvas, rRect);
    }
  }

  void _drawChannel(
    Canvas canvas,
    Rect rect,
    List<int> channel,
    double maxV,
    double binWidth,
    Color color, {
    bool stroke = false,
    BlendMode blendMode = BlendMode.srcOver,
  }) {
    final paint = Paint()
      ..color = color
      ..style = stroke ? PaintingStyle.stroke : PaintingStyle.fill
      ..strokeWidth = stroke ? 1.0 : 0.0
      ..blendMode = blendMode;

    final path = Path();
    path.moveTo(rect.left, rect.bottom);
    for (int i = 0; i < channel.length && i < 256; i++) {
      final v = channel[i].toDouble();
      final h = (v / maxV) * rect.height;
      final x = rect.left + i * binWidth;
      final y = rect.bottom - h;
      path.lineTo(x, y);
    }
    if (!stroke) {
      path.lineTo(rect.right, rect.bottom);
      path.close();
      canvas.drawPath(path, paint);
    } else {
      canvas.drawPath(path, paint);
    }
  }

  void _drawClippingMarkers(Canvas canvas, Rect rect) {
    if (data.shadowsClip > 0.02) {
      final paint = Paint()
        ..color = const Color(0xCC00FFFF)
        ..style = PaintingStyle.fill;
      final w = rect.width * 0.012;
      canvas.drawRect(
        Rect.fromLTWH(rect.left, rect.top, w, rect.height),
        paint,
      );
    }
    if (data.highlightsClip > 0.02) {
      final paint = Paint()
        ..color = const Color(0xCCFF3232)
        ..style = PaintingStyle.fill;
      final w = rect.width * 0.012;
      canvas.drawRect(
        Rect.fromLTWH(rect.right - w, rect.top, w, rect.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HistogramPainter old) {
    return old.data != data ||
        old.showChannels != showChannels ||
        old.showClipping != showClipping;
  }
}

class HistogramSection extends StatelessWidget {
  final HistogramData data;
  const HistogramSection({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: GlassColors.backgroundCard.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GlassColors.glassBorder, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.barChart3,
                size: 14,
                color: GlassColors.textMuted,
              ),
              const SizedBox(width: 8),
              Text(
                'RGBW COLOR SPECTRUM',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: GlassColors.textMuted,
                  letterSpacing: 1.2,
                  fontSize: 10,
                ),
              ),
              const Spacer(),
              if (data.maxValue > 0)
                Text(
                  'peak ${_formatCount(data.maxValue)} · '
                  'avg ${data.averageLuminance.toStringAsFixed(0)}/255',
                  style: GlassTextStyles.bodySmall.copyWith(
                    fontSize: 9,
                    color: GlassColors.textMuted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          AspectRatio(aspectRatio: 2.0, child: HistogramView(data: data)),
          const SizedBox(height: 8),
          _buildLegend(theme),
          const SizedBox(height: 8),
          if (data.shadowsClip > 0.02 || data.highlightsClip > 0.02)
            _buildClippingInfo(theme),
        ],
      ),
    );
  }

  Widget _buildLegend(ThemeData theme) {
    Widget chip(String label, Color color) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 4,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: GlassTextStyles.bodySmall.copyWith(
              fontSize: 9,
              color: GlassColors.textMuted,
            ),
          ),
        ],
      );
    }

    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        chip('R', const Color(0xFFFF3B30)),
        chip('G', const Color(0xFF34C759)),
        chip('B', const Color(0xFF0070FF)),
        chip('W', Colors.white),
      ],
    );
  }

  Widget _buildClippingInfo(ThemeData theme) {
    return Row(
      children: [
        if (data.shadowsClip > 0.02)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFF00FFFF),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  'shadows ${(data.shadowsClip * 100).toStringAsFixed(1)}%',
                  style: GlassTextStyles.bodySmall.copyWith(
                    fontSize: 9,
                    color: GlassColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        if (data.highlightsClip > 0.02)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFFFF3232),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                'highlights ${(data.highlightsClip * 100).toStringAsFixed(1)}%',
                style: GlassTextStyles.bodySmall.copyWith(
                  fontSize: 9,
                  color: GlassColors.textMuted,
                ),
              ),
            ],
          ),
      ],
    );
  }

  String _formatCount(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toString();
  }
}
