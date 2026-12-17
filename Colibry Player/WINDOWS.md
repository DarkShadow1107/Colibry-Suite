# Windows Build Notes

Colibry Player can be built for Windows with Flutter. The desktop target relies
on the Visual Studio C++ toolchain and uses `media_kit` (libmpv) for playback,
which provides broad audio and video format coverage.

## What's in the build

- `media_kit` + `media_kit_libs_windows_video` ship native libmpv DLLs alongside
  the app for direct playback of every common audio/video format.
- `media_kit_video` provides the Flutter video widget that the now-playing
  card uses for video files.

## Likely limitations

- Some niche or DRM-protected media may still not play reliably; libmpv
  supports the overwhelming majority of formats but cannot bypass DRM.
- The app is treated as a foreground player on Windows; background playback
  behavior is not the same as on Android.
- File access is local-only; there is no network/cloud browsing.
- The first launch will unpack the libmpv DLLs (~30 MB) into the app's
  directory.

## Development steps

1. Install Flutter and verify it with `flutter doctor`.
2. Install **Visual Studio 2022** with the `Desktop development with C++`
   workload, including:
   - MSVC v142 (or newer) — VS C++ x64/x86 build tools
   - C++ CMake tools for Windows
   - Windows 10 SDK (or Windows 11 SDK)
3. Enable Windows desktop support:
   ```bash
   flutter config --enable-windows-desktop
   ```
4. Fetch dependencies:
   ```bash
   flutter pub get
   ```
5. Run the app in desktop mode:
   ```bash
   flutter run -d windows
   ```
6. Build a release binary:
   ```bash
   flutter build windows
   ```
7. Test the generated app from
   `build\windows\x64\runner\Release` before packaging it.

## What to do next for the Windows release

- Validate the supported file formats on the target Windows machines.
- Decide whether the app needs a custom installer, auto-updater, or Microsoft
  Store packaging.
- Add any missing icons, app metadata, and release signing steps before
  distributing builds.
- The settings sheet exposes the app data folder path; you can ship an option
  in a future release to reveal the cache/library directory for power users.
