import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../engine/audio_controller.dart';
import '../theme/colors.dart';

class AudioLevelMeter extends StatelessWidget {
  const AudioLevelMeter({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    final theme = GlassColors.themes[controller.currentTheme] ??
        GlassColors.themes['Midnight Aurora']!;
    final levels = controller.eqFftData;
    final levelL = _rms(levels);
    final levelR = _rms(levels);
    final peak = _peak(levels);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: GlassColors.glassBorder, width: 0.6),
      ),
      child: Row(
        children: [
          Icon(lucideMeter(context), size: 16, color: theme.secondary),
          const SizedBox(width: 10),
          Expanded(child: _MeterBar(level: levelL, peak: peak, theme: theme, label: 'L')),
          const SizedBox(width: 12),
          Expanded(child: _MeterBar(level: levelR, peak: peak, theme: theme, label: 'R')),
          const SizedBox(width: 10),
          SizedBox(
            width: 38,
            child: Text(
              '${(-60 + levelL * 60).clamp(0, 60).toStringAsFixed(0)}dB',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 10,
                color: theme.secondary,
                fontWeight: FontWeight.bold,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static double _rms(List<double> data) {
    if (data.isEmpty) return 0.0;
    double s = 0.0;
    for (final v in data) { s += v * v; }
    final r = math.sqrt(s / data.length);
    return r.clamp(0.0, 1.0);
  }

  static double _peak(List<double> data) {
    if (data.isEmpty) return 0.0;
    double m = 0.0;
    for (final v in data) { if (v > m) m = v; }
    return m.clamp(0.0, 1.0);
  }
}

IconData lucideMeter(BuildContext context) {
  return Icons.equalizer_rounded;
}

class _MeterBar extends StatelessWidget {
  final double level;
  final double peak;
  final ZenithThemeColors theme;
  final String label;
  const _MeterBar({required this.level, required this.peak, required this.theme, required this.label});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: level),
      duration: const Duration(milliseconds: 80),
      builder: (context, value, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: TextStyle(fontSize: 9, color: theme.secondary, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            LayoutBuilder(
              builder: (context, c) {
                return SizedBox(
                  height: 8,
                  child: Stack(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: GlassColors.glassWhite.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      FractionallySizedBox(
                        widthFactor: value,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            color: theme.isNothing ? theme.secondary : null,
                            gradient: theme.isNothing
                                ? null
                                : (theme.gradientPrimaryToSecondary() ??
                                    LinearGradient(colors: [theme.secondary, theme.tertiary])),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
