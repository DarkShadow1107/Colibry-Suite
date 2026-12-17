import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../providers/theme_settings.dart';
import '../../theme/colors.dart';
import '../../theme/text_styles.dart';
import '../../widgets/glass_container.dart';

/// Shared scaffold for the static legal/info pages. Renders a glassmorphic
/// back button + title bar and a scrollable body. Body is provided by the
/// caller as a list of [Section] widgets so the page composes naturally.
class LegalPageScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Widget> sections;
  final String? versionBadge;

  const LegalPageScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.sections,
    this.versionBadge,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth > 520
            ? 520.0
            : constraints.maxWidth;
        return Center(
          child: SizedBox(
            width: maxWidth,
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: SafeArea(
                child: Column(
                  children: [
                    _buildHeader(theme, context),
                    Expanded(
                      child: ListView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                        children: [
                          for (int i = 0; i < sections.length; i++) ...[
                            sections[i],
                            if (i < sections.length - 1)
                              const SizedBox(height: 16),
                          ],
                          if (versionBadge != null) ...[
                            const SizedBox(height: 24),
                            Center(
                              child: Text(
                                versionBadge!,
                                style: GlassTextStyles.bodySmall.copyWith(
                                  color: GlassColors.textMuted,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(ZenithThemeColors theme, BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: GlassColors.glassBorder, width: 0.5),
              ),
              child: Icon(
                LucideIcons.arrowLeft,
                size: 18,
                color: theme.secondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Icon(icon, size: 18, color: theme.secondary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GlassTextStyles.titleSmall.copyWith(
                    color: theme.secondary,
                    letterSpacing: 1.2,
                    fontSize: 15,
                  ),
                ),
                Text(
                  subtitle,
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: GlassColors.textMuted,
                    fontSize: 9,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A single labelled block on a legal page. Optional [icon] is shown next to
/// the heading; [body] is rendered as one or more paragraphs.
class Section extends StatelessWidget {
  final String heading;
  final List<String> body;
  final IconData? icon;

  const Section({
    super.key,
    required this.heading,
    required this.body,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;
    return GlassContainer(
      padding: const EdgeInsets.all(16),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: theme.secondary),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  heading,
                  style: GlassTextStyles.labelLarge.copyWith(
                    color: theme.secondary,
                    letterSpacing: 0.8,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < body.length; i++) ...[
            Text(
              body[i],
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textSecondary,
                height: 1.5,
                fontSize: 12,
              ),
            ),
            if (i < body.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}
