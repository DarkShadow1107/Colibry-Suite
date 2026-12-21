# Colibry Dots — product and engineering plan

**Status:** passenger beta `0.3.0+3`, registered as app 23, `com.colibry.dots`.
Kotlin and Jetpack Compose, Android 12+ (min SDK 31, target SDK 36).
Android 12–17 is the verification range. Physical-device safety and comfort
testing and distribution policy review remain release gates.

### Verification scope

Version 0.3.0 adds live, straight motion across the display with staggered
groups. Its Android build and device tests remain unverified. The earlier
results below apply to **0.1.0+1**.

- Seven JVM tests replay synthetic motion and check the four display rotations,
  quiet drift, grip changes, invalid readings, irregular sampling, settling,
  touch opacity and elapsed-time decisions.
- On the Android 15 Pixel 7 Pro emulator, the service completed 100 instrumented
  start/pause/resume/stop cycles. Checks counted windows, sensor threads and
  notifications and exercised duplicate commands and stale ride IDs.
- Emulator checks also covered the still, simulated and live previews, large
  text, accessibility labels, screen off/on, rotation, notification controls,
  the tile, simulated severe heat and overlay revocation. Emulated motion
  cannot establish passenger comfort or sensor accuracy on real trips.
- Android Center includes Dots in its phone catalog. Signed distribution still
  requires the checks below. In particular, keep the full OS and OEM matrix,
  physical touch and secure-window tests, Perfetto and battery measurements,
  supervised passenger feedback and distribution review open.

## 1. Purpose and limits

Help a **passenger** who feels uncomfortable reading a phone in a moving car.
Small groups of dots cross the display in the direction the phone moves.
The idea is to reduce the mismatch between a stationary
screen and motion the passenger feels. Effectiveness will vary; this is a
comfort aid with no guarantee of relief or medical benefit.

Use screen-relative directions in both portrait and landscape. Dots must work
offline over a browser, book or messages, keep the dots sparse enough for
reading and allow all normal taps, scrolling and typing.
Use original Colibry artwork, motion and controls. No camera, road recognition,
GPS, speedometer, driver detection, account, ads or cloud service.

**Safety copy:** “For passengers only. Never use while driving. If you feel
worse, stop the dots, put your phone down and look outside.” Explain that the
phone cannot reliably tell who is driving. Do not prompt anyone to test while
operating a vehicle. No flashing, rapid oscillation or forced demo on launch.

## 2. First use and controls

1. **Home:** a stationary phone illustration, one sentence about the cues, a
   passenger warning, **Try preview** and **Start ride**. Show the real service
   state: Off, Starting, Calibrating, Active, Paused or Needs permission.
2. **Preview:** render the same dot layer inside the app, with no permissions.
   The passenger starts and stops an optional slow demonstration of left,
   right, down and up motion. A separate live preview uses local sensors.
   Explain which mode is simulated. Offer **Gentler**, **Default** and
   **Stronger** and let the user choose five or six groups before granting access.
3. **Start ride:** explain why the app needs “Display over other apps” and show
   what it can and cannot access. Open Android's per-app overlay settings,
   recheck the grant on return and handle denial without reopening Settings in
   a loop. On Android 13+, ask for notification access to make Stop available
   outside the app. For the initial release require an accessible ongoing
   notification to start an overlay; retain in-app preview if declined or blocked.
4. **Startup:** begin sensing immediately. The first two valid samples establish
   direction. Estimate bias only during quiet startup samples. Offer **Recenter**
   to reset motion history if the cues drift.
5. **During a ride:** the ongoing notification has Pause/Resume and Stop.
   Home has the same actions, Recenter and a live intensity
   control. Pausing hides the layer and stops sensor work. Resume recalibrates.
   Stop removes the window, sensors, pending callbacks and notification.
6. **Quick Settings tile:** user-added and optional. Stop an active ride directly.
   When off, open a visible confirmation screen using a `PendingIntent` on
   supported versions, then start from there. No boot or Bluetooth triggers.
7. **Manual sessions only:** always require explicit passenger confirmation.
   Never monitor travel in the background or start from a vehicle event.

### Appearance and accessibility

- Start with six evenly spaced groups of four circular dots, diameter 6 dp.
  Stagger adjacent groups vertically, including the last and first across a wrap.
  Measure on narrow, wide, foldable and landscape screens.
- Offer 5–6 groups, 3–6 dots per group, 4–10 dp size, edge fade, opacity, light/dark and a
  dual-contrast rim. Default to an unobtrusive two-tone dot that stays legible
  on both white and dark pages. Never sample pixels from other apps.
- Respect safe insets, cutouts, rounded corners and gesture navigation. Avoid
  drawing over status/navigation bars. Adjust the visible area for the IME
  when insets are available. Keep positions stable across split-screen changes.
