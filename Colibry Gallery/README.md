# Colibry Gallery

A premium photo and video gallery for Android, built with Flutter. Browse, organize, and edit your media with a glassmorphic dark UI. v1.2 adds full storage access so the camera folder is always visible, an extensive EXIF / info panel with R/G/B/W histograms and dominant colors, and a much richer editor.

## Features

### Library
- **Media grid** with responsive thumbnail sizes (S/M/L) and sort by date, name, or size
- **Album browser** with auto-generated and custom albums
- **Timeline view** grouped by date with sticky headers and a date-jump sheet
- **Full-screen viewer** with pinch-to-zoom, swipe navigation, and EXIF reload
- **Video playback** with controls, seek bar, and fullscreen
- **Favorites** with slideshow mode
- **Multi-select** with batch operations (delete, favorite, hide)
- **Search** across all media by name or path
- **Filter** by type (All, Images, Videos, GIFs)
- **5 themes** including Nothing Phone (red/white/black)
- **Storage card** showing total library size with a stacked images/videos bar

### Storage & permissions
- **Full storage access** (MANAGE_EXTERNAL_STORAGE on Android 11+) reads the DCIM/Camera folder directly so every photo from the camera app shows up
- **READ_MEDIA_IMAGES / READ_MEDIA_VIDEO** (Android 13+) and legacy READ_EXTERNAL_STORAGE for older Android
- **ACCESS_MEDIA_LOCATION** so EXIF GPS data is surfaced
- **Manual disk scan** as a final fallback when the MediaStore doesn't expose the camera folder

### Media info panel
- **Device hero card** with the camera body, lens, and exposure trinity (aperture / shutter / ISO) at a glance
- **File** — name, size, dimensions, megapixels, aspect ratio, dates, MIME, path
- **Image properties** — EXIF resolution, print resolution, bits per sample, photometric interpretation, ICC profile, file source
- **Camera** — body serial, owner, firmware, software, artist, copyright, sub-second, timezone offset
- **Lens** — make, model, serial, specification, focal length, 35mm equivalent, subject distance, digital zoom
- **Exposure** — ISO (and recommended ISO), shutter, aperture, EV bias, program, mode, metering, flash details, flash energy, AF mode, AF point, subject area
- **Light & Color** — white balance, light source, scene capture, scene type, custom rendered, gain control, contrast, saturation, sharpness
- **Color** — color space description, dominant-color palette with percentages and hex codes
- **RGBW Color Spectrum histogram** — additive R/G/B + W luminance channels with shadows/highlights clipping indicators
- **Location** — latitude/longitude with N/S/E/W, altitude (above/below sea), direction, bearing, GPS time, processing method, plus a "Maps" button to open the system maps app
- **Video** — resolution, duration, container, path
- **Raw EXIF tags** — the full list of tags dumped for advanced users

### Editor
- **17 filters** with intensity slider — Original, Vivid, Chrome, Process, Drama, Cinema, Matte, Fade, Vintage, Cool, Warm, Cyber, Mono, Noir, Sepia, B&W, Invert
- **Light** — brightness, contrast, exposure (EV), highlights, shadows, whites, blacks, gamma
- **Color** — saturation, vibrance, hue rotation (°), temperature, tint
- **Detail & effects** — sharpen, blur, vignette, grain, fade
- **Transform** — rotate left/right, flip horizontal/vertical, with readout
- **Crop** — 1:1, 3:2, 2:3, 4:3, 3:4, 16:9, 9:16, free, with grid overlay
- **Auto-enhance** — one-tap balanced baseline that the user can then fine-tune
- **Save** as a new asset via the system gallery, then automatically refresh the library
- **Reset** button to drop every adjustment back to neutral

## Architecture

```
lib/
  main.dart
  models/
    media_item.dart, album.dart, exif_metadata.dart
  providers/
    gallery_provider.dart, theme_settings.dart
  services/
    media_service.dart, settings_service.dart, exif_service.dart, thumbnail_cache.dart
  ui/
    screens/  (home, album, album_media, timeline, favorites, viewer, media_info, edit, settings)
    widgets/  (media_grid_item, album_card, video_player, filter_chip_row, grid_size_slider,
               glass_container, animated_gradient_bg, cached_asset_image, theme_selector_sheet,
               histogram_widget, dominant_colors_widget)
    theme/    (colors, text_styles, app_theme)
```

### Diagrams

System diagrams are in the `system/` folder (`.mmd` source, convert to `.svg` with Mermaid CLI):

- [`system/architecture.svg`](system/architecture.svg) — Component architecture
- [`system/how_it_works.svg`](system/how_it_works.svg) — End-to-end flow
- [`system/use_cases.svg`](system/use_cases.svg) — Use cases
- [`system/interaction.svg`](system/interaction.svg) — Interaction sequence
- [`system/state.svg`](system/state.svg) — State machine
- [`system/activity.svg`](system/activity.svg) — Activity workflow

## Build

```bash
flutter pub get
flutter build apk
```

## Permissions

- `READ_MEDIA_IMAGES` / `READ_MEDIA_VIDEO` — access photo and video library (Android 13+)
- `READ_MEDIA_VISUAL_USER_SELECTED` — partial photo access (Android 14+)
- `READ_EXTERNAL_STORAGE` — legacy permission (Android <= 12)
- `MANAGE_EXTERNAL_STORAGE` — "All files access" so the DCIM/Camera folder is fully visible (Android 11+; user has to grant it from system settings)
- `ACCESS_MEDIA_LOCATION` — exposes GPS coordinates in EXIF
- `INTERNET` — required to open GPS coordinates in the system maps app from the info panel

## Part of Zenith Suite

See [../README.md](../README.md) for the full collection and [../system/zenith_suite_architecture.svg](../system/zenith_suite_architecture.svg) for the suite architecture.
