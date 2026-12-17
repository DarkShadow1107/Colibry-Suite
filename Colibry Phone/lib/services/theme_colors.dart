import 'package:flutter/material.dart';
import 'theme_service.dart';

/// Semantic colors that change per-theme for complete visual overhaul
class AppSemanticColors {
  final Color scaffold;
  final Color surface;
  final Color surfaceAlt;
  final Color divider;
  final Color textPrimary;
  final Color textSecondary;
  final Color textHint;
  final Color accent;
  final Color accentDim;
  final Color success;
  final Color destructive;
  final Color favorite;
  final Color navBackground;
  final Color navIndicator;
  final Color inputFill;
  final Color inputBorder;
  final Color overlay;
  final Color callEndBg;
  final Color callActive;
  final Color callInactive;
  final Color glassBgStart;
  final Color glassBgEnd;
  final Color glassSurface;
  final Color glassBorder;
  final Color glassOverlay;
  final Color orbSecondary;
  final Color shimmerBase;
  final Color shimmerHighlight;

  const AppSemanticColors({
    required this.scaffold,
    required this.surface,
    required this.surfaceAlt,
    required this.divider,
    required this.textPrimary,
    required this.textSecondary,
    required this.textHint,
    required this.accent,
    required this.accentDim,
    required this.success,
    required this.destructive,
    required this.favorite,
    required this.navBackground,
    required this.navIndicator,
    required this.inputFill,
    required this.inputBorder,
    required this.overlay,
    required this.callEndBg,
    required this.callActive,
    required this.callInactive,
    required this.glassBgStart,
    required this.glassBgEnd,
    required this.glassSurface,
    required this.glassBorder,
    required this.glassOverlay,
    required this.orbSecondary,
    required this.shimmerBase,
    required this.shimmerHighlight,
  });

  // --- Frosted Glass (Apple iOS-style) ---
  static const frostedLight = AppSemanticColors(
    scaffold: Color(0x14F2F2F7),
    surface: Color(0x80FFFFFF),
    surfaceAlt: Color(0x60FFFFFF),
    divider: Color(0x1F767680),
    textPrimary: Color(0xFF000000),
    textSecondary: Color(0x993C3C43),
    textHint: Color(0x4D3C3C43),
    accent: Color(0xFF007AFF),
    accentDim: Color(0x14007AFF),
    success: Color(0xFF34C759),
    destructive: Color(0xFFFF3B30),
    favorite: Color(0xFFFF9500),
    navBackground: Color(0x4DFFFFFF),
    navIndicator: Color(0x66007AFF),
    inputFill: Color(0x1F767680),
    inputBorder: Color(0x1A000000),
    overlay: Color(0x99FFFFFF),
    callEndBg: Color(0xFFF2F2F7),
    callActive: Color(0x40007AFF),
    callInactive: Color(0x1F767680),
    glassBgStart: Color(0xFFF2F2F7),
    glassBgEnd: Color(0xFFE5E5EA),
    glassSurface: Color(0x80FFFFFF),
    glassBorder: Color(0x40FFFFFF),
    glassOverlay: Color(0x0D000000),
    orbSecondary: Color(0x405856D6),
    shimmerBase: Color(0x1F767680),
    shimmerHighlight: Color(0x4D767680),
  );
  static const frostedDark = AppSemanticColors(
    scaffold: Color(0xFF0A0E14),
    surface: Color(0x35FFFFFF),
    surfaceAlt: Color(0x25FFFFFF),
    divider: Color(0x33FFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xB3EBEBF5),
    textHint: Color(0x66EBEBF5),
    accent: Color(0xFF0A84FF),
    accentDim: Color(0x280A84FF),
    success: Color(0xFF30D158),
    destructive: Color(0xFFFF453A),
    favorite: Color(0xFFFF9F0A),
    navBackground: Color(0xB31C1C1E),
    navIndicator: Color(0x800A84FF),
    inputFill: Color(0x80767680),
    inputBorder: Color(0x33FFFFFF),
    overlay: Color(0xB31C1C1E),
    callEndBg: Color(0xFF0A0E14),
    callActive: Color(0x600A84FF),
    callInactive: Color(0x80767680),
    glassBgStart: Color(0xFF05080C),
    glassBgEnd: Color(0xFF1C1C1E),
    glassSurface: Color(0x35FFFFFF),
    glassBorder: Color(0x40FFFFFF),
    glassOverlay: Color(0x28FFFFFF),
    orbSecondary: Color(0x405E5CE6),
    shimmerBase: Color(0x80767680),
    shimmerHighlight: Color(0xB3767680),
  );

  static const customLight = frostedLight;
  static const customDark = frostedDark;

