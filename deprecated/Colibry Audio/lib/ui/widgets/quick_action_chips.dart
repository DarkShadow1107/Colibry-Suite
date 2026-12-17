import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../engine/audio_controller.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class QuickActionChips extends StatelessWidget {
  const QuickActionChips({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    final theme = controller.currentEffectiveTheme;
    final eqOn = controller.eqEnabled;

    return Row(
      children: [
        Expanded(
          child: _QuickChip(
            label: 'Boost Bass',
            shortLabel: 'BASS',
            icon: LucideIcons.waves,
            isActive: controller.boostBassActive,
            enabled: eqOn,
            color: theme.primary,
            onTap: () => controller.toggleBoostBass(),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _QuickChip(
            label: 'Vocal Clarity',
            shortLabel: 'VOCALS',
            icon: LucideIcons.mic,
            isActive: controller.vocalClarityActive,
            enabled: eqOn,
            color: theme.secondary,
            onTap: () => controller.toggleVocalClarity(),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _QuickChip(
            label: 'EQ',
            shortLabel: 'EQ',
            icon: eqOn ? LucideIcons.toggleRight : LucideIcons.toggleLeft,
            isActive: eqOn,
            enabled: true,
            color: theme.tertiary,
            onTap: () => controller.setEqEnabled(!eqOn),
          ),
        ),
      ],
    );
  }
}

class _QuickChip extends StatelessWidget {
  final String label;
  final String shortLabel;
  final IconData icon;
  final bool isActive;
  final bool enabled;
  final Color color;
  final VoidCallback onTap;

  const _QuickChip({
    required this.label,
    required this.shortLabel,
    required this.icon,
    required this.isActive,
    required this.enabled,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final canTap = enabled;
    final bgColor = isActive
        ? color.withValues(alpha: 0.20)
        : GlassColors.glassWhite.withValues(alpha: 0.10);
    final borderColor = isActive
        ? color.withValues(alpha: 0.55)
        : GlassColors.glassBorder;
    final iconColor = !canTap
        ? GlassColors.textMuted
        : (isActive ? color : GlassColors.textSecondary);
    final textColor = !canTap
        ? GlassColors.textMuted
        : (isActive ? color : GlassColors.textSecondary);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: canTap ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: isActive ? 1.0 : 0.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: iconColor),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  shortLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: textColor,
                    fontWeight: isActive ? FontWeight.bold : FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
