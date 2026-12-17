import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../services/library_service.dart';
import '../services/player_service.dart';
import '../services/playlist_service.dart';
import '../theme/zenith_colors.dart';
import 'glass_card.dart';
import 'track_tile.dart';

class PlaylistsPage extends StatelessWidget {
  const PlaylistsPage({
    super.key,
    required this.player,
    required this.library,
    required this.playlists,
  });

  final PlayerService player;
  final LibraryService library;
  final PlaylistService playlists;

  @override
  Widget build(BuildContext context) {
    final all = playlists.playlists;
    final theme = Theme.of(context);

    if (all.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.listMusic,
              size: 56,
              color: Colors.white.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            Text(
              'No playlists yet',
              style: TextStyle(color: GlassColors.textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 8),
            Text(
              'Create a playlist to organize your music.',
              style: TextStyle(color: GlassColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 160),
      itemCount: all.length,
      itemBuilder: (context, index) {
        final pl = all[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard.tap(
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PlaylistDetailPage(
                    playlist: pl,
                    playlistIndex: index,
                    player: player,
                    library: library,
                    service: playlists,
                  ),
                ),
              );
            },
            radius: 12,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: theme.colorScheme.primary.withValues(alpha: 0.15),
                  ),
                  child: Center(
                    child: Icon(
                      LucideIcons.listMusic,
                      size: 28,
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pl.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${pl.count} tracks',
                        style: TextStyle(
                          color: GlassColors.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    LucideIcons.x,
                    color: Colors.white38,
                    size: 18,
                  ),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    playlists.delete(index);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class PlaylistDetailPage extends StatelessWidget {
  const PlaylistDetailPage({
    super.key,
    required this.playlist,
    required this.playlistIndex,
    required this.player,
    required this.library,
    required this.service,
  });

  final Playlist playlist;
  final int playlistIndex;
  final PlayerService player;
  final LibraryService library;
  final PlaylistService service;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tracks = playlist.trackPaths
        .map((p) => library.tracks.where((t) => t.filePath == p))
        .expand((t) => t)
        .toList();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          playlist.name,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: tracks.isEmpty
          ? Center(
              child: Text(
                'No tracks in this playlist.',
                style: TextStyle(color: GlassColors.textSecondary),
              ),
            )
          : ListView.builder(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 160),
              itemCount: tracks.length,
              itemBuilder: (context, index) {
                final track = tracks[index];
                final isActive =
                    player.currentTrack?.filePath == track.filePath;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TrackTile(
                    track: track,
                    isActive: isActive,
                    isPlaying: isActive && player.isPlaying,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      player.setQueueAndPlay(tracks, startIndex: index);
                    },
                    onFavorite: () => library.toggleFavorite(track),
                    onRemove: () {
                      HapticFeedback.lightImpact();
                      service.removeTrackFromPlaylist(
                        playlistIndex,
                        track.filePath,
                      );
                    },
                  ),
                );
              },
            ),
    );
  }
}
