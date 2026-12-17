import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';

class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().colors;
    final gt = context.watch<ThemeSettings>().isDark
        ? GlassTheme.dark
        : GlassTheme.light;

    return Scaffold(
      backgroundColor: theme.background,
      appBar: AppBar(
        backgroundColor: theme.backgroundCard,
        elevation: 0,
        leading: IconButton(
          icon: Icon(LucideIcons.chevronLeft, color: gt.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Contact',
            style: TextStyle(color: gt.textPrimary, fontSize: 18)),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _section('Last Updated', 'August 8, 2026'),
            const SizedBox(height: 24),
            _section(
              'Get in Touch',
              'We\'d love to hear from you! Whether you have a question, found a bug, '
                  'want to suggest a feature, or just want to say hello — feel free to reach out.',
            ),
            const SizedBox(height: 24),
            _contactItem(
              icon: LucideIcons.mail,
              title: 'Email',
              value: 'support@zenith.app',
              subtitle: 'Primary contact for support, feedback, and inquiries',
            ),
            const SizedBox(height: 16),
            _contactItem(
              icon: LucideIcons.messageCircle,
              title: 'Help & Feedback',
              value: 'Available in Settings',
              subtitle: 'Send support requests with device and app details',
            ),
            const SizedBox(height: 16),
            _contactItem(
              icon: LucideIcons.bug,
              title: 'Bug Reports',
              value: 'support@zenith.app',
              subtitle: 'Help us fix issues faster',
            ),
            const SizedBox(height: 24),
            _section(
              'Response Time',
              'We typically respond within 24-48 hours on business days. For urgent weather-related '
                  'issues, please contact your local meteorological authority directly.',
            ),
            const SizedBox(height: 24),
            _section(
              'Contributing',
              'Feedback is welcome:\n\n'
                  '• Bug reports with clear reproduction steps\n'
                  '• Feature requests and usability notes\n'
                  '• Device, Android, and app-version details\n\n'
                  'Use Help & Feedback in Settings or email support@zenith.app.',
            ),
            const SizedBox(height: 24),
            _section(
              'Support the Project',
              'If you find Weather useful, provide feedback, report problems, '
                  'and share the app with people who may benefit from it.',
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _section(String title, String content) {
    return Consumer<ThemeSettings>(
      builder: (context, settings, _) {
        final theme = settings.colors;
        final gt = settings.isDark ? GlassTheme.dark : GlassTheme.light;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: theme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: gt.glassWhite,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: gt.glassBorder),
              ),
              child: Text(
                content,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.6,
                  color: gt.textPrimary,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _contactItem({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
  }) {
    return Consumer<ThemeSettings>(
      builder: (context, settings, _) {
        final theme = settings.colors;
        final gt = settings.isDark ? GlassTheme.dark : GlassTheme.light;
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: gt.glassWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: gt.glassBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.primary.withAlpha(30),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 20, color: theme.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: gt.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 11,
                            color: gt.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SelectableText(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontFamily: 'monospace',
                  color: gt.textSecondary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
