# Colibry Suite

A collection of 25 Android apps: 15 Flutter apps and ten native Android projects. [Colibry Center](Colibry%20Center/) is app 20, [Center WearOS](Colibry%20Center%20WearOS/) is app 21, [Agent](Colibry%20Agent/) is app 22, [Dots](Colibry%20Dots/) is app 23, [Coder](Colibry%20Coder/) is app 24 and [UI](Colibry%20UI/) is app 25. Older phase notes below are historical.

Use `check_suite.ps1 -Analyze -Test` for no-app-build verification and `generate_icons.ps1 -Check` for launcher-source checks. Build and collection tooling reads `apps.json`; Audio and Converter are deprecated. Preview the canonical icon family in `branding/index.html`.

---

## Apps

| App | Package | Status | Key Features |
|-----|---------|--------|-------------|
| **Center** | `colibry_center` | 0.99.0 | Signed catalog, downloads, installation, daily checks and self-update; includes Colibry UI |
| **Coder** | `com.colibry.coder` | 0.6.0 | Offline IDE, selection and clipboard controls, WASI project files, terminal, SQLite and Browser-only web previews |
| **UI** | `com.colibry.ui` | 0.2.0 | Optional Android Home launcher, searchable and pinned apps, five themes, grid and icon controls, wallpaper selection and dimmed screensaver clock |
| **Dots** | `com.colibry.dots` | 0.3.0 | Staggered groups follow phone motion across the screen, with untimed manual rides, live preview and Quick Settings |
| **Center WearOS** | `com.colibry.center.wear` | New | Watch-only signed catalog, installation, daily checks and self-update |
| **Agent** | `com.colibry.agent` | 0.73.0 | Local models, reviewed tools, CPU/Adreno comparison, Live, Browser-assisted reading and document editing |
| **Browser** | `zenith_browser` | 0.98.0 | GeckoView tabs, private Coder previews, downloads, tracker protection and an expandable Omni page chat |
| **Files WearOS** | `com.colibry.files.wear` | Beta | FTP client, APK installation, watch storage and FTP server |
| **Player** | `zenith_player` | Working | VLC-grade media player, 10-band EQ, gapless, streams, subtitles, ReplayGain |
| **Weather** | `zenith_weather` | Working | 8 immersive weather scenes, particles, wiper, multi-city, AQI, warnings, map |
| **Clock** | `zenith_clock` | Working | Alarms (real notifications), world times (DST-correct), timer, stopwatch |
| **Notes** | `zenith_notes` | Working | SQLite, rich text, folders, labels, PDF/CSV export, LaTeX, speech-to-text |
| **Gallery** | `zenith_gallery` | Working | SQLite albums/favorites/hidden, masonry grids, video playback, EXIF |
| **Files** | `zenith_files` | Working | File manager, browse/search/archive, Open/Share, date-bucketed recents |
| **Calculator** | `zenith_calculator` | Working | Standard/Scientific/Converter/History modes, currency conversion, fl_chart |
| **PDF** | `zenith_pdf` | Working | PDFBox native reader, theme selector, BackdropFilter glass, zoom/DPI persist |
| **Colibry Desktop** | `com.colibry.desktop` | Working | Consent-based screen casting and an independent external-display workspace; optional Linux userland is planned, not yet implemented. |
| **Island** | `com.colibry.island` | Experimental | Native notification and media overlay; device verification required. |
| **Calendar** | `zenith_calendar` | Working | table_calendar integration, events |
| **Phone** | `flutter_phone` | 0.96.3 | Contacts, call log, Android Telecom dialer and call controls |
| **Game Center** | zenith_game_center | Beta | 11 offline games, all seven Phone games ported, 0.95 Beta |
| **Password Manager** | `zenith_password_manager` | Beta | AES-256-GCM local vault, password generator, health center, auto-lock, 0.95 Beta |
| **Watch** | `com.colibry.watch` | 0.96.1 | 26 watch faces, independent app and face themes, static always-on previews and a lightweight Wear OS receiver |

### Future beta work


- **Password Manager** -- Autofill/passkey provider integration is staged for a later beta; the local vault is implemented.

---

## Shared Design System: `zenith_ui`

**Path:** `packages/zenith_ui/`  
**Package:** `zenith_ui` v1.0.0  
**Status:** Declared as a path dependency by all 15 included apps; app-specific screens may still retain local widget copies until migrated.

### Exports

