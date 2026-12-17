import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../providers/theme_controller.dart';

void showThemeSelectorSheet(BuildContext context) {
  final controller = context.read<ThemeController>();
  final active = controller.currentEffectiveTheme;
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.65,
      ),
      decoration: BoxDecoration(
        color: active.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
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
          child: Row(children: [
            Icon(LucideIcons.palette, size: 18, color: active.secondary),
            const SizedBox(width: 8),
            Text('THEMES',
                style: GlassTextStyles.titleSmall.copyWith(
                    color: active.secondary, letterSpacing: 1.2)),
          ]),
        ),
        const SizedBox(height: 4),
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
                onTap: () {
                  controller.setTheme(name);
                  Navigator.pop(ctx);
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: selected
                        ? t.primary.withValues(alpha: 0.18)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected
                          ? t.primary
                          : GlassColors.glassBorder,
                      width: selected ? 1.2 : 0.6,
                    ),
                  ),
                  child: Row(children: [
                    _Swatch(color: t.primary, isNothing: t.isNothing),
                    const SizedBox(width: 6),
                    _Swatch(color: t.secondary, isNothing: t.isNothing),
                    const SizedBox(width: 6),
                    _Swatch(color: t.tertiary, isNothing: t.isNothing),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        name,
                        style: GlassTextStyles.bodyMedium.copyWith(
                          color: selected
                              ? t.secondary
                              : GlassColors.textPrimary,
                          fontWeight:
                              selected ? FontWeight.bold : FontWeight.w500,
                        ),
                      ),
                    ),
                    if (selected)
                      Icon(LucideIcons.check, size: 18, color: t.secondary),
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

class _Swatch extends StatelessWidget {
  final Color color;
  final bool isNothing;
  const _Swatch({required this.color, required this.isNothing});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: isNothing
            ? null
            : [BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: 4)],
        border: isNothing
            ? Border.all(color: Colors.white.withValues(alpha: 0.2), width: 0.5)
            : null,
      ),
    );
  }
}
