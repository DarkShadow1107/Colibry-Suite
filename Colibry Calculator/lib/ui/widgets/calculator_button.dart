import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../../providers/theme_settings.dart';

class CalculatorButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool accent;
  final bool equals;
  final Color? accentColor;
  final bool small;
  final bool outlined;

  const CalculatorButton({
    super.key,
    required this.label,
    this.onTap,
    this.accent = false,
    this.equals = false,
    this.accentColor,
    this.small = false,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    final accentColor = this.accentColor ?? theme.primary;

    final isOperator =
        label == '\u00F7' ||
        label == '\u00D7' ||
        label == '-' ||
        label == '+' ||
        label == '=' ||
        label == '%' ||
        label == '^';

    Color bgColor;
    Color txtColor;
    Color borderColor;

    if (equals) {
      bgColor = accentColor;
      txtColor = GlassColors.background;
      borderColor = bgColor;
    } else if (accent) {
      bgColor = GlassColors.glassWhiteSelected;
      txtColor = accentColor;
      borderColor = GlassColors.glassBorder;
    } else if (isOperator) {
      bgColor = GlassColors.glassWhite;
      txtColor = accentColor;
      borderColor = GlassColors.glassBorder;
    } else if (outlined) {
      bgColor = Colors.transparent;
      txtColor = GlassColors.textPrimary;
      borderColor = GlassColors.glassBorder;
    } else {
      bgColor = GlassColors.glassWhite;
      txtColor = GlassColors.textPrimary;
      borderColor = GlassColors.glassBorder;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        splashColor: accentColor.withValues(alpha: 0.2),
        child: Container(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style:
                (small ? GlassTextStyles.bodySmall : GlassTextStyles.bodyLarge)
                    .copyWith(color: txtColor, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}
