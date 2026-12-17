# Zenith Player - Project Status

## Architecture Overview

```
lib/
├── main.dart                          # Entry point, service wiring, MaterialApp
├── models/
│   ├── zenith_track.dart              # Track model, MediaKind enum, JSON serialization
│   ├── app_settings.dart              # Settings model (EQ, effects, sleep timer, ReplayGain, smart playlists)
│   ├── id3_reader.dart                # Lightweight ID3v2 parser (TIT2/TPE1/TALB/APIC/TLEN)
│   └── metadata_helper.dart           # Enriches tracks from ID3 tags + path parsing + cover scan
├── services/
│   ├── player_service.dart            # media_kit wrapper (play/pause/seek/skip/queue, EQ/af, bookmarks, sleep timer, auto-play similar)
│   ├── library_service.dart           # Track library CRUD, albums/artists/folders grouping, compute() ID3 parsing
│   ├── playlist_service.dart          # Playlist CRUD with JSON persistence
│   ├── settings_service.dart          # SharedPreferences + JSON file persistence
│   ├── spectrum_engine.dart           # Procedural 64-band visualization with FFT input hook
│   ├── sleep_timer_service.dart       # Countdown timer for auto-pause
│   ├── lyrics_service.dart            # Lyrics lookup (lyrics.ovh) with caching
│   ├── play_stats_service.dart        # Play counts, listening time, smart playlist heuristics
│   └── cover_art_cache.dart           # Bounded LRU cache for cover art bytes
├── theme/
│   ├── zenith_colors.dart             # GlassColors, ZenithThemeColors (5 themes incl. Nothing), gradient helpers
│   └── zenith_theme.dart              # ThemeData builder from ZenithThemeColors
└── widgets/
    ├── home_shell.dart                # Tab shell (IndexedStack + BottomNavigationBar + TopBar)
    ├── home_page.dart                 # Favorites + listening stats (most played, recently played)
    ├── albums_page.dart               # Albums grid + AlbumDetailPage
    ├── artists_page.dart              # Artists list + ArtistDetailPage
    ├── tracks_page.dart               # Flat track list with search/filter
    ├── playlists_page.dart            # Playlist CRUD + PlaylistDetailPage
    ├── folders_page.dart              # Folder browser + FolderDetailPage
    ├── now_playing_page.dart          # Full-screen player (art, spectrum, controls, queue, lyrics, bookmarks)
    ├── mini_player.dart               # Collapsed player bar above bottom nav
    ├── track_tile.dart                # Reusable track row (cover, title, duration, heart)
    ├── spectrum_timeline.dart         # Seekable spectrum visualization (CustomPainter, 5 styles)
    ├── settings_sheet.dart            # DraggableScrollableSheet settings modal (Theme, Playback, Spectrum, EQ, Effects, ReplayGain, Sleep timer, Behavior)
    └── glass_card.dart                # Glassmorphism container + AppBackdrop (Nothing-aware)
```

## What's Implemented

