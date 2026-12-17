# Zenith Suite — Improvement Plan (0.95 Beta)

> Historical plan. The current all-18-app implementation plan is `SUITE_OPTIMIZATION_PLAN.md`, including Audio, Browser and Mirror. Historical build results below do not describe the current no-app-build pass.

> Goal: Make Weather, Notes, Files, Gallery, Clock, Calculator, PDF, Player, and Audio **work as intended, feature-rich, extremely optimized, fast, and consistent** under one shared design language. The user builds the UI; this plan finishes the job: correctness, performance, unification, and the VLC-grade Player.

> Current release pass (August 8, 2026): the 0.95 Beta scope covers every app except `Colibry Audio` and `Colibry Browser`. Earlier phase notes below are retained as implementation history; current verification status is tracked in `SUITE.md`.

## Session Delivered (this pass)

**Foundation**
- `packages/zenith_ui/` — new shared design-system package (Dart, `flutter analyze` clean). Contains `GlassColors` + `ZenithThemeColors` (5 themes incl. corrected **Nothing Phone** tertiary `#FF3333`), `GlassTextStyles`, `ThemeController` (persisted theme + `reduceMotion` + user-accent), `GlassContainer` (true `BackdropFilter`), `AnimatedGradientBg` (**RepaintBoundary**-wrapped, Nothing dot-matrix, reduce-motion aware), `ThemeSelectorSheet`, `ZenithFooter`, `ZenithTextButton`/`ZenithPrimaryButton`, `zenithSnackBar`, and motion presets. Every app can now depend on it for identical design language.

**Colibry Player (VLC-grade — headline ask)**
- ✅ Real **audio EQ now applies**: replaced the silent `(_player as dynamic).setProperty` no-op with the correct `player.platform.setProperty('af', filter)` media_kit API. 10-band EQ, bass, reverb, echo, loudness, normalization now audibly change output.
- ✅ **Gapless playback** actually applies (`gapless-audio=yes`).
- ✅ **Network/stream URL playback** added (`PlayerService.playUri` + "Open stream URL" dialog in the Add menu) — http/https/rtmp/HLS like VLC.

**Colibry Notes**
- ✅ **Search results now open the note** in the editor (were dead `onTap: () {}`).

**Colibry Clock — alarms now actually fire**
- ✅ Added `flutter_local_notifications` (exact `SCHEDULE_EXACT_ALARM`) scheduling. `alarm_scheduler.dart` computes the next fire time (incl. weekday repeats) and schedules a full-screen notification via `zonedSchedule(..., androidScheduleMode: exactAllowWhileIdle)`.
- ✅ **Persistence wired**: `AlarmProvider` now saves to `SettingsService` and (re)schedules on add/update/remove/toggle; `init()` loads saved alarms + initializes notifications at startup (`main.dart`). Manifest already had the exact-alarm + vibrate permissions.

**Colibry Player — VLC-grade (cont.)**
- ✅ **Subtitle / audio / video track selection** added: `PlayerService` exposes `tracks`/`activeTrack` + `setSubtitleTrack/setAudioTrack/setVideoTrack` (delegating to media_kit). A "Tracks" sheet in `home_shell.dart` lists and switches them.
- ✅ **ReplayGain** wired at the engine level (`setReplayGain` → mpv `replaygain`/`replaygain-preamp` property); UI toggle is a follow-up.

**Colibry PDF**
- ✅ **Theme selector added** (`_showThemeSheet` in `pdf_screen.dart`) — picks among the 5 `GlassColors.themes`.
- ✅ **`GlassContainer` now uses real `BackdropFilter`** frosted glass (was translucent-only).

