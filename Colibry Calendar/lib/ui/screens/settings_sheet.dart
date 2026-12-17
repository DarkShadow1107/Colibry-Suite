import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/support.dart';
import '../../providers/event_provider.dart';
import '../../providers/theme_settings.dart';
import '../../services/calendar_widget_service.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/theme_selector_sheet.dart';

class SettingsSheet extends StatelessWidget {
  const SettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final eventProvider = context.watch<EventProvider>();
    final theme = themeSettings.currentTheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      decoration: BoxDecoration(
        color: theme.backgroundCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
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
                    color: theme.glassSelected,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                'SETTINGS',
                style: ZenithTextStyles.sectionLabel(theme.secondary),
              ),
              const SizedBox(height: 20),
              _SettingsTile(
                icon: Icons.palette_outlined,
                title: 'Theme',
                subtitle: themeSettings.currentThemeName,
                color: theme.primary,
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => ChangeNotifierProvider.value(
                      value: themeSettings,
                      child: const ThemeSelectorSheet(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              _SettingsTile(
                icon: Icons.widgets_outlined,
                title: 'Home screen widget',
                subtitle: 'Show your next events and tasks',
                color: theme.secondary,
                onTap: () async {
                  final requested =
                      await CalendarWidgetService.instance.requestPinWidget();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        requested
                            ? 'Choose a size to add the Calendar widget'
                            : 'Add the Calendar widget from your launcher',
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              _SettingsTile(
                icon: Icons.info_outline,
                title: 'Help & Feedback',
                subtitle: 'Getting started, tips, and calendar troubleshooting',
                color: theme.secondary,
                onTap: () => ZenithSupportSheet.show(
                  context,
                  profile: ZenithSupportProfiles.calendar,
                ),
              ),
              const SizedBox(height: 8),
              _SettingsTile(
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy Policy',
                subtitle: 'Local events, reminders, widgets, and services',
                color: theme.secondary,
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const ZenithLegalDocumentScreen(
                      profile: ZenithSupportProfiles.calendar,
                      document: ZenithLegalDocument.privacy,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _SettingsTile(
                icon: Icons.description_outlined,
                title: 'Terms of Use',
                subtitle: 'Reminders, widgets, and local schedule limitations',
                color: theme.secondary,
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const ZenithLegalDocumentScreen(
                      profile: ZenithSupportProfiles.calendar,
                      document: ZenithLegalDocument.terms,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _SettingsTile(
                icon: Icons.delete_sweep_outlined,
                title: 'Clear calendar',
                subtitle:
                    '${eventProvider.eventCount} saved item${eventProvider.eventCount == 1 ? '' : 's'}',
                color: Colors.redAccent,
                onTap: () => _confirmClear(context),
              ),
              const SizedBox(height: 20),
              Text(
                'CATEGORY COLORS',
                style: ZenithTextStyles.sectionLabel(theme.secondary),
              ),
              const SizedBox(height: 12),
              const Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _CategoryColorChip('Work', Color(0xFF00E5FF)),
                  _CategoryColorChip('Personal', Color(0xFF8A2BE2)),
                  _CategoryColorChip('Health', Color(0xFF00FF88)),
                  _CategoryColorChip('Meeting', Color(0xFFFFA500)),
                  _CategoryColorChip('Travel', Color(0xFF1E88E5)),
                  _CategoryColorChip('Birthday', Color(0xFFFF2E93)),
                  _CategoryColorChip('Finance', Color(0xFFFFCC00)),
                  _CategoryColorChip('Other', Color(0xFF80FF00)),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'CALENDAR PREFERENCES',
                style: ZenithTextStyles.sectionLabel(theme.secondary),
              ),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('24-hour time'),
                subtitle: const Text('Use 13:30 instead of 1:30 PM'),
                value: themeSettings.use24h,
                activeThumbColor: theme.primary,
                onChanged: themeSettings.setUse24h,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Week numbers'),
                subtitle: const Text('Show ISO week numbers in month view'),
                value: themeSettings.showWeekNumbers,
                activeThumbColor: theme.primary,
                onChanged: themeSettings.setShowWeekNumbers,
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final eventCount = context.read<EventProvider>().eventCount;
    if (eventCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your calendar is already empty')),
      );
      return;
    }
    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Clear calendar?'),
        content: Text(
          'Remove all $eventCount saved event${eventCount == 1 ? '' : 's'}? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Clear all',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (shouldClear != true || !context.mounted) return;
    await context.read<EventProvider>().clearAllEvents();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Calendar cleared')),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.watch<ThemeSettings>().currentTheme.glass,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: context.watch<ThemeSettings>().currentTheme.border,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withAlpha(30),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: ZenithTextStyles.bodyMedium),
                  const SizedBox(height: 2),
                  Text(subtitle, style: ZenithTextStyles.bodySmall),
                ],
              ),
            ),
            const Icon(Icons.chevron_right,
                size: 18, color: GlassColors.textMuted),
          ],
        ),
      ),
    );
  }
}

class _CategoryColorChip extends StatelessWidget {
  final String label;
  final Color color;

  const _CategoryColorChip(this.label, this.color);

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.glass,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(label, style: ZenithTextStyles.bodySmall),
        ],
      ),
    );
  }
}
