import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../models/app_settings.dart';
import '../models/zenith_track.dart';
import '../services/library_service.dart';
import '../services/lyrics_service.dart';
import '../services/player_service.dart';
import '../services/spectrum_engine.dart';
import '../theme/zenith_colors.dart';
import 'glass_card.dart';
import 'spectrum_timeline.dart';

class NowPlayingPage extends StatefulWidget {
  const NowPlayingPage({
    super.key,
    required this.player,
    required this.engine,
    required this.style,
    required this.showVideo,
    required this.library,
    required this.lyricsService,
    required this.settings,
  });

  final PlayerService player;
  final SpectrumEngine engine;
  final SpectrumStyle style;
  final bool showVideo;
  final LibraryService library;
  final LyricsService lyricsService;
  final AppSettings settings;

  @override
  State<NowPlayingPage> createState() => _NowPlayingPageState();
}

class _NowPlayingPageState extends State<NowPlayingPage> {
  VideoController? _videoController;
  VoidCallback? _listener;
  String? _lyricsForPath;
  String? _lastTrackPath;
  bool _showLyrics = false;

  @override
  void initState() {
    super.initState();
    _syncVideoController();
    _lastTrackPath = widget.player.currentTrack?.filePath;
    _listener = _onPlayerChanged;
    widget.player.addListener(_listener!);
    widget.player.progressListenable.addListener(_onProgressChanged);
    widget.player.sleepTimer.addListener(_listener!);
  }

  void _onPlayerChanged() {
    final path = widget.player.currentTrack?.filePath;
    if (path != _lastTrackPath) {
      _lastTrackPath = path;
      _lyricsForPath = null;
      widget.lyricsService.clear();
      if (_showLyrics && path != null) unawaited(_loadLyricsForCurrent());
    }
    _syncVideoController();
    if (mounted) setState(() {});
  }

  void _onProgressChanged() {
    if (mounted) setState(() {});
  }

  void _syncVideoController() {
    // Create one controller lazily when this page first reaches a video. Keep
    // it while the page lives so switching audio/video does not churn native
    // textures on older media_kit_video builds.
    final needsVideo =
        widget.showVideo && widget.player.currentTrack?.kind == MediaKind.video;
    if (needsVideo && _videoController == null) {
      _videoController = VideoController(widget.player.raw);
    }
  }

  @override
  void dispose() {
    widget.player.removeListener(_listener!);
    widget.player.progressListenable.removeListener(_onProgressChanged);
    widget.player.sleepTimer.removeListener(_listener!);
    _videoController = null;
    super.dispose();
  }

  double get _progress {
    final ms = widget.player.duration.inMilliseconds;
    if (ms <= 0) return 0;
    return (widget.player.position.inMilliseconds / ms).clamp(0.0, 1.0);
  }

  void _seek(double ratio) {
    final ms = (ratio * widget.player.duration.inMilliseconds).round();
    widget.player.seek(Duration(milliseconds: ms));
  }

  Future<void> _toggleLyrics() async {
    setState(() {
      _showLyrics = !_showLyrics;
    });
    if (_showLyrics) {
      await _loadLyricsForCurrent();
    }
  }

  Future<void> _loadLyricsForCurrent() async {
    final track = widget.player.currentTrack;
    if (track == null) return;
    final path = track.filePath;
    if (_lyricsForPath == path && widget.lyricsService.current != null) return;
    _lyricsForPath = path;
    await widget.lyricsService.fetch(track.artist, track.displayTitle);
    if (mounted && widget.player.currentTrack?.filePath == path) {
      setState(() {});
    }
  }

  void _toggleBookmark() {
    final t = widget.player.currentTrack;
    if (t == null) return;
    final pos = widget.player.position;
    final existing = widget.player.bookmarkFor(t);
    if (existing > Duration.zero &&
        (existing - pos).abs() < const Duration(seconds: 2)) {
      widget.player.clearBookmark(t);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Bookmark removed')));
    } else {
      widget.player.setBookmark(t, pos);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Bookmarked at ${_fmt(pos)}')));
    }
  }

