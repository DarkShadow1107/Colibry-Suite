# Colibry Suite

A collection of Android applications built with Flutter and native Kotlin, united by a shared design language: **dark, glassmorphic, and neon-accented**.

Colibry Suite reimagines everyday mobile utilities with a cohesive visual identity inspired by Apple's Liquid Glass, Windows 11 Acrylic, and cyberpunk aesthetics.

The suite contains **22 apps**. [Colibry Center](Colibry%20Center/) manages phone and tablet apps. [Center WearOS](Colibry%20Center%20WearOS/) manages watch apps. Both support self-updates, daily checks and automatic APK cleanup after installation.

**Install:** Once the first beta is published, download `Colibry-Center-arm64-v8a.apk` from [GitHub Releases](https://github.com/DarkShadow1107/Colibry-Suite/releases) on an ARM64 Android phone or tablet (Android 8 or later). Newer partial releases may only contain apps that changed. Use the most recent release containing Center. Watch-only APKs belong on a Wear OS device.

[`apps.json`](./apps.json) defines the apps, package IDs and build order. Each app has its own `releases/<version>+<build>.md`. See [the release workflow](RELEASE.md) for versioning, signing and publication.

---

## Apps

| App | Description | Folder |
|-----|-------------|--------|
| **Colibry Agent** | Offline Chat, Work and Live with separately downloaded Liquid AI models (Android 12+, ARM64) | [Colibry Agent](Colibry%20Agent/) |
| **Colibry Calculator** | Standard, scientific, converter, and history modes | `Colibry Calculator/` |
| **Colibry Calendar** | Day/week/month views with events and recurrence | `Colibry Calendar/` |
| **Colibry Center** | Install, open and update Colibry apps from signed beta catalogs | `Colibry Center/` |
| **Colibry Center WearOS** | Install, open and update verified watch apps | `Colibry Center WearOS/` |
| **Colibry Browser** | Gecko-based browser with a Safari-style start page | `Colibry Browser/` |
| **Colibry Clock** | World clock, alarms, stopwatch, and timer | `Colibry Clock/` |
| **Colibry Files** | File manager with browsing, search, storage analysis, trash and network locations | `Colibry Files/` |
| **Colibry Files WearOS** | Browse FTP servers, install APKs and manage watch files | `Colibry Files WearOS/` |
| **Colibry Game Center** | Offline arcade hub with 11 games, including all Phone games | `Colibry Game Center/` |
| **Colibry Gallery** | Photo/video gallery with albums, timeline, editing | `Colibry Gallery/` |
| **Colibry Health** | Fitness, heart rate, sleep, nutrition, body, cycle and mindfulness tracking | `Colibry Health/` |
| **Colibry Island** | Dynamic-Island style live activities: notifications with reply, media with lyrics, calls, navigation, payments, timers, downloads, charging, hotspot, recording, flashlight and system events | `Colibry Island/` |
| **Colibry Keyboard** | Local-first keyboard with themes, suggestions and clipboard history | `Colibry Keyboard/` |
| **Colibry Desktop** | External-display workspace and consent-based screen casting | `Colibry Desktop/` |
| **Colibry Notes** | Note-taking with rich text, folders, checklists | `Colibry Notes/` |
| **Colibry Password Manager** | Local-first encrypted vault with generator and security health | `Colibry Password Manager/` |
| **Colibry PDF** | Android PDF reader with persistent viewing settings | `Colibry PDF/` |
| **Colibry Player** | Universal media player with spectrum timeline | `Colibry Player/` |
| **Colibry Phone** | Contacts, call log, speed dial, and call alerts | `Colibry Phone/` |
| **Colibry Weather** | Weather forecasts with animated visualizations | `Colibry Weather/` |
| **Colibry Watch** | Ten animated watch faces for phone and Wear OS, with phone-to-watch sync | `Colibry Watch/` |

Android IDs use `com.colibry.*`, while launchers show short names such as **Files**.
Apps whose IDs changed install separately: restore Trash and export local data
from the previous installation before removing it. Audio and Converter live in
`deprecated/` and are excluded from the build menu.

---

## Design Language

All Colibry apps share a unified design system defined in [`DESIGN_LANGUAGE.md`](./DESIGN_LANGUAGE.md):

- **Frosted glass surfaces** with translucent layers and hairline borders
- **Neon accent colors** (cyan, purple, pink, green, orange) on dark backgrounds
- **Soft motion** with fade + slide animations (no bounces or rotations)
- **Animated gradient backgrounds** with orbiting color blobs
- **Outfit typeface** for clean, geometric typography

### Themes

Every app ships with **5 built-in themes**:

| Theme | Vibe |
|-------|------|
| **Midnight Aurora** | Purple / aqua / pink — neon city night |
| **Emerald Abyss** | Emerald / mint / lime — deep jungle |
| **Solar Flare** | Burnt orange / orange / gold — sunset on metal |
| **Cyberpunk Neon** | Hot pink / aqua / yellow — vaporwave |
| **Nothing Phone** | Red / white / black — minimalist dark |

---
## Tech Stack

- **Framework:** Flutter 3.38.5 (Dart 3.10.4; pinned by [`.fvmrc`](./.fvmrc))
- **Platform:** Android (minSdk 26, targetSdk 36)
- **State management:** Provider
- **Persistence:** SharedPreferences
- **Animations:** flutter_animate
- **Icons:** Lucide Icons
- **Typography:** Google Fonts (Outfit)

---

## Getting Started

### Prerequisites

- Flutter SDK 3.38.5 (FVM reads the root `.fvmrc`)
- Android SDK (compileSdk 36, NDK 28.2+)
- Java JDK 17+
- For Colibry Watch: a Wear OS watch or emulator (API 30+) paired with the phone for face sync

### Building an App

```bash
cd "Colibry Calculator"
flutter pub get
flutter build apk
```

`./build_all.ps1` **publishes a public beta** (ARM64 phones, ARMv7 watches) after a successful signed full or selected build. Use `-LocalOnly` for local builds or `-ValidateOnly` to preview without building. Contributors without production keys can use `./build_all.ps1 -Selection 20 -LocalOnly -AllowDebugSigning` for diagnostics. See [`RELEASE.md`](./RELEASE.md).

### Running

```bash
cd "Colibry Calculator"
flutter run
```

---

## Architecture

Each app follows a consistent architecture:

```
lib/
  main.dart              # Entry point with MultiProvider setup
  icons/
    icon.svg             # App icon source
    icon_*.png           # Generated PNG icons
  models/                # Data classes
  providers/             # State management (ChangeNotifier)
  services/              # Business logic and persistence
  ui/
    theme/
      colors.dart        # GlassColors, ZenithThemeColors
      text_styles.dart   # GlassTextStyles
      app_theme.dart     # GlassTheme
    widgets/             # Reusable components
      animated_gradient_bg.dart
      glass_container.dart
      theme_selector_sheet.dart
    screens/             # App screens
```

---

## Diagrams

Each app includes system diagrams in `system/` folder (`.mmd` format, convert to `.svg` with Mermaid CLI):

| Diagram | Description |
|---------|-------------|
| `system/architecture.svg` | Component architecture showing Models, Providers, Services, UI layers |
| `system/how_it_works.svg` | End-to-end flow of the core feature |
| `system/use_cases.svg` | Use case diagram with actors and interactions |
| `system/interaction.svg` | Sequence diagram of a key user flow |
| `system/state.svg` | State machine for main stateful components |
| `system/activity.svg` | Activity flowchart for primary workflow |

The suite-level `system/zenith_suite_architecture.svg` shows how all apps relate to the shared design system.

---

## Project Structure

```
Zenith/
  DESIGN_LANGUAGE.md       # Shared design system specification
  README.md                # This file
  RELEASE.md               # Release validation and signing gates
  apps.json                # Authoritative included-app registry
  .fvmrc                   # Pinned Flutter toolchain
  LICENSE                  # License file
  packages/zenith_ui/      # Shared theme, widgets, and motion foundation
  deprecated/Colibry Audio/            # Audio equalizer
  Colibry Browser/          # Gecko privacy browser
  Colibry Calculator/       # Standard, scientific, converter, and history modes
  Colibry Calendar/         # Day/week/month views with events and recurrence
  Colibry Clock/            # World clock, alarms, stopwatch, and timer
  deprecated/Colibry Converter/        # YouTube to AAC converter
  Colibry Files/             # File manager
  Colibry Game Center/      # Offline arcade hub
  Colibry Gallery/          # Photo/video gallery
  Colibry Keyboard/         # Local-first keyboard
  Colibry Center/           # Suite installer and updater
  Colibry Desktop/           # Colibry Desktop: native Android workspace and screen casting
  Colibry Notes/             # Note-taking app
  Colibry Password Manager/ # Encrypted password vault
  Colibry PDF/               # PDF reader
  Colibry Player/            # Media player
  Colibry Phone/             # Contacts and call log
  Colibry Weather/           # Weather app
```

---

## License

This project is licensed under a custom license. See [LICENSE](./LICENSE) for details.

---

## Acknowledgments

- **Design inspiration:** Apple Liquid Glass, Windows 11 Acrylic, Cyberpunk 2077, Nothing Phone
- **Flutter team** for the framework
- **Lucide** for the icon set
- **Google Fonts** for the Outfit typeface
