import 'package:flutter/material.dart';
import 'glass_colors.dart';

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
}

const _bg = GlassColors.background;
const _bgCard = GlassColors.backgroundCard;

final Map<String, ZenithThemeColors> zenithThemes = {
  'Midnight Aurora': const ZenithThemeColors(
    background: _bg,
    backgroundCard: _bgCard,
    primary: GlassColors.accentPurple,
    secondary: GlassColors.accentAqua,
    tertiary: GlassColors.accentPink,
  ),
  'Emerald Abyss': const ZenithThemeColors(
    background: _bg,
    backgroundCard: _bgCard,
    primary: GlassColors.accentEmerald,
    secondary: GlassColors.accentMint,
    tertiary: GlassColors.accentLime,
  ),
  'Solar Flare': const ZenithThemeColors(
    background: _bg,
    backgroundCard: _bgCard,
    primary: GlassColors.accentBurnt,
    secondary: GlassColors.accentOrange,
    tertiary: GlassColors.accentGold,
  ),
  'Cyberpunk Neon': const ZenithThemeColors(
    background: _bg,
    backgroundCard: _bgCard,
    primary: GlassColors.accentHotPink,
    secondary: GlassColors.accentAqua,
    tertiary: GlassColors.accentYellow,
  ),
  'Nothing': const ZenithThemeColors(
    background: Color(0xFF000000),
    backgroundCard: Color(0xFF0A0A0A),
    primary: Color(0xFFFF0000),
    secondary: Color(0xFFFFFFFF),
    tertiary: Color(0xFF666666),
  ),
};

class ZenithTheme extends ThemeExtension<ZenithTheme> {
  final ZenithThemeColors colors;

  const ZenithTheme({required this.colors});

  @override
  ZenithTheme copyWith({ZenithThemeColors? colors}) =>
      ZenithTheme(colors: colors ?? this.colors);

  @override
  ZenithTheme lerp(ThemeExtension<ZenithTheme>? other, double t) => this;

  static ZenithTheme of(BuildContext context) {
    final ext = Theme.of(context).extension<ZenithTheme>();
    assert(ext != null, '$ZenithTheme not found in Theme');
    return ext!;
  }
}

ThemeData buildAppTheme(ZenithThemeColors colors) {
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: colors.background,
    colorScheme: ColorScheme.dark(
      surface: colors.background,
      primary: colors.primary,
      secondary: colors.secondary,
      tertiary: colors.tertiary,
    ),
    textTheme: const TextTheme(
      titleSmall: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.0,
        color: GlassColors.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w500,
        color: GlassColors.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: GlassColors.textPrimary,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: GlassColors.textSecondary,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.0,
        color: GlassColors.textSecondary,
      ),
    ),
    extensions: [ZenithTheme(colors: colors)],
  );
}
