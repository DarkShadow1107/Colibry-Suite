import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../providers/settings_controller.dart';

class GraniteBanner extends StatelessWidget {
  const GraniteBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    if (!settings.graniteEnabled) return const SizedBox.shrink();

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                GlassColors.accentPink.withValues(alpha: 0.25),
                GlassColors.accentPink.withValues(alpha: 0.08),
              ],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            border: Border(
              bottom: BorderSide(
                color: GlassColors.accentPink.withValues(alpha: 0.5),
                width: 1,
              ),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: GlassColors.accentPink,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'WARNING: Granite engine is experimental (Stage 0). '
                  'Rendering falls back to Gecko. Not for daily use. '
                  'Switch to Gecko in Settings > Developer > Granite engine.',
                  style: GlassTextStyles.bodySmall.copyWith(
                    color: GlassColors.textPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  settings.setEngineMode(ZenithConstants.engineModeGecko);
                },
                child: Text(
                  'SWITCH TO GECKO',
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: GlassColors.accentCyan,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
        ),
        const GraniteEnableOverlay(),
      ],
    );
  }
}

class GraniteEnableOverlay extends StatelessWidget {
  const GraniteEnableOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    if (!settings.graniteEnabled) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: GlassColors.accentPink.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: GlassColors.accentPink.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.alertTriangle,
                  size: 16, color: GlassColors.accentPink),
              const SizedBox(width: 8),
              Text(
                'Granite Engine — NOT PRODUCTION SAFE',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: GlassColors.accentPink,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'The Granite engine is in Stage 0 (pre-design). It does not '
            'exist yet. All pages are rendered by GeckoView (Mozilla\'s '
            'Gecko engine) as a fallback. Enabling Granite mode only '
            'activates this warning — there is NO performance or feature '
            'benefit.\n\n'
            'This mode is intended for developers following the Granite '
            'project. For normal browsing, please switch back to the '
            'Gecko engine.',
            style: GlassTextStyles.bodySmall.copyWith(
              color: GlassColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: GlassColors.accentCyan,
                side: const BorderSide(
                  color: GlassColors.accentCyan,
                  width: 0.5,
                ),
                padding: const EdgeInsets.symmetric(vertical: 8),
              ),
              icon: const Icon(LucideIcons.arrowLeft, size: 14),
              label: const Text('SWITCH TO GECKO (RECOMMENDED)',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  )),
              onPressed: () {
                settings.setEngineMode(ZenithConstants.engineModeGecko);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class GraniteChip extends StatelessWidget {
  const GraniteChip({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    if (!settings.graniteEnabled) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.sparkles,
              size: 11, color: GlassColors.accentPink),
          const SizedBox(width: 4),
          Text(
            'Granite · stage 0 (Gecko fallback)',
            style: GlassTextStyles.labelSmall.copyWith(
              color: GlassColors.accentPink,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}