| File | What it provides |
|------|-----------------|
| `colors.dart` | `GlassColors` (base palette), `ZenithThemeColors` (5 themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon, Nothing) |
| `app_theme.dart` | `zenithThemeData`, `ZenithTheme`, semantic color tokens, and a `ThemeExtension` for active themes |
| `text_styles.dart` | `GlassTextStyles` -- 8 Outfit font text style factories |
| `theme_controller.dart` | `ThemeController` with persisted theme selection, `reduceMotion`, accent color |
| `glass_container.dart` | `GlassContainer` -- BackdropFilter frosted glass card (radius 24, blur 20) |
| `animated_gradient_bg.dart` | `AnimatedGradientBg` -- 3 orbiting radial blobs, 25s loop, RepaintBoundary, Nothing dot-matrix aware |
| `theme_selector_sheet.dart` | `ThemeSelectorSheet` -- bottom-sheet theme picker |
| `footer.dart` | `ZenithFooter` -- standard app footer |
| `glass_button.dart` | `ZenithTextButton` / `ZenithPrimaryButton` |
| `accessibility.dart` | `ZenithTapTarget`, tooltip, and semantic helpers with 48 dp minimum targets |
| `snack_bar.dart` | `zenithSnackBar` with glass white background |
| `motion.dart` | Shared `flutter_animate` fade+slide presets + `reduceMotion` flag |

### Dependencies
`provider`, `google_fonts`, `flutter_animate`, `lucide_icons`, `shared_preferences`

---

## Design Language

### Philosophy
Dark, glass, neon. Frosted glass surfaces with saturated accent colors and soft motion. Defined in `DESIGN_LANGUAGE.md` (580 lines).

### Core Principles
- **Glassmorphism everywhere**: `BackdropFilter` blur on cards, translucent backgrounds, subtle borders
- **5 color themes**: Each with dark + light variants, 3 accent colors (primary/secondary/tertiary)
- **Typography**: Outfit font exclusively, 8 text styles (titleLarge through labelSmall)
- **Icons**: Lucide Icons exclusively
- **Motion**: Fade + slide patterns via `flutter_animate`, no bounce/rotation/extreme movement
- **Layout**: 24px/16px padding, 520px max width, responsive

### Theme Tokens

| Token | Description |
|-------|-------------|
| `background` | Deep theme-colored background |
| `backgroundCard` | Slightly lighter card surface |
| `primary` | Main accent color |
| `secondary` | Supporting accent |
| `tertiary` | Highlight accent |
| `textPrimary` | High-contrast text |
| `textSecondary` | Medium-contrast text |
| `textMuted` | Low-contrast text |
| `glassWhite` | Translucent white for glass effects |
| `glassBorder` | Subtle border color |

---

## Common Dependencies Across Apps

| Package | Used By | Purpose |
|---------|---------|---------|
| `google_fonts` | 13/14 apps | Outfit font (all except Phone) |
| `provider` | 12/14 apps | State management (all except Phone, Converter) |
| `flutter_animate` | 13/14 apps | Transition animations (all except Phone) |
| `lucide_icons` | 13/14 apps | Icon set (all except Phone) |
| `shared_preferences` | All 14 apps | Local persistence |
| `intl` | 9/14 apps | Date/time/number formatting |
| `path_provider` | 6/14 apps | File system paths |
| `permission_handler` | 7/14 apps | Runtime permissions |
| `share_plus` | 6/14 apps | Share functionality |

---

## Build System

### `build_all.ps1`
Select one or more apps (1–25), or all. The script reads individual release Markdown files, runs Flutter or native Gradle, verifies the APKs and publishes a beta with a signed catalog. Use `-LocalOnly` to skip publication or `-ValidateOnly` to preview. See [RELEASE.md](RELEASE.md).

### `collect_arm64.ps1`
Post-build collector. Copies verified phone (`arm64-v8a`) and watch (`armeabi-v7a`) APKs from local `dist/` to root `dist/`. Missing or stale sources fail collection.

### Output
Local splits default to `arm64-v8a`, `armeabi-v7a`, and `x86_64`. Agent produces only `arm64-v8a`. Publication selects ARM64 for phones and ARMv7 for Wear OS. Unexpected or stale ABI outputs are rejected.

---

## Per-App Architecture Pattern

