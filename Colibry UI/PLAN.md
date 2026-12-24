# Colibry UI

<img src="icon.svg" width="112" alt="Colibry UI folding aurora icon">

**Android 12+ · package `com.colibry.ui` · first native release `0.1.0+1`**

The first release is a home launcher and personalization studio. One UI 9 is the interaction reference: large headers that collapse on scroll, reachable controls, grouped settings, rounded surfaces and smooth transitions. Use original artwork, type, icons and motion. The supplied [vector icon](icon.svg) combines a home grid with folded wings.

## Delivery status

| Area | Status |
|---|---|
| Home role and recovery | Implemented: explicit Android Home-role request, current-role refresh, app search and launch, a pinned app grid and a link back to Android's default-home settings. |
| Personalization studio | Implemented: a separate app-drawer entry, five themes, system/light/dark modes, three-to-six columns, icon masks, labels and system wallpaper selection. |
| System-surface previews | Implemented: palette-matched lock-screen and Quick Settings previews, plus links to supported Android wallpaper, security and connectivity controls. Preview tiles do not claim to change system state. |
| Always-on preview | Implemented as an optional dimmed `DreamService` screensaver clock; it is not a manufacturer AOD or secure lock-screen replacement. |
| Planned launcher features | Folders, pages, dock editing, widget hosting, shortcut menus, profile-aware layout editing, backup/restore and crash-safe layout recovery remain future work. |
| Device verification | Not yet performed. Check role prompts, wallpaper behavior, launcher return, visibility, accessibility, rotation, foldables and screensaver behavior on supported devices before release. |

## First use and recovery

1. Open a working preview with sample shortcuts, a clock and a dock. Choose a palette, light/dark mode, grid and icon style. No required sign-in or special permissions.
2. Show **Preview → Apply to home → Set default launcher**. Explain the Home role and request `RoleManager.ROLE_HOME` only on confirmation. Declare `MAIN`, `HOME` and `DEFAULT` on the home activity. Keep a separate launcher entry for the studio.
3. If denied or managed by an administrator, keep preview mode. Recheck the role on resume. Offer **Android Settings → Default apps → Home app** via `ACTION_HOME_SETTINGS` to switch back.
4. Apply changes as a transaction. Keep the last working layout and offer Undo. After repeated startup crashes, open a minimal home with app search, restore, reset layout and system settings.

## Launcher and menu

| Surface | Interaction and options |
|---|---|
| Home | 4–6 columns on phones, adaptive tablet and foldable grids, page overview, resizable dock, folders, label size, page effects, layout lock, landscape and separate cover layouts. |
| Apps | Swipe up for an alphabetical list or pages. Search apps, shortcuts and studio settings locally. Separate personal and work profiles, respect paused profiles and system private-space restrictions. |
| Long press | App shortcuts, info, change icon, add to folder, remove from home. Long-press empty space for Wallpaper, Themes, Widgets and Settings. Provide button alternatives for gestures. |
| Widgets | Host Android widgets with `AppWidgetHost`, system binding confirmation, configuration, resize handles and cleanup. Ship matching clock, calendar and battery widgets. |
| Settings | Searchable groups: Home, Apps & folders, Icons, Wallpaper & color, Lock screen, Always On Display, Gestures, Accessibility, Backup and Default apps. Include a live before/after preview and reset for each section. |
| Icons | Original adaptive and monochrome icons, shape, scale, background, badge position, optional installed icon packs and per-app overrides keyed by component and profile. Unmapped apps retain their own artwork. |

## Five suite themes

| Theme | Direction | Clock and icon treatment |
|---|---|---|
| Midnight Aurora | Indigo, cyan and lavender on deep navy | Layered glass, soft gradient numerals |
| Emerald Abyss | Pine, jade and mint | Rounded outlines, compact digital clock |
| Solar Flare | Warm charcoal, amber and coral | Sunlit edges, bold stacked time |
| Cyberpunk Neon | Ink, electric violet and turquoise | Angular glyphs, segmented time |
| Nothing Phone | Black, white, gray and a red accent | Monochrome glyphs, dot-matrix clock |

Define semantic tokens for surfaces, foregrounds, focus, selection, warnings, dividers, type, radii and motion. Support light, dark and scheduled system mode, wallpaper-derived accents, high contrast, large text and reduced motion. Check legibility against every wallpaper. Target 48 dp touch areas, 4.5:1 normal text contrast and TalkBack support for moving items.

## What Android allows

The studio labels each action **Apply**, **Open system settings**, or **Preview only**, based on device capabilities. Never show success for a change that Android did not confirm.

| Area | Standard Android implementation | Deeper integration |
|---|---|---|
| Wallpaper and lock screen | Crop and apply home and lock images separately with `WallpaperManager` where permitted. Preview clocks, notification placement, shortcuts and depth effects. Link to available device customization controls. | Real keyguard layout, biometrics, shortcuts and clock providers require supported OEM hooks or a system build. Keep authentication with Android. |
| Always On Display | Design digital, analog, minimal and image clocks. Offer a user-enabled `DreamService` for charging/idle screensavers with dimming, pixel shifting and a timeout. | System doze and native AOD styles depend on the manufacturer. A screensaver cannot guarantee display while locked or asleep. |
| Settings and controls | Theme the studio, add a searchable settings hub and deep-link to Android panels for network, display, sound, notifications and security. Offer optional Quick Settings tiles for launcher actions. | System Settings, notification shade, status bar, navigation bar, volume panel, power menu, recents and boot animation require platform integration. |
| Apps | Apply icon changes inside the launcher. Offer compatible Colibry apps an explicit opt-in theme import. | Other launchers, recent-app icons and third-party app layouts remain under their owners’ control. |

Keep any OEM or custom-ROM integration in a separate project with a documented permission contract and rollback path. Never cover the keyguard, request accessibility control to simulate system changes, or require root for home features.

## Engineering and validation

- **Architecture:** Kotlin, Compose, Material 3, `LauncherApps` callbacks for package/profile changes, Room for layouts and folders, DataStore for preferences. Cache scaled icons by profile, version, density and style. Load pages incrementally and survive process death.
- **Privacy:** offline by default. Use Android’s photo picker for wallpaper. Ask for notification access only when enabling notification dots; retain counts in memory and ignore message contents. Store no search history by default. Keep work-profile data separate.
- **Backup:** export a versioned layout through the system file picker. Validate coordinates, sizes and referenced components before import. Preview missing apps, rebind widgets with consent and exclude grants, private apps and notification data.
- **Delivery:** (1) Home role, search, app launching and recovery. (2) Editing, folders, dock, widgets and restoration. (3) Five complete themes, icon editor and wallpaper. (4) Lock/AOD studio, screensaver and settings links. (5) Optional vendor integrations after capability tests.
- **Release checks:** cold start and return Home after reboot, denied role, uninstall/reinstall, work pause, revoked permissions, rotation, fold/unfold, missing widget provider, corrupt backup, high contrast and offline operation. Test on Pixel, Samsung and a low-memory device. Confirm changing launchers always works and an unsupported system action never appears as applied.

References: [Home role](https://developer.android.com/reference/android/app/role/RoleManager#ROLE_HOME), [LauncherApps](https://developer.android.com/reference/android/content/pm/LauncherApps), [widgets](https://developer.android.com/develop/ui/views/appwidgets/host), [WallpaperManager](https://developer.android.com/reference/android/app/WallpaperManager), [DreamService](https://developer.android.com/reference/android/service/dreams/DreamService).