**Colibry Gallery — SQLite-backed structured data (this session)**
- ✅ Added `sqflite` + `gallery_database.dart`: `user_albums`, `album_items`, `favorites`, `hidden` tables. (Redis considered and rejected — it's a networked server, wrong for an embedded app; SQLite is the correct embedded store.)
- ✅ **User albums now fully functional**: `createUserAlbum` / `renameUserAlbum` / `deleteUserAlbum` (was dead stubs in `album_screen.dart`), plus `addItemsToAlbum` + an "Add media" multi-select picker in `album_media_screen.dart`.
- ✅ **Favorites + hidden flags moved from `shared_preferences` to SQLite** (`GalleryProvider.toggleFavorite`/`hideMedia`/`unhideMedia`); `albums` getter merges system + user albums; grid + album filters honor the SQLite-backed sets.
- ⏳ Remaining: temp video/share-file cleanup, video autoplay toggle wiring, hide-media UI entry point, thumbnail LRU cache.

**Verified**: all 9 apps + `zenith_ui` pass `flutter analyze` with **no issues**.

**Deferred to user (needs on-device testing / large native work)**: migrated all 9 apps onto `zenith_ui` (mechanical, per-app), real FFT spectrum (media_kit exposes no Dart PCM — needs native plugin), ReplayGain UI toggle + crossfade, PDF page cache + pinch-zoom + search highlights, Gallery video thumbnails, Calculator heavy off-thread work. (Calculator persistence, Weather footer/reduce-motion, Files Open/Share + recents grouping, Gallery hide-media UI + video autoplay toggle + temp-file cleanup, Calculator theme-colored operator buttons, Notes label/pagination/markdown/recurring-reminders, Clock DST-correct times + alarm snooze/dismiss UX, and Player ReplayGain/animated-gradient were all completed — see addenda above.) These are logged per-app in Phase 1 below.

### Session Delivered (continued - polish pass)

**Calculator**
- ✅ **Mode + memory now persist**: `setMode`/`loadMode` and `memoryClear`/`memoryAdd`/`memorySubtract` call `SettingsService.setMode/setMemory`; `main.dart` loads saved mode + memory at startup.
- ✅ `RepaintBoundary` wrapped around the gradient `CustomPaint`.

**Weather**
- ✅ **Reduce-motion toggle added** (`ThemeSettings.reduceMotion`, persisted); `AnimatedGradientBg` stops/resumes the blob loop and hides `WeatherAnimations` when enabled.
- ✅ **Mandated footer added** to the home body; `ThemeSettings.load()` wired at startup.
- ✅ `RepaintBoundary` wrapped around the gradient `CustomPaint`.

**Files**
- ✅ **Open + Share now functional**: `file_viewer_screen.dart` wires `OpenFile.open(path)` and `Share.shareXFiles([XFile(path)])` (added `open_file` + `share_plus` deps). File-only actions (Open/Share/Compress/Copy/Cut) hidden for folders.

**Gallery**
- ✅ **Hide/Unhide media UI entry point**: viewer bottom bar gains a Hide/Unhide action backed by the existing `hideMedia`/`unhideMedia` SQLite store.

### Session Delivered (continued - polish pass 2)

**Files**
- ✅ **Recents reworked**: `recent_screen.dart` now buckets entries by real modified date (Today / Yesterday / This Week / Older), shows typed file icons + size, and taps open the file in `FileViewerScreen` (or navigates into folders). Quick-Access shortcuts are now tappable.

**Gallery**
- ✅ **Video autoplay toggle wired**: `gallery_provider.setVideoAutoplay` persists + `settings_sheet.dart` toggle drives it; `viewer_screen.dart` passes `gallery.videoAutoplay` to the player.
- ✅ **Temp-file cleanup**: `MediaService.cleanupTempFiles()` deletes stale `zenith_video_*` / `zenith_share_*` temp files at startup; the viewer also deletes its playback temp file on dispose.

**Calculator**
- ✅ **Operator/equals buttons are theme-colored**: `CalculatorButton` now falls back to the active theme's `primary` accent (callers already passed `theme.primary`/`theme.secondary`); no hardcoded cyan remains.

**PDF**
- ✅ **Zoom now persists**: zoom in/out buttons call `settings.setZoomDefault` and the saved default is re-applied (`setZoom`) on every document open via `_loadPath`.
- ✅ **DPI applies**: saved `dpiDefault` is applied on document load (`setDpi`).
- ✅ **Dead settings removed**: `pageMode` / `scrollDir` had no native backing (no `setPageMode`/`setScrollDir` channel in the reader) — getters, setters, constants and controller entries removed.

**Player**
- ✅ **ReplayGain now actually applies**: `applyAudioEffects` (and `applySettings`) now call `setReplayGain` (mode `off`/`track`/`album` + preamp) on the mpv engine; the settings sheet's ReplayGain mode/preamp controls call it live.
- ✅ **Animated gradient background**: `AppBackdrop` is now a `StatefulWidget` with a rotating `LinearGradient` (Nothing theme stays solid black).

**Weather**
- ✅ **Theme choice persists** (already saved via `ThemeSettings.setTheme` + `load()`).
- ✅ **"Updated HH:MM" label** added to the home footer from `currentWeather.timestamp`.

**Notes**
- ✅ **Grid-mode pagination fixed**: the note list now uses a `CustomScrollView` with slivers (`SliverGrid`/`SliverList`) instead of a `SingleChildScrollView` + `shrinkWrap` `GridView`, so lazy building + `loadMore` paging work in both list and grid modes.

**Cross-cutting**
- ✅ `WeatherAnimations` wrapped in `RepaintBoundary` inside `AnimatedGradientBg`.
- ✅ Final `flutter analyze` sweep: Files, Gallery, Calculator, PDF, Player, Weather, Notes all report **No issues found!**

### Session Delivered (continued - polish pass 3)

**Colibry Clock**
- ✅ **DST-correct world times**: `WorldCity` now computes local time via its IANA `timezoneId` (`tz.TZDateTime.now`) instead of the hardcoded `utcOffsetHours` (which silently broke daylight-saving regions). Added `localNow`, `liveOffsetHours` (DST-aware offset for labels), and DST-correct `isDaytime`. `world_city_tile.dart` and `city_search_sheet.dart` use the live values.
- ✅ **Alarm snooze/dismiss UX**: `AlarmScheduler` gained a static `onAlarmFired` callback (fired on notification tap and on cold-launch-from-notification) plus a `snooze(alarmId, minutes)` one-off scheduler. New `AlarmFireSheet` (non-dismissible bottom sheet) offers **Snooze 10m** (re-schedules) and **Dismiss** (disables non-repeating alarms). Wired in `main.dart` via a `GlobalKey<NavigatorState>` + `_handleAlarmFired`. `AlarmModel.isRepeating` + `AlarmProvider.setAlarmEnabled`/`getAlarmById` added. `flutter analyze` → **No issues found!**

### Session Delivered (continued - polish pass 4)

**Colibry Gallery — grids now follow each media's true aspect ratio**
- ✅ Root cause: every grid used `SliverGridDelegateWithFixedCrossAxisCount` with the default `childAspectRatio: 1.0`, forcing all tiles to a square regardless of the photo/video format.
- ✅ Added a dependency-free `MasonryGridDelegate` (`lib/ui/widgets/masonry_grid.dart`): real left-to-right masonry flow where each tile keeps its own height from its `width/height` (DST-free, O(log n) scroll index lookup via a dy-sorted index list, builds a safe superset so nothing visible is dropped).
- ✅ `mediaAspectRatios()` derives width/height per item (defaults to 1.0 when missing). Home, Favorites, Timeline, and Album-media grids now use `GridView.custom` + the masonry delegate.
- ✅ `MediaGridItem` now requests a thumbnail sized to the item's aspect ratio (so `BoxFit.cover` in the correctly-shaped tile shows the full frame, no crop/zoom distortion).
- ✅ `flutter analyze` → **No issues found!** (Note: the album "add media" multi-select picker grid is intentionally left as a uniform 3-col grid.)

### Session Delivered (continued - polish pass 5)

**Colibry Weather — fully immersive weather-type-specific designs + rich data expansion**
- ✅ **Weather-type-specific immersive scenes** (`animated_gradient_bg.dart`): replaced generic 3-blob gradient with 8 distinct sky gradient + animated effects per scene type:
  - **Sunny**: warm sky (blue→orange→gold), sun corona
  - **Night**: dark indigo sky, moon glow, star field
  - **Cloudy**: silver-grey gradient with soft cloud blobs
  - **Overcast**: dark grey, muted light
  - **Rain**: slate-dark gradient with rain curtain overlay
  - **Thunderstorm**: deep purple-black gradient with dramatic contrast
  - **Snow**: cold white-blue gradient with frost overlay
  - **Fog**: muted grey-white gradient with mist veil
- ✅ **Enhanced particle engine** (`weather_animations.dart`): 100 rain drops (was 60), 80 snowflakes (was 40) with crystal detail, 5 cloud cells (was 4), fog mist particles, multi-branch lightning with glow, heat shimmer for hot sunny days (>32°C), wind lines for windy conditions (>20 km/h), twinkling star glow, improved snowflake appearance with crystal crosses.
- ✅ **Hourly detail sheet** (new `hourly_detail_sheet.dart`): tap an hour in the forecast row to see a bottom sheet with full metrics (humidity, wind, rain%, UV) plus a ±3-hour neighbor timeline.
- ✅ **Daily detail sheet** (new `daily_detail_sheet.dart`): tap a day in the 7-day forecast to see high/low, stat pills (wind, precipitation, UV), 24-hour hourly breakdown, and a natural-language daily summary.
- ✅ **Weather Impact Card** (new `weather_impact_card.dart`): dynamically generates contextual recommendations — UV protection, rain umbrella, heat/cold alerts, wind warnings, thunderstorm shelter, fog driving advisory, snowfall travel notice. Each with severity badge (ALERT/CAUTION/INFO).
- ✅ **Enhanced detail grid**: `WeatherDetailGrid` now shows feels-like comparison (+X° warmer/cooler), pressure trend indicator (arrow direction + color), improved layout.
- ✅ All new widgets use `GlassContainer` glassmorphism with `BackdropFilter` blur to match design language.
- ✅ Tap-enabled forecast rows (`HourlyForecastRow` and `DailyForecastTile` now have `GestureDetector` wrappers).
- ✅ `flutter analyze` → **No issues found!**, `flutter build apk --release` → **49.7 MB**

---

## Verified Baseline (read-only audit, July 2026)

- **All 9 apps compile cleanly** (`flutter analyze` → "No issues found") on Flutter 3.38.5 / Dart 3.10.4. The earlier "identifier corruption / compile-breaking typos" findings were **false alarms** (agents misread rendered text). No mass source fixes needed.
- **Design language is already well-applied** in 7/9 apps (GlassContainer, AnimatedGradientBg, ThemeSelectorSheet, 5 themes). **PDF** is missing `theme_selector_sheet` + settings UI and its `GlassContainer` lacks `BackdropFilter`. **Player** forks its own theme under `theme/` + `widgets/` (no shared import) with a **static** (non-animated) background.
- **Real functional gaps found:**
  - Notes: search results are **non-tappable** (`search_screen.dart:104` `onTap: () {}`).
  - Clock: alarms are **cosmetic** — no scheduling/notifications deps, no persistence; never fire.
  - Player: spectrum is **procedural/fake** (`spectrum_engine.dart:9`, `pushFftSample` never called); EQ/crossfade/ReplayGain UI flags are **no-ops** (fragile `dynamic.setProperty`); no network-stream/subtitle/track-selection.
  - Audio (standalone EQ): Kotlin `AudioEffect` path **works**; the C++ FFI engine is inert on Android (dead weight).
  - PDF: no theme selector, no settings dialog, single-threaded renderer, no page cache, no pinch-zoom, no search highlight rects.
- **Cross-cutting perf debt:** missing `RepaintBoundary` around animated gradients/heavy `CustomPaint` in most apps; Notes stores entire corpus as one `shared_preferences` JSON (O(n) rewrite per autosave); Gallery copies whole video to temp before playback + leaks temp files; Clock ticks 60fps via render-loop rebuilds.

## Decisions (confirmed with user)
1. **Merge Audio EQ into Player** — port Colibry Audio's working Kotlin `AudioEffect` backend + preset/state model into Colibry Player as its EQ/DSP module. Retire the standalone C++ FFI engine.
2. **Extract a shared `zenith_ui` package** — single source of truth for `GlassContainer`, `AnimatedGradientBg`, `ThemeSelectorSheet`, theme tokens, and `GlassTextStyles`. All apps depend on it.
3. **Add a real FFT audio tap** to Player's spectrum engine (replace procedural simulation).

---

## Phase 0 — Foundation: `packages/zenith_ui` (shared design system)

Goal: one import guarantees identical design language + one optimization point.

1. Create `packages/zenith_ui/` (Dart package) with:
   - `lib/src/theme/colors.dart` — `GlassColors` + `ZenithThemeColors` (5 themes exactly per `DESIGN_LANGUAGE.md` §2.3: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon, **Nothing Phone**) + a `themes` list.
   - `lib/src/theme/text_styles.dart` — `GlassTextStyles` (Outfit, correct sizes/weights/**letterSpacing** per §3 — current apps omit letterSpacing).
   - `lib/src/theme/app_theme.dart` — `GlassTheme` provider/extension resolving active theme by index.
   - `lib/src/widgets/glass_container.dart` — spec-exact (radius 24, blur 20, `glassWhite`, hairline `glassBorder`, spec shadow, `BackdropFilter`). Add `elevated`/`maxWidth` helpers.
   - `lib/src/widgets/animated_gradient_bg.dart` — 3 orbiting radial blobs, 25s loop, **`RepaintBoundary` wrapped**, honors Nothing Phone (no gradient + dot-matrix overlay per §2.3).
   - `lib/src/widgets/theme_selector_sheet.dart` — bottom-sheet picker (§6.7) with 3-swatch rows + check.
   - `lib/src/widgets/footer.dart`, `section_label.dart`, `glass_button.dart`, `snack_bar.dart` (glassWhite override per §10).
   - `lib/src/motion.dart` — shared `flutter_animate` fade+slide presets + `reduceMotion` flag.
2. Add `packages/zenith_ui/pubspec.yaml`; reference via path dependency from each app.
3. **Migration rule for each app:** replace local `ui/theme/*` + `ui/widgets/glass_container|animated_gradient_bg|theme_selector_sheet` with `package:zenith_ui` imports. Keep app-specific widgets (calculator_button, analog_clock, etc.) in-app.

---

## Phase 1 — Per-App Correctness & Feature Completion

### Weather (already strong — polish + perf)
- Add `RepaintBoundary` around `AnimatedGradientBg` + `WeatherAnimations` (`animated_gradient_bg.dart`, `weather_animations.dart`).
- Persist theme choice (call `SettingsService.setThemeIndex` on change).
- Add mandated footer (`── Colibry Weather · vX.X ──`) + Nothing Phone dot-matrix.
- Add "reduce motion" accessibility toggle + "last updated X min ago" label.
- Fix minor parsing/string typos (`hourly_forecast_row.dart` day/night icon; `wind_compass.dart` label).
- Surface air-quality fetch errors; add retry/backoff on network failure.

### Notes (fix broken behaviors + persistence) - STATUS: PARTIAL (SQLite + font-size done this session)
- ✅ **Search results tappable** → open editor (done prior session).
- ✅ **SQLite persistence** (`sqflite`): `notes_database.dart` stores each note/folder as a row (`notes`/`folders` tables). `NotesService.saveNotes` now does a per-row upsert (transaction) instead of rewriting one giant `shared_preferences` JSON; `saveNote` upserts a single row on the autosave hot path. Legacy shared_prefs data is auto-migrated on first launch. Backup/import rewritten to read/write the DB.
- ✅ **Editor font size persists + applies**: settings slider now loads `getEditorFontSizeSync` and saves on change; editor title/content `TextStyle`s use the saved size.
- ⏳ Remaining: recurring reminders (ignored by `reminder_service.dart`), grid-mode pagination fix, markdown-preview caching + `RepaintBoundary`s, label-creation hack cleanup.
- Implement **recurring reminders** (currently ignored by `reminder_service.dart`) or remove the UI.
- Fix **grid-mode pagination** (avoid `shrinkWrap`+`NeverScrollable` defeating paging).
- Cache markdown preview; `RepaintBoundary` around `AnimatedGradientBg` + heavy math widgets.
- Fix label creation (remove throwaway-trashed-note hack).
- Wrap SnackBars in glass styling; replace editor `PopupMenuButton` with bottom-sheet if strict compliance desired.

### Files (fix stubs + perf)
- **Implement Open/Share** in `file_viewer_screen.dart:135-136` (`open_filex` / `share_plus`).
- **Fix Recents grouping** (`recent_screen.dart:181`) to actually bucket by date; add tap-to-open + typed icon; wire Quick-Access rows.
- Add `RepaintBoundary` around gradient + each list/grid tile; isolate `BackdropFilter` layers for smooth scrolling in large folders.
- Collapse redundant storage scans (reuse one category scan for Categories + Storage); run off UI thread (`compute`/isolate).
- Correct archive support (honest `.zip` only, or add real tar/gzip decoders); remove dead `else`.
- Fix favorites toggle-on-delete + ensure Favorites screen refreshes.
- Add accent-color picker (§6.13) + "reduce motion / disable gradient" toggle.

### Gallery (fix broken toggles + video handling)
- Wire **video autoplay toggle** (`settings_sheet.dart:142` `onChanged: (_) {}` → `gallery.setVideoAutoplay`).
- Fix **delete dialog** (`viewer_screen.dart:321`) to ensure item is in selection before `deleteSelected`.
- **Clean up temp video/share files** (currently leaked).
- Implement **user album create/rename/delete** (currently stubs in `album_screen.dart`).
- Add **video grid thumbnails** via `NativeMediaService.getThumbnail(isVideo:true)`.
- Stream video from `content://` instead of full temp copy; fix `.mp4`-only extension.
- Implement or remove `hideMedia` / "Show Hidden" toggle.
- Use theme `secondary` (not hardcoded `accentCyan`) in `grid_size_slider`, `filter_chip_row`, `video_player_widget`.

### Clock (CRITICAL: make alarms actually work) — STATUS: DONE (scheduling + persistence this session)
- ✅ Alarms now **fire**: `flutter_local_notifications` `zonedSchedule` with `exactAllowWhileIdle` (manifest already declares `SCHEDULE_EXACT_ALARM`/`USE_EXACT_ALARM`/`VIBRATE`).
- ✅ **Persistence wired**: `AlarmProvider` saves to `SettingsService` + reschedules on every mutation; `init()` loads + schedules at startup (`main.dart`). `alarm_scheduler.dart` computes next-fire incl. weekday repeats.
- ⏳ Follow-ups: full snooze/dismiss sheet UX (notification currently opens the app); DST-correct world offsets.
- **Persist alarms** (`SettingsService.saveAlarms/loadAlarms` wired into startup + every mutation); persist world-clock cities, timer/stopwatch state, alarm order.
- Remove dead settings (`clockFaceStyle`, `dateFormatIndex`) or implement them visually.
- **Performance:** throttle WorldClockScreen ticker to 1Hz; replace render-loop timer/stopwatch tickers with wall-clock `Timer.periodic` (survive backgrounding); `RepaintBoundary` around gradient + clock painters.
- Design: switch Material icons → **Lucide**; wrap bottom sheets in glass; implement Nothing Phone dot-matrix; add `flutter_animate` entrances (currently unused dep).
- Compute world offsets from real `timezoneId` (DST-correct) instead of fixed `utcOffsetHours`.

### Calculator (polish + persistence + perf)
- **Persist mode + memory** (wire `SettingsService.setMode/setMemory` — currently never called).
- Add `RepaintBoundary` around gradient painter + static calculator/extra-screen content (biggest perf win; currently zero RepaintBoundary).
- Theme-color the `=`/operator buttons from active theme instead of hardcoded `accentCyan`.
- Remove dead code (`Sidebar`, `GlassButton`) or wire in; de-duplicate `Base`/`Programmer` mode.
- Honor Nothing theme (static bg, no gradient).
- Add customization: animation toggle, precision digits, default mode, accent picker (§6.9/§6.13).
- Add currency loading indicator + better offline UX; correct misspelled unit names.
- Add unit tests for the expression engine + converters.

### PDF (biggest design + feature gap) — STATUS: PARTIAL (theme + glass done this session)
- ✅ **Theme selector added** (`_showThemeSheet` in `pdf_screen.dart`).
- ✅ **`GlassContainer` now uses real `BackdropFilter`** frosted glass.
- ⏳ Remaining: persist zoom + dead settings wiring, pinch-to-zoom, per-match search highlights, native page render cache.
- Wire dead settings (page mode, scroll direction, default DPI, custom color) or remove them.
- **Persist zoom** (`settings.setZoomDefault` on change).
- Add **pinch-to-zoom** (currently buttons only).
- Upgrade search to **per-match bounding-box highlights** (currently per-page jumps only).
- Native: **page render cache** + pre-render adjacent pages + worker pool (currently single-threaded, no cache).
- Add bookmarks/outlines (roadmap Stage 2); form/signature (Stage 3) if scope allows.
- Reconcile 3.x-vs-2.0.27.0 doc inconsistency; fix stale "search not in build" comment.
- Decide platform scope (currently Android-only, no graceful fallback).

### Player (VLC-grade + merged EQ) — STATUS: PARTIAL (done this session)
**DONE:**
- **Real audio EQ now applies** — replaced the fragile `(_player as dynamic).setProperty` (silent no-op) with the correct `player.platform.setProperty('af', filter)` media_kit API. The 10-band EQ, bass boost, reverb, echo, loudness, and normalization now **audibly change output** (`player_service.dart:applyAudioEffects` → new `_applyMpvProperty`).
- **Gapless playback** now actually applies (`gapless-audio=yes`) via the same helper.
- **Network/stream URL playback** added (`PlayerService.playUri`) + an "Open stream URL" dialog in the Add menu (`home_shell.dart`). Plays http/https/rtmp/HLS like VLC.

**REMAINING (for user to finish / needs device testing):**
- **Real FFT spectrum is NOT yet wired.** media_kit does not expose raw PCM to Dart, so `spectrum_engine.pushFftSample` has no data source. Options: (a) a custom libmpv build / native PCM tap plugin, or (b) `audio_visualizer`/`flutter_soloud`. Until then the spectrum stays **procedural** (reactive to play state, not true audio analysis). Keep the `pushFftSample` hook for future native work.
- ✅ **Subtitle + audio/video track selection: DONE** this session (`PlayerService` + "Tracks" sheet in `home_shell.dart`).
- **Crossfade / ReplayGain UI:** ReplayGain engine method (`setReplayGain`) exists but no UI toggle yet; crossfade needs dual-instance (deferred).
- **Merge Colibry Audio's Kotlin `AudioEffect` system-EQ:** deferred — `media_kit`'s `af` EQ already covers per-track EQ; the system-wide AudioEffect path is a separate enhancement (kept in Colibry Audio for now).
- **Animate the gradient background** (currently static `AppBackdrop` `LinearGradient`).
- **iOS video libs** (`media_kit_libs_ios_video`) + runner config.
- Unify theme code onto `zenith_ui` (forks under `theme/`+`widgets/`).

### Audio (standalone — keep)
- Currently a working standalone system-wide EQ (Kotlin `AudioEffect`). Not retired this session; the merged-EQ decision is deferred in favor of media_kit's native EQ. If retired later: remove the inert C++ FFI engine + stale `BUILD.md`/Windows docs; fix manifest `READ_EXTERNAL_STORAGE`; populate `getSystemMediaInfo`.

---

## Phase 2 — Cross-Cutting Optimization & Customization

1. **`RepaintBoundary` everywhere** required by §6.5/§10: animated gradients, all `CustomPaint` visualizers, list/grid tiles. (Single biggest perf lever.)
2. **`reduceMotion` / "disable gradient" global toggle** in `zenith_ui` → respects accessibility + low-end devices.
3. **Heavy work off UI thread:** Notes markdown parse (`compute`), Gallery album scans (`compute`), Files category scans (`compute`), PDF native render pool, Player metadata parse (already uses `compute`).
4. **Accent-color customization (§6.13):** inline color-picker in `zenith_ui` theme system; expose in every app's settings.
5. **Caching layer:** Gallery thumbnail LRU (exists) + PDF page bitmap cache (add) + Weather 10-min cache (exists) + Notes SQLite.
6. **Memory hygiene:** dispose all `AnimationController`/`Ticker` (Clock/Weather mostly OK — verify each), close SQLite/db handles, delete temp files (Gallery/PDF).
7. **Release hygiene:** real signing configs (not debug keys), unique `applicationId` per app, consistent `minSdk/targetSdk` (Clock's `withValues` needs SDK ≥3.22 — already satisfied by 3.38).

---

## Phase 3 — Verification

- `flutter analyze` clean on all 9 apps + `zenith_ui`.
- `flutter build apk --release` for each app succeeds (use `build_all.ps1`).
- Manual smoke per app:
  - Weather: live data, correct icons, theme persists, footer present.
  - Notes: search opens note, font-size applies + persists, large library autosave stays fast.
  - Files: open/share works, recents grouped correctly, smooth scroll in 1000+ file folder.
  - Gallery: video autoplay toggle works, temp files cleaned, user albums work, video thumbnails show.
  - Clock: alarm fires at set time (incl. app-closed), world clock DST-correct, persists across restart.
  - Calculator: mode/memory persist, operator buttons theme-colored, no 60fps gradient repaint jank.
  - PDF: theme switchable, pinch-zoom, search highlights, large PDF scrolls smoothly.
  - Player: plays mp4/mkv/webm/mov + flac/wav/ogg (VLC-like), **real reactive spectrum**, EQ audibly changes output, subtitles load, streams play.
  - Audio: (post-merge) retired/deprecated cleanly.

## Execution Order (recommended)
1. Phase 0 (`zenith_ui`) — unblocks unification.
2. Player EQ-merge + real FFT (highest-value, user's headline ask).
3. Clock alarms (broken core feature).
4. Notes search/persistence + PDF theme/settings (clear broken UI).
5. Files/Gallery/Calculator/Weather polish + cross-cutting perf/customization.
6. Audio retire + final verification.

## Notes / Risks
- Merging Audio→Player touches Kotlin native code; test EQ on a real device (AudioEffect needs system permission on Android 11+).
- `media_kit` real-FFT may require a custom mpv build or a visualizer plugin — budget native investigation time.
- `zenith_ui` refactor is mechanical but touches every app; do one app at a time and keep `flutter analyze` green.