- Companion UI follows the suite theme; overlay color is independent. Large
  text, TalkBack names, high contrast, 48 dp controls and a static preview for
  reduced-motion users. Dots are decorative and never enter accessibility focus.
- **Gentler** reduces flow speed. Offer a fade-to-idle setting.
  Manual sessions and pauses stay under passenger control without a time limit.

## 3. Motion pipeline

Treat all numeric values as starting points for measurement. Validate sign,
latency and comfort before freezing presets.

| Stage | Initial design | Failure behavior |
|---|---|---|
| Acquire | Prefer `TYPE_LINEAR_ACCELERATION` at 50 Hz on a dedicated `HandlerThread` without batching. Use the optional game rotation vector to detect rapid rotations. | Fall back to accelerometer minus measured or estimated gravity. Offer the demo if neither source works. |
| Establish axes | Map the phone's X/Y axes to the current display rotation and invert vertical coordinates for Canvas. Ignore screen-normal motion. | Reset on rotation and sensor gaps over 250 ms. |
| Filter | Estimate bias during the first eight quiet samples. Apply a three-sample median, spike bounds, a 0.10 m/s² dead zone and cross-axis noise suppression. | Reject non-finite, stale and out-of-order samples. Suppress sharp rotations and shocks. |
| Map | Use a bounded short-term acceleration impulse per axis. The opposing acceleration as a hand slows can cancel the starting impulse. Decay the estimate quickly when the sensor goes quiet. | This estimates motion direction. Absolute speed and distance are unavailable. |
| Animate | Translate every group by the same fraction of the display using elapsed frame time and preset gain. Wrap on both axes with a short fade at each edge. | Clamp long frame intervals. Stop in place at rest, optionally fading after 2.4 seconds. |

Phone sensors cannot fully separate vehicle motion from hand motion. Verify
the four directions with a real phone held flat, upright and tilted. Test
direction changes, sustained acceleration, stops and low-amplitude vibrations.

Implement a pure `MotionEstimator` accepting timestamped samples and display
rotation, returning normalized flow rates and sensor readiness.
Keep Android sensor acquisition, smoothing and drawing separate. Use the same
estimator for live preview, the overlay and offline trace replay.

## 4. Android architecture

| Component | Responsibility |
|---|---|
| `MainActivity` and Compose screens | Home, permissions, preview, settings and explicit start. Observe service state; survive recreation without starting a second ride. |
| `RideService` | Single owner of the ride state machine, foreground notification, display/lock listeners, sensor lifecycle and overlay. Non-exported, `START_NOT_STICKY`. |
| `SensorSource` and `MotionEstimator` | Collect and filter on a worker thread. Publish only the latest immutable motion snapshot. No per-frame coroutine queues. |
| `CueWindow` and `CueView` | One full-display transparent `TYPE_APPLICATION_OVERLAY` window, custom Canvas drawing, cached paints and positions, `Choreographer` invalidation only during changes. Reuse the renderer in preview. |
| `RideTileService` | Platform Quick Settings integration protected by `BIND_QUICK_SETTINGS_TILE`. Reflect current state on listening; tolerate service death. |
| `SettingsStore` | Typed DataStore for appearance, intensity and onboarding choices only. Never persist an active ride or raw motion traces. |

### State and lifecycle rules

`Off → Starting → Calibrating → Active ⇄ Paused → Stopping → Off`.
Permission denial or sensor failure returns to a safe visible explanation.
Serialize commands, make Start and Stop idempotent and reject a stale notification
action from a previous ride. Use monotonic time for motion events.

- Start the foreground service only from the visible app following a user action.
  Promote promptly with a low-importance, silent ongoing notification **before**
  starting sensor acquisition. Catch start restrictions and window errors.
- On screen off or device lock immediately remove the overlay and unregister
  sensors. On unlock, recheck permissions and pose before starting cues.
  A manual pause remains paused. No wake lock or screen-on flag.
- On revoke, notification loss, service failure, task removal or
  explicit Stop, clean up synchronously where possible. If Android kills the
  process, its window disappears; next launch starts Off. No restart alarms.
- One overlay on the primary display only. React to inset, density and display
  changes on the main thread. Suspend on severe thermal status. Reduce update
  rate under battery saver and avoid redrawing when still.

### Permissions and platform policy

| Requirement | Scope |
|---|---|
| `SYSTEM_ALERT_WINDOW` | Explicit opt-in special access for cross-app cues. Check `Settings.canDrawOverlays` at entry, return to foreground and when access changes. |
| `FOREGROUND_SERVICE` and API 34+ `FOREGROUND_SERVICE_SPECIAL_USE` | Assess `specialUse` for the continuous, passenger-started visual aid. Declare `android:foregroundServiceType="specialUse"` and `android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE` with the exact user-facing purpose. Verify current OS and distribution policy before release. |
| `POST_NOTIFICATIONS` on API 33+ | Surface ride controls and stop access. Check channel availability too. Android's FGS permission rules and the app's own Start policy are separate. |
| Standard motion sensors | At 50 Hz no high-rate sensor permission is needed. No activity recognition, location, accessibility service, usage access, Internet, microphone or screen capture. |

