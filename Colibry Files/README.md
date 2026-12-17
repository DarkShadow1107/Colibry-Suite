# Colibry Files

A premium file manager for Android, built with Flutter. Browse, search, manage, and analyze storage with a glassmorphic dark UI.

## Features

- **File browsing** with list and grid views
- **Breadcrumb navigation** for quick path traversal
- **Multi-select** with batch operations (copy, move, trash, share, compress)
- **Trash bin** (`.trash` in the app's private storage, following Android scoped-storage rules) with restore, permanent erase, empty-all and an Undo action after deleting. Retention is configurable in Settings: 0, 7, 14, 30 (default), 60 or 90 days, and each entry shows the days left.
- **Storage analyzer** with visual breakdown by category
- **Category browser** (Images, Videos, Audio, Documents, Archives, APKs)
- **Recent files** grouped by date
- **Favorites** for quick access to important files/folders
- **File search** with real-time filtering
- **Archive support** (ZIP extract/compress)
- **Hidden files** toggle
- **Sort** by name, date, size, or type, with an explicit ascending/descending order
- **File properties** viewer with detailed info
- **Network locations** with saved FTP and explicit-FTPS profiles, secure password storage, remote browsing, file/folder operations, and upload/download transfers. Files open straight from the server; APKs install through Android's PackageInstaller without being kept on the device. Plain FTP is clearly marked unencrypted; FTPS certificates are verified.
- **5 themes** including Nothing Phone (red/white/black)

## Architecture

```
lib/
  main.dart
  models/file_item.dart
  providers/file_provider.dart, theme_settings.dart
  services/file_service.dart, settings_service.dart, trash_service.dart, temp_files.dart
  ui/
    screens/ (home, categories, storage, recent, favorites, file_viewer, trash, settings)
    widgets/ (file_list_tile, file_grid_item, storage_bar, breadcrumb_bar, ...)
    theme/ (colors, text_styles, app_theme)
```

### Diagrams

System diagrams are in the `system/` folder (`.mmd` source, convert to `.svg` with Mermaid CLI):

- [`system/architecture.svg`](system/architecture.svg) — Component architecture
- [`system/how_it_works.svg`](system/how_it_works.svg) — End-to-end flow
- [`system/use_cases.svg`](system/use_cases.svg) — Use cases
- [`system/interaction.svg`](system/interaction.svg) — Interaction sequence
- [`system/state.svg`](system/state.svg) — State machine
- [`system/activity.svg`](system/activity.svg) — Activity workflow

## Build

```bash
flutter pub get
flutter build apk
```

## Part of Zenith Suite

See [../README.md](../README.md) for the full collection and [../system/zenith_suite_architecture.svg](../system/zenith_suite_architecture.svg) for the suite architecture.
