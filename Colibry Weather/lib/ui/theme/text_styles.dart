import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'colors.dart';

class ZenithTextStyles {
  static TextStyle titleLarge(BuildContext context) {
    return GoogleFonts.outfit(
      fontSize: 32,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.8,
      color: GlassColors.textPrimary,
    );
  }

  static TextStyle titleMedium(BuildContext context) {
    return GoogleFonts.outfit(
      fontSize: 24,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.4,
      color: GlassColors.textPrimary,
    );
  }

  static TextStyle titleSmall(BuildContext context) {
    return GoogleFonts.outfit(
      fontSize: 18,
      fontWeight: FontWeight.w600,
      color: GlassColors.textPrimary,
    );
  }

  static TextStyle bodyLarge(BuildContext context) {
    return GoogleFonts.outfit(
      fontSize: 16,
      fontWeight: FontWeight.w400,
      color: GlassColors.textPrimary,
    );
  }

  static TextStyle bodyMedium(BuildContext context) {
    return GoogleFonts.outfit(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      color: GlassColors.textPrimary,
    );
  }

  static TextStyle bodySmall(BuildContext context) {
    return GoogleFonts.outfit(
      fontSize: 12,
      fontWeight: FontWeight.w400,
      color: GlassColors.textSecondary,
    );
  }

  static TextStyle labelLarge(BuildContext context) {
    return GoogleFonts.outfit(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.2,
      color: GlassColors.textSecondary,
    );
  }

  static TextStyle labelSmall(BuildContext context) {
    return GoogleFonts.outfit(
      fontSize: 10,
      fontWeight: FontWeight.w700,
      letterSpacing: 1.2,
      color: GlassColors.textMuted,
    );
  }
}
