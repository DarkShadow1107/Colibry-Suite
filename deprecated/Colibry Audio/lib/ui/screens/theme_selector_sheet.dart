import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

void showThemeSelectorSheet(BuildContext context, dynamic controller, ZenithThemeColors currentTheme) {
  final activeTheme = (controller.currentEffectiveTheme is ZenithThemeColors)
      ? controller.currentEffectiveTheme
      : (GlassColors.themes[controller.currentTheme] ?? GlassColors.themes['Midnight Aurora']!);
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.6),
      decoration: BoxDecoration(
        color: activeTheme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 12),
        Container(width: 36, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(children: [
            Icon(LucideIcons.palette, size: 18, color: activeTheme.secondary),
            const SizedBox(width: 8),
            Text('THEMES', style: GlassTextStyles.titleSmall.copyWith(color: activeTheme.secondary, letterSpacing: 1.2)),
          ]),
        ),
        const SizedBox(height: 8),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            itemCount: GlassColors.themes.length,
            itemBuilder: (_, i) {
              final entry = GlassColors.themes.entries.elementAt(i);
              final name = entry.key;
              final t = entry.value;
              final selected = controller.currentTheme == name;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () { controller.setTheme(name); Navigator.pop(ctx); },
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: selected ? t.primary.withValues(alpha: 0.18) : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: selected ? t.primary : GlassColors.glassBorder, width: selected ? 1.2 : 0.6),
                  ),
                  child: Row(children: [
                    _ThemeSwatch(color: t.primary, size: 16, isNothing: t.isNothing),
                    const SizedBox(width: 6),
                    _ThemeSwatch(color: t.secondary, size: 16, isNothing: t.isNothing),
                    const SizedBox(width: 6),
                    _ThemeSwatch(color: t.tertiary, size: 16, isNothing: t.isNothing),
                    const SizedBox(width: 14),
                    Expanded(child: Text(name, style: GlassTextStyles.bodyMedium.copyWith(color: selected ? t.secondary : GlassColors.textPrimary, fontWeight: selected ? FontWeight.bold : FontWeight.w500))),
                    if (selected) Icon(LucideIcons.check, size: 18, color: t.secondary),
                  ]),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
      ]),
    ),
  );
}

class _ThemeSwatch extends StatelessWidget {
  final Color color;
  final double size;
  final bool isNothing;
  const _ThemeSwatch({required this.color, required this.size, this.isNothing = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: isNothing ? null : [BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 4)],
        border: isNothing ? Border.all(color: Colors.white.withValues(alpha: 0.2), width: 0.5) : null,
      ),
    );
  }
}
