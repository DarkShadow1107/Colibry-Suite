import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../theme/colors.dart';
import '../theme/app_theme.dart';
import '../theme/text_styles.dart';
import '../theme/theme_controller.dart';

/// Bottom-sheet theme picker (DESIGN_LANGUAGE.md section 6.7).
/// Shows the 5 built-in themes as 3-swatch rows with a check on the selected one.
void showZenithThemeSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (context) => const _ThemeSheet(),
  );
}

class _ThemeSheet extends StatelessWidget {
  const _ThemeSheet();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ThemeController>();
    final names = controller.themeNames;
    final tokens = zenithThemeOf(context).colors;
    return Container(
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: tokens.textMuted,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Row(
                children: [
                  Icon(
                    LucideIcons.palette,
                    size: 18,
                    color: tokens.textSecondary,
                  ),
                  const SizedBox(width: 10),
                  Text('THEME', style: GlassTextStyles.labelSmall),
                ],
              ),
              const SizedBox(height: 14),
              ...names.map((name) {
                final theme = GlassColors.themeByName(name);
                final selected = controller.themeIndex == names.indexOf(name);
                return Container(
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  decoration: BoxDecoration(
                    color: selected
                        ? theme.primary.withValues(alpha: 0.18)
                        : Colors.transparent,
                    border: Border.all(
                      color: selected ? theme.primary : tokens.border,
                      width: selected ? 1.2 : 1.0,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Semantics(
                    button: true,
                    selected: selected,
                    label: name,
                    child: ListTile(
                      onTap: () {
                        controller.setThemeIndex(names.indexOf(name));
                        Navigator.of(context).pop();
                      },
                      title: Text(
                        name,
                        style: GlassTextStyles.bodyMedium.copyWith(
                          color: selected
                              ? theme.secondary
                              : tokens.textPrimary,
                          fontWeight: selected
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _Swatch(theme.primary),
                          const SizedBox(width: 6),
                          _Swatch(theme.secondary),
                          const SizedBox(width: 6),
                          _Swatch(theme.tertiary),
                          const SizedBox(width: 10),
                          if (selected)
                            Icon(
                              LucideIcons.check,
                              size: 16,
                              color: theme.secondary,
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  final Color color;
  const _Swatch(this.color);

  @override
  Widget build(BuildContext context) => Container(
    width: 14,
    height: 14,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 4),
      ],
    ),
  );
}