Most apps follow this structure:
```
lib/
  main.dart                    Entry point
  models/                      Data models
  providers/                   ChangeNotifier state
  services/                    API, persistence, platform
  ui/
    theme/
      colors.dart              GlassColors + theme palettes
      app_theme.dart           ThemeData factory
      text_styles.dart         Text style factories
    screens/                   Full-page widgets
    widgets/                   Reusable components
      glass_container.dart     GlassContainer (local copy)
      animated_gradient_bg.dart AnimatedGradientBg (local copy)
      theme_selector_sheet.dart Theme picker (local copy)
```

Most apps maintain local copies of the glass/gradient/theme widgets while migration remains incremental, even though all included apps declare the shared path dependency.

---

## Known Issues / Technical Debt

1. **zenith_ui adoption**: All included apps declare the shared package, but migration from local screen/widget copies remains incremental.
2. **No shared state or IPC**: Apps are fully independent; no inter-app communication.
3. **Android-only builds**: Phone app has iOS-incompatible plugins. Most apps target Android exclusively.
4. **Media_kit limitations**: Player spectrum is procedural/fake (media_kit doesn't expose raw PCM to Dart). Real FFT requires a native plugin.
5. **Audio merge deferred**: Colibry Audio's Kotlin AudioEffect EQ works but merging into Player is complex.
6. **Phone app naming**: Package is `flutter_phone` (not `zenith_phone`), uses different icon scheme, older SDK.
7. **Beta integrations**: Password Manager autofill and passkey provider integrations are staged for a later beta.

---

## Plan Status (from PLAN.md)

| Phase | Description | Status |
|-------|-------------|--------|
| **Phase 0** | Foundation: `zenith_ui` package extracted | Done (shared package available; adoption remains incremental) |
| **Phase 1** | Per-app correctness: features working, bugs fixed | Substantially complete across the 15 included apps |
| **Phase 2** | Cross-cutting optimization: RepaintBoundary, reduceMotion, caching, memory hygiene | In progress |
| **Phase 3** | Verification: flutter analyze clean, release builds, smoke tests | In progress; release signing and native build blockers remain |

### Core Apps (Phase 1 status)
- **Player**: Real EQ, gapless, streams, subtitles, ReplayGain -- DONE
- **Weather**: 8 scenes, particles, wiper, multi-city, AQI, warnings -- DONE
- **Clock**: Alarms fire, DST world times, snooze/dismiss -- DONE
- **Notes**: SQLite, search-to-editor, font-size persist, grid fix -- DONE
- **Gallery**: SQLite albums/favorites/hidden, masonry, video -- DONE
- **Files**: Open/Share, date-bucketed recents -- DONE
- **Calculator**: Modes + memory persist, theme operators -- DONE
- **PDF**: Theme selector, real glass, zoom/DPI persist -- DONE
- **Audio**: Standalone working, merge deferred -- DONE

---

## File Structure

```
Zenith/
  packages/zenith_ui/           Shared design system
  Colibry Watch/                Phone + Wear OS watch face (native Gradle)
  system/                       Architecture diagrams
  dist/                         Collected release APKs
  deprecated/Colibry Audio/                 System audio EQ
  Colibry Browser/               GeckoView browser with Agent page sharing
  Colibry Calendar/              Calendar with events
  Colibry Calculator/            Multi-mode calculator
  Colibry Clock/                 Alarms + world clock
  Colibry Dots/                  Passenger motion cues
  Colibry Coder/                 Offline IDE and browser toolchains
  deprecated/Colibry Converter/             YouTube Music converter
  Colibry Files/                 File manager
  Colibry Gallery/               Photo gallery
  Colibry Game Center/           11-game offline arcade hub (0.95 Beta)
  Colibry Center/                Suite installer and updater
  Colibry Notes/                 Rich note-taking
  Colibry Password Manager/      Encrypted local vault (0.95 Beta)
  Colibry PDF/                   PDF reader
  Colibry Phone/                 Contacts + call log
  Colibry Player/                Media player (flagship)
  Colibry Weather/               Weather app
  build_all.ps1                 Batch build script
  collect_arm64.ps1             APK collector
  validate_apps.ps1             Registry/version validator
  release_helpers.ps1            APK metadata/signature helpers
  RELEASE.md                    Release gates and signing hook
  .fvmrc                        Pinned Flutter toolchain
  DESIGN_LANGUAGE.md            Design system spec (580 lines)
  PLAN.md                       Master improvement plan (295 lines)
  WEATHER.md                    Weather app documentation
  SUITE.md                      This file
```


