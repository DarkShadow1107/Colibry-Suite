import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/colors.dart';

class GridSizeSlider extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;

  const GridSizeSlider({
    super.key,
    required this.currentIndex,
    required this.onChanged,
  });

  static final _configs = <Map<String, dynamic>>[
    {'icon': LucideIcons.grid, 'label': 'S'},
    {'icon': LucideIcons.layoutGrid, 'label': 'M'},
    {'icon': LucideIcons.square, 'label': 'L'},
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(_configs.length, (index) {
        final config = _configs[index];
        final isSelected = currentIndex == index;
        return GestureDetector(
          onTap: () => onChanged(index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 32,
            height: 32,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: isSelected
                  ? GlassColors.accentCyan.withValues(alpha: 0.15)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isSelected ? GlassColors.accentCyan : GlassColors.glassBorder,
                width: isSelected ? 1.2 : 0.5,
              ),
            ),
            child: Icon(
              config['icon'] as IconData,
              size: 16,
              color: isSelected ? GlassColors.accentCyan : GlassColors.textMuted,
            ),
          ),
        );
      }),
    );
  }
}
