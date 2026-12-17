# Colibry Weather

A premium weather app for Android, built with Flutter. Forecasts with animated visualizations and location support in a glassmorphic dark UI.

## Features

- **Current conditions** with temperature, humidity, wind, UV index
- **Hourly forecast** with animated chart
- **7-day forecast** with daily high/low
- **Location search** with saved locations
- **Weather visualizations** using CustomPaint
- **Animated backgrounds** that respond to conditions
- **5 themes** including Nothing Phone (red/white/black)

## Architecture

```
lib/
  main.dart
  models/weather_data.dart
  providers/weather_provider.dart, theme_settings.dart
  services/
  ui/
    screens/ (home, settings)
    widgets/ (weather charts, condition cards, ...)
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
