import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../engine/audio_controller.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/section_header.dart';

class SystemPage extends StatelessWidget {
  const SystemPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    final theme = controller.currentEffectiveTheme;
    final hasMedia = controller.detectedTitle.isNotEmpty || controller.detectedArtist.isNotEmpty;
    final hasSessionInfo = controller.sampleRateHz > 0 || controller.bitrateKbps > 0 || controller.audioFormat.isNotEmpty;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const SectionHeader(title: 'Now playing', icon: LucideIcons.music2),
        GlassContainer(
          padding: const EdgeInsets.all(16),
          child: hasMedia
              ? Row(
                  children: [
                    Container(
                      width: 38, height: 38,
                      decoration: BoxDecoration(
                        color: theme.secondary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: theme.secondary.withValues(alpha: 0.45), width: 0.6),
                      ),
                      child: Icon(
                        controller.detectedIsPlaying ? LucideIcons.play : LucideIcons.pause,
                        size: 16, color: theme.secondary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            controller.detectedTitle.isEmpty ? 'Unknown track' : controller.detectedTitle,
                            style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textPrimary, fontWeight: FontWeight.bold),
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                          ),
                          if (controller.detectedArtist.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(controller.detectedArtist, style: GlassTextStyles.bodySmall),
                          ],
                        ],
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Icon(LucideIcons.music, size: 20, color: GlassColors.textMuted),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('No active media detected. Play audio in any app to see it here.',
                          style: GlassTextStyles.bodySmall),
                    ),
                  ],
                ),
        ),
        if (hasSessionInfo) ...[
          const SizedBox(height: 18),
          const SectionHeader(title: 'Audio session', icon: LucideIcons.signal, subtitle: 'Best-effort info from system media'),
          GlassContainer(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                _SessionRow(
                  icon: LucideIcons.waves,
                  label: 'Sample rate',
                  value: controller.sampleRateHz > 0
                      ? '${(controller.sampleRateHz / 1000).toStringAsFixed(controller.sampleRateHz % 1000 == 0 ? 0 : 1)} kHz'
                      : 'Unknown',
                  color: theme.secondary,
                ),
                const SubtleDivider(indent: 32, endIndent: 0),
                _SessionRow(
                  icon: LucideIcons.gauge,
                  label: 'Bitrate',
                  value: controller.bitrateKbps > 0 ? '${controller.bitrateKbps} kbps' : 'Unknown',
                  color: theme.tertiary,
                ),
                if (controller.audioFormat.isNotEmpty) ...[
                  const SubtleDivider(indent: 32, endIndent: 0),
                  _SessionRow(
                    icon: LucideIcons.fileAudio,
                    label: 'Format',
                    value: controller.audioFormat.toUpperCase(),
                    color: theme.primary,
                  ),
                ],
                if (controller.activePackageName.isNotEmpty) ...[
                  const SubtleDivider(indent: 32, endIndent: 0),
                  _SessionRow(
                    icon: LucideIcons.appWindow,
                    label: 'Source',
                    value: controller.activePackageName,
                    color: GlassColors.textPrimary,
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        const SectionHeader(title: 'Bands', icon: LucideIcons.sliders, subtitle: 'Number of equalizer bands'),
        GlassContainer(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.sliders, size: 16, color: GlassColors.textMuted),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Number of EQ bands', style: GlassTextStyles.bodyMedium)),
                  Text('${controller.bandCount}', style: GlassTextStyles.bodySmall.copyWith(color: theme.secondary, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text('5', style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted, fontSize: 9)),
                  Expanded(
                    child: Slider(
                      value: controller.bandCount.toDouble(),
                      min: 5, max: 30, divisions: 25,
                      activeColor: theme.secondary,
                      label: '${controller.bandCount}',
                      onChanged: (v) => controller.setBandCount(v.round()),
                    ),
                  ),
                  Text('30', style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted, fontSize: 9)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Changing the number of bands reinterpolates all presets to match the new frequency grid.',
                style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Quick actions', icon: LucideIcons.zap),
        GlassContainer(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            leading: Icon(LucideIcons.rotateCcw, color: GlassColors.accentPink),
            title: Text('Reset to defaults', style: GlassTextStyles.bodyMedium),
            subtitle: Text('Restores Flat preset, clears custom presets and effects', style: GlassTextStyles.bodySmall),
            onTap: () => _confirmReset(context, controller),
          ),
        ),
      ],
    );
  }

  void _confirmReset(BuildContext context, AudioController controller) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        title: Text('Reset to defaults?', style: GlassTextStyles.titleSmall),
        content: Text(
          'This will reset all EQ, effects, presets, and preferences to factory defaults.',
          style: GlassTextStyles.bodyMedium.copyWith(color: GlassColors.textSecondary),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('CANCEL', style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted))),
          TextButton(
            onPressed: () { controller.resetAllToDefaults(); Navigator.pop(ctx); },
            child: Text('RESET', style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.accentPink, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  const _SessionRow({required this.icon, required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: GlassTextStyles.bodyMedium)),
          Text(value, style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textPrimary, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
