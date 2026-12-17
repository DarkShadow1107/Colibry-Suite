import 'package:flutter/material.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class GlassButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color? backgroundColor;
  final Color? textColor;
  final double borderRadius;
  final double height;
  final bool fullWidth;
  final IconData? icon;
  final bool outlined;

  const GlassButton({
    super.key,
    required this.label,
    this.onPressed,
    this.backgroundColor,
    this.textColor,
    this.borderRadius = 12.0,
    this.height = 44.0,
    this.fullWidth = false,
    this.icon,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    if (outlined) {
      return SizedBox(
        width: fullWidth ? double.infinity : null,
        height: height,
        child: OutlinedButton.icon(
          onPressed: onPressed,
          icon: icon != null
              ? Icon(
                  icon,
                  size: 14,
                  color: textColor ?? GlassColors.textPrimary,
                )
              : const SizedBox.shrink(),
          label: Text(
            label,
            style: GlassTextStyles.bodyMedium.copyWith(
              color: textColor ?? GlassColors.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: backgroundColor ?? GlassColors.glassBorder),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(borderRadius),
            ),
            backgroundColor: Colors.transparent,
          ),
        ),
      );
    }

    return SizedBox(
      width: fullWidth ? double.infinity : null,
      height: height,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: icon != null
            ? Icon(icon, size: 14, color: textColor ?? GlassColors.textPrimary)
            : const SizedBox.shrink(),
        label: Text(
          label,
          style: GlassTextStyles.bodyMedium.copyWith(
            color: textColor ?? GlassColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: textColor ?? GlassColors.textPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
          minimumSize: Size(fullWidth ? double.infinity : 0, height),
        ),
      ),
    );
  }
}
