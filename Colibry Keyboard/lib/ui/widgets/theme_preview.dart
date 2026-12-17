import 'package:flutter/material.dart';
import '../../models/keyboard_theme.dart';

class ThemePreviewTile extends StatelessWidget {
  final KeyboardThemeData theme;
  final bool isSelected;
  final VoidCallback onTap;

  const ThemePreviewTile({
    super.key,
    required this.theme,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? theme.accentColor : Colors.transparent,
              width: 2,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                _buildKeyRow(theme),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        theme.name,
                        style: TextStyle(
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: theme.keyText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          _swatch(theme.keyBackground),
                          _swatch(theme.keyboardBackground),
                          _swatch(theme.accentColor),
                          _swatch(theme.functionKeyBackground),
                        ],
                      ),
                    ],
                  ),
                ),
                if (isSelected)
                  Icon(Icons.check_circle, color: theme.accentColor, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKeyRow(KeyboardThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: theme.keyboardBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.keyBorder, width: 0.5),
      ),
      child: Row(
        children: 'QWERTY'
            .split('')
            .map(
              (letter) => Container(
                width: 18,
                height: 22,
                margin: const EdgeInsets.all(1),
                decoration: BoxDecoration(
                  color: theme.keyBackground,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Center(
                  child: Text(
                    letter,
                    style: TextStyle(
                      color: theme.keyText,
                      fontSize: 8,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _swatch(Color color) {
    return Container(
      width: 14,
      height: 14,
      margin: const EdgeInsets.only(right: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: Colors.white.withAlpha(30), width: 0.5),
      ),
    );
  }
}
