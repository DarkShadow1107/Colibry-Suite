import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class FilterChipRow extends StatelessWidget {
  final String selectedType;
  final ValueChanged<String> onSelected;

  const FilterChipRow({
    super.key,
    required this.selectedType,
    required this.onSelected,
  });

  static final _filters = <Map<String, dynamic>>[
    {'key': 'all', 'label': 'All', 'icon': LucideIcons.layoutGrid},
    {'key': 'images', 'label': 'Images', 'icon': LucideIcons.image},
    {'key': 'videos', 'label': 'Videos', 'icon': LucideIcons.video},
    {'key': 'gifs', 'label': 'GIFs', 'icon': LucideIcons.film},
  ];

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _filters.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final filter = _filters[index];
          final isSelected = selectedType == filter['key'];
          return _buildChip(
            filter['label'] as String,
            filter['icon'] as IconData,
            isSelected,
            theme,
            () => onSelected(filter['key'] as String),
          );
        },
      ),
    );
  }

  Widget _buildChip(
    String label,
    IconData icon,
    bool selected,
    ZenithThemeColors theme,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? theme.primary.withValues(alpha: 0.15)
              : GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? theme.primary : GlassColors.glassBorder,
            width: selected ? 1.2 : 0.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? theme.secondary : GlassColors.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GlassTextStyles.bodySmall.copyWith(
                color: selected ? theme.secondary : GlassColors.textMuted,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
