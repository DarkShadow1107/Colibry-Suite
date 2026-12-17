# Colibry Files for Wear OS

A tiny, dependency-free file manager for Wear OS watches. It is built as a
plain Android app (no Compose, no AppCompat, no third-party file libraries) so
the APK stays small and the UI stays readable on a round screen.

## Features

- Browse shared storage and removable volumes, with breadcrumb path, storage bar and free space.
- Recent and Favourites views, plus recursive search in the current folder.
- The five Colibry suite themes, remembered between launches.
- Folders, documents, media, archives and APK badges.
- Open a document with any installed viewer through the built-in file provider.
- Install APKs with `PackageInstaller`, including the Android
  "install unknown apps" permission prompt.
- Long-press for favourites, Share, Rename, Delete and Details.
- Create folders, sort by name/date/size, show hidden files, jump to Downloads.
- Built-in FTP server (passive mode, one client) to move APKs and media to/from
  the watch over Wi-Fi without a cable.
- Network locations: connect to `ftp://user:pass@host:port/path`, browse remote
  folders, download and install APKs, or upload local files to the server.
- All-files access with a graceful limited mode (app folders only) if denied.

The watch screen can't fit the phone app's full layout, so a few Android Files
features remain phone-only: archive compression and extraction, multi-select
batches, and thumbnails. Network access is plain FTP (no SFTP).

## Build

```powershell
cd "Colibry Files WearOS"
$env:JAVA_HOME = 'C:\Program Files\Java\jdk-21'
.\gradlew.bat assembleRelease
```

The suite script builds it as app 18:

```powershell
.\build_all.ps1 -Selection 18
```

It produces the usual per-ABI artifacts for `armeabi-v7a`, `arm64-v8a` and
`x86_64` in `dist/`.

## Install

```powershell
adb -s <watch-serial> install -r "dist\Colibry-Files-WearOS-arm64-v8a.apk"
```

On first launch, allow **All files access** for the app. If the Wear OS
settings page does not expose it, grant it over adb:

```powershell
adb shell appops set com.colibry.files.wear MANAGE_EXTERNAL_STORAGE allow
```

To install APKs, Android also requires **Install unknown apps** for Files;
the app opens the exact settings page when you tap an APK.

## FTP transfers

### Server (receive files on the watch)

Open the **⋯** menu and choose **Start FTP server**. The dialog shows the
address (`ftp://<watch-ip>:2121`), a per-session user (`colibry`) and a random
four-digit password. Connect from any FTP client on the phone or computer,
then upload files into the folder that was open when you started the server.

- Passive mode only, one client at a time.
- Plain FTP on the local network: don't use it on untrusted Wi-Fi.
- Keep Files open on the watch while transferring.
- After uploading an APK, tap it in Files to install it.

### Client (reach a host by URL)

Open the **⋯** menu and choose **Network location**. Enter a URL such as:

```
ftp://user:password@192.168.1.20:21/Download
```

Folders open as lists; downloading an APK offers to install it immediately.
While connected, a local file's long-press menu also offers **Upload to
server**, which stores it in the remote folder you are browsing. Anonymous
servers work too: `ftp://host/`. Only plain FTP is supported (no SFTP).
