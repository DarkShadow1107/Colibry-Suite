import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'colors.dart';
import 'theme_controller.dart';

/// Semantic colors derived from the active Zenith palette.
@immutable
class ZenithSemanticColors {
  final Color background;
  final Color surface;
  final Color glass;
  final Color glassSelected;
  final Color border;
  final Color focus;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color disabled;
  final Color error;
  final Color success;
  final Color warning;
  final Color shadow;

  const ZenithSemanticColors({
    required this.background,
    required this.surface,
    required this.glass,
    required this.glassSelected,
    required this.border,
    required this.focus,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.disabled,
    required this.error,
    required this.success,
    required this.warning,
    required this.shadow,
  });

  factory ZenithSemanticColors.fromPalette(
    ZenithThemeColors palette, {
    bool highContrast = false,
  }) {
    final border = palette.isNothing
        ? const Color(0x14FFFFFF)
        : GlassColors.glassBorder;
    final glass = palette.isNothing
        ? const Color(0x0AFFFFFF)
        : GlassColors.glassWhite;
    final glassSelected = palette.isNothing
        ? const Color(0x18FFFFFF)
        : GlassColors.glassWhiteSelected;

    return ZenithSemanticColors(
      background: palette.background,
      surface: palette.backgroundCard,
      glass: glass,
      glassSelected: glassSelected,
      border: highContrast ? const Color(0x66FFFFFF) : border,
      focus: palette.secondary,
      textPrimary: GlassColors.textPrimary,
      textSecondary: highContrast
          ? GlassColors.textPrimary
          : GlassColors.textSecondary,
      textMuted: highContrast
          ? GlassColors.textSecondary
          : GlassColors.textMuted,
      disabled: highContrast
          ? GlassColors.textSecondary
          : GlassColors.textMuted,
      error: GlassColors.accentPink,
      success: GlassColors.accentMint,
      warning: GlassColors.accentOrange,
      shadow: GlassColors.glassShadow,
    );
  }

  ZenithSemanticColors copyWith({
    Color? background,
    Color? surface,
    Color? glass,
    Color? glassSelected,
    Color? border,
    Color? focus,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? disabled,
    Color? error,
    Color? success,
    Color? warning,
    Color? shadow,
  }) {
    return ZenithSemanticColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      glass: glass ?? this.glass,
      glassSelected: glassSelected ?? this.glassSelected,
      border: border ?? this.border,
      focus: focus ?? this.focus,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      disabled: disabled ?? this.disabled,
      error: error ?? this.error,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      shadow: shadow ?? this.shadow,
    );
  }

  ZenithSemanticColors lerp(ZenithSemanticColors other, double t) {
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? b;
    return ZenithSemanticColors(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      glass: mix(glass, other.glass),
      glassSelected: mix(glassSelected, other.glassSelected),
      border: mix(border, other.border),
      focus: mix(focus, other.focus),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      textMuted: mix(textMuted, other.textMuted),
      disabled: mix(disabled, other.disabled),
      error: mix(error, other.error),
      success: mix(success, other.success),
      warning: mix(warning, other.warning),
      shadow: mix(shadow, other.shadow),
    );
  }
}

/// Theme extension carrying both the five-color Zenith palette and semantic
/// tokens for Material and shared widgets.
@immutable
class ZenithThemeExtension extends ThemeExtension<ZenithThemeExtension> {
  final ZenithThemeColors palette;
  final ZenithSemanticColors colors;

  const ZenithThemeExtension({required this.palette, required this.colors});

  Color get background => colors.background;
  Color get surface => colors.surface;
  Color get border => colors.border;
  Color get focus => colors.focus;
  Color get textPrimary => colors.textPrimary;
  Color get textSecondary => colors.textSecondary;
  Color get textMuted => colors.textMuted;
  Color get disabled => colors.disabled;
  Color get error => colors.error;
  Color get success => colors.success;
  Color get warning => colors.warning;

  @override
  ZenithThemeExtension copyWith({
    ZenithThemeColors? palette,
    ZenithSemanticColors? colors,
  }) {
    return ZenithThemeExtension(
      palette: palette ?? this.palette,
      colors: colors ?? this.colors,
    );
  }

  @override
  ZenithThemeExtension lerp(covariant ZenithThemeExtension? other, double t) {
    if (other == null) return this;
    final palette = ZenithThemeColors(
      background:
          Color.lerp(this.palette.background, other.palette.background, t) ??
          other.palette.background,
      backgroundCard:
          Color.lerp(
            this.palette.backgroundCard,
            other.palette.backgroundCard,
            t,
          ) ??
          other.palette.backgroundCard,
      primary:
          Color.lerp(this.palette.primary, other.palette.primary, t) ??
          other.palette.primary,
      secondary:
          Color.lerp(this.palette.secondary, other.palette.secondary, t) ??
          other.palette.secondary,
      tertiary:
          Color.lerp(this.palette.tertiary, other.palette.tertiary, t) ??
          other.palette.tertiary,
    );
    return ZenithThemeExtension(
      palette: palette,
      colors: colors.lerp(other.colors, t),
    );
  }
}

/// Creates a Material theme from a Zenith palette.
class ZenithTheme {
  const ZenithTheme._();

