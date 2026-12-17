import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../models/zenith_track.dart';
import '../theme/zenith_colors.dart';
import 'glass_card.dart';

class TrackTile extends StatelessWidget {
  const TrackTile({
    super.key,
    required this.track,
    required this.isActive,
    required this.isPlaying,
    required this.onTap,
    required this.onFavorite,
    this.onRemove,
    this.onAddToPlaylist,
    this.showArtist = true,
    this.coverPath,
  });

  final ZenithTrack track;
  final bool isActive;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback onFavorite;
  final VoidCallback? onRemove;
  final VoidCallback? onAddToPlaylist;
  final bool showArtist;
  final String? coverPath;

  @override
  Widget build(BuildContext context) {
    final cover = coverPath ?? track.coverPath;
    return GlassCard.tap(
      onTap: onTap,
      radius: 12,
      padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
      child: Row(
        children: [
          _CoverArt(coverPath: cover, isVideo: track.kind == MediaKind.video),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  track.displayTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isActive ? Colors.white : GlassColors.textSecondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  showArtist ? track.displaySubtitle : (track.artist ?? ''),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: GlassColors.textMuted,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Text(
              track.duration != null ? _fmt(track.duration!) : '--:--',
              style: TextStyle(
                color: GlassColors.textMuted,
                fontSize: 12,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              track.isFavorite ? LucideIcons.heart : LucideIcons.heart,
              color: track.isFavorite
                  ? GlassColors.accentPink
                  : GlassColors.textMuted,
              size: 18,
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              onFavorite();
            },
          ),
          if (onAddToPlaylist != null)
            IconButton(
              icon: const Icon(
                LucideIcons.plus,
                color: Colors.white54,
                size: 18,
              ),
              onPressed: onAddToPlaylist,
            ),
          if (onRemove != null)
            IconButton(
              icon: const Icon(LucideIcons.x, color: Colors.white38, size: 18),
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (h > 0) return '$h:$m:$s';
    return '$m:$s';
  }
}

class _CoverArt extends StatelessWidget {
  const _CoverArt({required this.coverPath, required this.isVideo});
  final String? coverPath;
  final bool isVideo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: GlassColors.glassWhite,
      ),
      clipBehavior: Clip.antiAlias,
      child: coverPath != null && coverPath!.isNotEmpty
          ? Image.file(
              File(coverPath!),
              fit: BoxFit.cover,
              // Avoid re-decoding the JPEG on every rebuild by caching the
              // image in the framework's ImageCache (which is bounded).
              cacheWidth: 96,
              cacheHeight: 96,
              errorBuilder: (_, e, s) => _fallbackIcon(isVideo, theme),
            )
          : _fallbackIcon(isVideo, theme),
    );
  }

  Widget _fallbackIcon(bool isVideo, ThemeData theme) {
    return Center(
      child: Icon(
        isVideo ? LucideIcons.video : LucideIcons.music,
        color: theme.colorScheme.secondary,
        size: 22,
      ),
    );
  }
}
