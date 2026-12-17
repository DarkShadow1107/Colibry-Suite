# Colibry Player

Colibry Player is a Flutter local media player for Android and Windows. It plays
nearly every audio and video format through `media_kit` (libmpv) and ships a
glassmorphism UI with a procedurally animated spectrum timeline that doubles as
the seek bar.

## Highlights

- Plays virtually every audio format (MP3, FLAC, AAC, OGG, Opus, WAV, ALAC,
  AIFF, WMA, AC3, DTS, WavPack, TTA, AMR, MIDI, …) and every common video
  format (MP4, MKV, WebM, AVI, MOV, WMV, FLV, MPEG, 3GP, TS, M2TS, HEVC, AV1, …)
  via `media_kit` (libmpv).
- Animated spectrum timeline that is also a fully seekable progress bar — tap
  or drag anywhere on it to jump.
- Library with persistence between sessions, search, sort, drag-to-reorder,
  per-track remove, and clear-all.
- Settings sheet with volume, playback speed, spectrum style (bars, mirror,
  wave, dots), bar count, smoothing, sensitivity, shuffle, loop mode,
  persist-library toggle, video-on/off, etc.
- Video surface that auto-shows when a video track is playing.
- Pick single files, multiple files, or a whole folder of media.

## Targets

- Android 7.0 and above (`minSdkVersion 24`).
- Windows 10/11 desktop (requires Visual Studio 2022 with the *Desktop
  development with C++* workload, see `WINDOWS.md`).

## Run

```bash
flutter pub get
flutter run
```

To run the Windows build specifically:

```bash
flutter run -d windows
```

## Architecture

```
lib/
  main.dart
  models/
  providers/
  services/
  ui/
    screens/
    widgets/
    theme/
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
flutter build apk
flutter build windows
```

See `WINDOWS.md` for desktop-specific build requirements and notes.

## Part of Zenith Suite

See [../README.md](../README.md) for the full collection and [../system/zenith_suite_architecture.svg](../system/zenith_suite_architecture.svg) for the suite architecture.
