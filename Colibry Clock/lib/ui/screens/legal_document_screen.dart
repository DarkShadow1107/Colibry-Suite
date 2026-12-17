import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';

class LegalSection {
  final String title;
  final String body;

  const LegalSection(this.title, this.body);
}

class LegalDocumentScreen extends StatelessWidget {
  final String title;
  final String lastUpdated;
  final List<LegalSection> sections;

  const LegalDocumentScreen({
    super.key,
    required this.title,
    required this.lastUpdated,
    required this.sections,
  });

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
          title,
          style: GlassTextStyles.titleSmall.copyWith(color: theme.secondary),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'LAST UPDATED',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: theme.primary,
                  fontSize: 9,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                lastUpdated,
                style: GlassTextStyles.bodySmall.copyWith(
                  color: GlassColors.textMuted,
                ),
              ),
              const SizedBox(height: 20),
              ...sections.map(
                (section) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: GlassContainer(
                    borderRadius: 16,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          section.title,
                          style: GlassTextStyles.titleSmall.copyWith(
                            color: theme.secondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          section.body,
                          style: GlassTextStyles.bodyMedium.copyWith(
                            color: GlassColors.textSecondary,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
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
