import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../providers/bookmarks_controller.dart';
import '../../providers/history_controller.dart';
import '../widgets/glass_container.dart';
import '../widgets/section_header.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final history = context.read<HistoryController>();
    final topSites = context.read<TopSitesController>();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: ListView(
            physics: const BouncingScrollPhysics(),
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(LucideIcons.arrowLeft),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Back',
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Clear browsing data',
                    style: GlassTextStyles.titleMedium,
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
                child: Text(
                  'Remove saved browser activity or site data. Bookmarks and downloaded files are not deleted.',
                  style: GlassTextStyles.bodySmall,
                ),
              ),
              const SectionHeader(
                title: 'Clear data',
                icon: LucideIcons.trash2,
              ),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  children: [
                    _ClearRow(
                      icon: LucideIcons.history,
                      label: 'Clear history and top sites',
                      onTap: () => _confirm(
                        context,
                        'Clear history?',
                        'Saved history and start-page top sites will be deleted.',
                        () async {
                          await history.clear();
                          await topSites.reset();
                        },
                      ),
                    ),
                    const SubtleDivider(indent: 32),
                    _ClearRow(
                      icon: LucideIcons.cookie,
                      label: 'Clear cookies & site data',
                      onTap: () => _confirm(
                        context,
                        'Clear cookies?',
                        'You will be signed out of most sites.',
                        () async {
                          await const MethodChannel(
                            'zenith/browser/data',
                          ).invokeMethod('clearCookies');
                        },
                      ),
                    ),
                    const SubtleDivider(indent: 32),
                    _ClearRow(
                      icon: LucideIcons.hardDrive,
                      label: 'Clear cache',
                      onTap: () => _confirm(
                        context,
                        'Clear cache?',
                        'Cached files will be deleted.',
                        () async {
                          await const MethodChannel(
                            'zenith/browser/data',
                          ).invokeMethod('clearCache');
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirm(
    BuildContext context,
    String title,
    String body,
    Future<void> Function() action,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        title: Text(title, style: GlassTextStyles.titleSmall),
        content: Text(body, style: GlassTextStyles.bodyMedium),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'CANCEL',
              style: TextStyle(color: GlassColors.textMuted),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'CONFIRM',
              style: TextStyle(
                color: GlassColors.accentPink,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await action();
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$title complete')));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not clear the selected data.')),
        );
      }
    }
  }
}

class _ClearRow extends StatelessWidget {
  const _ClearRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 16, color: GlassColors.accentPink),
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
              LucideIcons.chevronRight,
              size: 14,
              color: GlassColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
