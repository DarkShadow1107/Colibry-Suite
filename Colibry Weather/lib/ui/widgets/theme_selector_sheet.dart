import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class ThemeSelectorSheet extends StatelessWidget {
  const ThemeSelectorSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.colors;

    return Container(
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
              color: const Color(0x40FFFFFF),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Select Theme',
              style: ZenithTextStyles.titleSmall(context).copyWith(
                color: theme.secondary,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.4,
              children: [
                _themeOption(
                  context,
                  'Midnight Aurora',
                  const Color(0xFF8A2BE2),
                  const Color(0xFF00FFE0),
                  const Color(0xFFFF2E93),
                  ZenithThemeType.midnightAurora,
                  themeSettings,
                ),
                _themeOption(
                  context,
                  'Emerald Abyss',
                  const Color(0xFF00A86B),
                  const Color(0xFF00FF88),
                  const Color(0xFF80FF00),
                  ZenithThemeType.emeraldAbyss,
                  themeSettings,
                ),
                _themeOption(
                  context,
                  'Solar Flare',
                  const Color(0xFFD43F00),
                  const Color(0xFFFFA500),
                  const Color(0xFFFFCC00),
                  ZenithThemeType.solarFlare,
                  themeSettings,
                ),
                _themeOption(
                  context,
                  'Cyberpunk Neon',
                  const Color(0xFFFF007F),
                  const Color(0xFF00FFE0),
                  const Color(0xFFFFFF00),
                  ZenithThemeType.cyberpunkNeon,
                  themeSettings,
                ),
                _themeOption(
                  context,
                  'Nothing',
                  const Color(0xFFFF0000),
                  const Color(0xFFFFFFFF),
                  const Color(0xFF666666),
                  ZenithThemeType.nothing,
                  themeSettings,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _themeOption(
    BuildContext context,
    String name,
    Color prim,
    Color sec,
    Color tert,
    ZenithThemeType type,
    ThemeSettings themeSettings,
  ) {
    final isSelected = themeSettings.currentThemeType == type;

    return GestureDetector(
      onTap: () {
        themeSettings.setTheme(type);
        Navigator.pop(context);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? prim : GlassColors.glassBorder,
            width: isSelected ? 1.5 : 1.0,
          ),
          color: isSelected ? prim.withAlpha(30) : GlassColors.glassWhite,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: prim,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: sec,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: tert,
                    shape: BoxShape.circle,
                  ),
                ),
                const Spacer(),
                if (isSelected)
                  Icon(LucideIcons.checkCircle, size: 18, color: prim),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              name,
              style: ZenithTextStyles.bodyMedium(context).copyWith(
                fontWeight: FontWeight.w600,
                color: isSelected ? prim : GlassColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
