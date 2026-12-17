# Colibry Keyboard

Zenith is a Flutter control center paired with a native Android input method. The app keeps keyboard settings, theme synchronization, clipboard history, and offline suggestions in clearly separated layers.

## Architecture

- `lib/ui` contains screens and keyboard preview widgets.
- `lib/providers` owns presentation state and exposes immutable views to widgets.
- `lib/services` contains platform, persistence, clipboard, and prediction boundaries.
- `lib/models` contains immutable application data.
- `android/app/src/main/kotlin` contains the low-latency Android IME and the Flutter method-channel bridge.

Clipboard persistence is accessed through `ClipboardStore`, which keeps SQLite details out of providers and makes state transitions testable with an in-memory fake. Android-specific calls are isolated behind `KeyboardPlatform`.

## Local quality checks

Run these from the project directory:

```powershell
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

Android lint requires JDK 17 or newer:

```powershell
$env:JAVA_HOME = 'C:\Program Files\Java\jdk-21'
.\gradlew.bat :app:lintDebug --console=plain
```

The same checks run in `.github/workflows/quality.yml` for pushes and pull requests.

## Privacy and performance

Predictions are computed locally. Clipboard capture is opt-in at runtime, bounded to 500 entries, deduplicated, and never logs clipboard contents. The Android keyboard avoids network work on the key-event path; settings synchronization happens through the platform bridge outside the typing loop.

Before release, validate the IME on physical devices and password fields, measure key-to-commit latency, test rotation and process recreation, and perform a signed release build.