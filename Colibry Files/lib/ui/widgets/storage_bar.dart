import 'package:flutter/material.dart';
import '../theme/colors.dart';

class StorageBar extends StatelessWidget {
  final double usedPercent;
  final dynamic theme;

  const StorageBar({super.key, required this.usedPercent, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 12,
            child: Stack(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: GlassColors.glassWhiteSelected,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: usedPercent.clamp(0.0, 1.0),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      color: theme.gradientPrimaryToSecondary() == null
                          ? theme.primary
                          : null,
                      gradient: theme.gradientPrimaryToSecondary() == null
                          ? null
                          : LinearGradient(
                              colors: [theme.primary, theme.secondary],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            _segmentIndicator(theme.primary, 'Apps'),
            const SizedBox(width: 12),
            _segmentIndicator(const Color(0xFF00FF88), 'Images'),
            const SizedBox(width: 12),
            _segmentIndicator(const Color(0xFFFF2E93), 'Videos'),
            const SizedBox(width: 12),
            _segmentIndicator(GlassColors.textMuted, 'Other'),
          ],
        ),
      ],
    );
  }

  Widget _segmentIndicator(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 9,
            color: GlassColors.textMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
