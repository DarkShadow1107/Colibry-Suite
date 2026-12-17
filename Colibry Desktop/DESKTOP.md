# Colibry Desktop

Colibry presents the Fedora ARM64 Xfce desktop on an Android presentation display. The app requires Android 14 or newer and an ARM64 build with the pinned Fedora runtime included in Desktop release builds.

1. Connect the monitor through **Connect wireless display** (or a supported wired connection). Android must expose it as a separate presentation display.
2. Select the display and tap **Install Fedora**. Setup downloads the Fedora base and full Xfce environment; allow at least 6 GB free.
3. Tap **Start Fedora**. Fedora fills the external display. The phone touchpad moves, clicks, drags and scrolls inside Fedora. A Bluetooth mouse and keyboard can also work if Android routes their input to that display.
4. The foreground service owns the external session while you use other apps on the phone. Stop from the app or notification. A partial wake lock keeps the CPU awake while the presentation runs; Android or the receiver can still suspend or disconnect a display when the phone locks.

The touchpad requires the phone screen to be open. Standard Bluetooth peripherals paired to a TV do not necessarily send input back to Android. A receiver must support a wireless-display protocol offered by the phone, and many Chromecast or mirroring connections are not independent Android presentation displays. This is not a universal wireless-display sender or an OEM desktop shell.

**Fedora recovery & backups** contains setup output, repair, export, import, and removal controls. Back up guest files before removal. See [FEDORA.md](FEDORA.md) for runtime provenance and limitations.

The Xfce/Glycin fix, new presentation, pointer routing, background behavior, installation and screen-off operation require Android device verification. A successful build or host test does not establish device compatibility.
