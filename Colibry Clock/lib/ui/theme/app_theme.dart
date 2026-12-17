import 'package:flutter/material.dart';

class ZenithThemeColors {
  final Color background;
  final Color backgroundCard;
  final Color primary;
  final Color secondary;
  final Color tertiary;

  const ZenithThemeColors({
    required this.background,
    required this.backgroundCard,
    required this.primary,
    required this.secondary,
    required this.tertiary,
  });

  bool get isNothing => background == const Color(0xFF000000);

  LinearGradient? gradientPrimaryToSecondary() {
    if (isNothing) return null;
    return LinearGradient(colors: [primary, secondary]);
  }

  LinearGradient? gradientAllAccents() {
    if (isNothing) return null;
    return LinearGradient(colors: [primary, secondary, tertiary]);
  }

  static const midnightAurora = ZenithThemeColors(
    background: Color(0xFF0F071D),
    backgroundCard: Color(0xFF160D25),
    primary: Color(0xFF8A2BE2),
    secondary: Color(0xFF00FFE0),
    tertiary: Color(0xFFFF2E93),
  );

  static const emeraldAbyss = ZenithThemeColors(
    background: Color(0xFF041812),
    backgroundCard: Color(0xFF08261E),
    primary: Color(0xFF00A86B),
    secondary: Color(0xFF00FF88),
    tertiary: Color(0xFF80FF00),
  );

  static const solarFlare = ZenithThemeColors(
    background: Color(0xFF1B0700),
    backgroundCard: Color(0xFF260D04),
    primary: Color(0xFFD43F00),
    secondary: Color(0xFFFFA500),
    tertiary: Color(0xFFFFCC00),
  );

  static const cyberpunkNeon = ZenithThemeColors(
    background: Color(0xFF120216),
    backgroundCard: Color(0xFF1E0424),
    primary: Color(0xFFFF007F),
    secondary: Color(0xFF00FFE0),
    tertiary: Color(0xFFFFFF00),
  );

  static const nothing = ZenithThemeColors(
    background: Color(0xFF000000),
    backgroundCard: Color(0xFF0A0A0A),
    primary: Color(0xFFFF0000),
    secondary: Color(0xFFFFFFFF),
    tertiary: Color(0xFF666666),
  );

  static const List<ZenithThemeColors> all = [
    midnightAurora,
    emeraldAbyss,
    solarFlare,
    cyberpunkNeon,
    nothing,
  ];

  /// Stable identifiers used for persistence. Keep these independent from
  /// the display order so adding or reordering themes does not change a
  /// user's saved selection.
  static const List<String> ids = [
    'midnight_aurora',
    'emerald_abyss',
    'solar_flare',
    'cyberpunk_neon',
    'nothing',
  ];

  static const List<String> names = [
    'Midnight Aurora',
    'Emerald Abyss',
    'Solar Flare',
    'Cyberpunk Neon',
    'Nothing',
  ];
}

class AppTheme {
  static ThemeData build(ZenithThemeColors theme) {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: theme.background,
      fontFamily: 'Outfit',
      colorScheme: ColorScheme.dark(
        primary: theme.primary,
        secondary: theme.secondary,
        surface: theme.backgroundCard,
      ),
    );
  }
}