  static ThemeData build(
    ZenithThemeColors palette, {
    Brightness brightness = Brightness.dark,
    bool highContrast = false,
  }) {
    final semantic = ZenithSemanticColors.fromPalette(
      palette,
      highContrast: highContrast,
    );
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: palette.primary,
          brightness: brightness,
        ).copyWith(
          primary: palette.primary,
          onPrimary: _onColor(palette.primary),
          secondary: palette.secondary,
          onSecondary: _onColor(palette.secondary),
          tertiary: palette.tertiary,
          onTertiary: _onColor(palette.tertiary),
          surface: semantic.surface,
          onSurface: semantic.textPrimary,
          error: semantic.error,
          onError: _onColor(semantic.error),
        );

    final extension = ZenithThemeExtension(palette: palette, colors: semantic);
    final baseTextTheme = ThemeData(brightness: brightness, useMaterial3: true)
        .textTheme
        .apply(
          bodyColor: semantic.textPrimary,
          displayColor: semantic.textPrimary,
          fontFamily: 'packages/zenith_ui/Outfit',
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: semantic.background,
      canvasColor: semantic.background,
      colorScheme: colorScheme,
      textTheme: baseTextTheme,
      fontFamily: 'packages/zenith_ui/Outfit',
      extensions: <ThemeExtension<dynamic>>[extension],
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: semantic.textPrimary),
        titleTextStyle: TextStyle(
          color: semantic.textPrimary,
          fontFamily: 'packages/zenith_ui/Outfit',
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: semantic.glass,
        behavior: SnackBarBehavior.floating,
        contentTextStyle: TextStyle(
          color: semantic.textPrimary,
          fontFamily: 'packages/zenith_ui/Outfit',
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: semantic.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: semantic.glass,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: semantic.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: semantic.focus),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: semantic.border),
        ),
        hintStyle: TextStyle(
          color: semantic.textMuted,
          fontFamily: 'packages/zenith_ui/Outfit',
        ),
        labelStyle: TextStyle(
          color: semantic.textSecondary,
          fontFamily: 'packages/zenith_ui/Outfit',
        ),
      ),
      iconTheme: IconThemeData(color: semantic.textPrimary),
      dividerColor: semantic.border,
      sliderTheme: SliderThemeData(
        activeTrackColor: palette.primary,
        inactiveTrackColor: semantic.glassSelected,
        thumbColor: palette.primary,
        overlayColor: palette.primary.withValues(alpha: 0.2),
      ),
      splashColor: semantic.glassSelected,
      highlightColor: semantic.glass,
    );
  }

  static ThemeData fromController(
    ThemeController controller, {
    Brightness brightness = Brightness.dark,
    bool highContrast = false,
  }) {
    return build(
      controller.theme,
      brightness: brightness,
      highContrast: highContrast,
    );
  }

  static Color _onColor(Color color) {
    return color.computeLuminance() > 0.5 ? Colors.black : Colors.white;
  }
}

/// Convenience factory for apps that persist only a theme index.
ThemeData zenithThemeData({
  int themeIndex = 0,
  Color? userAccent,
  Brightness brightness = Brightness.dark,
  bool highContrast = false,
}) {
  final index = clampZenithThemeIndex(themeIndex);
  final base = GlassColors.themeByName(GlassColors.themeNames[index]);
  final palette = userAccent == null ? base : base.withUserAccent(userAccent);
  return ZenithTheme.build(
    palette,
    brightness: brightness,
    highContrast: highContrast,
  );
}

/// Resolves the active palette from [ThemeController] when present, otherwise
/// from the Material theme extension or the default Zenith palette.
ZenithThemeColors zenithColorsOf(BuildContext context) {
  try {
    return context.select((ThemeController controller) => controller.theme);
  } on ProviderNotFoundException {
    return Theme.of(context).extension<ZenithThemeExtension>()?.palette ??
        GlassColors.themeByName(GlassColors.themeNames.first);
  }
}

/// Resolves the complete semantic token set used by shared widgets.
ZenithThemeExtension zenithThemeOf(BuildContext context) {
  try {
    final palette = context.select(
      (ThemeController controller) => controller.theme,
    );
    final inherited = Theme.of(context).extension<ZenithThemeExtension>();
    if (inherited != null &&
        inherited.palette.primary == palette.primary &&
        inherited.palette.background == palette.background &&
        inherited.palette.backgroundCard == palette.backgroundCard &&
        inherited.palette.secondary == palette.secondary &&
        inherited.palette.tertiary == palette.tertiary) {
      return inherited;
    }
    return ZenithThemeExtension(
      palette: palette,
      colors: ZenithSemanticColors.fromPalette(
        palette,
        highContrast: MediaQuery.maybeOf(context)?.highContrast ?? false,
      ),
    );
  } on ProviderNotFoundException {
    return Theme.of(context).extension<ZenithThemeExtension>() ??
        ZenithThemeExtension(
          palette: GlassColors.themeByName(GlassColors.themeNames.first),
          colors: ZenithSemanticColors.fromPalette(
            GlassColors.themeByName(GlassColors.themeNames.first),
          ),
        );
  }
}
