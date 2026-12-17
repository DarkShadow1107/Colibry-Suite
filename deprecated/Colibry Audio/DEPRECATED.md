# Deprecated: Windows Version

**Deprecation Date:** June 1, 2026

The Windows version of Zenith Audio has been deprecated and is no longer maintained.

## Reasons

- **Fundamental WASAPI limitation:** Windows does not allow capturing system audio and injecting processed audio back into the same playback device without a virtual audio loopback driver (e.g., VB-Cable).
- **Virtual audio cable complexity:** System-wide EQ requires routing all system audio through a virtual device, capturing it, processing it, and playing it back — introducing latency, setup friction, and reliability issues.
- **Android audiofx API is native and clean:** The Android version uses the built-in `android.media.audiofx` framework (Equalizer, BassBoost, Virtualizer, Visualizer, LoudnessEnhancer) which works without any virtual audio workarounds.
- **Development resources:** Maintaining the Windows C++ DSP engine + WASAPI/WinMM routing layer exceeded available development resources.

## What was removed

- `windows/` — Flutter Windows runner, CMake build, Inno Setup installer
- `pack_portable.ps1` — Windows portable packaging script
- `lib/engine/audio_engine_bindings.dart` — Windows FFI bindings (StartAudioOutput, GetSystemVolume, etc.)
- `lib/engine/audio_controller.dart` — Windows routing logic (VB-Cable detection, waveOut lifecycle, device enumeration)
- `lib/ui/screens/home_screen.dart` — Windows warning banner, system EQ routing controls, device dropdowns

## Future

If Windows support is revisited, a clean-slate rewrite using a virtual audio device SDK (such as VB-Cable or a custom WDM driver) would be the recommended approach. The current codebase is Android-only.
