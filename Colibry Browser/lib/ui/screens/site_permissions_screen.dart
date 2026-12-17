import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../models/site_permission.dart';
import '../../providers/site_permissions_controller.dart';
import '../../providers/theme_controller.dart';
import '../widgets/glass_container.dart';

class SitePermissionsScreen extends StatelessWidget {
  const SitePermissionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SitePermissionsController>();
    final rules = controller.all;
    final origins = <String>{for (final r in rules) r.origin}.toList();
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
                  ),
                  const SizedBox(width: 4),
                  Text('Site permissions',
                      style: GlassTextStyles.titleMedium),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(LucideIcons.trash2,
                        color: GlassColors.accentPink),
                    onPressed: () => _confirm(context, controller),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Permissions you have granted or blocked for individual sites. The list is populated as you visit sites.',
                style: GlassTextStyles.bodySmall,
              ),
              const SizedBox(height: 12),
              if (origins.isEmpty)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Text('No site permissions yet',
                        style: GlassTextStyles.bodyMedium),
                  ),
                )
              else
                ...origins.map((o) => _OriginCard(origin: o)),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirm(
      BuildContext context, SitePermissionsController c) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        title: Text('Clear all site permissions?',
            style: GlassTextStyles.titleSmall),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('CANCEL',
                  style: TextStyle(color: GlassColors.textMuted))),
          TextButton(
            onPressed: () {
              c.clearAll();
              Navigator.pop(ctx);
            },
            child: const Text('CLEAR',
                style: TextStyle(
                    color: GlassColors.accentPink,
                    fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

class _OriginCard extends StatelessWidget {
  final String origin;
  const _OriginCard({required this.origin});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SitePermissionsController>();
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final list = controller.forOrigin(origin);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassContainer(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(LucideIcons.appWindow, size: 14, color: theme.secondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(origin,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GlassTextStyles.bodyMedium.copyWith(
                          color: GlassColors.textPrimary,
                          fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.x, size: 14),
                  onPressed: () => controller.clearOrigin(origin),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ...list.map((r) => _PermissionRow(
                  rule: r,
                  onChanged: (d) => controller.set(
                      origin: r.origin,
                      permission: r.permission,
                      decision: d),
                )),
          ],
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final SitePermissionRule rule;
  final ValueChanged<SitePermissionDecision> onChanged;
  const _PermissionRow({required this.rule, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(rule.permission.label,
                style: GlassTextStyles.bodySmall),
          ),
          Expanded(
            child: SegmentedButton<SitePermissionDecision>(
              style: ButtonStyle(
                backgroundColor:
                    WidgetStateProperty.resolveWith<Color?>((states) {
                  if (states.contains(WidgetState.selected)) {
                    return GlassColors.glassWhiteSelected;
                  }
                  return null;
                }),
                foregroundColor:
                    WidgetStateProperty.resolveWith<Color?>((states) {
                  if (states.contains(WidgetState.selected)) {
                    return GlassColors.textPrimary;
                  }
                  return GlassColors.textMuted;
                }),
              ),
              segments: const [
                ButtonSegment(
                    value: SitePermissionDecision.allow, label: Text('Allow')),
                ButtonSegment(
                    value: SitePermissionDecision.ask, label: Text('Ask')),
                ButtonSegment(
                    value: SitePermissionDecision.block, label: Text('Block')),
              ],
              selected: {rule.decision},
              onSelectionChanged: (s) {
                if (s.isNotEmpty) onChanged(s.first);
              },
            ),
          ),
        ],
      ),
    );
  }
}
