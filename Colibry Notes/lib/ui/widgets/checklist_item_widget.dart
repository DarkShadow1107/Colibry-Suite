import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../../models/note.dart';

class ChecklistItemWidget extends StatelessWidget {
  final ChecklistItem item;
  final ValueChanged<bool?> onChanged;
  final VoidCallback onDelete;
  final Color? themeColor;

  const ChecklistItemWidget({
    super.key,
    required this.item,
    required this.onChanged,
    required this.onDelete,
    this.themeColor,
  });

  @override
  Widget build(BuildContext context) {
    final accent = themeColor ?? GlassColors.accentCyan;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: item.isDone
            ? accent.withValues(alpha: 0.05)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => onChanged(!item.isDone),
            child: AnimatedContainer(
              duration: 250.ms,
              curve: Curves.easeInOut,
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: item.isDone ? accent : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: item.isDone ? accent : GlassColors.textMuted,
                  width: 1.5,
                ),
                boxShadow: item.isDone
                    ? [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.3),
                          blurRadius: 4,
                        ),
                      ]
                    : null,
              ),
              child: item.isDone
                  ? const Icon(
                      LucideIcons.check,
                      size: 14,
                      color: GlassColors.textPrimary,
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AnimatedDefaultTextStyle(
              duration: 250.ms,
              style: GlassTextStyles.bodyMedium.copyWith(
                color: item.isDone
                    ? GlassColors.textMuted
                    : GlassColors.textSecondary,
                decoration: item.isDone
                    ? TextDecoration.lineThrough
                    : TextDecoration.none,
                decorationColor: GlassColors.textMuted,
              ),
              child: Text(item.text),
            ),
          ),
          GestureDetector(
            onTap: onDelete,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                LucideIcons.x,
                size: 16,
                color: GlassColors.textMuted.withValues(alpha: 0.5),
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 200.ms).slideX(begin: -0.05);
  }
}
