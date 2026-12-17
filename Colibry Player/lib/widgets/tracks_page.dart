import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../services/library_service.dart';
import '../services/player_service.dart';
import '../theme/zenith_colors.dart';
import 'track_tile.dart';

class TracksPage extends StatelessWidget {
  const TracksPage({
    super.key,
    required this.player,
    required this.library,
    this.search = '',
    this.onSearchChanged,
  });

  final PlayerService player;
  final LibraryService library;
  final String search;
  final ValueChanged<String>? onSearchChanged;

  @override
  Widget build(BuildContext context) {
    final tracks = library.visibleTracks;

    if (tracks.isEmpty && library.tracks.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.music,
              size: 56,
              color: Colors.white.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            Text(
              'No tracks yet',
              style: TextStyle(color: GlassColors.textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 8),
            Text(
              'Add music to get started.',
              style: TextStyle(color: GlassColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 160),
      itemCount: tracks.length,
      itemBuilder: (context, index) {
        final track = tracks[index];
        final isActive = player.currentTrack?.filePath == track.filePath;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TrackTile(
            track: track,
            isActive: isActive,
            isPlaying: isActive && player.isPlaying,
            onTap: () {
              HapticFeedback.selectionClick();
              final libIdx = library.tracks.indexOf(track);
              if (libIdx < 0) return;
              player.setQueueAndPlay(
                library.tracks,
                startIndex: libIdx,
                followsLibrary: true,
              );
            },
            onFavorite: () => library.toggleFavorite(track),
            onRemove: () {
              HapticFeedback.lightImpact();
              final libIdx = library.tracks.indexOf(track);
              if (libIdx < 0) return;
              final wasActive = libIdx == player.index;
              library.removeAt(libIdx);
              if (wasActive && library.tracks.isEmpty) player.stop();
            },
          ),
        );
      },
    );
  }
}
