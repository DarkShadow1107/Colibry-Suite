import 'package:flutter/material.dart';
import 'colors.dart';

class GlassTheme {
  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: GlassColors.background,
      useMaterial3: true,
      colorScheme: const ColorScheme.dark(
        primary: GlassColors.accentCyan,
        secondary: GlassColors.accentPurple,
        surface: GlassColors.backgroundCard,
        error: GlassColors.accentPink,
      ),
      cardTheme: CardThemeData(
        color: GlassColors.glassWhite,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: GlassColors.glassBorder, width: 1),
        ),
      ),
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
      ),
      iconTheme: const IconThemeData(
        color: GlassColors.textPrimary,
        size: 24,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: GlassColors.accentCyan,
        selectionColor: GlassColors.accentCyan.withValues(alpha: 0.3),
        selectionHandleColor: GlassColors.accentCyan,
      ),
    );
  }
}
