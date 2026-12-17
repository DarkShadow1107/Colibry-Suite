import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class ThemeSelectorSheet extends StatelessWidget {
  const ThemeSelectorSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final currentTheme = themeSettings.currentTheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      decoration: BoxDecoration(
        color: currentTheme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: currentTheme.glassSelected,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text(
            'THEMES',
            style: ZenithTextStyles.sectionLabel(
                themeSettings.currentTheme.secondary),
          ),
          const SizedBox(height: 16),
          ...List.generate(ZenithThemeColors.themes.length, (index) {
            final theme = ZenithThemeColors.themes[index];
            final isActive = themeSettings.themeIndex == index;
            return GestureDetector(
              onTap: () {
                themeSettings.setTheme(index);
                Navigator.pop(context);
              },
              child: AnimatedContainer(
                duration: 200.ms,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isActive ? theme.primary.withAlpha(30) : theme.glass,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color:
                        isActive ? theme.primary.withAlpha(160) : theme.border,
                    width: isActive ? 1.5 : 0.8,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: LinearGradient(
                          colors: [theme.primary, theme.secondary],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: isActive
                          ? const Icon(Icons.check,
                              color: Colors.white, size: 20)
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ZenithThemeColors.themeNames[index],
                            style: ZenithTextStyles.labelLarge.copyWith(
                              color: isActive ? theme.primary : Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              _ColorDot(theme.primary),
                              const SizedBox(width: 4),
                              _ColorDot(theme.secondary),
                              const SizedBox(width: 4),
                              _ColorDot(theme.tertiary),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (isActive)
                      Icon(Icons.check_circle, color: theme.primary, size: 22),
                  ],
                ),
              ),
            );
          }),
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
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: color.withAlpha(100), blurRadius: 4),
        ],
      ),
    );
  }
}
