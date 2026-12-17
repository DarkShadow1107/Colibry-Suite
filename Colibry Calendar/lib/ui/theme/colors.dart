import 'package:flutter/material.dart';

class GlassColors {
  GlassColors._();

  static const Color background = Color(0xFF07050E);
  static const Color backgroundCard = Color(0xFF100D1F);
  static const Color glassWhite = Color(0x10FFFFFF);
  static const Color glassWhiteSelected = Color(0x1EFFFFFF);
  static const Color glassBorder = Color(0x1AFFFFFF);
  static const Color glassBorderFocused = Color(0x40FFFFFF);
  static const Color glassShadow = Color(0x33000000);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xB3FFFFFF);
  static const Color textMuted = Color(0x66FFFFFF);
  static const Color accentCyan = Color(0xFF00E5FF);
  static const Color accentPurple = Color(0xFF8A2BE2);
  static const Color accentPink = Color(0xFFFF2E93);
  static const Color accentMint = Color(0xFF00FF88);
  static const Color accentOrange = Color(0xFFFFA500);
  static const Color accentYellow = Color(0xFFFFFF00);
  static const Color accentAqua = Color(0xFF00FFE0);
  static const Color accentHotPink = Color(0xFFFF007F);
}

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

  Color get glass => primary.withAlpha(18);
  Color get glassSelected => secondary.withAlpha(36);
  Color get border => primary.withAlpha(52);
  Color get borderFocused => secondary.withAlpha(125);
  Color get textSecondary => Colors.white.withAlpha(179);
  Color get textMuted => Colors.white.withAlpha(102);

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

  static const List<ZenithThemeColors> themes = [
    midnightAurora,
    emeraldAbyss,
    solarFlare,
    cyberpunkNeon,
    nothing,
  ];

  static const List<String> themeNames = [
    'Midnight Aurora',
    'Emerald Abyss',
    'Solar Flare',
    'Cyberpunk Neon',
    'Nothing',
  ];
}
