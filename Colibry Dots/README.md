# Colibry Dots · 0.2.0

<img src="icon.png" alt="Dots launcher icon" width="100">

Dots is a comfort aid for **passengers** reading on Android 12 or later.
Two dotted paths curve left on a left turn and right on a right turn. The
upper dots lead the curve while the lower dots stay near their starting point.
Both paths shift up during braking and down during acceleration. They settle
at constant speed on a straight road. Results vary. Dots cannot identify
the driver and does not provide medical treatment.

**Never use while driving.** If you feel worse, stop the dots, put your phone
down and look outside.

## Try it

1. Choose **Try preview**. Check the still dots, play the slow simulation or
   choose live sensors. Preview needs no special permissions.
2. Choose **Appearance** to set strength, contrast, diameter, opacity, margin,
   pairs and fading.
   The interface follows system light/dark mode or one of the five Colibry
   palettes. The dot color is independent of the interface.
3. For use over other apps, tap **Start ride**. Allow **Display over other apps**
   for Dots and enable the **Ride controls** notification channel. Return to Dots
   and confirm you are a passenger.
4. Face forward and hold the phone upright in a comfortable reading position.
   Wait for two steady seconds. If the cues feel wrong, pause or recenter.
   The phone can confuse hand motion with vehicle motion.
5. Pause, resume or stop in the notification or in Dots. Add the optional
   **Dots** tile from Quick Settings. While running, tapping the tile stops
   the ride. Otherwise it opens the passenger check.

Manual rides and pauses have no time limit. Use **Stop ride** when you finish.
Screen lock and severe heat suspend cues. Unlocking or cooling down triggers
fresh calibration unless you paused manually. Removing the task ends the ride.
Pause before banking, signing in or responding to permission prompts. Android
and other apps may hide overlays.

## Privacy and platform requirements

You start every session yourself. Dots uses Android’s built-in motion sensors
only during a live preview or an active ride. It works offline without Google
Play services or the Physical activity permission.

Sensor data stays in memory. The app stores only local preferences and the
notification prompt state. Dots has no internet or location permission, ads, account, capture, accessibility
service, microphone, foreground-app detection or ride history. Optional
diagnostics show the delivered sample rate, last animation frame interval,
thermal status and calibration progress. The confidence indicator describes
calibration, not medical effectiveness.

One non-touchable, non-focusable window uses a conservative opacity below
Android's touch obscuration threshold. The foreground service uses
`specialUse` on Android 14+. A compatible accelerometer or fused motion
sensors are needed for live operation. Simulation remains available without
them. Use the [acceptance matrix](PLAN.md) before distribution.

## Development

- Suite app **23** · `com.colibry.dots` · min SDK 31 · target SDK 36.
- JDK 17+ and Android SDK 36. Run `./gradlew testDebugUnitTest` here to
  replay synthetic motion and test path geometry and ride states.
- To stress the service on a dedicated, unlocked emulator, build `:app:assembleDebug`
  and `:app:assembleDebugAndroidTest`, install both debug APKs, then allow
  overlays and notifications in Android Settings. With Dots stopped, run
  `adb shell am instrument -w -e rideCycles 100 com.colibry.dots.test/androidx.test.runner.AndroidJUnitRunner`.
  This opt-in test checks each transition for extra windows, sensor threads,
  stale commands and missing or lingering ride notifications.
- From the repository root, `./build_all.ps1 -Selection '20,23' -LocalOnly`
  signs and verifies Android Center and Dots. Center uses the phone ARM64
  package. No Wear OS component is required.
- `icon.svg` is the editable artwork. Render it on a transparent 512 × 512
  canvas to `icon.png`, then run `python branding/generate_icons.py` at
  the repository root to refresh launcher, catalog and gallery assets.
