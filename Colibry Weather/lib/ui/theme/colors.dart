import 'package:flutter/material.dart';

class GlassColors {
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

class GlassColorsLight {
  static const Color background = Color(0xFFF5F0EB);
  static const Color backgroundCard = Color(0xFFFFFFFF);
  static const Color glassWhite = Color(0x22000000);
  static const Color glassWhiteSelected = Color(0x40000000);
  static const Color glassBorder = Color(0x1A000000);
  static const Color glassBorderFocused = Color(0x33000000);
  static const Color glassShadow = Color(0x1A000000);
  static const Color textPrimary = Color(0xFF1A1A2E);
  static const Color textSecondary = Color(0x991A1A2E);
  static const Color textMuted = Color(0x661A1A2E);
  static const Color accentCyan = Color(0xFF00B8D4);
  static const Color accentPurple = Color(0xFF7C4DFF);
  static const Color accentPink = Color(0xFFFF4081);
  static const Color accentMint = Color(0xFF00E676);
  static const Color accentOrange = Color(0xFFFFAB00);
  static const Color accentYellow = Color(0xFFFFD600);
  static const Color accentAqua = Color(0xFF00BFA5);
  static const Color accentHotPink = Color(0xFFFF1744);
}

class GlassTheme {
  final Color glassWhite;
  final Color glassWhiteSelected;
  final Color glassBorder;
  final Color glassBorderFocused;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  const GlassTheme({
    required this.glassWhite,
    required this.glassWhiteSelected,
    required this.glassBorder,
    required this.glassBorderFocused,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
  });

  static const dark = GlassTheme(
    glassWhite: Color(0x10FFFFFF),
    glassWhiteSelected: Color(0x1EFFFFFF),
    glassBorder: Color(0x1AFFFFFF),
    glassBorderFocused: Color(0x40FFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xB3FFFFFF),
    textMuted: Color(0x66FFFFFF),
  );

  static const light = GlassTheme(
    glassWhite: Color(0x22000000),
    glassWhiteSelected: Color(0x40000000),
    glassBorder: Color(0x1A000000),
    glassBorderFocused: Color(0x33000000),
    textPrimary: Color(0xFF1A1A2E),
    textSecondary: Color(0x991A1A2E),
    textMuted: Color(0x661A1A2E),
  );
}
