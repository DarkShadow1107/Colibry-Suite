# Colibry Watch

Choose from 26 faces and five themes on the phone. Update both apps to
**0.96.1** or newer. On Wear OS 6 (API 36), open **Watch** once and allow
activation. Choose a face and theme on the phone and tap **Send to watch**.
The palette button changes only the companion app. Each face remembers
its own **Face theme** for previews, APK export and sending to the watch.
Auto-send applies to face selection and face colors only.
The installed face runs independently of the phone.

```
Colibry Watch/
  app/        Phone picker, artwork, validated packages and export
  wear/       Receiver, activation permission and transfer status
  watchface/  26 Watch Face Format layouts, each packaged in five palettes
  shared/     Face identifiers, themes, wire contract and preview renderer
```

## How a face gets to the watch

The phone sends just the selected APK and its validation token to the paired
watch using `/colibry/watchface/package` in ordered 80 KiB chunks. The receiver
checks the package ID, passes the file and token to Watch Face Push, deletes
the temporary APK and reports the result. Confirmed installations are also
published to `/colibry/watch/status`. Interrupted transfers expire after a minute.

Wear OS 6 gives Watch one slot. The first install adds a face. Subsequent
changes replace the contents of that slot with `updateWatchFace`, preserving
activation. There is no app-imposed switch count. [Wear OS allows automatic
activation only once](https://developer.android.com/training/wearables/watch-face-push/wear-os-app).
If you switched to another provider, or declined activation, touch and hold
the current watch face and select the installed Colibry design from the picker.

## Faces

| Face | Package flavor | Notes |
|---|---|---|
| Paper Blocks | `tetris` | Falling clusters, seconds and battery on a paper dial |
| Flip Clock | `flip` | Split cards and minute track |
| Aurora Glass | `aurora` | Layered aurora ribbons |
| Neon Orbit | `orbit` | Concentric rings and satellites |
| Heritage Analog | `analog` | Analog hands over a printed dial |
| Quiet Digital | `digital` | Oversized thin time |
| Pulse Equalizer | `equalizer` | Ring of equalizer bars |
| Starlight | `starfield` | Drifting stars |
| Neon Matrix | `matrix` | Falling glyph columns |
| Neon Cascade | `tetromino` | Wide board, stacking clusters and row clears |
| Pulse Trace | `pulse` | Heart rate and steps |
| Stride | `stride` | Steps, progress bar and daily goal |
| Summit | `summit` | Date, heart rate and steps |
| Relay | `relay` | Heart rate and steps in side-by-side panels |
| Tempo | `tempo` | Stacked time, heart rate and steps |
| Oxygen Lab | `oxygen` | VO₂ max slot, heart rate and steps |
| Fast Lanes | `lanes` | Steps, heart rate and battery |
| Daily Target | `target` | Steps and daily goal progress |
| Vital Signs | `vitals` | VO₂ max slot, battery, steps and heart rate |
| Trail Map | `trail` | Time zone, date and steps |
| Studio | `studio` | Unread notifications, date and steps |
| Circuit | `circuit` | Battery, unread notifications, heart rate and steps |
| Eclipse | `eclipse` | Crescent dial with date and time |
| Blue Hour | `ridge` | Mountain skyline, date and time zone |
| Metro | `metro` | Transit lines, steps and battery |
| Vinyl | `vinyl` | Moving reflections over record grooves |

Phone previews use sample health and notification values. Installed faces use
Wear OS readings when available. For VO₂ max, long-press Oxygen Lab or Vital
Signs, open the system face editor and assign a compatible health app's
short-text VO₂ max complication. An unassigned slot shows a dash. Watch
doesn't estimate VO₂ max or send health readings back to the phone.

`python branding/generate_watch_faces.py` from the suite root regenerates the
shared artwork, layouts and system picker thumbnails (Pillow and NumPy).
Previews and installed faces share their artwork and time-based motion. Wear OS
renders text using device fonts, locale and 12/24-hour settings. Tap **Always on**
in the face details to preview the dim time and date on black. This layout uses
no animation, seconds, sensors or complications. The two block sequences start
again when visible. Wear OS controls visibility and screen-off rendering.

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
  `dist/Colibry-Watch-wear-armeabi-v7a.apk`.
- `dist/watchfaces/<face><palette>.apk` for 130 WFF packages (no suffix for Midnight).

The build validates every WFF package with Google's official validator and
writes `watchface/build/generated/watchface-tokens/tokens.json`. Only the phone
bundles the WFF APKs. It can also export the selected themed APK.

The suite build script builds everything through `assembleRelease`:

```powershell
.\build_all.ps1 -Selection 15 -LocalOnly
```

Release signing for the phone and bridge comes from the suite's signing
configuration (or a local `keystore.properties`). WFF packages deliberately use
a different key (debug by default) as Watch Face Push requires; provide a
dedicated watch-face keystore for production.

## Install

```powershell
adb install -r "Colibry Watch/dist/Colibry-Watch-arm64-v8a.apk"   # phone
adb -s <watch-serial> install -r "Colibry Watch/dist/Colibry-Watch-wear-armeabi-v7a.apk"
```

## Tests

```powershell
cd "Colibry Watch"
.\gradlew.bat :shared:testDebugUnitTest
```

The shared tests cover the self-playing Tetris engine (bounds, line clears,
reset), the face catalogue and the config wire format.
