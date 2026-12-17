import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class ThemeSelectorSheet extends StatelessWidget {
  final Map<String, ZenithThemeColors> themes;
  final String currentThemeName;
  final void Function(String) onThemeChanged;

  const ThemeSelectorSheet({
    super.key,
    required this.themes,
    required this.currentThemeName,
    required this.onThemeChanged,
  });

  static void show(
    BuildContext context,
    Map<String, ZenithThemeColors> themes,
    String currentThemeName,
    void Function(String) onChanged,
  ) {
    final theme =
        GlassColors.themes[currentThemeName] ??
        GlassColors.themes['Midnight Aurora']!;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.55,
        ),
        decoration: BoxDecoration(
          color: theme.backgroundCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Icon(LucideIcons.palette, size: 18, color: theme.secondary),
                  const SizedBox(width: 8),
                  Text(
                    'THEMES',
                    style: GlassTextStyles.titleSmall.copyWith(
                      color: theme.secondary,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                itemCount: themes.length,
                itemBuilder: (_, i) {
                  final entry = themes.entries.elementAt(i);
                  final name = entry.key;
                  final t = entry.value;
                  final selected = currentThemeName == name;

                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      onChanged(name);
                      Navigator.pop(ctx);
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? t.primary.withValues(alpha: 0.18)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected ? t.primary : GlassColors.glassBorder,
                          width: selected ? 1.2 : 0.6,
                        ),
                      ),
                      child: Row(
                        children: [
                          _ThemeSwatch(color: t.primary, size: 16),
                          const SizedBox(width: 6),
                          _ThemeSwatch(color: t.secondary, size: 16),
                          const SizedBox(width: 6),
                          _ThemeSwatch(color: t.tertiary, size: 16),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              name,
                              style: GlassTextStyles.bodyMedium.copyWith(
                                color: selected
                                    ? t.secondary
                                    : GlassColors.textPrimary,
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          if (selected)
                            Icon(
                              LucideIcons.check,
                              size: 18,
                              color: t.secondary,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _ThemeSwatch extends StatelessWidget {
  final Color color;
  final double size;

  const _ThemeSwatch({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 4),
        ],
      ),
    );
  }
}
