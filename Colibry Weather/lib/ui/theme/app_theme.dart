import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../providers/theme_settings.dart';
import 'colors.dart';

class ZenithAppTheme {
  static ThemeData get baseTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: Colors.transparent,
      fontFamily: 'Outfit',
      colorScheme: const ColorScheme.dark(
        surface: Colors.transparent,
        onSurface: GlassColors.textPrimary,
        primary: GlassColors.accentCyan,
        secondary: GlassColors.accentPurple,
        tertiary: GlassColors.accentPink,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.outfit(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: GlassColors.textPrimary,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: GlassColors.backgroundCard,
        contentTextStyle: GoogleFonts.outfit(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: GlassColors.textPrimary,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  static Color primaryColor(BuildContext context) {
    return context.watch<ThemeSettings>().colors.primary;
  }

  static Color secondaryColor(BuildContext context) {
    return context.watch<ThemeSettings>().colors.secondary;
  }

  static Color tertiaryColor(BuildContext context) {
    return context.watch<ThemeSettings>().colors.tertiary;
  }

  static Color cardColor(BuildContext context) {
    return context.watch<ThemeSettings>().colors.backgroundCard;
  }
}
