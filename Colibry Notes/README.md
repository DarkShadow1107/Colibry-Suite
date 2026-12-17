# Colibry Notes

A premium note-taking app for Android, built with Flutter. Version 0.95 Beta turns quick capture into a flexible notebook for typed notes, checklists, and editable handwriting.

## Features

- **Rich note editor** with markdown support
- **Ink & draw workspace** with finger/stylus input, editable vector strokes, undo, and erase
- **Pen and highlighter tools** with adjustable width and a multi-color palette
- **Paper styles** including plain, ruled, graph, dot grid, and midnight pages
- **Writing colors** for typed note content and ink pages
- **Checklists** with animated check transitions
- **Folders** with custom colors and icons
- **Labels** for cross-folder organization
- **Pin notes** to keep important ones on top
- **Archive** notes you want to keep but hide
- **Trash** with restore and permanent delete
- **Search** with real-time filtering across all notes
- **Color coding** for visual organization (8 colors)
- **Sort** by date modified, date created, or title
- **List and grid** view modes
- **Word and character count** in editor
- **Auto-save** with visual indicator
- **Duplicate and export** notes
- **5 themes** including Nothing Phone (red/white/black)
- **Quick capture rail** for typed notes, ink pages, and checklists
- **Fast local autosave** using single-note SQLite upserts

## Architecture

```
lib/
  main.dart
  models/note.dart, folder.dart
  providers/notes_provider.dart, folders_provider.dart, theme_settings.dart
  services/notes_service.dart, settings_service.dart
  ui/
    screens/ (home, editor, folders, labels, trash, search, settings)
    widgets/ (note_card, folder_card, checklist_item, color_picker, ink_canvas, label_chip)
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
