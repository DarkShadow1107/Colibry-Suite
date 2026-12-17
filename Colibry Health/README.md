# Colibry Health

A private, offline-first health and fitness app for Android, built natively with **Kotlin + Jetpack Compose**.

## Why native

Health needs Android platform work - step and heart-rate sensors, a foreground step service, GPS, Health Connect and SQLite - so the app is one native Gradle module. Compose keeps the interface in the same language, with no second runtime or bridge to maintain.

## Features

- **Today** - activity ring with steps, distance, calories and active minutes, goal streak, heart rate, sleep, water, weight/BMI, mindfulness and quick actions.
- **Steps** - background step counter, daily goal, 14-day bar chart and history.
- **Heart rate** - measure with the phone sensor, add manual readings, training zones and history.
- **Sleep** - log bedtime and wake time, stage estimates, sleep score, trend and history.
- **Fitness** - six workout types (running, walking, cycling, strength, yoga, swimming), GPS distance, timer with pause/resume, calorie estimate, average/max heart rate and history.
- **Food** - calorie budget, protein/carb/fat macros, meals and water tracking.
- **Body** - weight, body fat, waist, BMI and a weight trend.
- **Cycle** - period logging, average cycle, next-period and fertile-window estimates.
- **Mindfulness** - Box, 4-7-8 and Calm breathing patterns with an animated breathing ring and session log.
- **You** - daily goals, reminders, achievements, theme picker, automatic Health Connect sync, JSON export/import and delete-all.

## Data and privacy

- Everything is stored on the device in SQLite (`colibry-health.db`) plus a small profile in SharedPreferences.
- No account, analytics or network call. A backup leaves the app only when the user exports it.
- Health Connect is optional and **read-only**; each data type is granted by the user in the system dialog. Once granted, data is retrieved automatically on launch and after the grant - there is no import button - and repeats are de-duplicated by timestamp.
- Permissions: activity recognition (steps), body sensors (heart rate), fine location (workout distance), notifications, and Health Connect reads.

## Technical notes

- Package `com.colibry.health`, minSdk 26, targetSdk 36, compileSdk 36.
- Steps use `TYPE_STEP_COUNTER` with a persisted day baseline; `StepCounterService` is a `health` foreground service. A reboot or day change is handled by resetting/stashing the baseline.
- Watches and other trackers can share steps, distance, calories, heart rate, sleep and weight through Health Connect. If Health Connect is missing or outdated, the You tab links to its Play Store page; permissions are requested through the system Health Connect dialog, and the app never writes to the shared store.
- Five Colibry themes (Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon, Nothing Phone) recolor the glass surfaces and accents; semantic data colors stay fixed so charts remain readable.
- The UI is dark-first to match the Colibry suite: glass cards, neon accents, hand-drawn Canvas rings and charts.

## Build

From this directory:

```powershell
cd android
.\gradlew.bat assembleRelease
```

Or from the suite root: `.\build_all.ps1 -Selection 19`.

Sensor, GPS and Health Connect behaviour still need verification on a physical device.
