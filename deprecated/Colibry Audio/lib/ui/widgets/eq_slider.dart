import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../engine/audio_controller.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class EqSlider extends StatelessWidget {
  final int bandIndex;
  final String label;

  static const List<Color> rainbowColors = [
    Color(0xFFFF3366),
    Color(0xFFFF6633),
    Color(0xFFFFCC33),
    Color(0xFF33FF66),
    Color(0xFF33FFCC),
    Color(0xFF33CCFF),
    Color(0xFF3366FF),
    Color(0xFF8A2BE2),
    Color(0xFFFF00FF),
    Color(0xFFFF2E93),
  ];

  const EqSlider({
    super.key,
    required this.bandIndex,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final audioController = context.watch<AudioController>();
    final double gain = audioController.bandGains[bandIndex];

    final Color sliderColor = audioController.rainbowMode
        ? rainbowColors[bandIndex % rainbowColors.length]
        : audioController.customSliderColor;

    return RepaintBoundary(
      child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          '${gain > 0 ? "+" : ""}${gain.toStringAsFixed(1)}',
          style: GlassTextStyles.bodySmall.copyWith(
            color: gain == 0.0 ? GlassColors.textMuted : sliderColor,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'dB',
          style: TextStyle(
            fontSize: 8,
            color: GlassColors.textMuted.withValues(alpha: 0.6),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 12,
                child: Center(
                  child: Text(
                    '+12',
                    style: TextStyle(
                      fontSize: 7,
                      color: GlassColors.textMuted.withValues(alpha: 0.5),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: RotatedBox(
                  quarterTurns: 3,
                  child: SliderTheme(
                    data: Theme.of(context).sliderTheme.copyWith(
                      activeTrackColor: sliderColor,
                      thumbColor: GlassColors.textPrimary,
                      overlayColor: sliderColor.withValues(alpha: 0.2),
                    ),
                    child: Slider(
                      value: gain,
                      min: -12.0,
                      max: 12.0,
                      divisions: 48,
                      onChanged: audioController.eqEnabled
                          ? (newValue) {
                              context.read<AudioController>().setBandGain(bandIndex, newValue);
                            }
                          : null,
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 12,
                child: Center(
                  child: Text(
                    '-12',
                    style: TextStyle(
                      fontSize: 7,
                      color: GlassColors.textMuted.withValues(alpha: 0.5),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: GlassTextStyles.bodyMedium.copyWith(
            fontWeight: FontWeight.bold,
            color: GlassColors.textPrimary,
          ),
        ),
      ],
    ),
    );
  }
}
