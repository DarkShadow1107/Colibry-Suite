import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/theme_settings.dart';
import '../theme/event_palette.dart';
import '../theme/text_styles.dart';

class EventColorPicker extends StatelessWidget {
  final Color? selectedColor;
  final ValueChanged<Color?> onColorSelected;

  const EventColorPicker({
    super.key,
    required this.selectedColor,
    required this.onColorSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'COLOR',
          style: ZenithTextStyles.sectionLabel(theme.secondary),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _PaletteChoice(
              label: 'Auto',
              color: theme.secondary,
              selected: selectedColor == null,
              onTap: () => onColorSelected(null),
              child: Icon(
                Icons.auto_awesome_outlined,
                size: 17,
                color: selectedColor == null ? Colors.white : theme.textMuted,
              ),
            ),
            ...List.generate(ZenithEventPalette.colors.length, (index) {
              final color = ZenithEventPalette.colors[index];
              return _PaletteChoice(
                label: ZenithEventPalette.names[index],
                color: color,
                selected: selectedColor == color,
                onTap: () => onColorSelected(color),
              );
            }),
          ],
        ),
      ],
    );
  }
}

class _PaletteChoice extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final Widget? child;

  const _PaletteChoice({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    return Tooltip(
      message: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: selected ? color : theme.glass,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? Colors.white : color.withAlpha(150),
              width: selected ? 2 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: color.withAlpha(100),
                      blurRadius: 10,
                    ),
                  ]
                : null,
          ),
          child: child ??
              (selected
                  ? const Icon(Icons.check, size: 16, color: Colors.white)
                  : null),
        ),
      ),
    );
  }
}
