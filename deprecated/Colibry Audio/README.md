# Colibry Audio

> **System-wide audio equalizer for Android** — a glass-styled, themeable, and lightweight EQ that runs on top of any audio output on your device.

**Version:** v0.9 Beta

---

## What is Colibry Audio?

Colibry Audio is a Flutter + native (Kotlin / C++) Android application that applies a 10-band parametric equalizer and a set of DSP effects to the device's global audio stream. It is a strict successor to the original Windows desktop build of the project, which has been deprecated and removed in favour of a single, focused Android-only experience.

The app uses the Android `AudioEffect` family (`Equalizer`, `BassBoost`, `Virtualizer`, `LoudnessEnhancer`, `PresetReverb`) combined with a custom C++ DSP layer (FFI) to deliver low-latency, real-time audio processing.

---

## Features

### 10-Band Parametric Equalizer
- 10 log-spaced frequency bands from **32 Hz** to **16 kHz**
- Gain range: **-12 dB to +12 dB** per band
- Live, smooth animation as you drag sliders
- **EQ curve graph** drawn above the bands — a smooth Catmull-Rom spline that visualises the curve in real time and fills the area under it with a gradient
- 22 built-in factory presets, plus unlimited custom presets

### Built-in Presets
`Flat`, `Bass Boost`, `Treble Boost`, `Powerful`, `Vocal Boost`, `Electronic`, `Rock`, `Pop`, `Jazz`, `Classical`, `Hip Hop`, `R&B`, `Latin`, `Acoustic`, `Live`, `Gaming`, `Movie`, `Podcast`, `Bass Reducer`, `Midnight`, `Small Spkrs`, `Loudness`

### Preset Management
- Tap the preset button to open a **modal preset list**
- Scrollable list of all presets with a checkmark on the active one
- **+** button to save your current EQ shape as a new custom preset
- **✕** button to delete any custom preset (factory presets are protected)
- Custom presets are persisted across app restarts
- A confirmation snackbar appears after saving (`Saved "<name>"`)

### DSP Effects (2 rows of 3 knobs)

| Row 1 | Row 2 |
|---|---|
| **BASS BOOST** | **CLARITY** |
| **SURROUND** (Virtualizer) | **DYNAMIC** (Dynamic Boost) |
| **LOUDNESS** | **AMBIANCE** (Preset Reverb) |

Each effect has its own intensity slider (0-100%). All effects are off by default and apply only when EQ is enabled.

### Audio Effects Stack
- **Bass Boost** — Android `BassBoost` audio effect, targeting low-end punch
- **Surround** — Android `Virtualizer`, 3D positional widening
- **Loudness** — Android `LoudnessEnhancer`, full-range gain compensation with adjustable max boost (0-30 dB)
- **Clarity** — custom EQ curve targeting the 4-8 kHz range for vocal and instrument presence
- **Dynamic Boost** — combines `BassBoost` strength with `LoudnessEnhancer` for a more aggressive, full-range punch
- **Ambiance** — Android `PresetReverb` with 5 selectable stages

### Master System Volume
A dedicated slider that maps to the device's media stream volume. Updates when the hardware volume keys are pressed.

### Themes
Four built-in glass themes, selectable from a glass-style modal that matches the app's design language:

| Theme | Vibe |
|---|---|
| **Midnight Aurora** (default) | Purple / cyan / pink neon |
| **Emerald Abyss** | Deep greens with lime accent |
| **Solar Flare** | Warm reds, oranges, gold |
| **Cyberpunk Neon** | Hot pink / cyan / yellow |

The active theme tints:
- The background, EQ card, and effect knobs
- The EQ curve graph
- The preset modal and theme modal
- The slider color (or rainbow mode)

### Slider Color Customization
- Choose any of six accent colors for the EQ sliders
- **Rainbow Mode** paints each band in a different color from a full spectrum
- Selection persists across launches

### Spectrum Analyzer (Optional)
- Toggle in **Settings → Spectrum Analyzer**
- 10-band FFT visualization that mirrors the system audio output
- Uses Android `Visualizer` API
- **Auto-disabled on Android 10+** (SDK 29+) — the `Visualizer` API can no longer capture other apps' audio from Android 10. A hint label appears in the settings when disabled
- Auto-recovery: if the visualizer produces 90 frames of zero data, the app re-initialises it automatically
- Polls at 32 ms to balance smoothness with battery / thermal cost

### Glass Design Language
- Glassmorphic cards, frosted backgrounds, soft borders
- Spring-physics `flutter_animate` entrance animations
- `lucide_icons` icon set
- Responsive layout: centered single-column on mobile, glass card on larger screens

### Privacy
- **No analytics**, **no tracking**, **no third-party SDKs**
- All processing is local on the device
- Custom presets and preferences stored in `SharedPreferences` only
- Full Privacy Policy available in **Settings → Privacy Policy → View**

