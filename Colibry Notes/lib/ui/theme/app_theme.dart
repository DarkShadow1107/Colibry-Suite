import 'package:flutter/material.dart';
import 'colors.dart';

class GlassTheme {
  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: Colors.transparent,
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
      iconTheme: const IconThemeData(color: GlassColors.textPrimary, size: 24),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }
}
