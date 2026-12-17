import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../engine/audio_controller.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import 'glass_container.dart';

class NowPlayingStrip extends StatelessWidget {
  const NowPlayingStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AudioController>();
    final theme = controller.currentEffectiveTheme;
    final hasMedia = controller.detectedTitle.isNotEmpty || controller.detectedArtist.isNotEmpty;
    final isPlaying = controller.detectedIsPlaying;
    final hasSessionInfo = controller.sampleRateHz > 0 || controller.bitrateKbps > 0 || controller.audioFormat.isNotEmpty;

    return GlassContainer(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderRadius: 18,
      child: Row(
        children: [
          _AlbumIcon(isPlaying: isPlaying && hasMedia, theme: theme, hasMedia: hasMedia),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      isPlaying && hasMedia ? 'NOW PLAYING' : 'STATUS',
                      style: GlassTextStyles.labelSmall.copyWith(
                        color: (isPlaying && hasMedia) ? theme.secondary : GlassColors.textMuted,
                        letterSpacing: 1.4,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (isPlaying && hasMedia) ...[
                      const SizedBox(width: 6),
                      _PulsingDot(color: theme.secondary),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  hasMedia
                      ? (controller.detectedTitle.isEmpty ? 'Unknown track' : controller.detectedTitle)
                      : 'No active audio session',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GlassTextStyles.bodyMedium.copyWith(
                    color: GlassColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (hasSessionInfo) ...[
                  const SizedBox(height: 2),
                  Text(
                    _formatSessionInfo(controller),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GlassTextStyles.bodySmall.copyWith(color: GlassColors.textMuted, fontSize: 11),
                  ),
                ] else if (hasMedia && controller.detectedArtist.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    controller.detectedArtist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GlassTextStyles.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatSessionInfo(AudioController c) {
    final parts = <String>[];
    if (c.sampleRateHz > 0) {
      final khz = c.sampleRateHz / 1000.0;
      parts.add(khz == khz.roundToDouble() ? '${khz.toInt()} kHz' : '${khz.toStringAsFixed(1)} kHz');
    }
    if (c.bitrateKbps > 0) parts.add('${c.bitrateKbps} kbps');
    if (c.audioFormat.isNotEmpty) parts.add(c.audioFormat.toUpperCase());
    if (c.detectedArtist.isNotEmpty) parts.add(c.detectedArtist);
    return parts.join(' · ');
  }
}

class _AlbumIcon extends StatelessWidget {
  final bool isPlaying;
  final ZenithThemeColors theme;
  final bool hasMedia;
  const _AlbumIcon({required this.isPlaying, required this.theme, required this.hasMedia});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38, height: 38,
      decoration: BoxDecoration(
        color: (isPlaying ? theme.secondary : theme.primary).withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: (isPlaying ? theme.secondary : theme.primary).withValues(alpha: 0.4),
          width: 0.6,
        ),
      ),
      child: Icon(
        isPlaying ? LucideIcons.radio : (hasMedia ? LucideIcons.pause : LucideIcons.music2),
        size: 16,
        color: isPlaying ? theme.secondary : theme.primary,
      ),
    );
  }
}

class _PulsingDot extends StatefulWidget {
  final Color color;
  const _PulsingDot({required this.color});
  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.3, end: 1.0).animate(_c),
      child: Container(
        width: 6, height: 6,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      ),
    );
  }
}
