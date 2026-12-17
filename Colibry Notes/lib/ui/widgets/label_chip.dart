import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class LabelChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final bool removable;
  final Color? color;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  const LabelChip({
    super.key,
    required this.label,
    this.isSelected = false,
    this.removable = false,
    this.color,
    this.onTap,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final chipColor = color ?? GlassColors.accentCyan;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected
              ? chipColor.withValues(alpha: 0.2)
              : GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? chipColor : GlassColors.glassBorder,
            width: isSelected ? 1.2 : 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSelected)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(LucideIcons.tag, size: 11, color: chipColor),
              ),
            Text(
              label,
              style: GlassTextStyles.bodySmall.copyWith(
                color: isSelected ? chipColor : GlassColors.textSecondary,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                fontSize: 12,
              ),
            ),
            if (removable) ...[
              const SizedBox(width: 4),
              GestureDetector(
                onTap: onRemove,
                child: const Icon(
                  LucideIcons.x,
                  size: 12,
                  color: GlassColors.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
