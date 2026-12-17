# Colibry Calculator

A premium calculator for Android, built with Flutter. Standard, scientific, converter, and history modes with a glassmorphic dark UI.

## Features

- **Standard mode** with basic arithmetic and memory (MC, MR, M+, M-)
- **Scientific mode** with trigonometric, logarithmic, and exponential functions
- **Unit converter** with multiple categories
- **Calculation history** with persistent storage
- **Expression display** with real-time result preview
- **5 themes** including Nothing Phone (red/white/black)

## Architecture

```
lib/
  main.dart
  models/calculation_history.dart, unit_conversion.dart
  providers/calculator_provider.dart, theme_settings.dart
  services/settings_service.dart
  ui/
    screens/ (home, scientific, converter, settings)
    widgets/ (calculator_button, number_display, history_panel, glass_button, ...)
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
