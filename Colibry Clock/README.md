# Colibry Clock

A premium clock app for Android, built with Flutter. World clock, alarms, stopwatch, and timer with analog and digital displays.

## Features

- **World clock** with city search and multiple timezones
- **Digital and analog** clock displays
- **Alarms** with repeat days, snooze, and custom labels
- **Stopwatch** with lap tracking
- **Timer** with animated circular progress
- **5 themes** including Nothing Phone (red/white/black)

## Architecture

```
lib/
  main.dart
  models/
  providers/clock_provider.dart, alarm_provider.dart, stopwatch_provider.dart, timer_provider.dart, theme_settings.dart
  services/
  ui/
    screens/ (home, world_clock, alarm, stopwatch, timer, settings)
    widgets/ (digital_clock_display, analog_clock, alarm_tile, timer_circle, ...)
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
