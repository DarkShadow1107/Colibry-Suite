import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../models/app_settings.dart';
import '../models/zenith_track.dart';
import '../services/player_service.dart';
import '../services/spectrum_engine.dart';
import '../theme/zenith_colors.dart';
import 'glass_card.dart';
import 'spectrum_timeline.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({
    super.key,
    required this.player,
    required this.engine,
    required this.theme,
    required this.onExpand,
  });

  final PlayerService player;
  final SpectrumEngine engine;
  final ZenithThemeColors theme;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PlaybackProgress>(
      valueListenable: player.progressListenable,
      builder: (context, playback, _) {
        final track = player.currentTrack;
        if (track == null) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: GlassCard.tap(
            onTap: () {
              HapticFeedback.selectionClick();
              onExpand();
            },
            radius: 20,
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    _MiniThumbnail(
                      track: track,
                      isPlaying: playback.isPlaying,
                      theme: theme,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            track.displayTitle,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            track.displaySubtitle,
                            style: TextStyle(
                              color: GlassColors.textSecondary,
                              fontSize: 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    _MiniControl(
                      icon: LucideIcons.skipBack,
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        player.skipPrevious();
                      },
                    ),
                    const SizedBox(width: 4),
                    _MiniControl(
                      icon: playback.isPlaying
                          ? LucideIcons.pause
                          : LucideIcons.play,
                      isPrimary: true,
                      color: theme.primary,
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        player.togglePlay();
                      },
                    ),
                    const SizedBox(width: 4),
                    _MiniControl(
                      icon: LucideIcons.skipForward,
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        player.skipNext();
                      },
                    ),
                  ],
                ),
                SizedBox(
                  height: 42,
                  child: SpectrumTimeline(
                    engine: engine,
                    progress: playback.fraction,
                    style: SpectrumStyle.bars,
                    onSeek: (ratio) => player.seek(
                      Duration(
                        milliseconds: (ratio * playback.duration.inMilliseconds)
                            .round(),
                      ),
                    ),
                    height: 34,
                    compact: true,
                    activeColor: theme.secondary,
                    inactiveColor: theme.primary,
                    accentColor: theme.tertiary,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MiniThumbnail extends StatelessWidget {
  const _MiniThumbnail({
    required this.track,
    required this.isPlaying,
    required this.theme,
  });

  final ZenithTrack track;
  final bool isPlaying;
  final ZenithThemeColors theme;

  @override
  Widget build(BuildContext context) {
    final isVideo = track.kind == MediaKind.video;
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.primary.withValues(alpha: 0.5),
            theme.backgroundCard,
            theme.secondary.withValues(alpha: 0.4),
          ],
          stops: const [0.0, 0.7, 1.0],
        ),
      ),
      child: Center(
        child: track.coverPath != null && track.coverPath!.isNotEmpty
            ? ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  File(track.coverPath!),
                  width: 44,
                  height: 44,
                  fit: BoxFit.cover,
                  cacheWidth: 88,
                  cacheHeight: 88,
                  errorBuilder: (_, _, _) => _icon(isVideo),
                ),
              )
            : _icon(isVideo),
      ),
    );
  }

  Widget _icon(bool isVideo) => Icon(
    isVideo
        ? LucideIcons.video
        : (isPlaying ? LucideIcons.equal : LucideIcons.music),
    color: Colors.white,
    size: 20,
  );
}

class _MiniControl extends StatelessWidget {
  const _MiniControl({
    required this.icon,
    required this.onPressed,
    this.isPrimary = false,
    this.color,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final bool isPrimary;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? GlassColors.glassWhiteSelected;
    return Material(
      color: Colors.transparent,
      child: InkResponse(
        onTap: onPressed,
        radius: isPrimary ? 26 : 22,
        child: Container(
          width: isPrimary ? 44 : 40,
          height: isPrimary ? 44 : 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isPrimary ? c : GlassColors.glassWhite,
            border: Border.all(
              color: isPrimary
                  ? c.withValues(alpha: 0.3)
                  : GlassColors.glassBorder,
              width: isPrimary ? 0 : 0.5,
            ),
          ),
          child: Icon(
            icon,
            color: isPrimary ? Colors.white : GlassColors.textSecondary,
            size: isPrimary ? 24 : 20,
          ),
        ),
      ),
    );
  }
}
