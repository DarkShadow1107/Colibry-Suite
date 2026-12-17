import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../models/exif_metadata.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class DominantColorsSection extends StatelessWidget {
  final List<DominantColor> colors;

  const DominantColorsSection({super.key, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: GlassColors.backgroundCard.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GlassColors.glassBorder, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.palette,
                size: 14,
                color: GlassColors.textMuted,
              ),
              const SizedBox(width: 8),
              Text(
                'COLOR PALETTE',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: GlassColors.textMuted,
                  letterSpacing: 1.2,
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (colors.isEmpty)
            Text(
              'No color data available',
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textMuted,
                fontSize: 11,
              ),
            )
          else
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: colors
                  .map((c) => _ColorChip(color: c))
                  .toList(growable: false),
            ),
        ],
      ),
    );
  }
}

class _ColorChip extends StatelessWidget {
  final DominantColor color;
  const _ColorChip({required this.color});

  @override
  Widget build(BuildContext context) {
    final swatch = Color.fromARGB(255, color.r, color.g, color.b);
    final fg = color.isLight ? Colors.black : Colors.white;
    final percent = (color.percentage * 100).toStringAsFixed(1);
    return Container(
      width: 84,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: GlassColors.glassBorder, width: 0.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 40,
            width: double.infinity,
            decoration: BoxDecoration(
              color: swatch,
              borderRadius: BorderRadius.circular(6),
              boxShadow: [
                BoxShadow(color: swatch.withValues(alpha: 0.6), blurRadius: 6),
              ],
            ),
            alignment: Alignment.center,
            child: Text(
              '$percent%',
              style: GlassTextStyles.bodySmall.copyWith(
                color: fg,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            color.hex,
            style: GlassTextStyles.bodySmall.copyWith(
              fontSize: 9,
              color: GlassColors.textMuted,
              fontFamily: 'monospace',
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
