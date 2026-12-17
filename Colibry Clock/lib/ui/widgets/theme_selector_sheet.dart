import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/theme_settings.dart';
import '../../ui/theme/app_theme.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class ThemeSelectorSheet extends StatelessWidget {
  const ThemeSelectorSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<ThemeSettings>();
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: settings.currentTheme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'CHOOSE THEME',
            style: GlassTextStyles.labelSmall
                .copyWith(color: settings.currentTheme.secondary),
          ),
          const SizedBox(height: 20),
          ...List.generate(ZenithThemeColors.all.length, (index) {
            final theme = ZenithThemeColors.all[index];
            final isSelected = index == settings.themeIndex;
            return GestureDetector(
              onTap: () {
                settings.setTheme(index);
                Navigator.pop(context);
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: isSelected
                      ? theme.primary.withValues(alpha: 0.18)
                      : GlassColors.glassWhite,
                  border: Border.all(
                    color: isSelected
                        ? theme.primary.withValues(alpha: 0.4)
                        : GlassColors.glassBorder,
                    width: isSelected ? 1.2 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Row(
                      children: [
                        _ColorDot(theme.primary),
                        const SizedBox(width: 6),
                        _ColorDot(theme.secondary),
                        const SizedBox(width: 6),
                        _ColorDot(theme.tertiary),
                      ],
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        ZenithThemeColors.names[index],
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected
                              ? theme.secondary
                              : GlassColors.textSecondary,
                        ),
                      ),
                    ),
                    if (isSelected)
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: theme.primary,
                        ),
                        child: const Icon(Icons.check,
                            size: 14, color: Colors.white),
                      ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: settings.currentTheme.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: Text('CLOSE', style: GlassTextStyles.labelLarge),
            ),
          ),
        ],
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  final Color color;
  const _ColorDot(this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 15,
      height: 15,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 4)
        ],
      ),
    );
  }
}