  Future<void> _resumeBookmark() async {
    final t = widget.player.currentTrack;
    if (t == null) return;
    final pos = widget.player.bookmarkFor(t);
    if (pos > Duration.zero) {
      await widget.player.seek(pos);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Resumed from ${_fmt(pos)}')));
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No bookmark for this track')),
      );
    }
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final theme = Theme.of(context);
    final track = widget.player.currentTrack;
    final showVid = widget.showVideo && track?.kind == MediaKind.video;
    final isActive = track != null;
    final isBookmark =
        isActive && widget.player.bookmarkFor(track) > Duration.zero;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(
        children: [
          const AppBackdrop(),
          SafeArea(
            child: Column(
              children: [
                _TopBar(
                  onCollapse: () => Navigator.of(context).maybePop(),
                  onStop: track == null
                      ? null
                      : () {
                          widget.player.stop();
                          Navigator.of(context).maybePop();
                        },
                  onFavorite: track == null
                      ? null
                      : () => widget.library.toggleFavorite(track),
                  onLyrics: widget.settings.showLyrics && track != null
                      ? _toggleLyrics
                      : null,
                  onBookmark: isActive ? _toggleBookmark : null,
                  onResumeBookmark: isActive && isBookmark
                      ? _resumeBookmark
                      : null,
                  isFavorite: track?.isFavorite ?? false,
                  isLyricsOpen: _showLyrics,
                  theme: theme,
                ),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      16,
                      0,
                      16,
                      24 + mq.padding.bottom,
                    ),
                    child: _showLyrics && track != null
                        ? _LyricsBlock(
                            lyricsService: widget.lyricsService,
                            track: track,
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (showVid && _videoController != null)
                                _VideoBlock(
                                  controller: _videoController!,
                                  isPlaying: widget.player.isPlaying,
                                )
                              else ...[
                                const SizedBox(height: 8),
                                Center(
                                  child: _ArtDisc(track: track, theme: theme),
                                ),
                              ],
                              const SizedBox(height: 16),
                              _TitleBlock(track: track),
                              const SizedBox(height: 18),
                              GlassCard(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  16,
                                  14,
                                  12,
                                ),
                                child: SpectrumTimeline(
                                  engine: widget.engine,
                                  progress: _progress,
                                  style: widget.style,
                                  onSeek: _seek,
                                  height: 180,
                                  activeColor: theme.colorScheme.secondary,
                                  inactiveColor: theme.colorScheme.primary,
                                  accentColor: theme.colorScheme.tertiary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              _PositionRow(
                                position: widget.player.position,
                                duration: widget.player.duration,
                              ),
                              const SizedBox(height: 18),
                              _ControlsRow(player: widget.player, theme: theme),
                              const SizedBox(height: 18),
                              _SecondaryRow(
                                player: widget.player,
                                theme: theme,
                              ),
                              if (widget.player.queue.length > 1) ...[
                                const SizedBox(height: 24),
                                _UpcomingQueue(
                                  player: widget.player,
                                  library: widget.library,
                                ),
                              ],
                              if (widget.player.lastError != null) ...[
                                const SizedBox(height: 12),
                                Text(
                                  widget.player.lastError!,
                                  style: TextStyle(
                                    color: GlassColors.accentPink.withValues(
                                      alpha: 0.85,
                                    ),
                                    fontSize: 12,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.onCollapse,
    this.onStop,
    this.onFavorite,
    this.onLyrics,
    this.onBookmark,
    this.onResumeBookmark,
    required this.isFavorite,
    required this.isLyricsOpen,
    required this.theme,
  });
  final VoidCallback onCollapse;
  final VoidCallback? onStop;
  final VoidCallback? onFavorite;
  final VoidCallback? onLyrics;
  final VoidCallback? onBookmark;
  final VoidCallback? onResumeBookmark;
  final bool isFavorite;
  final bool isLyricsOpen;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          SizedBox(
            width: 80,
            child: Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                icon: Icon(
                  LucideIcons.arrowDown,
                  color: theme.colorScheme.secondary,
                  size: 22,
                ),
                onPressed: onCollapse,
                tooltip: 'Close',
              ),
            ),
          ),
          Text(
            'NOW PLAYING',
            style: TextStyle(
              color: GlassColors.textSecondary,
              fontSize: 11,
              letterSpacing: 2.4,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(
            width: 120,
            child: Align(
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onResumeBookmark != null)
                    IconButton(
                      icon: Icon(
                        LucideIcons.bookOpen,
                        color: GlassColors.accentMint,
                        size: 18,
                      ),
                      onPressed: onResumeBookmark,
                      tooltip: 'Resume from bookmark',
                    ),
                  if (onBookmark != null)
                    IconButton(
                      icon: Icon(
                        LucideIcons.bookmark,
                        color: onResumeBookmark != null
                            ? theme.colorScheme.tertiary
                            : GlassColors.textMuted,
                        size: 18,
                      ),
                      onPressed: onBookmark,
                      tooltip: 'Bookmark position',
                    ),
                  if (onLyrics != null)
                    IconButton(
                      icon: Icon(
                        LucideIcons.mic,
                        color: isLyricsOpen
                            ? theme.colorScheme.secondary
                            : GlassColors.textMuted,
                        size: 18,
                      ),
                      onPressed: onLyrics,
                      tooltip: 'Lyrics',
                    ),
                  if (onFavorite != null)
                    IconButton(
                      icon: Icon(
                        LucideIcons.heart,
                        color: isFavorite
                            ? GlassColors.accentPink
                            : GlassColors.textMuted,
                        size: 20,
                      ),
                      onPressed: onFavorite,
                    ),
                  IconButton(
                    icon: Icon(
                      LucideIcons.stopCircle,
                      color: theme.colorScheme.tertiary,
                      size: 22,
                    ),
                    onPressed: onStop,
                    tooltip: 'Stop',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ArtDisc extends StatelessWidget {
  const _ArtDisc({required this.track, required this.theme});
  final ZenithTrack? track;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    const size = 220.0;
    final coverPath = track?.coverPath;
    // Use a 3-stop gradient through the active scheme's accent colors. For
    // the Nothing theme, this falls back to a solid card color.
    final grad = LinearGradient(
      colors: [
        theme.colorScheme.primary.withValues(alpha: 0.55),
        theme.scaffoldBackgroundColor,
        theme.colorScheme.secondary.withValues(alpha: 0.40),
      ],
      stops: const [0.0, 0.72, 1.0],
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: grad,
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.primary.withValues(alpha: 0.25),
            blurRadius: 36,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (coverPath != null && coverPath.isNotEmpty)
            ClipOval(
              child: Image.file(
                File(coverPath),
                width: size - 24,
                height: size - 24,
                fit: BoxFit.cover,
                errorBuilder: (_, e, s) => _initials(size),
              ),
            )
          else
            _initials(size),
          if (track?.kind == MediaKind.video)
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                  child: const Text(
                    'VIDEO',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 10,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _initials(double size) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: size - 24,
          height: size - 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.04),
          ),
        ),
        Text(
          track?.initials ?? 'ZX',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 72,
            letterSpacing: -2,
          ),
        ),
      ],
    );
  }
}

class _VideoBlock extends StatelessWidget {
  const _VideoBlock({required this.controller, required this.isPlaying});
  final VideoController controller;
  final bool isPlaying;
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 16 / 9,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: ColoredBox(
        color: Colors.black,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Video(controller: controller, fit: BoxFit.contain),
            if (!isPlaying)
              Container(
                color: Colors.black.withValues(alpha: 0.3),
                child: const Center(
                  child: Icon(
                    LucideIcons.play,
                    size: 60,
                    color: Colors.white70,
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _TitleBlock extends StatelessWidget {
  const _TitleBlock({required this.track});
  final ZenithTrack? track;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        track?.displayTitle ?? 'No track loaded',
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      const SizedBox(height: 4),
      Text(
        track?.displaySubtitle ?? '—',
        textAlign: TextAlign.center,
        style: TextStyle(color: GlassColors.textSecondary, fontSize: 14),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ],
  );
}

class _PositionRow extends StatelessWidget {
  const _PositionRow({required this.position, required this.duration});
  final Duration position, duration;
  String _f(Duration d) {
    final s = d < Duration.zero ? Duration.zero : d;
    final h = s.inHours;
    final m = s.inMinutes.remainder(60).toString().padLeft(2, '0');
    final sec = s.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$sec' : '$m:$sec';
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          _f(position),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        Text(
          _f(duration),
          style: TextStyle(
            color: GlassColors.textMuted,
            fontSize: 13,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

class _ControlsRow extends StatelessWidget {
  const _ControlsRow({required this.player, required this.theme});
  final PlayerService player;
  final ThemeData theme;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      _CtrlBtn(
        icon: LucideIcons.skipBack,
        onPressed: player.queue.isEmpty
            ? null
            : () {
                HapticFeedback.selectionClick();
                player.skipPrevious();
              },
        theme: theme,
      ),
      const SizedBox(width: 18),
      GestureDetector(
        onTap: () {
          HapticFeedback.mediumImpact();
          player.togglePlay();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: theme.colorScheme.primary,
            boxShadow: [
              BoxShadow(
                color: theme.colorScheme.primary.withValues(alpha: 0.45),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (c, a) => ScaleTransition(
                scale: a,
                child: FadeTransition(opacity: a, child: c),
              ),
              child: player.isBuffering
                  ? const SizedBox(
                      key: ValueKey('buf'),
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Icon(
                      key: ValueKey(player.isPlaying ? 'pause' : 'play'),
                      player.isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 34,
                    ),
            ),
          ),
        ),
      ),
      const SizedBox(width: 18),
      _CtrlBtn(
        icon: LucideIcons.skipForward,
        onPressed: player.queue.isEmpty
            ? null
            : () {
                HapticFeedback.selectionClick();
                player.skipNext();
              },
        theme: theme,
      ),
    ],
  );
}

class _CtrlBtn extends StatelessWidget {
  const _CtrlBtn({required this.icon, this.onPressed, required this.theme});
  final IconData icon;
  final VoidCallback? onPressed;
  final ThemeData theme;
  @override
  Widget build(BuildContext context) => Container(
    width: 56,
    height: 56,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: GlassColors.glassWhite,
      border: Border.all(color: GlassColors.glassBorder, width: 0.5),
    ),
    child: IconButton(
      icon: Icon(
        icon,
        color: onPressed != null
            ? theme.colorScheme.secondary
            : GlassColors.textMuted,
        size: 28,
      ),
      onPressed: onPressed,
    ),
  );
}

class _SecondaryRow extends StatelessWidget {
  const _SecondaryRow({required this.player, required this.theme});
  final PlayerService player;
  final ThemeData theme;
  @override
  Widget build(BuildContext context) {
    final isSleeping = player.sleepTimer.isActive;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          icon: Icon(
            LucideIcons.shuffle,
            color: player.shuffleEnabled
                ? theme.colorScheme.secondary
                : GlassColors.textMuted,
            size: 20,
          ),
          onPressed: () {
            HapticFeedback.selectionClick();
            player.setShuffleEnabled(!player.shuffleEnabled);
          },
        ),
        const SizedBox(width: 12),
        IconButton(
          icon: Icon(
            player.loopMode == LoopModeOption.one
                ? LucideIcons.repeat1
                : LucideIcons.repeat,
            color: player.loopMode != LoopModeOption.off
                ? theme.colorScheme.secondary
                : GlassColors.textMuted,
            size: 20,
          ),
          onPressed: () {
            HapticFeedback.selectionClick();
            player.cycleLoopMode();
          },
        ),
        const SizedBox(width: 12),
        if (isSleeping) ...[
          Icon(LucideIcons.moon, color: theme.colorScheme.tertiary, size: 16),
          const SizedBox(width: 4),
          Text(
            player.sleepTimer.formatRemaining(),
            style: TextStyle(
              color: theme.colorScheme.tertiary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 12),
        ],
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: GlassColors.glassWhite,
            border: Border.all(color: GlassColors.glassBorder, width: 0.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.listMusic,
                color: theme.colorScheme.secondary,
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                '${player.index + 1} / ${player.queue.length}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _UpcomingQueue extends StatelessWidget {
  const _UpcomingQueue({required this.player, required this.library});
  final PlayerService player;
  final LibraryService library;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final queue = player.queue;
    final currentIdx = player.index;
    final upcoming = <ZenithTrack>[];
    for (int i = currentIdx + 1; i < queue.length; i++) {
      upcoming.add(queue[i]);
    }
    if (upcoming.isEmpty) return const SizedBox.shrink();

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.listMusic,
                size: 16,
                color: theme.colorScheme.secondary,
              ),
              const SizedBox(width: 8),
              Text(
                'UP NEXT',
                style: TextStyle(
                  color: theme.colorScheme.secondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < upcoming.length.clamp(0, 8); i++) ...[
            _QueueRow(
              track: upcoming[i],
              index: i + 1,
              theme: theme,
              onTap: () {
                HapticFeedback.selectionClick();
                final idx = queue.indexOf(upcoming[i]);
                if (idx >= 0) player.playTrackAt(idx);
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _QueueRow extends StatelessWidget {
  const _QueueRow({
    required this.track,
    required this.index,
    required this.theme,
    required this.onTap,
  });
  final ZenithTrack track;
  final int index;
  final ThemeData theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '$index',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: GlassColors.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      track.displayTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      track.artist ?? '',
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
              if (track.duration != null)
                Text(
                  _fmt(track.duration!),
                  style: TextStyle(
                    color: GlassColors.textMuted,
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

class _LyricsBlock extends StatelessWidget {
  const _LyricsBlock({required this.lyricsService, required this.track});
  final LyricsService lyricsService;
  final ZenithTrack track;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = lyricsService.current;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  LucideIcons.mic,
                  color: theme.colorScheme.secondary,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  'LYRICS',
                  style: TextStyle(
                    color: theme.colorScheme.secondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                  ),
                ),
                const Spacer(),
                if (lyricsService.isLoading)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              track.displayTitle,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              track.artist ?? 'Unknown artist',
              style: TextStyle(color: GlassColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            if (current == null && lyricsService.isLoading)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: Text(
                    'Looking up lyrics…',
                    style: TextStyle(color: GlassColors.textSecondary),
                  ),
                ),
              )
            else if (current == null || current.error != null)
              _NoLyrics(message: current?.error ?? 'No lyrics loaded yet.')
            else
              Text(
                current.text!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  height: 1.6,
                  fontWeight: FontWeight.w500,
                ),
              ),
            const SizedBox(height: 10),
            if (current?.source != null)
              Text(
                'Source: ${current!.source}',
                style: TextStyle(color: GlassColors.textMuted, fontSize: 11),
              ),
          ],
        ),
      ),
    );
  }
}

class _NoLyrics extends StatelessWidget {
  const _NoLyrics({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      children: [
        Icon(LucideIcons.micOff, size: 36, color: GlassColors.textMuted),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: GlassColors.textSecondary, fontSize: 13),
        ),
      ],
    ),
  );
}
