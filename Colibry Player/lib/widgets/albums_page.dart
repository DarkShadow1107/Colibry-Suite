import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../services/library_service.dart';
import '../services/player_service.dart';
import '../theme/zenith_colors.dart';
import 'glass_card.dart';
import 'track_tile.dart';

class AlbumsPage extends StatelessWidget {
  const AlbumsPage({super.key, required this.player, required this.library});

  final PlayerService player;
  final LibraryService library;

  @override
  Widget build(BuildContext context) {
    final albums = library.albums;
    final theme = Theme.of(context);

    if (albums.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.disc,
              size: 56,
              color: Colors.white.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            Text(
              'No albums found',
              style: TextStyle(color: GlassColors.textSecondary, fontSize: 14),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 160),
      itemCount: albums.length,
      itemBuilder: (context, index) {
        final album = albums[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard.tap(
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AlbumDetailPage(
                    album: album,
                    player: player,
                    library: library,
                  ),
                ),
              );
            },
            radius: 12,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                _AlbumCover(album: album, theme: theme),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        album.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${album.artist ?? "Unknown"}  •  ${album.count} tracks',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: GlassColors.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  LucideIcons.chevronDown,
                  color: Colors.white38,
                  size: 18,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AlbumCover extends StatelessWidget {
  const _AlbumCover({required this.album, required this.theme});
  final AlbumInfo album;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final coverPath = album.coverPath;
    if (coverPath != null && File(coverPath).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.file(
          File(coverPath),
          width: 56,
          height: 56,
          fit: BoxFit.cover,
          errorBuilder: (_, e, s) => _fallback(theme),
        ),
      );
    }
    return _fallback(theme);
  }

  Widget _fallback(ThemeData theme) => Container(
    width: 56,
    height: 56,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      color: theme.colorScheme.primary.withValues(alpha: 0.15),
    ),
    child: Center(
      child: Icon(
        LucideIcons.disc,
        size: 28,
        color: theme.colorScheme.secondary,
      ),
    ),
  );
}

class AlbumDetailPage extends StatelessWidget {
  const AlbumDetailPage({
    super.key,
    required this.album,
    required this.player,
    required this.library,
  });
  final AlbumInfo album;
  final PlayerService player;
  final LibraryService library;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          album.name,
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
        actions: [
          IconButton(
            icon: Icon(
              LucideIcons.play,
              color: theme.colorScheme.secondary,
              size: 22,
            ),
            onPressed: () {
              if (album.tracks.isNotEmpty)
                player.setQueueAndPlay(album.tracks, startIndex: 0);
            },
            tooltip: 'Play all',
          ),
        ],
      ),
      body: ListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 160),
        itemCount: album.tracks.length,
        itemBuilder: (context, index) {
          final track = album.tracks[index];
          final isActive = player.currentTrack?.filePath == track.filePath;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TrackTile(
              track: track,
              isActive: isActive,
              isPlaying: isActive && player.isPlaying,
              onTap: () {
                HapticFeedback.selectionClick();
                player.setQueueAndPlay(album.tracks, startIndex: index);
              },
              onFavorite: () => library.toggleFavorite(track),
            ),
          );
        },
      ),
    );
  }
}
