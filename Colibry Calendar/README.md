# Colibry Calendar

A premium calendar app for Android, built with Flutter. Manage events with day, week, and month views in a glassmorphic dark UI.

## Features

- **Day view** with hourly timeline
- **Week view** with multi-day grid
- **Month view** with calendar grid
- **Agenda view** with upcoming events list
- **Event creation** with title, description, location, color
- **Recurring events** (daily, weekly, monthly, yearly, custom)
- **Event detail** sheets with edit/delete
- **Color-coded events** for visual organization
- **5 themes** including Nothing Phone (red/white/black)

## Architecture

```
lib/
  main.dart
  models/calendar_event.dart
  providers/calendar_provider.dart, theme_settings.dart
  services/settings_service.dart
  ui/
    screens/ (home, settings)
    widgets/ (day_timeline, week_view, month_grid, agenda_list, event_card, event_form_sheet, event_detail_sheet, recurrence_picker, ...)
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
