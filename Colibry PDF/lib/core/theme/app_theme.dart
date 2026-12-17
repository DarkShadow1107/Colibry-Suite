import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'colors.dart';

class GlassTheme {
  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: GlassColors.background,
      canvasColor: GlassColors.background,
      colorScheme: const ColorScheme.dark(
        surface: GlassColors.backgroundCard,
        primary: GlassColors.accentCyan,
        secondary: GlassColors.accentPurple,
        onPrimary: GlassColors.textPrimary,
        onSecondary: GlassColors.textPrimary,
        onSurface: GlassColors.textPrimary,
      ),
      textTheme: GoogleFonts.outfitTextTheme(
        const TextTheme(
          bodyLarge: TextStyle(color: GlassColors.textPrimary),
          bodyMedium: TextStyle(color: GlassColors.textPrimary),
          bodySmall: TextStyle(color: GlassColors.textSecondary),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: GlassColors.textPrimary),
        titleTextStyle: TextStyle(
          color: GlassColors.textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
      iconTheme: const IconThemeData(color: GlassColors.textPrimary),
      sliderTheme: const SliderThemeData(
        activeTrackColor: GlassColors.accentCyan,
        inactiveTrackColor: GlassColors.glassBorder,
        thumbColor: GlassColors.accentCyan,
        overlayColor: Color(0x3300E5FF),
        trackHeight: 2,
      ),
      dividerColor: GlassColors.glassBorder,
      splashColor: GlassColors.glassWhite,
      highlightColor: GlassColors.glassWhite,
    );
  }
}
