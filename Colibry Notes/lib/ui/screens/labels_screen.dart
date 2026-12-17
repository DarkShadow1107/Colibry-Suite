import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'dart:async';

import 'package:provider/provider.dart';
import '../../providers/notes_provider.dart';
import '../../providers/theme_settings.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';

class LabelsScreen extends StatefulWidget {
  const LabelsScreen({super.key});

  @override
  State<LabelsScreen> createState() => _LabelsScreenState();
}

class _LabelsScreenState extends State<LabelsScreen> {
  final TextEditingController _labelController = TextEditingController();

  @override
  void dispose() {
    _labelController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final notesProvider = context.watch<NotesProvider>();
    final theme = themeSettings.currentTheme;
    final allLabels = notesProvider.allLabels;
    final labelCounts = notesProvider.labelCounts;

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
                  const SizedBox(height: 16),
                  _buildAddLabel(context, theme, notesProvider),
                  const SizedBox(height: 12),
                  Expanded(
                    child: allLabels.isEmpty
                        ? _buildEmptyState(theme)
                        : ListView.builder(
                            physics: const BouncingScrollPhysics(),
                            itemCount: allLabels.length,
                            itemBuilder: (ctx, i) {
                              final label = allLabels[i];
                              final count = labelCounts[label] ?? 0;
                              return _buildLabelRow(
                                context,
                                theme,
                                notesProvider,
                                label,
                                count,
                                i,
                              );
                            },
                          ),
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
            color: theme.isNothing ? theme.primary : null,
          ),
          child: const Icon(
            LucideIcons.tag,
            color: GlassColors.textPrimary,
            size: 16,
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'LABELS',
              style: GlassTextStyles.titleSmall.copyWith(
                fontWeight: FontWeight.w900,
                letterSpacing: 1.0,
                fontSize: 16,
              ),
            ),
            Text(
              'CATEGORIZE NOTES',
              style: GlassTextStyles.labelSmall.copyWith(
                color: theme.secondary,
                fontSize: 9,
              ),
            ),
          ],
        ),
      ],
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.2);
  }

  Widget _buildAddLabel(
    BuildContext context,
    ZenithThemeColors theme,
    NotesProvider notesProvider,
  ) {
    return GlassContainer(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      borderRadius: 14,
      blur: 10,
      child: Row(
        children: [
          Icon(LucideIcons.plus, size: 18, color: theme.secondary),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _labelController,
              style: GlassTextStyles.bodyMedium.copyWith(
                color: GlassColors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: 'Add new label...',
                hintStyle: GlassTextStyles.bodySmall,
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
              onSubmitted: (v) {
                if (v.trim().isNotEmpty) {
                  _addLabel(v.trim(), notesProvider);
                }
              },
            ),
          ),
          GestureDetector(
            onTap: () {
              if (_labelController.text.trim().isNotEmpty) {
                _addLabel(_labelController.text.trim(), notesProvider);
              }
            },
            child: Icon(LucideIcons.check, size: 18, color: theme.secondary),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms, delay: 100.ms).slideY(begin: -0.1);
  }

  void _addLabel(String label, NotesProvider notesProvider) {
    unawaited(notesProvider.addLabel(label));
    _labelController.clear();
  }

  Widget _buildLabelRow(
    BuildContext context,
    ZenithThemeColors theme,
    NotesProvider notesProvider,
    String label,
    int count,
    int index,
  ) {
    return Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: GlassColors.glassWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: GlassColors.glassBorder, width: 0.8),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.secondary,
                  boxShadow: [
                    BoxShadow(
                      color: theme.secondary.withValues(alpha: 0.4),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: GlassTextStyles.bodyMedium.copyWith(
                    color: GlassColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: theme.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: theme.secondary,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () {
                  notesProvider.setLabelFilter(label);
                  Navigator.pop(context);
                },
                child: const Icon(
                  LucideIcons.filter,
                  size: 16,
                  color: GlassColors.textMuted,
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _showDeleteConfirm(context, theme, label),
                child: Icon(
                  LucideIcons.trash,
                  size: 16,
                  color: GlassColors.accentPink.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        )
        .animate()
        .fadeIn(duration: 400.ms, delay: (index * 50 + 150).ms)
        .slideX(begin: -0.03);
  }

  Widget _buildEmptyState(ZenithThemeColors theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.tag,
            size: 48,
            color: GlassColors.textMuted.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 12),
          Text(
            'No labels yet',
            style: GlassTextStyles.bodyMedium.copyWith(
              color: GlassColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Add labels to categorize notes',
            style: GlassTextStyles.bodySmall,
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirm(
    BuildContext context,
    ZenithThemeColors theme,
    String label,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.backgroundCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: GlassColors.glassBorder),
        ),
        title: Text('Delete Label', style: GlassTextStyles.titleSmall),
        content: Text(
          'Remove "$label" from all notes?',
          style: GlassTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: GlassTextStyles.bodySmall),
          ),
          TextButton(
            onPressed: () async {
              final navigator = Navigator.of(ctx);
              final notesProvider = context.read<NotesProvider>();
              await notesProvider.removeLabel(label);
              navigator.pop();
            },
            child: Text(
              'Delete',
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.accentPink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
