import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../providers/calculator_provider.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class Sidebar extends StatelessWidget {
  final CalculatorProvider provider;
  final ZenithThemeColors theme;

  const Sidebar({super.key, required this.provider, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        color: GlassColors.glassWhite,
        border: Border(right: BorderSide(color: GlassColors.glassBorder)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildSidebarButton(
            context,
            LucideIcons.calculator,
            'STD',
            provider.mode == CalculatorMode.standard,
            () => provider.setMode(CalculatorMode.standard),
          ),
          const SizedBox(height: 4),
          _buildSidebarButton(
            context,
            LucideIcons.flaskConical,
            'SCI',
            provider.mode == CalculatorMode.scientific,
            () => provider.setMode(CalculatorMode.scientific),
          ),
          const SizedBox(height: 4),
          _buildSidebarButton(
            context,
            LucideIcons.arrowRightLeft,
            'CNV',
            provider.mode == CalculatorMode.converter,
            () => provider.setMode(CalculatorMode.converter),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebarButton(
    BuildContext context,
    IconData icon,
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 56,
        padding: const EdgeInsets.symmetric(vertical: 8),
        margin: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: selected
              ? theme.primary.withValues(alpha: 0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: selected
              ? Border.all(
                  color: theme.primary.withValues(alpha: 0.5),
                  width: 1.2,
                )
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? theme.secondary : GlassColors.textMuted,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: GlassTextStyles.labelSmall.copyWith(
                fontSize: 8,
                color: selected ? theme.secondary : GlassColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
