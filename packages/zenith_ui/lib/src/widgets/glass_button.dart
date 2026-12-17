import 'package:flutter/material.dart';
import '../theme/text_styles.dart';
import '../theme/app_theme.dart';
import '../accessibility.dart';

/// Inline text-button with an icon, themed to the active secondary accent.
class ZenithTextButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final String? tooltip;
  const ZenithTextButton({
    super.key,
    required this.icon,
    required this.label,
    this.onPressed,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final theme = zenithThemeOf(context).palette;
    return ZenithTapTarget(
      semanticLabel: label,
      tooltip: tooltip,
      enabled: onPressed != null,
      button: true,
      child: TextButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 14, color: theme.secondary),
        label: Text(
          label,
          style: GlassTextStyles.bodySmall.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.secondary,
          ),
        ),
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          visualDensity: VisualDensity.standard,
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
    );
  }
}

/// Full-width primary action button (section 6.8).
class ZenithPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool fullWidth;
  final String? tooltip;
  const ZenithPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.fullWidth = true,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final activeTheme = zenithThemeOf(context);
    final theme = activeTheme.palette;
    final child = Container(
      constraints: const BoxConstraints(minHeight: 48),
      alignment: Alignment.center,
      child: Text(
        label,
        style: GlassTextStyles.bodyMedium.copyWith(
          color: Theme.of(context).colorScheme.onPrimary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
    return ZenithTapTarget(
      semanticLabel: label,
      tooltip: tooltip,
      enabled: onPressed != null,
      button: true,
      child: SizedBox(
        width: fullWidth ? double.infinity : null,
        child: Container(
          decoration: BoxDecoration(
            color: onPressed == null
                ? Color.alphaBlend(
                    theme.primary.withValues(alpha: .25),
                    activeTheme.surface,
                  )
                : theme.primary,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onPressed,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
