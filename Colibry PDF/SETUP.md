# Setup

This folder is a Flutter project, but the platform scaffolding (gradle wrapper JAR, `gradlew`, `gradlew.bat`, generated `mipmap-*` PNGs) is normally created by `flutter create`. Follow the steps below to bootstrap a buildable project.

## One-time setup

1. From this directory, scaffold the Android shell:
   ```bash
    flutter create . --platforms=android --org com.colibry
   ```
   This creates the gradle wrapper jar, `gradlew`, `gradlew.bat`, and the
   `mipmap-*/ic_launcher.png` icons. **Confirm the overwrite prompts** so the
   pre-written `android/app/src/main/AndroidManifest.xml`,
   `android/app/build.gradle.kts`, and `android/app/proguard-rules.pro` from
   this folder are kept (the scaffold will normally keep them; if asked to
   replace, choose **no**).

2. Get dependencies:
   ```bash
   flutter pub get
   ```

3. Generate launcher icons from `lib/icons/icon.svg` (the script reads
   `lib/icons/icon.png`; convert the SVG once if you want PNGs as the base):
   ```bash
   # Inkscape or rsvg-convert
   rsvg-convert -w 1024 lib/icons/icon.svg -o lib/icons/icon.png
   flutter pub run flutter_launcher_icons
   ```
   If you skip this, the default Flutter icon is used; the app will still build.

## Build

```bash
flutter build apk --release --split-per-abi
```

    The split APKs land in `build/app/outputs/flutter-apk/`. The top-level
    release tooling copies them to the Colibry PDF distribution folder.

## What lives where

| File | Purpose |
|---|---|
| `android/app/src/main/AndroidManifest.xml` | Permissions and intent filters (HTTP/HTTPS deep-linking, camera, location, downloads, notifications, foreground service) |
| `android/app/build.gradle.kts` | minSdk 26, targetSdk 36, NDK 28.2, split-per-abi, multidex |
| `android/app/proguard-rules.pro` | Keeps flutter_inappwebview + Chromium internals |
| `android/app/src/main/kotlin/.../MainActivity.kt` | Flutter activity, SAF intents, and persisted document grants |
| `lib/main.dart` | Provider wiring and theme root |
| `lib/core/theme/*` | Zenith design-system colors, text styles, Material dark theme |
| `lib/core/constants.dart` | Search engine list, default ad-block hosts, secure DNS providers, UAs |
| `lib/models/*` | Plain data classes (BrowserTab, Bookmark, HistoryEntry, DownloadItem, SearchEngine, Restriction, SitePermissionRule) |
| `lib/services/storage_service.dart` | SharedPreferences-backed persistence with JSON encoding |
| `lib/services/content_blocker.dart` | `flutter_inappwebview` ContentBlocker wiring (ad/tracker list + user-added hosts) |
| `lib/providers/*` | ChangeNotifier controllers — one per feature |
| `lib/ui/widgets/*` | GlassContainer, AnimatedGradientBg, SectionHeader, UrlBar, TabCard, FindBar, PermissionDialog |
| `lib/ui/screens/*` | BrowserScreen (root), StartScreen, TabsScreen, BookmarksScreen, HistoryScreen, DownloadsScreen, SettingsScreen, PrivacyScreen, RestrictionsScreen, SearchEngineScreen, SitePermissionsScreen, ThemeSelectorSheet |
| `system/*.mmd` | Mermaid diagrams (architecture, use cases, state, activity, sequence) |