---

## Project Structure

```
zenith_audio/
├── android/
│   └── app/src/main/
│       ├── AndroidManifest.xml
│       └── kotlin/com/zenithaudio/zenith_audio/
│           └── MainActivity.kt        # AudioEffect setup, method channels
├── lib/
│   ├── main.dart                       # App entry, theme
│   ├── engine/
│   │   ├── audio_controller.dart       # Main state, ChangeNotifier
│   │   ├── audio_engine_bindings.dart  # FFI bindings to C++ DSP
│   │   └── visualizer_mock.dart        # Visualizer data feed
│   └── ui/
│       ├── screens/
│       │   └── home_screen.dart        # Main UI, settings dialog
│       ├── theme/
│       │   ├── colors.dart             # GlassColors + themes
│       │   └── text_styles.dart        # Typography
│       └── widgets/
│           ├── glass_container.dart    # Glass card primitive
│           ├── eq_slider.dart          # Custom vertical slider
│           └── eq_graph_widget.dart    # EQ curve CustomPaint
├── src/
│   ├── zenith_audio_engine.h           # C++ DSP header
│   └── zenith_audio_engine.cpp         # C++ DSP implementation
├── pubspec.yaml
├── DEPRECATED.md                       # Windows deprecation notice
└── BUILD.md                            # Android build instructions
```

### Diagrams

System diagrams are in the `system/` folder (`.mmd` source, convert to `.svg` with Mermaid CLI):

- [`system/architecture.svg`](system/architecture.svg) — Component architecture
- [`system/how_it_works.svg`](system/how_it_works.svg) — End-to-end flow
- [`system/use_cases.svg`](system/use_cases.svg) — Use cases
- [`system/interaction.svg`](system/interaction.svg) — Interaction sequence
- [`system/state.svg`](system/state.svg) — State machine
- [`system/activity.svg`](system/activity.svg) — Activity workflow

---

## Permissions

The app declares two permissions in `AndroidManifest.xml`:

| Permission | Reason |
|---|---|
| `MODIFY_AUDIO_SETTINGS` | Required to attach `Equalizer`, `BassBoost`, `Virtualizer`, `LoudnessEnhancer`, `PresetReverb` to the global audio output |
| `RECORD_AUDIO` | Required only when the **Spectrum Analyzer** is enabled. On Android 10+ this permission cannot capture other apps' audio and the spectrum feature is disabled in the UI |

The app does **not** request `READ_EXTERNAL_STORAGE`, `WRITE_EXTERNAL_STORAGE`, or any other sensitive permission. There is no file picker and no media playback in this build.

---

## Build

### Requirements
- Flutter 3.27 or newer
- Android SDK 23 (Android 6.0) or higher
- Android NDK
- A physical Android device is recommended for testing audio effects (emulators have limited AudioEffect support)

### Steps
```bash
flutter pub get
flutter build apk --release
```

The signed release APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

### Branches
- `main` — stable releases
- `android-beta` — active development of the Android-only build

---

## Changelog

### v0.9 Beta (current)
- **Android-only focus** — Windows desktop build removed
- **Removed local file player** — app is now a strict system EQ, no media playback
- **EQ curve graph** — smooth Catmull-Rom spline drawn above the bands, gradient fill, dot at each band
- **Modal preset list** — replaced inline chip selector with a bottom sheet (scrollable, checkmark, delete, save)
- **Privacy Policy in Settings** — accessible from the settings dialog
- **App version footer** — "Colibry Audio · v0.9 Beta" pinned at the bottom of the screen
- **Glass-style theme selector** — replaced the default Material `DropdownButtonFormField` with a glass modal showing each theme's color palette and a checkmark on the active one
- **Restored DSP effects** — Clarity, Dynamic Boost, Ambiance knobs are back (2nd row of 3)
- **Renamed "3D Virtual" → "Surround"** to match the new effect layout
- **Spectrum analyzer** — moved to a settings toggle, auto-disabled on Android 10+
- **Performance** — Visualizer polling reduced to 32 ms, auto-recovery on dead frames
- **Lint cleanup** — all `curly_braces_in_flow_control_structures` warnings resolved

### Earlier (Windows desktop, deprecated 2026-06-01)
- Original Win32 + Flutter desktop build
- Local WAV / MP3 playback
- Synthesizer with `toggleSynthPlay`
- Windows portable build script (`pack_portable.ps1`)

---

## License

Private / unspecified. The Windows desktop artifacts are archived in `DEPRECATED.md` and are no longer maintained.

## Part of Zenith Suite

See [../README.md](../README.md) for the full collection and [../system/zenith_suite_architecture.svg](../system/zenith_suite_architecture.svg) for the suite architecture.

## Support

For issues, feature requests, or to report a bug, open an issue on the project's GitHub repository.
