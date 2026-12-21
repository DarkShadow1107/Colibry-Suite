# Colibry Center WearOS

Standalone watch client (app **21**, `com.colibry.center.wear`, API 30+).
For the first install, sideload `Colibry-Center-WearOS-armeabi-v7a.apk`
on the watch, or run `.\test-tools\install_center_wearos.ps1` from the suite
root. Subsequent updates, including Center itself, appear in Center.

If **0.95.1** closes during startup, sideload **0.95.2 or newer** over the
existing install. The release checker inspects the actual APK with Android
SDK `dexdump` to ensure the constructor Room needs at startup survived R8.

Tap **Check for updates** or open an app to see its version and release notes.
**Update all** handles installed apps one at a time, with Center last.
Wear OS must allow installs from Center and provide a system installer.
Canceled installations keep the verified download for retry. Successful
installations remove it. Settings includes daily notifications, Wi-Fi-only
downloads and manual cache clearing. Under **Settings → Theme**, choose
Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon or Nothing Phone.
The watch saves your choice locally and applies it immediately.

The watch uses the `wearApps` section of the signed beta catalog, starting
with beta-2. The offline list includes Files, the Watch companion and Center.
The phone and watch clients share `packages/center_android`; the two watch
apps share the system installer and round-screen controls in `packages/wear_common`.