  // --- Material UI 3 (Google — clean, elevated surfaces) ---
  static const materialLight = AppSemanticColors(
    scaffold: Color(0xFFFEFBFF),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF5F0FF),
    divider: Color(0x0A000000),
    textPrimary: Color(0xFF1C1B1F),
    textSecondary: Color(0xFF49454F),
    textHint: Color(0xFF787579),
    accent: Color(0xFF6750A4),
    accentDim: Color(0x146750A4),
    success: Color(0xFF2E7D32),
    destructive: Color(0xFFB3261E),
    favorite: Color(0xFFF2BC21),
    navBackground: Color(0xFFFFFFFF),
    navIndicator: Color(0x1A6750A4),
    inputFill: Color(0x0A000000),
    inputBorder: Color(0x1A000000),
    overlay: Color(0xFFFFFFFF),
    callEndBg: Color(0xFFFEFBFF),
    callActive: Color(0x1A6750A4),
    callInactive: Color(0x14000000),
    glassBgStart: Color(0xFFF5F5F7),
    glassBgEnd: Color(0xFFEBEBF0),
    glassSurface: Color(0xFFFFFFFF),
    glassBorder: Color(0x0A000000),
    glassOverlay: Color(0x0F000000),
    orbSecondary: Color(0x266750A4),
    shimmerBase: Color(0x0A000000),
    shimmerHighlight: Color(0x1A000000),
  );
  static const materialDark = AppSemanticColors(
    scaffold: Color(0xFF121214),
    surface: Color(0xFF3A3D40),
    surfaceAlt: Color(0xFF45484C),
    divider: Color(0x28FFFFFF),
    textPrimary: Color(0xFFF5F0FF),
    textSecondary: Color(0xFFD6CFE3),
    textHint: Color(0xFFA8A3B3),
    accent: Color(0xFFD0BCFF),
    accentDim: Color(0x28D0BCFF),
    success: Color(0xFF8DE890),
    destructive: Color(0xFFFFC4C2),
    favorite: Color(0xFFFFD54F),
    navBackground: Color(0xFF1E2024),
    navIndicator: Color(0x30D0BCFF),
    inputFill: Color(0x18FFFFFF),
    inputBorder: Color(0x28FFFFFF),
    overlay: Color(0xFF3A3D40),
    callEndBg: Color(0xFF121214),
    callActive: Color(0x30D0BCFF),
    callInactive: Color(0x18FFFFFF),
    glassBgStart: Color(0xFF0E0E10),
    glassBgEnd: Color(0xFF1E2024),
    glassSurface: Color(0x28FFFFFF),
    glassBorder: Color(0x30FFFFFF),
    glassOverlay: Color(0x30FFFFFF),
    orbSecondary: Color(0x35D0BCFF),
    shimmerBase: Color(0x20FFFFFF),
    shimmerHighlight: Color(0x38FFFFFF),
  );

  // Samsung-inspired One UI palette: soft surfaces, clear action colors.
  static const oneUILight = AppSemanticColors(
    scaffold: Color(0xFFF6F8FC),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEFF3F9),
    divider: Color(0x16000000),
    textPrimary: Color(0xFF111318),
    textSecondary: Color(0xFF5D6470),
    textHint: Color(0xFF8B929E),
    accent: Color(0xFF1976D2),
    accentDim: Color(0x151976D2),
    success: Color(0xFF16853A),
    destructive: Color(0xFFD92D3A),
    favorite: Color(0xFFE98A00),
    navBackground: Color(0xFFFFFFFF),
    navIndicator: Color(0x241976D2),
    inputFill: Color(0x0F000000),
    inputBorder: Color(0x1A000000),
    overlay: Color(0xFFFFFFFF),
    callEndBg: Color(0xFFF6F8FC),
    callActive: Color(0x241976D2),
    callInactive: Color(0x0F000000),
    glassBgStart: Color(0xFFF6F8FC),
    glassBgEnd: Color(0xFFE8EEF7),
    glassSurface: Color(0xFFFFFFFF),
    glassBorder: Color(0x18000000),
    glassOverlay: Color(0x0A000000),
    orbSecondary: Color(0x223B82F6),
    shimmerBase: Color(0x0A000000),
    shimmerHighlight: Color(0x18000000),
  );
  static const oneUIDark = AppSemanticColors(
    scaffold: Color(0xFF101318),
    surface: Color(0xFF1C222B),
    surfaceAlt: Color(0xFF252D38),
    divider: Color(0x2AFFFFFF),
    textPrimary: Color(0xFFF5F7FA),
    textSecondary: Color(0xFFB6BEC9),
    textHint: Color(0xFF858E9A),
    accent: Color(0xFF8AB4F8),
    accentDim: Color(0x328AB4F8),
    success: Color(0xFF7DDB9A),
    destructive: Color(0xFFFF8A91),
    favorite: Color(0xFFFFB74D),
    navBackground: Color(0xFF171B21),
    navIndicator: Color(0x4A8AB4F8),
    inputFill: Color(0x18FFFFFF),
    inputBorder: Color(0x2AFFFFFF),
    overlay: Color(0xFF1C222B),
    callEndBg: Color(0xFF101318),
    callActive: Color(0x3A8AB4F8),
    callInactive: Color(0x18FFFFFF),
    glassBgStart: Color(0xFF0E1218),
    glassBgEnd: Color(0xFF1C222B),
    glassSurface: Color(0x24FFFFFF),
    glassBorder: Color(0x2AFFFFFF),
    glassOverlay: Color(0x24FFFFFF),
    orbSecondary: Color(0x355E8FEA),
    shimmerBase: Color(0x18FFFFFF),
    shimmerHighlight: Color(0x30FFFFFF),
  );
  static const pixelLight = materialLight;
  static const pixelDark = materialDark;

  // Zenith palette: deep-blue night surfaces with an aurora-ready accent.
  static const zenithLight = AppSemanticColors(
    scaffold: Color(0xFFF7FAFF),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEAF2FF),
    divider: Color(0x160B2545),
    textPrimary: Color(0xFF0B1B33),
    textSecondary: Color(0xFF52647A),
    textHint: Color(0xFF8292A8),
    accent: Color(0xFF0B7DFF),
    accentDim: Color(0x160B7DFF),
    success: Color(0xFF139B65),
    destructive: Color(0xFFD83A52),
    favorite: Color(0xFFE59419),
    navBackground: Color(0xFFF0F5FF),
    navIndicator: Color(0x280B7DFF),
    inputFill: Color(0x0D0B2545),
    inputBorder: Color(0x1C0B2545),
    overlay: Color(0xFFFFFFFF),
    callEndBg: Color(0xFFF7FAFF),
    callActive: Color(0x220B7DFF),
    callInactive: Color(0x100B2545),
    glassBgStart: Color(0xFFF7FAFF),
    glassBgEnd: Color(0xFFDDEBFF),
    glassSurface: Color(0xFFFFFFFF),
    glassBorder: Color(0x1A0B2545),
    glassOverlay: Color(0x0A0B2545),
    orbSecondary: Color(0x2A7C3AED),
    shimmerBase: Color(0x0D0B2545),
    shimmerHighlight: Color(0x1A0B2545),
  );
  static const zenithDark = AppSemanticColors(
    scaffold: Color(0xFF07111F),
    surface: Color(0xFF102238),
    surfaceAlt: Color(0xFF173250),
    divider: Color(0x32FFFFFF),
    textPrimary: Color(0xFFF2F7FF),
    textSecondary: Color(0xFFB8C9DD),
    textHint: Color(0xFF8198B5),
    accent: Color(0xFF70B7FF),
    accentDim: Color(0x3470B7FF),
    success: Color(0xFF63E6A4),
    destructive: Color(0xFFFF8296),
    favorite: Color(0xFFFFC565),
    navBackground: Color(0xFF0B1A2D),
    navIndicator: Color(0x5070B7FF),
    inputFill: Color(0x20FFFFFF),
    inputBorder: Color(0x32FFFFFF),
    overlay: Color(0xFF102238),
    callEndBg: Color(0xFF07111F),
    callActive: Color(0x4070B7FF),
    callInactive: Color(0x20FFFFFF),
    glassBgStart: Color(0xFF06101E),
    glassBgEnd: Color(0xFF102238),
    glassSurface: Color(0x20FFFFFF),
    glassBorder: Color(0x32FFFFFF),
    glassOverlay: Color(0x2870B7FF),
    orbSecondary: Color(0x405E5CE6),
    shimmerBase: Color(0x20FFFFFF),
    shimmerHighlight: Color(0x38FFFFFF),
  );

  static AppSemanticColors of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final style = themeService.style;
    switch (style) {
      case AppThemeStyle.frostedGlass:
        return isDark ? frostedDark : frostedLight;
      case AppThemeStyle.oneUI:
        return isDark ? oneUIDark : oneUILight;
      case AppThemeStyle.pixel:
        return isDark ? pixelDark : pixelLight;
      case AppThemeStyle.material:
        return isDark ? materialDark : materialLight;
      case AppThemeStyle.zenith:
        return isDark ? zenithDark : zenithLight;
      case AppThemeStyle.custom:
        return isDark ? customDark : customLight;
    }
  }
}

// Extension for easy access: context.colors.textPrimary
extension AppColorsX on BuildContext {
  AppSemanticColors get colors => AppSemanticColors.of(this);
}
