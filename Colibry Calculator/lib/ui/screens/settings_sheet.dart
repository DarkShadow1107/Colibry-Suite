import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/support.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/theme_selector_sheet.dart';

class SettingsSheet extends StatelessWidget {
  const SettingsSheet({super.key});

  static void show(BuildContext context) {
    showDialog(context: context, builder: (ctx) => const SettingsSheet());
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final theme = themeSettings.currentTheme;

    return Dialog(
      backgroundColor: Colors.transparent,
      child: GlassContainer(
        width: 420,
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'SETTINGS',
                style: GlassTextStyles.titleSmall.copyWith(
                  color: theme.secondary,
                  letterSpacing: 1.0,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),

              Text(
                'THEME',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: GlassColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  ThemeSelectorSheet.show(
                    context,
                    themeSettings.allThemes,
                    themeSettings.currentThemeName,
                    (name) => themeSettings.setTheme(name),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: GlassColors.glassWhite,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: GlassColors.glassBorder),
                  ),
                  child: Row(
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _ThemeSwatch(color: theme.primary, size: 14),
                          const SizedBox(width: 4),
                          _ThemeSwatch(color: theme.secondary, size: 14),
                          const SizedBox(width: 4),
                          _ThemeSwatch(color: theme.tertiary, size: 14),
                        ],
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          themeSettings.currentThemeName,
                          style: GlassTextStyles.bodyMedium.copyWith(
                            color: GlassColors.textPrimary,
                          ),
                        ),
                      ),
                      const Icon(
                        LucideIcons.chevronDown,
                        size: 18,
                        color: GlassColors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              const Divider(color: GlassColors.glassBorder, height: 1),
              const SizedBox(height: 20),

              Text(
                'ABOUT',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: GlassColors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Version', style: GlassTextStyles.bodyMedium),
                  Text(
                    '0.95 Beta',
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: theme.secondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Design', style: GlassTextStyles.bodyMedium),
                  Text(
                    'Colibry UI',
                    style: GlassTextStyles.bodyMedium.copyWith(
                      color: theme.secondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => ZenithSupportSheet.show(
                  context,
                  profile: ZenithSupportProfiles.calculator,
                ),
                icon: const Icon(LucideIcons.messageCircle, size: 17),
                label: const Text('Help & Feedback'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const ZenithLegalDocumentScreen(
                      profile: ZenithSupportProfiles.calculator,
                      document: ZenithLegalDocument.privacy,
                    ),
                  ),
                ),
                icon: const Icon(LucideIcons.shield, size: 17),
                label: const Text('Privacy Policy'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const ZenithLegalDocumentScreen(
                      profile: ZenithSupportProfiles.calculator,
                      document: ZenithLegalDocument.terms,
                    ),
                  ),
                ),
                icon: const Icon(LucideIcons.fileText, size: 17),
                label: const Text('Terms of Use'),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  minimumSize: const Size(double.infinity, 44),
                ),
                child: Text(
                  'CLOSE',
                  style: GlassTextStyles.bodyMedium.copyWith(
                    color: GlassColors.textPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