Use `FLAG_NOT_TOUCHABLE | FLAG_NOT_FOCUSABLE | FLAG_NOT_TOUCH_MODAL` and
`PixelFormat.TRANSLUCENT`. Android 12+ can block touch-through for untrusted
overlays even with transparent pixels. Use **one** window, cap its
`LayoutParams.alpha` below `InputManager.getMaximumObscuringOpacityForTouch()`
with a margin, and apply per-dot alpha separately. Never stack windows to
increase brightness. Stop if a safe touch-through configuration is unavailable.
Respect Android's protected windows, permission prompts and apps that hide or
reject overlays. Explain how to pause for banking, sign-in or other sensitive
screens. Do not try to identify the foreground app or defeat those protections.

## 5. Privacy, reliability and release gates

No analytics, ads, accounts, remote inference, GPS or ride history. Keep a
short in-memory sensor buffer only; clear it at Stop. Diagnostic mode displays
sample rate, frame time, thermal status and confidence locally. Use synthetic
traces for automated tests. Any volunteer recordings require separate informed
consent, bounded local retention and explicit deletion. Never log page content.

| Verification | Acceptance target |
|---|---|
| Motion unit tests | Rest, opposing impulses, sustained movement, drift, rotations, shocks, missing sensors and reversed timestamps. Check straight travel, staggered neighbors and wrap order on both axes. |
| Interaction | Test taps under dots, scrolling, typing, system back gestures and split screen on API 31, 33, 34, 35, 36 and 37. Zero intercepted touches in supported apps. Test protected surfaces and denied/revoked access. |
| Lifecycle | Repeat start/pause/stop 100 times. Verify no leaked sensor callbacks, windows or duplicate notifications. Lock, rotate, kill the process, remove the task, revoke access and block the channel. Verify manual sessions survive long pauses. |
| Performance | Target 60 fps while moving, around 30 fps with battery saver and no continuous redraw at rest. Measure sensor-to-pixel response and missed frames with Perfetto. Compare 60 minutes of reading with/without cues at fixed brightness; target under 3 additional battery percentage points per hour and no sustained thermal increase. |
| Hardware | Include Pixel, Xiaomi 15 Ultra/HyperOS, Samsung and a mid-range phone. Test both hand orientations, 60/120 Hz, very bright and dark pages, navigation modes, battery saver and OEM background restrictions. |
| Comfort | First use stationary simulations. Then conduct optional short, supervised passenger-only sessions comparing no cues, Gentle and Default on matched routes. Record voluntary comfort ratings, readability and stop reasons. End immediately on discomfort. Do not infer medical efficacy from a small trial. |

## 6. Delivery sequence

1. **Feasibility:** verify foreground-service policy, secure-window behavior,
   touch-through and sensor availability on Android 12 and 17. If cross-app
   behavior is unsafe or disallowed, keep the prototype in-app and reassess.
2. **Motion prototype:** implement the estimator, deterministic replay fixtures,
   renderer and permission-free preview. Verify direction and settle behavior.
3. **Ride MVP:** add the supervised foreground service, single overlay,
   notification controls, permission recovery and emergency stop tests.
4. **Polish:** add adjustable presets, theme integration, accessible settings,
   Quick Settings tile, onboarding, thermal handling and power measurements.
5. **Passenger beta:** evaluate comfort, device compatibility and safe defaults.
   Block release on touch interception, lock-screen visibility, uncontrolled
   movement, missing stop access or unresolved service-policy issues.
6. **Suite integration after approval:** allocate the next free registry number,
   add original icons and suite metadata, signing and version defaults, release
   notes, privacy documentation, installer checks and tests. Ship only after
   the acceptance matrix has results. No catalog entry in the planning phase.

Defer Bluetooth triggers, Wear OS controls and
personalized calibration until the manual controls and sensor model are proven.

### Platform references for implementation

- [Android motion sensors](https://developer.android.com/develop/sensors-and-location/sensors/sensors_motion)
- [Sensor axes and display rotation](https://developer.android.com/develop/sensors-and-location/sensors/sensors_overview)
- [Window types, flags and touch passthrough](https://developer.android.com/reference/android/view/WindowManager.LayoutParams#FLAG_NOT_TOUCHABLE)
- [Foreground service types and special use](https://developer.android.com/develop/background-work/services/fgs/service-types#special-use)
- [Background start restrictions](https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start)
- [Quick Settings tile guidance](https://developer.android.com/develop/ui/views/quicksettings-tiles)
