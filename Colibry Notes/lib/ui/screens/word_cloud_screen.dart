import 'dart:math';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../providers/notes_provider.dart';
import '../../providers/theme_settings.dart';
import '../../utils/word_cloud.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';

class WordCloudScreen extends StatelessWidget {
  const WordCloudScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final notesProvider = context.watch<NotesProvider>();
    final theme = themeSettings.currentTheme;
    final entries = WordCloudBuilder.build(notesProvider.allNotes);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(context, theme),
                  const SizedBox(height: 20),
                  Expanded(
                    child: entries.isEmpty
                        ? _buildEmpty(theme)
                        : _Cloud(entries: entries, theme: theme),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, ZenithThemeColors theme) {
    return Row(
      children: [
        GestureDetector(
          onTap: () => Navigator.pop(context),
          child: const Icon(
            LucideIcons.arrowLeft,
            size: 20,
            color: GlassColors.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: theme.gradientPrimaryToSecondary(),
          ),
          child: const Icon(
            LucideIcons.cloud,
            color: GlassColors.textPrimary,
            size: 16,
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'WORD CLOUD',
              style: GlassTextStyles.titleSmall.copyWith(
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
                fontSize: 16,
              ),
            ),
            Text(
              'NOTES OVERVIEW',
              style: GlassTextStyles.labelSmall.copyWith(
                color: theme.secondary,
                fontSize: 9,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEmpty(ZenithThemeColors theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.cloud,
            size: 48,
            color: GlassColors.textMuted.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 12),
          Text(
            'No words yet',
            style: GlassTextStyles.bodyMedium.copyWith(
              color: GlassColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Create some notes to see the word cloud',
            style: GlassTextStyles.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Cloud extends StatelessWidget {
  final List<WordCloudEntry> entries;
  final ZenithThemeColors theme;

  const _Cloud({required this.entries, required this.theme});

  @override
  Widget build(BuildContext context) {
    final colors = <Color>[
      theme.primary,
      theme.secondary,
      theme.tertiary,
      theme.secondary.withValues(alpha: 0.7),
      theme.primary.withValues(alpha: 0.7),
    ];
    final sorted = List<WordCloudEntry>.from(entries);
    sorted.shuffle(Random(42));
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Wrap(
        alignment: WrapAlignment.center,
        runAlignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: List.generate(sorted.length, (i) {
          final e = sorted[i];
          final color = colors[i % colors.length];
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Text(
              e.word,
              style: TextStyle(
                fontSize: 12 + e.weight * 28,
                fontWeight: e.weight > 0.7 ? FontWeight.bold : FontWeight.w500,
                color: color,
                letterSpacing: 0.3,
              ),
            ),
          );
        }),
      ),
    );
  }
}
