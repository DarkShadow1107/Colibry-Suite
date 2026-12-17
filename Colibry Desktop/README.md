# Colibry Desktop

Colibry Desktop is the native Android external-display workspace and screen-casting app. Its installed package remains `com.colibry.desktop`, and its source/artifact directory remains `Colibry Desktop/` for upgrade compatibility.

The Android app requires **Android 14 (API 34) or newer**. External displays and the optional Fedora preview also depend on device support.

## Available features

- Connect an Android presentation display and install an ARM64 Linux desktop: Fedora 44, Lubuntu 24.04 LTS, Debian 13, Alpine 3.23, Manjaro ARM, Kali Rolling, openSUSE Tumbleweed, Arch Linux ARM, or the tiny Openbox + Dillo profile (all Xfce except Lubuntu's LXQt and Tiny's Openbox).
- Start Fedora full screen on the selected external display, independently of the phone controls.
- Use the phone as a touchpad, or use a Bluetooth mouse and keyboard when Android routes input to the external display.
- Stop the session from the app or its foreground notification. Recovery and backup controls remain available.

See [DESKTOP.md](DESKTOP.md) for connection steps, supported controls, and implementation limits.

## Platform limits and roadmap

This is a regular Android app, not an OEM desktop shell. External-display support depends on the device. Chromecast discovery does not itself turn a Chromecast into an Android presentation display or provide a video sender/receiver. Universal Miracast, third-party global input injection, protected-content capture, screen-audio streaming, and DeX/Huawei system-shell parity are not provided.

The opt-in **Fedora ARM64 preview** opens the Xfce graphical desktop full screen on an external presentation, with an Applications menu, file manager, optional terminal and portable backup/restore. It requires the bundled native runtime; device verification is pending. See [FEDORA.md](FEDORA.md).

## Identity and verification

- App registry name: `Desktop` (App 16); package ID: `com.colibry.desktop`.
- Keep the source/artifact directory `Colibry Desktop/` unchanged.
- Source and manifest checks do not establish native compilation or device behavior. External-display, projection, service-lifecycle, and input behavior still require Android device testing.
