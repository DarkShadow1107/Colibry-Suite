import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../services/library_service.dart';
import '../services/play_stats_service.dart';
import '../services/player_service.dart';
import '../theme/zenith_colors.dart';
import 'glass_card.dart';
import 'track_tile.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.player,
    required this.library,
    required this.stats,
  });

  final PlayerService player;
  final LibraryService library;
  final PlayStatsService stats;

  @override
  Widget build(BuildContext context) {
    final favorites = library.favorites;
    final mostPlayed = stats.mostPlayed.take(5).toList();
    final totalMinutes = stats.totalListeningTime.inMinutes;
    final totalPlays = stats.totalPlayCount;
    final recent = stats.recentlyPlayed.take(5).toList();
    final hasContent =
        favorites.isNotEmpty || mostPlayed.isNotEmpty || recent.isNotEmpty;

    if (!hasContent) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.heart,
              size: 56,
              color: Colors.white.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            Text(
              'No favorites yet',
              style: TextStyle(color: GlassColors.textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap the heart on any track to add it here.',
              style: TextStyle(color: GlassColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 160),
      children: [
        _StatsCard(
          title: 'Listening stats',
          stats: [
            _StatItem(
              icon: LucideIcons.clock,
              label: 'Total time',
              value: _formatMinutes(totalMinutes),
            ),
            _StatItem(
              icon: LucideIcons.play,
              label: 'Plays',
              value: '$totalPlays',
            ),
            _StatItem(
              icon: LucideIcons.heart,
              label: 'Favorites',
              value: '${favorites.length}',
            ),
          ],
        ),
        if (mostPlayed.isNotEmpty) ...[
          const SizedBox(height: 16),
          _SectionHeader(icon: LucideIcons.trendingUp, title: 'MOST PLAYED'),
          const SizedBox(height: 8),
          for (final s in mostPlayed)
            _StatTrackRow(
              stat: s,
              library: library,
              onTap: () => _playFromStat(context, s.filePath),
            ),
        ],
        if (recent.isNotEmpty) ...[
          const SizedBox(height: 20),
          _SectionHeader(icon: LucideIcons.history, title: 'RECENTLY PLAYED'),
          const SizedBox(height: 8),
          for (final s in recent)
            _StatTrackRow(
              stat: s,
              library: library,
              onTap: () => _playFromStat(context, s.filePath),
            ),
        ],
        if (favorites.isNotEmpty) ...[
          const SizedBox(height: 20),
          _SectionHeader(icon: LucideIcons.heart, title: 'FAVORITES'),
          const SizedBox(height: 8),
          for (int i = 0; i < favorites.length.clamp(0, 8); i++) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TrackTile(
                track: favorites[i],
                isActive:
                    player.currentTrack?.filePath == favorites[i].filePath,
                isPlaying:
                    player.currentTrack?.filePath == favorites[i].filePath &&
                    player.isPlaying,
                onTap: () {
                  HapticFeedback.selectionClick();
                  final libIdx = library.tracks.indexOf(favorites[i]);
                  if (libIdx < 0) return;
                  player.setQueueAndPlay(
                    library.tracks,
                    startIndex: libIdx,
                    followsLibrary: true,
                  );
                },
                onFavorite: () => library.toggleFavorite(favorites[i]),
              ),
            ),
          ],
        ],
      ],
    );
  }

  void _playFromStat(BuildContext context, String filePath) {
    final t = library.tracks.where((t) => t.filePath == filePath).firstOrNull;
    if (t == null) return;
    HapticFeedback.selectionClick();
    final libIdx = library.tracks.indexOf(t);
    if (libIdx < 0) return;
    player.setQueueAndPlay(
      library.tracks,
      startIndex: libIdx,
      followsLibrary: true,
    );
  }

  String _formatMinutes(int m) {
    if (m < 60) return '${m}m';
    final h = m ~/ 60;
    final mm = m % 60;
    if (h < 24) return mm == 0 ? '${h}h' : '${h}h ${mm}m';
    final d = h ~/ 24;
    final hh = h % 24;
    return hh == 0 ? '${d}d' : '${d}d ${hh}h';
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.title, required this.stats});
  final String title;
  final List<_StatItem> stats;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              color: theme.colorScheme.secondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (int i = 0; i < stats.length; i++) ...[
                Expanded(child: _StatCell(item: stats[i])),
                if (i < stats.length - 1)
                  Container(
                    width: 1,
                    height: 36,
                    color: GlassColors.glassBorder,
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _StatItem {
  final IconData icon;
  final String label;
  final String value;
  const _StatItem({
    required this.icon,
    required this.label,
    required this.value,
  });
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.item});
  final _StatItem item;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Icon(item.icon, color: theme.colorScheme.secondary, size: 18),
        const SizedBox(height: 6),
        Text(
          item.value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          item.label,
          style: TextStyle(color: GlassColors.textSecondary, fontSize: 11),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.icon, required this.title});
  final IconData icon;
  final String title;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.secondary),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            color: theme.colorScheme.secondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }
}

class _StatTrackRow extends StatelessWidget {
  const _StatTrackRow({
    required this.stat,
    required this.library,
    required this.onTap,
  });
  final PlayStat stat;
  final LibraryService library;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final track = library.tracks
        .where((t) => t.filePath == stat.filePath)
        .firstOrNull;
    if (track == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: GlassCard(
          padding: const EdgeInsets.all(12),
          radius: 12,
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: GlassColors.glassWhite,
                ),
                child: Icon(
                  LucideIcons.music,
                  size: 18,
                  color: GlassColors.textMuted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stat.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (stat.artist != null)
                      Text(
                        stat.artist!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: GlassColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                '${stat.playCount}×',
                style: TextStyle(
                  color: theme.colorScheme.secondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TrackTile(
        track: track,
        isActive: false,
        isPlaying: false,
        onTap: onTap,
        onFavorite: () => library.toggleFavorite(track),
      ),
    );
  }
}
