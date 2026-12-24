# Colibry UI · 0.2.0+2

<img src="icon.png" alt="Colibry UI launcher icon" width="104">

Colibry UI is a native Android home launcher and personalization studio for
Android 12 or later. It is an optional home app: installing it does not change
your default launcher. Choose **Settings → Make Colibry UI your home** and
confirm Android's Home-app prompt. To return to your previous launcher, open
**Settings → Default home app**.
The app drawer has a separate **Personalize** entry for opening the studio
without changing your Home app.

## Screenshots & guided tour

These full-size captures were taken on the Pixel 7 Pro Android 15 (API 35)
emulator from the installed prebuilt Colibry UI `0.1.0+1` APK. No app build
was run. The first five images show app screens; the last two are Android
system handoffs. The installed APK predates the newer **Lock screen & quick
panel** preview page in the current source, so that page is intentionally not
pictured.

<table>
<tbody>
<tr>
<td><a href="../docs/img/ui/01-home.png"><img src="../docs/img/ui/01-home.png" alt="Colibry UI home with launcher setup, wallpaper, pinned-app and screensaver cards" width="300"></a><p><strong>01 · Home.</strong><br>Preview the optional launcher, reach wallpaper and personalization, browse installed apps and see the screensaver-clock handoff.</p></td>
<td><a href="../docs/img/ui/02-app-drawer.png"><img src="../docs/img/ui/02-app-drawer.png" alt="Searchable app drawer with app icons and pin controls" width="300"></a><p><strong>02 · App drawer.</strong><br>Search launchable apps and use the star controls to pin or unpin them. The separate Personalize entry opens launcher settings.</p></td>
</tr>
<tr>
<td><a href="../docs/img/ui/03-settings.png"><img src="../docs/img/ui/03-settings.png" alt="Colibry UI settings hub with Home role, appearance, icons, wallpaper and screensaver links" width="300"></a><p><strong>03 · Settings hub.</strong><br>Home-role setup, appearance, icon, wallpaper and screensaver actions are grouped in one place. Android retains system-level control.</p></td>
<td><a href="../docs/img/ui/04-appearance.png"><img src="../docs/img/ui/04-appearance.png" alt="Appearance settings with five Colibry palettes, display modes and home-grid columns" width="300"></a><p><strong>04 · Appearance.</strong><br>Compare five original palettes, choose the device display mode and set a three-to-six-column home grid.</p></td>
</tr>
<tr>
<td><a href="../docs/img/ui/05-icons-and-labels.png"><img src="../docs/img/ui/05-icons-and-labels.png" alt="Icon mask and app-label controls in Colibry UI" width="300"></a><p><strong>05 · Icons and labels.</strong><br>Change launcher icon masks and label visibility while preserving each installed app’s original artwork.</p></td>
<td><a href="../docs/img/ui/06-android-screensaver-settings.png"><img src="../docs/img/ui/06-android-screensaver-settings.png" alt="Android Screen saver settings showing the Colibry UI clock option" width="300"></a><p><strong>06 · Android screensaver settings.</strong><br>This is an Android-owned screen. Choose whether and when the optional dimmed clock can appear; it is not a manufacturer always-on display.</p></td>
</tr>
<tr>
<td colspan="2"><a href="../docs/img/ui/07-android-home-role-prompt.png"><img src="../docs/img/ui/07-android-home-role-prompt.png" alt="Android confirmation prompt for setting Colibry UI as the default Home app" width="300"></a><p><strong>07 · Android Home-role prompt.</strong><br>Android asks before changing the default launcher. The capture shows the prompt only; the choice was not confirmed.</p></td>
</tr>
</tbody>
</table>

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
