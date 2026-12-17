import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../engine/audio_controller.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/audio_level_meter.dart';
import '../widgets/section_header.dart';

class EffectsPage extends StatelessWidget {
  const EffectsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    final theme = controller.currentEffectiveTheme;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const SectionHeader(title: 'Live level meter', icon: LucideIcons.activity),
        const AudioLevelMeter(),
        const SizedBox(height: 18),
        const SectionHeader(title: 'System volume', icon: LucideIcons.volume2),
        GlassContainer(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                controller.systemVolume == 0.0
                    ? LucideIcons.volumeX
                    : controller.systemVolume < 0.5
                        ? LucideIcons.volume1
                        : LucideIcons.volume2,
                color: theme.secondary, size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SliderTheme(
                  data: Theme.of(context).sliderTheme.copyWith(
                    activeTrackColor: theme.secondary,
                    thumbColor: GlassColors.textPrimary,
                    trackHeight: 4.0,
                  ),
                  child: Slider(
                    value: controller.systemVolume,
                    onChanged: (val) => controller.setSystemVolume(val),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 40,
                child: Text(
                  '${(controller.systemVolume * 100).toInt()}%',
                  style: GlassTextStyles.bodySmall.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionHeader(title: 'DSP Effects', icon: LucideIcons.wand2, subtitle: 'Applied after the EQ band gains'),
        GlassContainer(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _EffectRow(
                label: 'BASS BOOST',
                icon: LucideIcons.waves,
                value: controller.bassBoostStrength,
                color: theme.primary,
                enabled: controller.eqEnabled,
                onChanged: (v) => controller.setBassBoostStrength(v),
              ),
              _EffectRow(
                label: 'SURROUND',
                icon: LucideIcons.ear,
                value: controller.virtualizerStrength,
                color: theme.secondary,
                enabled: controller.eqEnabled,
                onChanged: (v) => controller.setVirtualizerStrength(v),
              ),
              _EffectRow(
                label: 'LOUDNESS',
                icon: LucideIcons.volume2,
                value: controller.loudnessStrength,
                color: theme.tertiary,
                enabled: controller.eqEnabled,
                onChanged: (v) => controller.setLoudnessStrength(v),
              ),
              _EffectRow(
                label: 'CLARITY',
                icon: LucideIcons.gem,
                value: controller.clarityStrength,
                color: theme.primary,
                enabled: controller.eqEnabled,
                onChanged: (v) => controller.setClarityStrength(v),
              ),
              _EffectRow(
                label: 'DYNAMIC',
                icon: LucideIcons.zap,
                value: controller.dynamicBoostStrength,
                color: theme.secondary,
                enabled: controller.eqEnabled,
                onChanged: (v) => controller.setDynamicBoostStrength(v),
              ),
              _EffectRow(
                label: 'AMBIANCE',
                icon: LucideIcons.wind,
                value: controller.ambianceStrength,
                color: theme.tertiary,
                enabled: controller.eqEnabled,
                onChanged: (v) => controller.setAmbianceStrength(v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Effects run after the EQ band gains. EQ must be enabled for effects to be applied.',
            style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted),
          ),
        ),
      ],
    );
  }
}

class _EffectRow extends StatelessWidget {
  final String label;
  final IconData icon;
  final double value;
  final Color color;
  final bool enabled;
  final ValueChanged<double> onChanged;
  const _EffectRow({
    required this.label,
    required this.icon,
    required this.value,
    required this.color,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: enabled ? color : GlassColors.textMuted),
              const SizedBox(width: 8),
              Text(label, style: GlassTextStyles.labelSmall.copyWith(color: enabled ? GlassColors.textSecondary : GlassColors.textMuted, fontSize: 10, letterSpacing: 1.2)),
              const Spacer(),
              Text(
                '${(value * 100).toInt()}%',
                style: GlassTextStyles.bodySmall.copyWith(
                  fontWeight: FontWeight.bold,
                  color: enabled ? color : GlassColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SliderTheme(
            data: Theme.of(context).sliderTheme.copyWith(
              activeTrackColor: enabled ? color : GlassColors.glassBorder,
              thumbColor: GlassColors.textPrimary,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.0),
              trackHeight: 3.0,
            ),
            child: Slider(
              value: value,
              onChanged: enabled ? onChanged : null,
            ),
          ),
        ],
      ),
    );
  }
}
