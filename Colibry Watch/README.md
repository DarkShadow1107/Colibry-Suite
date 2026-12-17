# Colibry Watch

A phone companion and a Watch Face Push bridge for the Colibry suite. The phone
app browses ten faces in the suite's five themes, detects a paired Wear OS
watch, and pushes the chosen Watch Face Format package to it. The watch-side
bridge installs the package with the system `WatchFacePushManager`.

```
Colibry Watch/
  app/        Android phone companion (Compose)
  wear/       Minimal Wear OS bridge (Watch Face Push + Data Layer)
  watchface/  Ten Watch Face Format packages (no code)
  shared/     Face catalogue, suite themes and phone preview renderer
```

## How a face gets to the watch

1. The phone sends the selected WFF APK through a Wear `MessageClient` message
   on `/colibry/watchface/install`, prefixed with the face id, its validation
   token and the activation flag.
2. The Wear bridge installs the package with `WatchFacePushManager`
   (`addWatchFace` or `updateWatchFace`) and, when the runtime permission is
   granted, calls `setWatchFaceAsActive`.
3. The bridge reports `/colibry/watchface/status` back to the phone.

Wear OS requires the API to be called by an app on the watch, so the small
bridge APK must be installed once. The **watch face itself is not installed as
an app**: it is pushed at runtime and appears in the system watch-face picker.
The bridge needs Wear OS 6 (API 36) for Watch Face Push.

## Faces

| Face | Package flavor | Notes |
|---|---|---|
| Tetris 1989 | `tetris1989` | Block board, paper palette |
| Flip Clock | `flip` | Split cards and minute track |
| Aurora Glass | `aurora` | Layered aurora ribbons |
| Neon Orbit | `orbit` | Concentric rings and satellites |
| Heritage Analog | `analog` | Analog hands over a printed dial |
| Quiet Digital | `digital` | Oversized thin time |
| Pulse Equalizer | `equalizer` | Ring of equalizer bars |
| Starlight | `starfield` | Drifting stars |
| Neon Matrix | `matrix` | Falling glyph columns |
| Tetromino Rain | `tetromino` | Stacking tetromino skyline |

The phone previews are fully animated. WFF packages are declarative and show
the time plus each face's static identity; the Tetris packages cannot run a game
inside WFF.

## Build

Requirements: JDK 17+, Android SDK 36. The Gradle wrapper is included.

```powershell
cd "Colibry Watch"
$env:JAVA_HOME = 'C:\Program Files\Java\jdk-21'
.\gradlew.bat assembleRelease
```

Outputs:

- `app/build/outputs/apk/release/app-<abi>-release.apk` for `armeabi-v7a`,
  `arm64-v8a` and `x86_64`.
- `wear/build/outputs/apk/release/wear-release.apk` and its copy at
  `dist/Colibry-Watch-wear.apk`.
- `dist/watchfaces/<face>.apk` for all ten WFF packages.

The build validates every WFF package with Google's official validator and
writes `watchface/build/generated/watchface-tokens/tokens.json`. The phone app
bundles that file and the WFF APKs, so a normal build is self-contained.

The suite build script builds everything through `assembleRelease`:

```powershell
.\build_all.ps1 -Selection 15
```

Release signing for the phone and bridge comes from the suite's signing
configuration (or a local `keystore.properties`). WFF packages deliberately use
a different key (debug by default) as Watch Face Push requires; provide a
dedicated watch-face keystore for production.

## Install

```powershell
adb install -r "Colibry Watch/dist/Colibry-Watch-arm64-v8a.apk"   # phone
adb -s <watch-serial> install -r "Colibry Watch/dist/Colibry-Watch-wear.apk"  # bridge
```

Open the bridge once on the watch so it advertises its capability, then pick a
face on the phone and tap **Send to watch**.

## Tests

```powershell
cd "Colibry Watch"
.\gradlew.bat :shared:testDebugUnitTest
```

The shared tests cover the self-playing Tetris engine (bounds, line clears,
reset), the face catalogue and the config wire format.
