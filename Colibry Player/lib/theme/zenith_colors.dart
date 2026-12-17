import 'dart:ui';

import 'package:flutter/painting.dart' show LinearGradient;
import 'package:flutter/widgets.dart' show Alignment, AlignmentGeometry;

class GlassColors {
  const GlassColors._();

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
  static const Color accentBlue = Color(0xFF1E88E5);
  static const Color accentMint = Color(0xFF00FF88);
  static const Color accentOrange = Color(0xFFFFA500);
  static const Color accentYellow = Color(0xFFFFFF00);
  static const Color accentAqua = Color(0xFF00FFE0);
  static const Color accentHotPink = Color(0xFFFF007F);
  static const Color accentLime = Color(0xFF80FF00);
  static const Color accentEmerald = Color(0xFF00A86B);
  static const Color accentBurntOrange = Color(0xFFD43F00);
  static const Color accentGold = Color(0xFFFFCC00);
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

  bool get isNothing => background == const Color(0xFF000000);

  /// Returns a 2-stop gradient from primary to secondary.
  /// Returns null for the "Nothing" theme so callers can fall back to a solid color.
  LinearGradient? gradientPrimaryToSecondary({
    AlignmentGeometry begin = Alignment.topLeft,
    AlignmentGeometry end = Alignment.bottomRight,
  }) {
    if (isNothing) return null;
    return LinearGradient(colors: [primary, secondary], begin: begin, end: end);
  }

  /// Returns a 3-stop gradient through all accent colors.
  /// Returns null for the "Nothing" theme.
  LinearGradient? gradientAllAccents({
    AlignmentGeometry begin = Alignment.topLeft,
    AlignmentGeometry end = Alignment.bottomRight,
  }) {
    if (isNothing) return null;
    return LinearGradient(
      colors: [primary, secondary, tertiary],
      begin: begin,
      end: end,
    );
  }

  /// Returns a 2-stop gradient from secondary to primary (reversed).
  /// Returns null for the "Nothing" theme.
  LinearGradient? gradientSecondaryToPrimary({
    AlignmentGeometry begin = Alignment.topLeft,
    AlignmentGeometry end = Alignment.bottomRight,
  }) {
    if (isNothing) return null;
    return LinearGradient(colors: [secondary, primary], begin: begin, end: end);
  }

  static const midnightAurora = ZenithThemeColors(
    background: Color(0xFF07050E),
    backgroundCard: Color(0xFF100D1F),
    primary: Color(0xFF8A2BE2),
    secondary: Color(0xFF00E5FF),
    tertiary: Color(0xFFFF2E93),
  );

  static const emeraldAbyss = ZenithThemeColors(
    background: Color(0xFF060A07),
    backgroundCard: Color(0xFF0D1810),
    primary: Color(0xFF00A86B),
    secondary: Color(0xFF00FF88),
    tertiary: Color(0xFF80FF00),
  );

  static const solarFlare = ZenithThemeColors(
    background: Color(0xFF0D0604),
    backgroundCard: Color(0xFF1A0F0A),
    primary: Color(0xFFD43F00),
    secondary: Color(0xFFFFA500),
    tertiary: Color(0xFFFFCC00),
  );

  static const cyberpunkNeon = ZenithThemeColors(
    background: Color(0xFF0A040E),
    backgroundCard: Color(0xFF160A1F),
    primary: Color(0xFFFF007F),
    secondary: Color(0xFF00E5FF),
    tertiary: Color(0xFFFFFF00),
  );

  static const nothing = ZenithThemeColors(
    background: Color(0xFF000000),
    backgroundCard: Color(0xFF0A0A0A),
    primary: Color(0xFFFF0000),
    secondary: Color(0xFFFFFFFF),
    tertiary: Color(0xFF666666),
  );

  static const List<ZenithThemeColors> builtIn = [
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
