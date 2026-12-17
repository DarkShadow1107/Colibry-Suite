import 'package:flutter/material.dart';
import 'colors.dart';
import 'text_styles.dart';

class GlassTheme {
  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: GlassColors.background,
      colorScheme: const ColorScheme.dark(
        primary: GlassColors.accentCyan,
        secondary: GlassColors.accentPurple,
        surface: GlassColors.backgroundCard,
        error: GlassColors.accentPink,
      ),
      
            // Card configurations
      cardTheme: CardThemeData(
        color: GlassColors.glassWhite,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: GlassColors.glassBorder, width: 1),
        ),
      ),

      // Custom Slider configurations for the Equalizer
      sliderTheme: SliderThemeData(
        activeTrackColor: GlassColors.accentCyan,
        inactiveTrackColor: GlassColors.glassWhiteSelected,
        trackHeight: 6.0,
        thumbColor: GlassColors.textPrimary,
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 10.0,
          pressedElevation: 6.0,
        ),
        overlayColor: GlassColors.accentCyan.withValues(alpha: 0.2),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 20.0),
        valueIndicatorColor: GlassColors.backgroundCard,
        valueIndicatorTextStyle: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textPrimary),
        showValueIndicator: ShowValueIndicator.onDrag,
      ),

      // Icon Theme
      iconTheme: const IconThemeData(
        color: GlassColors.textPrimary,
        size: 24,
      ),
    );
  }
}
