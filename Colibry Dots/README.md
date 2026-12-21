# Colibry Dots · 0.3.0

<img src="icon.png" alt="Dots launcher icon" width="100">

Dots is a comfort aid for **passengers** reading on Android 12 or later.
Start a ride and the phone’s motion sensors drive the dots in real time.
Move the phone left, right, up or down and the dots follow in straight lines.
Six staggered groups of four dots fill the display by default. When you
move right, each group travels across the screen, disappears at the right
edge and returns on the left behind the next group. The same pattern works
in the other directions.

The sensors measure acceleration, so the dots settle when you stop or travel
at constant speed. Dots cannot distinguish every hand movement from vehicle
motion, identify the driver or guarantee relief. It is not a medical treatment.

**Never use while driving.** If you feel worse, stop the dots, put your phone
down and look outside.

## Try it

1. Choose **Try preview → Use live sensors** and gently move the phone in
   each direction. **Play slow demo** shows the four directions without
   sensors. Neither preview requires special permissions.
2. Choose **Appearance** for five or six groups, three to six dots per group,
   strength, contrast, diameter, opacity, edge fade and fading at rest.
   The previous pairs setting carries over as dots per group and the previous
   side margin sets the width of the fade at the edges.
   The interface follows system light/dark mode or one of the five Colibry
   palettes. The dot color is independent of the interface.
3. For use over other apps, tap **Start ride**. Allow **Display over other apps**
   for Dots and enable the **Ride controls** notification channel. Return to Dots
   and confirm you are a passenger.
4. Hold the phone in a comfortable reading position. The dots respond as soon
   as motion samples arrive. If they drift while the phone is still, tap
   **Recenter**. Screen rotation updates the directions automatically.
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
thermal status and sensor readiness. Dots requests 50 samples per second;
the actual rate depends on your phone. Battery saver lowers the frame rate
while keeping the dots moving at the same speed.

One non-touchable, non-focusable window uses a conservative opacity below
Android's touch obscuration threshold. The foreground service uses
`specialUse` on Android 14+. A compatible accelerometer or fused motion
sensors are needed for live operation. Simulation remains available without
them. Use the [acceptance matrix](PLAN.md) before distribution.

## Development

- Suite app **23** · `com.colibry.dots` · min SDK 31 · target SDK 36.
- JDK 17+ and Android SDK 36. Run `./gradlew testDebugUnitTest` here to
  replay synthetic motion and test direction, staggered spacing, wrapping and ride states.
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
