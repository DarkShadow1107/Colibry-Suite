import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/support.dart';
import '../../providers/theme_settings.dart';
import '../../ui/theme/colors.dart';
import '../../ui/theme/text_styles.dart';
import '../../ui/widgets/theme_selector_sheet.dart';
import 'contact_screen.dart';

class SettingsSheet extends StatelessWidget {
  const SettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<ThemeSettings>();
    final theme = settings.currentTheme;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 20),
            Text(
              'SETTINGS',
              style:
                  GlassTextStyles.labelSmall.copyWith(color: theme.secondary),
            ),
            const SizedBox(height: 24),
            Text(
              'THEME',
              style: GlassTextStyles.labelSmall
                  .copyWith(color: theme.primary, fontSize: 9),
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () {
                Navigator.pop(context);
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) => const ThemeSelectorSheet(),
                );
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: GlassColors.glassBorder),
                ),
                child: Row(
                  children: [
                    Row(
                      children: [
                        _Dot(theme.primary),
                        const SizedBox(width: 5),
                        _Dot(theme.secondary),
                        const SizedBox(width: 5),
                        _Dot(theme.tertiary),
                      ],
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        settings.currentThemeName,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: theme.secondary,
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded,
                        size: 20, color: GlassColors.textMuted),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'TIME FORMAT',
              style: GlassTextStyles.labelSmall
                  .copyWith(color: theme.primary, fontSize: 9),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: GlassColors.glassBorder),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Use 24-hour format',
                        style: GlassTextStyles.bodyMedium),
                  ),
                  Switch.adaptive(
                    value: settings.use24hFormat,
                    onChanged: (v) => settings.setUse24hFormat(v),
                    activeThumbColor: theme.secondary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'CLOCK FACE',
              style: GlassTextStyles.labelSmall
                  .copyWith(color: theme.primary, fontSize: 9),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: GlassColors.glassBorder),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const [
                  _FaceOption('classic', 'Classic'),
                  _FaceOption('minimal', 'Minimal'),
                  _FaceOption('bold', 'Bold'),
                ].map((opt) {
                  final sel = settings.clockFaceStyle == opt.code;
                  return InkWell(
                    onTap: () => settings.setClockFaceStyle(opt.code),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: sel
                            ? theme.secondary.withValues(alpha: 0.18)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: sel
                                ? theme.secondary
                                : GlassColors.glassBorder),
                      ),
                      child: Text(opt.label,
                          style: GlassTextStyles.labelSmall.copyWith(
                              color: sel
                                  ? theme.secondary
                                  : GlassColors.textPrimary)),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'ALARM',
              style: GlassTextStyles.labelSmall
                  .copyWith(color: theme.primary, fontSize: 9),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: GlassColors.glassBorder),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: Text('Snooze duration',
                              style: GlassTextStyles.bodyMedium)),
                      Text('${settings.snoozeDuration} min',
                          style: GlassTextStyles.bodyMedium.copyWith(
                              color: theme.secondary,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                  Slider(
                    value: settings.snoozeDuration.toDouble(),
                    min: 1,
                    max: 30,
                    divisions: 29,
                    activeColor: theme.secondary,
                    onChanged: (v) => settings.setSnoozeDuration(v.round()),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                          child: Text('Vibration',
                              style: GlassTextStyles.bodyMedium)),
                      Switch.adaptive(
                        value: settings.vibrationEnabled,
                        onChanged: (v) => settings.setVibrationEnabled(v),
                        activeThumbColor: theme.secondary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'LEGAL & SUPPORT',
              style: GlassTextStyles.labelSmall
                  .copyWith(color: theme.primary, fontSize: 9),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: GlassColors.glassBorder),
              ),
              child: Column(
                children: [
                  _SettingsLinkRow(
                    icon: Icons.privacy_tip_outlined,
                    label: 'Privacy Policy',
                    onTap: () => _openPage(
                      context,
                      const ZenithLegalDocumentScreen(
                        profile: ZenithSupportProfiles.clock,
                        document: ZenithLegalDocument.privacy,
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: GlassColors.glassBorder),
                  _SettingsLinkRow(
                    icon: Icons.description_outlined,
                    label: 'Terms of Use',
                    onTap: () => _openPage(
                      context,
                      const ZenithLegalDocumentScreen(
                        profile: ZenithSupportProfiles.clock,
                        document: ZenithLegalDocument.terms,
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: GlassColors.glassBorder),
                  _SettingsLinkRow(
                    icon: Icons.support_agent_outlined,
                    label: 'Contact Support',
                    onTap: () => _openPage(context, const ContactScreen()),
                  ),
                  const Divider(height: 1, color: GlassColors.glassBorder),
                  _SettingsLinkRow(
                    icon: Icons.feedback_outlined,
                    label: 'Help & Feedback',
                    onTap: () => ZenithSupportSheet.show(
                      context,
                      profile: ZenithSupportProfiles.clock,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'ABOUT',
              style: GlassTextStyles.labelSmall
                  .copyWith(color: theme.primary, fontSize: 9),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: GlassColors.glassBorder),
              ),
              child: const Column(
                children: [
                  _AboutRow('Version', '0.95 Beta'),
                  _AboutRow('Design', 'Colibry Language'),
                  _AboutRow('Platform', 'Flutter'),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: Text('CLOSE', style: GlassTextStyles.labelLarge),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openPage(BuildContext context, Widget page) {
    final navigator = Navigator.of(context);
    navigator.pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (navigator.mounted) {
        navigator.push<void>(
          MaterialPageRoute<void>(builder: (_) => page),
        );
      }
    });
  }
}

class _Dot extends StatelessWidget {
  final Color color;
  const _Dot(this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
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

class _AboutRow extends StatelessWidget {
  final String label;
  final String value;

  const _AboutRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: GlassTextStyles.bodySmall),
          Text(value,
              style: GlassTextStyles.bodySmall
                  .copyWith(color: GlassColors.textPrimary)),
        ],
      ),
    );
  }
}

class _SettingsLinkRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SettingsLinkRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 19, color: theme.secondary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textPrimary,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: GlassColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _FaceOption {
  final String code;
  final String label;
  const _FaceOption(this.code, this.label);
}
