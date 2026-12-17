# Colibry PDF

A PDFBox-powered, glassmorphic PDF reader built with Flutter. The UI
is pure Flutter; pages are rasterized by Apache PDFBox 3.x and drawn
to a `SurfaceView` through a `PlatformView`. Part of the Zenith suite
— dark, glass, and neon.

> **Status — working reader and editor**
> The native PDF viewer supports real local files and Android document URIs,
> navigation, search, outlines, annotations, page editing, save, and share.
> See the PDFBox engine plan and the parallel from-scratch engine work in
> Colibry Browser.

## Features

- **Open PDFs** from the device file picker, Android document URIs, and other apps
- **Recents** — last 10 files, persisted in SharedPreferences
- **Page navigation** — next / prev / jump-to-page dialog
- **Zoom in / out** — re-rasterize at a different DPI
- **Document metadata** — title and author in the top bar
- **PDF editing** — highlight, text, notes, rotate/delete/add pages, save a copy, and share
- **Page indicator** — current page / total, tap to jump
- **Open PDFs from other apps** — intent filter for `application/pdf`
- **High refresh rate** — asks the OS for the panel's highest rate (90/120/144 Hz) and scales animations proportionally
- **Zenith theme** — glassmorphic dark, 5 themes (Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon, Nothing)

## Architecture

```
lib/
  main.dart                    Entry point, MultiProvider wiring
  core/
    constants.dart             Storage keys, page mode / scroll dir defaults
    high_refresh_rate.dart     90/120/144 Hz hint + display-rate-aware durations
    theme/
      colors.dart              GlassColors, ZenithThemeColors, themes map
      text_styles.dart         GlassTextStyles (Outfit)
      app_theme.dart           GlassTheme dark theme
  providers/
    theme_controller.dart      Active theme, custom color
    settings_controller.dart   Reader defaults, recents
  services/
    storage_service.dart       SharedPreferences-backed JSON store
  ui/
    widgets/
      glass_container.dart     Frosted glass card
      animated_gradient_bg.dart Orbiting radial blobs
      pdf/
        pdf_view.dart          PdfView (AndroidView) + PdfController
    screens/
      pdf_screen.dart          Main reader surface
android/
  app/src/main/
    AndroidManifest.xml        PDF open intent filter
    kotlin/.../MainActivity.kt 120 Hz request
    kotlin/.../pdfbox/         PDFBox-backed platform view (Kotlin side)
      PdfPlugin.kt             FlutterPlugin + factory registration
      PdfPlatformView.kt       PlatformView wrapping SurfaceView + PDFRenderer
    res/                       Launcher icons, adaptive icons, themes
engines/
  pdfbox/                      The engine (Apache PDFBox 3.x)
    PDFBOX.md                  Stage-by-stage plan with checkboxes
    README.md                  Status overview
    docs/README.md             Design doc conventions
    crates/                    Rust crates placeholder (stage 4+)
```

### Engine

The PDF rendering engine is **Apache PDFBox 3.x** via the
`com.tom-roush:pdfbox-android` AAR. The AAR is downloaded from
Maven Central by Gradle at build time and packed into the APK.
We do not ship a fork of PDFBox.

PDFBox is **raster-only** — every page is rendered to a `Bitmap` at a
configurable DPI. The Bitmap is drawn to a `SurfaceView` on a
background executor, and the Dart side embeds the SurfaceView as a
`PlatformView`. Zoom is implemented by re-rasterizing at a higher
DPI; pinch-zoom in Dart space is a `Transform.scale`.

| Path | Source of engine |
| --- | --- |
| Android | PDFBox-Android AAR pinned in `android/app/build.gradle.kts` |

The native shim is at
`android/app/src/main/kotlin/com/zenithpdf/zenith_pdf/pdfbox/`. The
Dart side is at `lib/ui/widgets/pdf/pdf_view.dart`.

### Process / thread model

```mermaid
flowchart TB
    subgraph Dart["Flutter UI isolate (Dart, single-threaded)"]
        direction TB
        Widgets["Widgets\n(PdfView, PdfScreen, TopBar)"]
        Ctrl["PdfController\n(loadPath, gotoPage, setZoom)"]
        Storage["SettingsController\n(recents)"]
        Widgets <--> Ctrl
        Ctrl <--> Storage
    end

    Widgets <-->|"MethodChannel\nzenith/pdf/view/&lt;viewId&gt;"| MC

    subgraph Native["Native (Kotlin, MainActivity + PdfPlugin)"]
        direction TB
        PdfPlugin["PdfPlugin\nFlutterPlugin + ActivityAware"]
        PdfFactory["PdfPlatformViewFactory"]
        PdfViewImpl["PdfPlatformView\n(wraps SurfaceView)"]
        PdfPlugin --> PdfFactory --> PdfViewImpl
    end

    MC <-->|"async"| PdfViewImpl

    PdfViewImpl -->|"renderExecutor\n(single thread)"| Render[Render Bitmap]

    subgraph Engine["Apache PDFBox (com.tom-roush:pdfbox-android)"]
        direction TB
        Doc["PDDocument\n(loaded from path/bytes)"]
        Renderer["PDFRenderer\n(rasterize page)"]
        Doc --> Renderer
    end

    Render --> Engine
    PdfViewImpl --> Engine
```

The Flutter side runs on the **UI isolate**. The PDF renderer runs
on a **single-threaded executor** inside the Kotlin platform view.
Communication between Dart and Kotlin is async over a
`MethodChannel` — there is no shared memory.

## Setup

1. From the `Colibry PDF` directory, run `flutter pub get`.
2. If the platform folders are missing, run
   `flutter create . --platforms=android --org com.colibry` to scaffold them, then overwrite `android/app/src/main/AndroidManifest.xml` and `android/app/build.gradle.kts` with the versions in this folder.
3. To generate launcher icons, run `flutter pub run flutter_launcher_icons`.
4. Build: `flutter build apk --release --split-per-abi`.

The PDFBox AAR is downloaded automatically by Gradle the first time
you build. The version is pinned in
`android/app/build.gradle.kts` — bump it to update the engine.

## Permissions

- `READ_EXTERNAL_STORAGE` (≤ API 32) — to open PDFs from the device
- `POST_NOTIFICATIONS` — for download progress notifications