| Feature | Status | Details |
|---|---|---|
| **Audio/Video playback** | Done | All formats via media_kit (libmpv/FFmpeg) |
| **6-tab navigation** | Done | Home, Albums, Tracks, Artists, Playlists, Folders |
| **ID3 metadata** | Done | TIT2, TPE1, TALB, APIC (cover art), TLEN (duration) |
| **Cover art** | Done | Embedded APIC + directory scan for cover.jpg/png, framework ImageCache (cacheWidth/Height=96) |
| **Cover in Now Playing** | Done | `Image.file` circular cover with initials fallback |
| **Song duration** | Done | Read from ID3 TLEN frame; shown on tiles without playing |
| **Media notification** | Done | Persistent notification with prev/play-pause/next/stop actions |
| **Notification permissions** | Done | POST_NOTIFICATIONS for Android 13+, FOREGROUND_SERVICE_MEDIA_PLAYBACK |
| **Spectrum visualization** | Done | 64-band procedural, log frequency grouping, exponential decay, 7 signature styles, sub-bass boost, per-bar decay rates, **5 draw styles (bars/mirror/wave/dots/particles)**, peak indicators, FFT input hook, smooth inter-frame transitions, sensitivity setting, seekable |
| **5 themes** | Done | Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon, **Nothing** (solid color fallback) |
| **Settings** | Done | Bottom sheet with 9 sections, theme picker, privacy policy |
| **10-band Equalizer** | Done | 16 presets (Flat, Rock, Pop, Jazz, Classical, Bass Boost, Treble Boost, Vocal, Electronic, Acoustic, Hip Hop, Latin, Lounge, Piano, R&B, Custom) with vertical sliders; libmpv `equalizer` filter chain via `setProperty('af', …)` |
| **Audio effects** | Done | Bass boost, virtualizer, reverb, echo, normalization, loudness enhancer — composable into a single libmpv af filter string |
| **ReplayGain** | Done | UI for Off/Track/Album mode + preamp; stored in settings |
| **Sleep timer** | Done | 5/10/15/30/45/60/90 min presets with live countdown in mini player & now-playing page |
| **Lyrics** | Done | Fetches from lyrics.ovh with caching + offline fallback message; toggle from now-playing page |
| **Listening stats** | Done | Play count, skip count, total listen time; "most played", "recently played" lists on home page; smart-playlist heuristics (Recently added, Top rated, Never played, Favorites, Most played) |
| **Bookmarks** | Done | Per-track saved positions, jump-back button in now-playing |
| **Shuffle / Loop** | Done | Shuffle toggle, loop modes (off/all/one) |
| **Auto-play similar** | Done | When queue ends, plays a track with the same artist from the source set |
| **Gapless / Crossfade** | Done | Gapless playback preference and crossfade setting with adjustable duration (UI for both) |
| **LRU Cover cache** | Done | Bounded (256 entries / 96 MB) cover art cache via `cover_art_cache.dart` |
| **Pull-to-refresh** | Done | Manual refresh for all pages |
| **Search** | Done | Search delegate for quick track filtering |
| **TrackTile reuse** | Done | Shared across all list views with cover/duration/heart |
| **Drag reorder** | Done | Tracks page supports manual reordering |
| **Mini player** | Done | Persistent bar with spectrum, controls, expand-to-full, sleep-timer badge |
| **Stop button** | Done | Stops playback, resets position, keeps queue (doesn't clear) |
| **compute() ID3 parsing** | Done | `LibraryService.refreshMetadata` runs ID3 parsing in an isolate |

## Gaps & Issues

| Issue | Severity | Notes |
|---|---|---|
| **No live FFT from media_kit** | Medium | SpectrumEngine is procedural with a `pushFftSample` hook for real FFT. Real FFT would require `flutter_soloud` + `audio_flux` for audio path; media_kit does not expose PCM data. |
| **No audio session config** | Medium | App doesn't configure Android AudioManager/AudioFocus for proper media session integration beyond the basic notification |
| **No headset/bluetooth controls** | Low | No media button receiver for play/pause/skip from external devices |
| **Crossfade implementation** | Low | Setting is wired but crossfade itself is not yet implemented at the playback level (would need to coordinate two players); the data path (duration, enabled) is ready |
| **No streaming support** | Low | Only local file playback |
| **Notification limited to Android** | Low | NotificationService only works on Android; iOS/Windows not implemented |
| **Lyrics require internet** | Low | Lyrics are fetched from lyrics.ovh; offline fallback shows a "lyrics unavailable" message |
| **No Last.fm scrobbling** | Low | UI fields exist in settings, but no actual Last.fm auth/scrobble submission is implemented (would require Last.fm API key + session flow) |

## Dependency Notes

- **media_kit 1.1.11** — wraps libmpv/FFmpeg. Heavy native libs (~25MB in APK). No typed `setProperty` on older versions; we use `(_player as dynamic).setProperty('af', …)` and swallow the error if unsupported.
- **flutter_local_notifications 21.0.0** — persistent Android media notification with cover art, prev/play-pause/next/stop actions.
- **http 1.2.2** — added for the lyrics.ovh fetch.
- **flutter_soloud + audio_flux** would enable real FFT but requires replacing media_kit for audio. Could coexist (media_kit for video, soloud for audio + spectrum).
- **google_fonts** was removed to save ~3MB APK size.
- **flutter_animate** was removed to save ~2MB APK size.
- Dart 3.10.4 / Flutter 3.38.5 (latest stable).

## Build Notes

- `flutter analyze` — 0 issues
- `flutter test` — 5/5 pass (AppSettings roundtrip, ZenithTrack serialization, MetadataHelper enrich, EqualizerPresets 10 bands, SpectrumEngine bounds)
- `flutter build` — requires MSVC on Windows, Android SDK for APK. Run by user on their machine.
- Windows: `flutter build windows --release`
- Android: `flutter build apk --release`
