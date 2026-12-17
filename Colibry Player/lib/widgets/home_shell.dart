import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:media_kit/media_kit.dart';

import '../models/zenith_track.dart';
import '../services/cover_art_cache.dart';
import '../services/library_service.dart';
import '../services/lyrics_service.dart';
import '../services/player_service.dart';
import '../services/playlist_service.dart';
import '../services/play_stats_service.dart';
import '../services/settings_service.dart';
import '../services/spectrum_engine.dart';
import '../theme/zenith_colors.dart';
import 'albums_page.dart';
import 'artists_page.dart';
import 'folders_page.dart';
import 'glass_card.dart';
import 'home_page.dart';
import 'mini_player.dart';
import 'now_playing_page.dart';
import 'playlists_page.dart';
import 'settings_sheet.dart';
import 'tracks_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.player,
    required this.library,
    required this.playlists,
    required this.settings,
    required this.engine,
    required this.statsService,
    required this.lyricsService,
    required this.coverCache,
  });

  final PlayerService player;
  final LibraryService library;
  final PlaylistService playlists;
  final SettingsService settings;
  final SpectrumEngine engine;
  final PlayStatsService statsService;
  final LyricsService lyricsService;
  final CoverArtCache coverCache;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  bool _isLoading = false;
  int _tabIndex = 2;
  int _themeIndex = 0;
  final _searchController = TextEditingController();
  final List<VoidCallback> _disposers = <VoidCallback>[];

  static const _tabs = [
    'Home',
    'Albums',
    'Tracks',
    'Artists',
    'Playlists',
    'Folders',
  ];
  static const _tabIcons = [
    LucideIcons.heart,
    LucideIcons.disc,
    LucideIcons.music,
    LucideIcons.mic,
    LucideIcons.listMusic,
    LucideIcons.folderOpen,
  ];

  @override
  void initState() {
    super.initState();
    _themeIndex = widget.settings.settings.themeIndex.clamp(
      0,
      ZenithThemeColors.builtIn.length - 1,
    );
    final s = widget.settings.settings;
    widget.engine.barCount = s.spectrumBars;
    widget.engine.style = s.spectrumStyle;
    widget.engine.smoothing = s.spectrumSmoothing;
    widget.engine.sensitivity = s.spectrumSensitivity;

    void onPlayerChange() {
      if (!mounted) return;
      widget.engine.setActive(
        widget.player.isPlaying,
        seedKey: widget.player.currentTrack?.filePath ?? 'idle',
        audioBitrate: widget.player.audioBitrate,
      );
      widget.engine.setPosition(widget.player.position);
      setState(() {});
    }

    void onPlayerProgress() {
      widget.engine.setPosition(
        widget.player.progressListenable.value.position,
      );
    }

    void onLibraryChange() {
      unawaited(widget.player.reconcileLibrary(widget.library.tracks));
      if (!mounted) return;
      setState(() {});
    }

    void onPlaylistChange() {
      if (mounted) setState(() {});
    }

    void onSettingsChange() {
      if (!mounted) return;
      final s = widget.settings.settings;
      widget.engine.barCount = s.spectrumBars;
      widget.engine.style = s.spectrumStyle;
      widget.engine.smoothing = s.spectrumSmoothing;
      widget.engine.sensitivity = s.spectrumSensitivity;
      // Re-apply audio effects to the player if the settings changed.
      widget.player.applyAudioEffects(s);
      setState(() {});
    }

    widget.player.addListener(onPlayerChange);
    widget.player.progressListenable.addListener(onPlayerProgress);
    widget.library.addListener(onLibraryChange);
    widget.playlists.addListener(onPlaylistChange);
    widget.settings.addListener(onSettingsChange);
    _disposers.addAll([
      () => widget.player.removeListener(onPlayerChange),
      () => widget.player.progressListenable.removeListener(onPlayerProgress),
      () => widget.library.removeListener(onLibraryChange),
      () => widget.playlists.removeListener(onPlaylistChange),
      () => widget.settings.removeListener(onSettingsChange),
    ]);

    WidgetsBinding.instance.addPostFrameCallback((_) => onPlayerChange());
  }

  @override
  void dispose() {
    widget.library.cancelMetadataRefresh();
    _searchController.dispose();
    for (final d in _disposers) {
      d();
    }
    super.dispose();
  }

  Future<void> _pickMediaFiles() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: _allowedExtensions(),
      );
      if (result == null || result.files.isEmpty) return;
      final tracks = result.files
          .where((f) => f.path != null)
          .map(_buildTrack)
          .whereType<ZenithTrack>()
          .toList();
      if (tracks.isEmpty) return;
      final wasEmpty = widget.player.queue.isEmpty;
      final prev = widget.library.tracks.length;
      await widget.library.addTracks(tracks);
      await widget.library.refreshMetadata();
      final n = widget.library.tracks.length;
      final startIdx = wasEmpty
          ? prev.clamp(0, n - 1)
          : widget.player.index.clamp(0, n - 1);
      await widget.player.setQueueAndPlay(
        widget.library.tracks,
        startIndex: startIdx,
        autoPlaySimilar: widget.settings.settings.autoPlaySimilar,
        followsLibrary: true,
      );
    } catch (error) {
      _msg('Could not load media files: $error');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickFolder() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      final path = await FilePicker.platform.getDirectoryPath();
      if (path == null) return;
      final dir = Directory(path);
      if (!await dir.exists()) return;
      final files = await _listMedia(dir);
      if (files.isEmpty) {
        _msg('No supported media files found.');
        return;
      }
      final tracks = files
          .map(_trackFromFile)
          .whereType<ZenithTrack>()
          .toList();
      final wasEmpty = widget.player.queue.isEmpty;
      final prev = widget.library.tracks.length;
      await widget.library.addTracks(tracks);
      await widget.library.refreshMetadata();
      final n = widget.library.tracks.length;
      final startIdx = wasEmpty
          ? prev.clamp(0, n - 1)
          : widget.player.index.clamp(0, n - 1);
      await widget.player.setQueueAndPlay(
        widget.library.tracks,
        startIndex: startIdx,
        autoPlaySimilar: widget.settings.settings.autoPlaySimilar,
        followsLibrary: true,
      );
    } catch (error) {
      _msg('Could not load folder: $error');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<List<File>> _listMedia(Directory dir) async {
    final r = <File>[];
    final allowed = _allowedExtensions().toSet();
    try {
      await for (final e in dir.list(recursive: true, followLinks: false)) {
        if (r.length >= 10000) break;
        if (e is File &&
            allowed.contains(e.path.split('.').last.toLowerCase())) {
          r.add(e);
        }
      }
    } catch (_) {}
    return r;
  }

  ZenithTrack? _buildTrack(PlatformFile f) {
    final p = f.path;
    if (p == null) return null;
    final ext = p.contains('.') ? p.substring(p.lastIndexOf('.') + 1) : '';
    return ZenithTrack(
      filePath: p,
      title: f.name.replaceAll('.$ext', ''),
      kind: ZenithTrack.detectKindFromExtension(ext),
    );
  }

  ZenithTrack? _trackFromFile(File f) {
    final p = f.path;
    final ext = p.contains('.') ? p.substring(p.lastIndexOf('.') + 1) : '';
    final name = p.split(Platform.pathSeparator).last;
    return ZenithTrack(
      filePath: p,
      title: name.replaceAll('.$ext', ''),
      kind: ZenithTrack.detectKindFromExtension(ext),
    );
  }

  List<String> _allowedExtensions() => <String>[
    'mp3',
    'm4a',
    'aac',
    'flac',
    'ogg',
    'oga',
    'opus',
    'wav',
    'wv',
    'tta',
    'ac3',
    'dts',
    'alac',
    'aiff',
    'aif',
    'mka',
    'amr',
    'awb',
    'wma',
    'mp2',
    'mpga',
    'midi',
    'mid',
    'mp4',
    'm4v',
    'mkv',
    'webm',
    'avi',
    'mov',
    'wmv',
    'flv',
    'mpg',
    'mpeg',
    'mpe',
    '3gp',
    '3g2',
    'ts',
    'm2ts',
    'mts',
    'vob',
    'ogv',
    'rm',
    'rmvb',
    'asf',
    'divx',
    'f4v',
    'qt',
    'hevc',
  ];

  void _msg(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  void _openNowPlaying() {
    final s = widget.settings.settings;
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (ctx, a, _) => NowPlayingPage(
          player: widget.player,
          engine: widget.engine,
          style: s.spectrumStyle,
          showVideo: s.showVideo,
          library: widget.library,
          lyricsService: widget.lyricsService,
          settings: s,
        ),
        transitionsBuilder: (ctx, a, _, child) {
          final t = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(t),
            child: FadeTransition(opacity: t, child: child),
          );
        },
      ),
    );
  }

  void _openSettings() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SettingsSheet(
        settingsService: widget.settings,
        player: widget.player,
        library: widget.library,
        engine: widget.engine,
        onThemeChanged: (idx) async {
          setState(() => _themeIndex = idx);
          await widget.settings.update((s) {
            s.themeIndex = idx;
            return s;
          });
        },
      ),
    );
  }

  void _createPlaylist() {
    showDialog(
      context: context,
      builder: (ctx) {
        final tc = TextEditingController();
        return AlertDialog(
          backgroundColor: GlassColors.backgroundCard,
          title: const Text(
            'New Playlist',
            style: TextStyle(color: Colors.white),
          ),
          content: TextField(
            controller: tc,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              hintText: 'Playlist name…',
              hintStyle: TextStyle(color: GlassColors.textMuted),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final name = tc.text.trim();
                if (name.isNotEmpty) {
                  widget.playlists.create(name);
                }
                Navigator.of(ctx).pop();
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );
  }

  /// Show a dialog to paste a network/stream URL and play it (VLC-like).
  void _openStreamUrl() {
    final c = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        title: const Text(
          'Open stream URL',
          style: TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.url,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'https:// or rtmp:// ...',
            hintStyle: TextStyle(color: GlassColors.textMuted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final url = c.text.trim();
              Navigator.of(ctx).pop();
              if (url.isNotEmpty) {
                widget.player.playUri(url);
                _openNowPlaying();
              }
            },
            child: const Text('Play'),
          ),
        ],
      ),
    );
  }

  /// Show audio / subtitle / video track pickers (VLC-like).
  void _openTracksSheet() {
    final player = widget.player;
    final sub = player.tracks.subtitle;
    final aud = player.tracks.audio;
    final vid = player.tracks.video;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (c) {
        Widget section<T>(
          String title,
          List<T> items,
          dynamic active,
          void Function(T) onPick,
        ) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              if (items.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(
                    'None available',
                    style: TextStyle(
                      color: GlassColors.textMuted,
                      fontSize: 13,
                    ),
                  ),
                )
              else
                ...items.map((t) {
                  final track = t as dynamic;
                  final selected = track.id == active.id;
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      selected ? LucideIcons.checkCircle : LucideIcons.circle,
                      color: selected
                          ? Theme.of(c).colorScheme.secondary
                          : GlassColors.textMuted,
                      size: 18,
                    ),
                    title: Text(
                      _trackLabel(track),
                      style: TextStyle(
                        color: selected ? Colors.white : GlassColors.textMuted,
                        fontSize: 14,
                      ),
                    ),
                    onTap: () {
                      onPick(t);
                      Navigator.of(c).pop();
                    },
                  );
                }),
            ],
          );
        }

        return Container(
          decoration: const BoxDecoration(
            color: GlassColors.backgroundCard,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.only(bottom: 20),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(top: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.24),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 12, 20, 4),
                    child: Text(
                      'Tracks',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  section<SubtitleTrack>(
                    'Subtitles',
                    sub,
                    player.activeTrack.subtitle,
                    (t) => player.setSubtitleTrack(t),
                  ),
                  section<AudioTrack>(
                    'Audio',
                    aud,
                    player.activeTrack.audio,
                    (t) => player.setAudioTrack(t),
                  ),
                  section<VideoTrack>(
                    'Video',
                    vid,
                    player.activeTrack.video,
                    (t) => player.setVideoTrack(t),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _trackLabel(dynamic track) {
    final title = track.title as String?;
    if (title != null && title.isNotEmpty) return title;
    if (track.id == 'auto') return 'Auto';
    if (track.id == 'no') return 'Off';
    return track.id as String;
  }

  Widget _pageForTab(int index) {
    switch (index) {
      case 0:
        return HomePage(
          player: widget.player,
          library: widget.library,
          stats: widget.statsService,
        );
      case 1:
        return AlbumsPage(player: widget.player, library: widget.library);
      case 2:
        return TracksPage(player: widget.player, library: widget.library);
      case 3:
        return ArtistsPage(player: widget.player, library: widget.library);
      case 4:
        return PlaylistsPage(
          player: widget.player,
          library: widget.library,
          playlists: widget.playlists,
        );
      case 5:
        return FoldersPage(player: widget.player, library: widget.library);
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ZenithThemeColors
        .builtIn[_themeIndex.clamp(0, ZenithThemeColors.builtIn.length - 1)];
    final t = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.background,
      body: Stack(
        children: [
          const AppBackdrop(),
          SafeArea(
            child: Column(
              children: [
                _TopBar(
                  theme: theme,
                  onSettings: _openSettings,
                  onAdd: () => _showAddMenu(context),
                  onTracks: _openTracksSheet,
                  onSearch: (v) {
                    widget.library.setSearch(v);
                    setState(() => _tabIndex = 2);
                  },
                ),
                Expanded(
                  child: IndexedStack(
                    index: _tabIndex,
                    children: List.generate(6, (i) => _pageForTab(i)),
                  ),
                ),
                if (widget.player.currentTrack != null)
                  MiniPlayer(
                    player: widget.player,
                    engine: widget.engine,
                    theme: theme,
                    onExpand: _openNowPlaying,
                  ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tabIndex,
        onTap: (i) => setState(() => _tabIndex = i),
        type: BottomNavigationBarType.fixed,
        backgroundColor: theme.backgroundCard,
        selectedItemColor: t.colorScheme.secondary,
        unselectedItemColor: GlassColors.textMuted,
        selectedFontSize: 11,
        unselectedFontSize: 11,
        items: List.generate(
          6,
          (i) => BottomNavigationBarItem(
            icon: Icon(_tabIcons[i], size: 20),
            label: _tabs[i],
          ),
        ),
      ),
    );
  }

  void _showAddMenu(BuildContext ctx) {
    showModalBottomSheet(
      context: ctx,
      backgroundColor: Colors.transparent,
      builder: (c) => Container(
        decoration: const BoxDecoration(
          color: GlassColors.backgroundCard,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.only(bottom: 20),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              ListTile(
                leading: Icon(
                  LucideIcons.folderOpen,
                  color: Theme.of(ctx).colorScheme.secondary,
                ),
                title: const Text(
                  'Add folder',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickFolder();
                },
              ),
              ListTile(
                leading: Icon(
                  LucideIcons.music,
                  color: Theme.of(ctx).colorScheme.secondary,
                ),
                title: const Text(
                  'Add files',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickMediaFiles();
                },
              ),
              ListTile(
                leading: Icon(
                  LucideIcons.link,
                  color: Theme.of(ctx).colorScheme.secondary,
                ),
                title: const Text(
                  'Open stream URL',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openStreamUrl();
                },
              ),
              if (_tabIndex == 4)
                ListTile(
                  leading: Icon(
                    LucideIcons.listMusic,
                    color: Theme.of(ctx).colorScheme.secondary,
                  ),
                  title: const Text(
                    'New playlist',
                    style: TextStyle(color: Colors.white),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _createPlaylist();
                  },
                ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.theme,
    required this.onSettings,
    required this.onAdd,
    required this.onSearch,
    required this.onTracks,
  });
  final ZenithThemeColors theme;
  final VoidCallback onSettings;
  final VoidCallback onAdd;
  final ValueChanged<String> onSearch;
  final VoidCallback onTracks;

  @override
  Widget build(BuildContext context) {
    final grad = theme.gradientPrimaryToSecondary();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: grad == null ? theme.backgroundCard : null,
              gradient: grad,
            ),
            child: Center(
              child: Icon(LucideIcons.equal, color: Colors.white, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          const Text(
            'Colibry',
            style: TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const Spacer(),
          IconButton(
            icon: Icon(LucideIcons.search, color: theme.secondary, size: 20),
            onPressed: () {
              showSearch(
                context: context,
                delegate: _TrackSearchDelegate(onSearch: onSearch),
              );
            },
            tooltip: 'Search',
          ),
          IconButton(
            icon: Icon(LucideIcons.plus, color: theme.secondary, size: 20),
            onPressed: onAdd,
            tooltip: 'Add',
          ),
          IconButton(
            icon: Icon(LucideIcons.listVideo, color: theme.secondary, size: 20),
            onPressed: onTracks,
            tooltip: 'Tracks',
          ),
          IconButton(
            icon: Icon(LucideIcons.settings, color: theme.secondary, size: 20),
            onPressed: onSettings,
            tooltip: 'Settings',
          ),
        ],
      ),
    );
  }
}

class _TrackSearchDelegate extends SearchDelegate<String> {
  _TrackSearchDelegate({required this.onSearch});
  final ValueChanged<String> onSearch;

  @override
  String get searchFieldLabel => 'Search tracks…';

  @override
  ThemeData appBarTheme(BuildContext context) {
    final theme = Theme.of(context);
    return theme.copyWith(
      appBarTheme: AppBarTheme(backgroundColor: theme.scaffoldBackgroundColor),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: TextStyle(color: GlassColors.textMuted),
      ),
    );
  }

  @override
  List<Widget>? buildActions(BuildContext context) => [
    if (query.isNotEmpty)
      IconButton(
        icon: const Icon(LucideIcons.x),
        onPressed: () {
          query = '';
          onSearch('');
        },
      ),
  ];

  @override
  Widget? buildLeading(BuildContext context) => IconButton(
    icon: const Icon(LucideIcons.arrowLeft),
    onPressed: () {
      onSearch('');
      close(context, '');
    },
  );

  @override
  Widget buildResults(BuildContext context) {
    onSearch(query);
    close(context, query);
    return const SizedBox.shrink();
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    onSearch(query);
    close(context, query);
    return const SizedBox.shrink();
  }
}
