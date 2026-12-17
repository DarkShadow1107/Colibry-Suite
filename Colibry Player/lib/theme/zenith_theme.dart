import 'package:flutter/material.dart';

import 'zenith_colors.dart';

ThemeData buildZenithTheme(ZenithThemeColors theme) {
  final base = ThemeData.dark(useMaterial3: true);

  return base.copyWith(
    colorScheme: ColorScheme.dark(
      primary: theme.primary,
      secondary: theme.secondary,
      tertiary: theme.tertiary,
      surface: theme.backgroundCard,
      onPrimary: Colors.white,
      onSecondary: Colors.black,
      onSurface: GlassColors.textPrimary,
      error: theme.tertiary,
    ),
    scaffoldBackgroundColor: theme.background,
    canvasColor: theme.background,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    sliderTheme: base.sliderTheme.copyWith(
      trackHeight: 3,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      activeTrackColor: theme.secondary,
      inactiveTrackColor: Colors.white.withValues(alpha: 0.18),
      thumbColor: GlassColors.textPrimary,
      overlayColor: theme.secondary.withValues(alpha: 0.15),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return theme.secondary;
        return Colors.white.withValues(alpha: 0.6);
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return theme.secondary.withValues(alpha: 0.3);
        }
        return Colors.white.withValues(alpha: 0.12);
      }),
    ),
    dividerColor: Colors.white.withValues(alpha: 0.08),
    iconTheme: const IconThemeData(color: Colors.white),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: theme.backgroundCard,
      contentTextStyle: const TextStyle(color: GlassColors.textPrimary),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      behavior: SnackBarBehavior.floating,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: theme.backgroundCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    textTheme: base.textTheme.apply(
      bodyColor: GlassColors.textPrimary,
      displayColor: GlassColors.textPrimary,
    ),
  );
}
