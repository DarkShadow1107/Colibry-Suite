import 'package:flutter/material.dart';

/// A single Zenith theme: five colors that drive the entire glass/neon UI.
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

  /// Whether animated gradient blobs are allowed (Nothing Phone uses a flat bg).
  bool get allowsGradients => !isNothing;

  LinearGradient? gradientPrimaryToSecondary() {
    if (!allowsGradients) return null;
    return LinearGradient(colors: [primary, secondary]);
  }

  LinearGradient? gradientAllAccents() {
    if (!allowsGradients) return null;
    return LinearGradient(colors: [primary, secondary, tertiary]);
  }

  ZenithThemeColors copyWith({
    Color? primary,
    Color? secondary,
    Color? tertiary,
    Color? background,
    Color? backgroundCard,
  }) {
    return ZenithThemeColors(
      background: background ?? this.background,
      backgroundCard: backgroundCard ?? this.backgroundCard,
      primary: primary ?? this.primary,
      secondary: secondary ?? this.secondary,
      tertiary: tertiary ?? this.tertiary,
    );
  }

  /// Applies a user-chosen accent (used by the §6.13 inline picker).
  ZenithThemeColors withUserAccent(Color userColor) {
    if (isNothing) return this;
    return copyWith(secondary: userColor);
  }

  /// Nothing aesthetic: no gradients, sharper edges, neutral tertiary.
  ZenithThemeColors nothingFlattened() {
    if (!isNothing) return this;
    return copyWith(tertiary: const Color(0xFF1A1A1A));
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZenithThemeColors &&
          runtimeType == other.runtimeType &&
          background == other.background &&
          backgroundCard == other.backgroundCard &&
          primary == other.primary &&
          secondary == other.secondary &&
          tertiary == other.tertiary;

  @override
  int get hashCode =>
      Object.hash(background, backgroundCard, primary, secondary, tertiary);
}

/// Project-wide glass + neon tokens. Single source of truth for the suite.
class GlassColors {
  // Base dark backgrounds
  static const Color background = Color(0xFF07050E);
  static const Color backgroundCard = Color(0xFF100D1F);

  // Neon accents for gradients and visualizers
  static const Color accentPurple = Color(0xFF8A2BE2);
  static const Color accentCyan = Color(0xFF00E5FF);
  static const Color accentPink = Color(0xFFFF2E93);
  static const Color accentBlue = Color(0xFF1E88E5);
  static const Color accentMint = Color(0xFF00FF88);
  static const Color accentOrange = Color(0xFFFFA500);
  static const Color accentYellow = Color(0xFFFFFF00);
  static const Color accentAqua = Color(0xFF00FFE0);
  static const Color accentHotPink = Color(0xFFFF007F);
  static const Color accentLime = Color(0xFF80FF00);
  static const Color accentEmerald = Color(0xFF00A86B);
  static const Color accentBurnt = Color(0xFFD43F00);
  static const Color accentGold = Color(0xFFFFCC00);

  // Glassmorphic colors
  static const Color glassWhite = Color(0x10FFFFFF);
  static const Color glassWhiteSelected = Color(0x1EFFFFFF);
  static const Color glassBorder = Color(0x1AFFFFFF);
  static const Color glassBorderFocused = Color(0x40FFFFFF);
  static const Color glassShadow = Color(0x33000000);

  // Typography
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xB3FFFFFF);
  static const Color textMuted = Color(0x66FFFFFF);

  /// The five built-in themes (DESIGN_LANGUAGE.md §2.3).
  static const Map<String, ZenithThemeColors> themes = {
    'Midnight Aurora': ZenithThemeColors(
      background: Color(0xFF0F071D),
      backgroundCard: Color(0xFF160D25),
      primary: Color(0xFF8A2BE2),
      secondary: Color(0xFF00FFE0),
      tertiary: Color(0xFFFF2E93),
    ),
    'Emerald Abyss': ZenithThemeColors(
      background: Color(0xFF041812),
      backgroundCard: Color(0xFF08261E),
      primary: Color(0xFF00A86B),
      secondary: Color(0xFF00FF88),
      tertiary: Color(0xFF80FF00),
    ),
    'Solar Flare': ZenithThemeColors(
      background: Color(0xFF1B0700),
      backgroundCard: Color(0xFF260D04),
      primary: Color(0xFFD43F00),
      secondary: Color(0xFFFFA500),
      tertiary: Color(0xFFFFCC00),
    ),
    'Cyberpunk Neon': ZenithThemeColors(
      background: Color(0xFF120216),
      backgroundCard: Color(0xFF1E0424),
      primary: Color(0xFFFF007F),
      secondary: Color(0xFF00FFE0),
      tertiary: Color(0xFFFFFF00),
    ),
    'Nothing Phone': ZenithThemeColors(
      background: Color(0xFF000000),
      backgroundCard: Color(0xFF0A0A0A),
      primary: Color(0xFFFF0000),
      secondary: Color(0xFFFFFFFF),
      tertiary: Color(0xFFFF3333),
    ),
  };

  static List<String> get themeNames => themes.keys.toList();

  static ZenithThemeColors themeByName(String name) =>
      themes[name] ?? themes['Midnight Aurora']!;
}

/// Keeps persisted theme indexes inside the built-in theme range.
///
/// `num.clamp` returns a [num], so callers must convert the result back to an
/// `int` before assigning it to typed state.
int clampZenithThemeIndex(int index) {
  final maxIndex = GlassColors.themeNames.length - 1;
  return index.clamp(0, maxIndex).toInt();
}
