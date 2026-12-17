import 'package:flutter/material.dart';
import '../theme/colors.dart';

class ColorPickerRow extends StatelessWidget {
  final String selectedColor;
  final ValueChanged<String> onColorSelected;

  const ColorPickerRow({
    super.key,
    required this.selectedColor,
    required this.onColorSelected,
  });

  static const List<MapEntry<String, Color>> _colors = [
    MapEntry('', Color(0x00000000)),
    MapEntry('purple', GlassColors.accentPurple),
    MapEntry('cyan', GlassColors.accentCyan),
    MapEntry('pink', GlassColors.accentPink),
    MapEntry('blue', GlassColors.accentBlue),
    MapEntry('mint', GlassColors.accentMint),
    MapEntry('orange', GlassColors.accentOrange),
    MapEntry('yellow', GlassColors.accentYellow),
    MapEntry('aqua', GlassColors.accentAqua),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: _colors.map((entry) {
          final name = entry.key;
          final color = entry.value;
          final isSelected = selectedColor == name;

          return GestureDetector(
            onTap: () => onColorSelected(name),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(right: 10),
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: name.isEmpty
                    ? GlassColors.glassWhite
                    : color.withValues(alpha: name.isEmpty ? 1.0 : 0.8),
                border: Border.all(
                  color: isSelected
                      ? (name.isEmpty ? GlassColors.textPrimary : color)
                      : GlassColors.glassBorder,
                  width: isSelected ? 2.0 : 1.0,
                ),
                boxShadow: isSelected && name.isNotEmpty
                    ? [
                        BoxShadow(
                          color: color.withValues(alpha: 0.5),
                          blurRadius: 8,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: name.isEmpty
                  ? Icon(
                      Icons.block,
                      size: 16,
                      color: isSelected
                          ? GlassColors.textPrimary
                          : GlassColors.textMuted,
                    )
                  : isSelected
                  ? const Icon(
                      Icons.check,
                      size: 16,
                      color: GlassColors.textPrimary,
                    )
                  : null,
            ),
          );
        }).toList(),
      ),
    );
  }
}
