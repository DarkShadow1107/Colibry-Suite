# Colibry UI · 0.1.0+1

<img src="icon.png" alt="Colibry UI launcher icon" width="104">

Colibry UI is a native Android home launcher and personalization studio for
Android 12 or later. It is an optional home app: installing it does not change
your default launcher. Choose **Settings → Make Colibry UI your home** and
confirm Android's Home-app prompt. To return to your previous launcher, open
**Settings → Default home app**.
The app drawer has a separate **Personalize** entry for opening the studio
without changing your Home app.

## Emulator screenshots

<a href="screenshots/home.png"><img src="screenshots/home.png" width="220" alt="Colibry UI Home screen on the Pixel 7 Pro emulator"></a>
<a href="screenshots/apps-grid.png"><img src="screenshots/apps-grid.png" width="220" alt="Colibry UI installed-app grid on the Pixel 7 Pro emulator"></a>
<a href="screenshots/settings.png"><img src="screenshots/settings.png" width="220" alt="Colibry UI launcher settings on the Pixel 7 Pro emulator"></a>

Captured on the Pixel 7 Pro Android 15 (API 35) emulator using the existing
prebuilt APK. Source changes were not built for these captures.

## Home and apps

- Search installed launchable apps. Tap one to open it. Touch and hold an app,
  or use its star in **Apps**, to pin or unpin it on Home.
- Choose three to six grid columns and show or hide labels.
- Pinned apps and preferences stay local. The launcher lists the current
  Android user profile and observes app installs and removals.
- If an app is missing, check its Android profile, pause state, installation
  and launcher visibility. Work-profile and manufacturer private-space
  behavior depends on Android's launcher APIs.

## Appearance

Choose **Midnight Aurora**, **Emerald Abyss**, **Solar Flare**,
**Cyberpunk Neon** or **Nothing Phone**, and use the device's light mode, dark
mode or follow-device setting. Change app icon masks without replacing the
original app artwork.

Choose a photo and explicitly apply it to the **Home**, **Lock** or both
wallpaper surfaces. Android validates and applies the wallpaper. Colibry UI
does not draw over the keyguard.

The optional **Colibry UI clock** is an Android screensaver (`DreamService`).
Enable it in Android **Screensaver** settings and select when it may appear.
It is a dimmed screensaver, not a system always-on display; the manufacturer
controls AOD, sleep, lock-screen clock, biometrics, status/navigation bars,
recents, notification shade and system Settings.

## Lock screen and quick panel

Open **Settings → Lock screen & quick panel** for a palette-matched lock-screen
clock preview and a static Quick Settings tile preview. **Lock wallpaper**
opens Android's photo picker; **Android security** and
**Open Android connectivity controls** hand off to supported system screens.
Preview tiles do not toggle Wi-Fi, Bluetooth or other device settings.

These are previews and system links, not replacements for the keyguard,
notification shade or Quick Settings. Android retains authentication,
emergency access, notifications and system-controlled surfaces; Colibry UI
does not draw overlays or use root/accessibility workarounds.

## Current scope

This first app release implements Home-role onboarding and recovery links,
app search and launch, pinned icons, the five palettes, grid and label
settings, system wallpaper selection and a screensaver clock. Widget hosting,
folders, gestures, per-app icon overrides, work-profile editing, layout backup
and vendor-specific lock/AOD integration remain planned. Standard Android
permissions and APIs only; no root or accessibility workaround.

See the [design and engineering plan](PLAN.md) for milestones, boundaries and
device validation. Launcher role changes, wallpaper permissions, screensaver
availability, app visibility, rotation, foldables, TalkBack and recovery must
be verified on physical devices before broader release.
