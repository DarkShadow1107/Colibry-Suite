import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';

class PermissionDialog extends StatelessWidget {
  final String origin;
  final String permissionLabel;
  final VoidCallback onAllow;
  final VoidCallback onBlock;
  const PermissionDialog({
    super.key,
    required this.origin,
    required this.permissionLabel,
    required this.onAllow,
    required this.onBlock,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: GlassColors.backgroundCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: GlassColors.glassBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.shieldAlert,
                    size: 16, color: GlassColors.accentCyan),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Allow $permissionLabel?',
                    style: GlassTextStyles.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              origin,
              style: GlassTextStyles.monoSmall.copyWith(
                color: GlassColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'This site is requesting access to $permissionLabel. You can change this any time in Settings → Site permissions.',
              style: GlassTextStyles.bodySmall,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: onBlock,
                    child: Text(
                      'BLOCK',
                      style: GlassTextStyles.labelSmall
                          .copyWith(color: GlassColors.accentPink),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onAllow,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: GlassColors.accentCyan,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'ALLOW',
                      style: GlassTextStyles.labelLarge,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
