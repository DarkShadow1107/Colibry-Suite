import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';

import 'services/cover_art_cache.dart';
import 'services/library_service.dart';
import 'services/lyrics_service.dart';
import 'services/notification_service.dart';
import 'services/player_service.dart';
import 'services/playlist_service.dart';
import 'services/play_stats_service.dart';
import 'services/settings_service.dart';
import 'services/spectrum_engine.dart';
import 'theme/zenith_colors.dart';
import 'theme/zenith_theme.dart';
import 'widgets/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  unawaited(
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]),
  );
  runApp(const _PlayerBootstrap());
}

Future<ZenithPlayerApp> _loadPlayer() async {
  final settings = SettingsService();
  final statsService = PlayStatsService();
  await Future.wait([
    NotificationService.init(),
    settings.load(),
    statsService.load(),
  ]);
  NotificationService.configure(
    showMetadata: settings.settings.showNotificationMetadata,
  );

  final player = PlayerService(statsService: statsService);
  final library = LibraryService();
  final playlists = PlaylistService();
  try {
    await Future.wait([
      player.loadBookmarks(),
      player.applySettings(settings.settings),
      library.load(persistEnabled: settings.settings.persistLibrary),
      playlists.load(),
    ]);
  } catch (_) {
    player.dispose();
    library.dispose();
    playlists.dispose();
    settings.dispose();
    statsService.dispose();
    rethrow;
  }

  final engine = SpectrumEngine(
    barCount: settings.settings.spectrumBars,
    style: settings.settings.spectrumStyle,
  );
  engine.smoothing = settings.settings.spectrumSmoothing;
  engine.sensitivity = settings.settings.spectrumSensitivity;

  final lyrics = LyricsService();
  final coverCache = CoverArtCache();

  return ZenithPlayerApp(
    player: player,
    library: library,
    playlists: playlists,
    settings: settings,
    engine: engine,
    statsService: statsService,
    lyricsService: lyrics,
    coverCache: coverCache,
  );
}

class _PlayerBootstrap extends StatefulWidget {
  const _PlayerBootstrap();
  @override
  State<_PlayerBootstrap> createState() => _PlayerBootstrapState();
}

class _PlayerBootstrapState extends State<_PlayerBootstrap> {
  late Future<ZenithPlayerApp> _startup = _loadPlayer();
  @override
  Widget build(BuildContext context) => FutureBuilder<ZenithPlayerApp>(
    future: _startup,
    builder: (context, snapshot) {
      if (snapshot.hasData) return snapshot.data!;
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(),
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.play_circle_outline, size: 56),
                const SizedBox(height: 16),
                const Text('Player', style: TextStyle(fontSize: 24)),
                const SizedBox(height: 16),
                if (!snapshot.hasError)
                  const CircularProgressIndicator()
                else
                  Column(
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 28),
                        child: Text(
                          'Player could not open its library. Your music has not been removed.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () =>
                            setState(() => _startup = _loadPlayer()),
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class ZenithPlayerApp extends StatefulWidget {
  const ZenithPlayerApp({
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
  State<ZenithPlayerApp> createState() => _ZenithPlayerAppState();
}

class _ZenithPlayerAppState extends State<ZenithPlayerApp> {
  @override
  void initState() {
    super.initState();
    widget.settings.addListener(_onSettings);
  }

  @override
  void dispose() {
    widget.settings.removeListener(_onSettings);
    widget.player.dispose();
    widget.library.dispose();
    widget.playlists.dispose();
    widget.lyricsService.dispose();
    widget.settings.dispose();
    widget.statsService.dispose();
    widget.coverCache.clear();
    super.dispose();
  }

  void _onSettings() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final themeIdx = widget.settings.settings.themeIndex.clamp(
      0,
      ZenithThemeColors.builtIn.length - 1,
    );
    final theme = ZenithThemeColors.builtIn[themeIdx];

    return MaterialApp(
      title: 'Player',
      debugShowCheckedModeBanner: false,
      theme: buildZenithTheme(theme),
      home: HomeShell(
        player: widget.player,
        library: widget.library,
        playlists: widget.playlists,
        settings: widget.settings,
        engine: widget.engine,
        statsService: widget.statsService,
        lyricsService: widget.lyricsService,
        coverCache: widget.coverCache,
      ),
    );
  }
}
