import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/zenith_ui.dart';

import '../../models/vault_item.dart';

IconData vaultItemIcon(VaultItemType type) {
  switch (type) {
    case VaultItemType.login:
      return LucideIcons.globe;
    case VaultItemType.card:
      return LucideIcons.creditCard;
    case VaultItemType.identity:
      return LucideIcons.user;
    case VaultItemType.secureNote:
      return LucideIcons.fileText;
  }
}

class VaultMark extends StatelessWidget {
  final Color color;
  final double size;

  const VaultMark({super.key, required this.color, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: LinearGradient(
          colors: [color, color.withValues(alpha: 0.42)],
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.34),
            blurRadius: size * 0.35,
          ),
        ],
      ),
      child: Icon(LucideIcons.shield, color: Colors.white, size: size * 0.48),
    );
  }
}

class VaultPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final Color? borderColor;

  const VaultPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 22,
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      padding: padding,
      borderRadius: radius,
      blur: 18,
      // The panel stays a dark glass surface: glassWhite is 6% white, and
      // replacing its alpha would make it nearly opaque white.
      color: color ?? GlassColors.glassWhite,
      borderColor: borderColor,
      child: child,
    );
  }
}

class Eyebrow extends StatelessWidget {
  final String text;
  final Color? color;

  const Eyebrow(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: GlassTextStyles.labelSmall.copyWith(
        color: color ?? GlassColors.textMuted,
        letterSpacing: 1.4,
      ),
    );
  }
}

class StatusDot extends StatelessWidget {
  final Color color;
  final double size;

  const StatusDot({super.key, required this.color, this.size = 7});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 6),
        ],
      ),
    );
  }
}

class AccentButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool compact;

  const AccentButton({
    super.key,
    required this.label,
    required this.icon,
    this.onPressed,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: theme.gradientPrimaryToSecondary(),
        color: theme.isNothing ? theme.primary : null,
        borderRadius: BorderRadius.circular(compact ? 12 : 15),
        boxShadow: [
          BoxShadow(
            color: theme.primary.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(compact ? 12 : 15),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 12 : 16,
              vertical: compact ? 10 : 13,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: Colors.white, size: compact ? 15 : 17),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: GlassTextStyles.labelLarge.copyWith(
                    color: Colors.white,
                    fontSize: compact ? 12 : 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class QuietButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool destructive;

  const QuietButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    final color = destructive ? theme.tertiary : theme.secondary;
    return TextButton.icon(
      onPressed: onPressed,
      icon: icon == null ? null : Icon(icon, size: 15, color: color),
      label: Text(
        label,
        style: GlassTextStyles.bodySmall.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

class MetricTile extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color color;

  const MetricTile({
    super.key,
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: color.withValues(alpha: 0.18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(height: 8),
            Text(
              value,
              style: GlassTextStyles.titleSmall.copyWith(fontSize: 17),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              style: GlassTextStyles.bodySmall.copyWith(fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class SearchField extends StatelessWidget {
  final String hint;
  final ValueChanged<String>? onChanged;
  final TextEditingController? controller;
  final VoidCallback? onClear;

  const SearchField({
    super.key,
    required this.hint,
    this.onChanged,
    this.controller,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: GlassTextStyles.bodyMedium.copyWith(
        color: GlassColors.textPrimary,
      ),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(LucideIcons.search, size: 18, color: theme.secondary),
        suffixIcon: controller?.text.isNotEmpty == true
            ? IconButton(
                onPressed: onClear,
                icon: const Icon(LucideIcons.x, size: 16),
              )
            : null,
      ),
    );
  }
}

class TagPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  const TagPill({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    final color = selected ? theme.secondary : GlassColors.textSecondary;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? theme.secondary.withValues(alpha: 0.13)
              : GlassColors.glassWhite.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? theme.secondary.withValues(alpha: 0.55)
                : GlassColors.glassBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: GlassTextStyles.bodySmall.copyWith(
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String maskSecret(String secret) {
  if (secret.isEmpty) return '—';
  final length = secret.length < 6
      ? 6
      : secret.length > 16
      ? 16
      : secret.length;
  return '•' * length;
}
