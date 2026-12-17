import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../theme/text_styles.dart';
import '../theme/colors.dart';

/// A SnackBar whose surface uses the glass-white token (DESIGN section 10).
SnackBar zenithSnackBar(String message, {BuildContext? context}) {
  final tokens = context == null ? null : zenithThemeOf(context).colors;
  return SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: tokens?.glass ?? GlassColors.glassWhite,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: tokens?.border ?? GlassColors.glassBorder),
    ),
    content: Text(
      message,
      style:
          (context == null
                  ? GlassTextStyles.bodyMedium
                  : Theme.of(context).textTheme.bodyMedium)
              ?.copyWith(color: tokens?.textPrimary ?? GlassColors.textPrimary),
    ),
  );
}
