import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../services/library_service.dart';
import '../services/player_service.dart';
import '../theme/zenith_colors.dart';
import 'glass_card.dart';
import 'track_tile.dart';

class FoldersPage extends StatelessWidget {
  const FoldersPage({super.key, required this.player, required this.library});

  final PlayerService player;
  final LibraryService library;

  @override
  Widget build(BuildContext context) {
    final folders = library.folders;

    if (folders.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.folderOpen,
              size: 56,
              color: Colors.white.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            Text(
              'No folders yet',
              style: TextStyle(color: GlassColors.textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 8),
            Text(
              'Add music to see it organized by folder.',
              style: TextStyle(color: GlassColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 160),
      itemCount: folders.length,
      itemBuilder: (context, index) {
        final folder = folders[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GlassCard.tap(
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FolderDetailPage(
                    folder: folder,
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
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                  child: const Icon(
                    LucideIcons.folderOpen,
                    color: Colors.white70,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        folder.displayName,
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
                        '${folder.count} tracks',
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

class FolderDetailPage extends StatelessWidget {
  const FolderDetailPage({
    super.key,
    required this.folder,
    required this.player,
    required this.library,
  });

  final FolderInfo folder;
  final PlayerService player;
  final LibraryService library;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          folder.displayName,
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
      body: ListView.builder(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 160),
        itemCount: folder.tracks.length,
        itemBuilder: (context, index) {
          final track = folder.tracks[index];
          final isActive = player.currentTrack?.filePath == track.filePath;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TrackTile(
              track: track,
              isActive: isActive,
              isPlaying: isActive && player.isPlaying,
              onTap: () {
                HapticFeedback.selectionClick();
                player.setQueueAndPlay(folder.tracks, startIndex: index);
              },
              onFavorite: () => library.toggleFavorite(track),
            ),
          );
        },
      ),
    );
  }
}
