import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';

class ContactScreen extends StatelessWidget {
  static const supportEmail = 'support@zenith.app';
  static const appVersion = '0.95 Beta';

  const ContactScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;

    return Scaffold(
      backgroundColor: theme.background,
      appBar: AppBar(
        backgroundColor: theme.backgroundCard,
        elevation: 0,
        foregroundColor: theme.secondary,
        title: Text(
          'Contact',
          style: GlassTextStyles.titleSmall.copyWith(color: theme.secondary),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "WE'RE HERE TO HELP",
                style: GlassTextStyles.labelSmall.copyWith(
                  color: theme.primary,
                  fontSize: 9,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Have a question or found a problem?',
                style: GlassTextStyles.titleSmall.copyWith(
                  color: theme.secondary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Send us a note and include enough detail for us to understand what happened. Please do not include private alarm labels or other sensitive information.',
                style: GlassTextStyles.bodyMedium.copyWith(
                  color: GlassColors.textSecondary,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 22),
              GlassContainer(
                borderRadius: 16,
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.mail_outline_rounded,
                          color: theme.secondary,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'EMAIL SUPPORT',
                          style: GlassTextStyles.labelSmall.copyWith(
                            color: theme.secondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SelectableText(
                      supportEmail,
                      style: GlassTextStyles.bodyLarge.copyWith(
                        color: GlassColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(
                            const ClipboardData(text: supportEmail),
                          );
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Support email copied'),
                            ),
                          );
                        },
                        icon: Icon(
                          Icons.copy_rounded,
                          size: 16,
                          color: theme.secondary,
                        ),
                        label: Text(
                          'COPY EMAIL',
                          style: GlassTextStyles.labelSmall.copyWith(
                            color: theme.secondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GlassContainer(
                borderRadius: 16,
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: theme.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'For the quickest response, mention your device, operating system, the app version, and the steps that reproduce the issue.',
                        style: GlassTextStyles.bodySmall.copyWith(
                          color: GlassColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      appVersion,
                      style: GlassTextStyles.labelSmall.copyWith(
                        color: theme.secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
