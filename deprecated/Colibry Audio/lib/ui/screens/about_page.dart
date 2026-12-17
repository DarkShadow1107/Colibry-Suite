import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/section_header.dart';
import 'privacy_sheet.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = GlassColors.themes[GlassColors.themes.keys.first]!;
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        GlassContainer(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 64, height: 64,
                decoration: BoxDecoration(
                  color: theme.secondary.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(LucideIcons.sliders, size: 32, color: theme.secondary),
              ),
              const SizedBox(height: 12),
              Text('Audio', style: GlassTextStyles.titleLarge),
              const SizedBox(height: 4),
              Text('v0.9 Beta', style: GlassTextStyles.bodySmall),
              const SizedBox(height: 8),
              Text(
                'A system-wide DSP equalizer for Android, powered by a custom native audio engine.',
                textAlign: TextAlign.center,
                style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        GlassContainer(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionHeader(title: 'Features', icon: LucideIcons.star, padding: EdgeInsets.fromLTRB(0, 0, 0, 8)),
              _FeatureRow(icon: LucideIcons.slidersHorizontal, text: '10-band parametric equalizer (5-30 bands)'),
              _FeatureRow(icon: LucideIcons.listMusic, text: '22 built-in + unlimited custom presets'),
              _FeatureRow(icon: LucideIcons.wand2, text: 'Bass Boost, Surround, Loudness, Clarity, Dynamic, Ambiance'),
              _FeatureRow(icon: LucideIcons.activity, text: 'Real-time level meter and spectrum analyzer'),
              _FeatureRow(icon: LucideIcons.smartphone, text: 'Per-app audio routing'),
              _FeatureRow(icon: LucideIcons.palette, text: 'Multiple themes with custom color picker'),
            ],
          ),
        ),
        const SizedBox(height: 18),
        GlassContainer(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionHeader(title: 'Legal', icon: LucideIcons.scale, padding: EdgeInsets.fromLTRB(0, 12, 0, 4)),
              InkWell(
                onTap: () => showPrivacyPolicySheet(context, theme),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.shield, size: 16, color: GlassColors.textMuted),
                      const SizedBox(width: 12),
                      Expanded(child: Text('Privacy Policy', style: GlassTextStyles.bodyMedium)),
                      const Icon(LucideIcons.chevronRight, size: 16, color: GlassColors.textMuted),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Center(
          child: Text(
            'Made with care · 2026',
            style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted),
          ),
        ),
      ],
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _FeatureRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 14, color: GlassColors.textMuted),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: GlassTextStyles.bodyMedium)),
        ],
      ),
    );
  }
}
