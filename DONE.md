# Done

## Specifications for all apps

The suite contains **18 Android applications** (17 Flutter apps and one native Kotlin/Compose app). The specifications below state each app's product purpose, main user-visible capabilities, and its primary local/native integration.

| App | Product specification |
| --- | --- |
| **Colibry Audio** | System audio equalizer. Provide 10 logarithmically spaced bands (32 Hz–16 kHz, ±12 dB), built-in and custom presets, effect controls for bass, surround, loudness, clarity, dynamic boost and ambience, master media volume, themes, and an optional system visualizer where Android permits capture. Keep processing and preferences on-device. |
| **Colibry Browser** | Android web browser using GeckoView. Provide URL/search navigation, multiple regular and private tabs, independent private-session data, bookmarks, history, find-in-page, downloads, reader/start pages, sharing/printing, and site-permission prompts. Provide configurable search engine, HTTPS policy, tracking/cookie controls, desktop site, text scale, and site restrictions. Never persist private tabs or private browsing records. |
| **Colibry Calculator** | General-purpose calculator with expression preview, standard/scientific functions, memory, calculation history, unit and currency conversion, graphing, statistics, matrices, complex numbers, base conversion, and date/loan/tip/BMI/age tools. Preserve calculation precision and saved user settings. |
| **Colibry Calendar** | Local calendar and task organizer. Provide day/week/month/agenda views, event and task creation/editing, recurrence, color and category organization, reminders, search, iCalendar import/export, and home-screen calendar data. Use local dates/time zones and preserve events through app restarts. |
| **Colibry Clock** | Clock and time tools: digital/analog display, searchable world clocks with time-zone/DST-aware local times, labeled weekday-repeat alarms with snooze/dismiss, stopwatch with laps, and multiple countdown timers. Timer/notification state must have independent deadlines and predictable lifecycle behavior. |
| **Colibry Converter** | Media audio conversion workflow: inspect supported video/audio links and playlists, retrieve metadata, queue download jobs, convert to available audio formats, report progress/errors, support cancellation/retry, and maintain bounded job history. Use native download/codec capabilities and local output storage; do not present unsupported codecs as available. |
| **Colibry Files** | On-device file manager. Browse folders with list/grid modes and breadcrumbs; search, sort, filter hidden items, view categories, recents, favorites, and storage usage; inspect properties; open/share files; perform multi-select copy/move/delete; create/extract supported archives. Reject traversal/symlink escapes and bound scans and extraction sizes. |
| **Colibry Gallery** | Local photo/video library. Browse timeline and system/custom albums; search/filter/sort and multi-select; view media full-screen with zoom/swipe; play videos; favorite/hide items; inspect file, camera, exposure, color-histogram, GPS and raw EXIF metadata; edit image appearance/crop/rotation and save a new asset. Respect Android media permissions and visibility. |
| **Colibry Game Center** | Offline arcade hub with 11 games: Tetris, Noughts and Crosses, Memory Match, Reflex, Space Orbit, Flappy Jet, 2048, Minesweeper, Connect Four, Simon Pulse, and Color Rush. Provide game-specific controls, pause/restart, local high scores and play counts, and lifecycle-safe game timing. No account or network required. |
| **Colibry Keyboard** | Android input method with configurable themes/layouts, key and cursor input, suggestions/autocorrection, language selection, clipboard history, and keyboard preview/settings. Prediction is local. Clipboard capture is opt-in, excludes sensitive fields, expires old entries, is deduplicated and storage-bounded, and must not log typed/clipboard contents. |
| **Colibry Messages** | Android SMS inbox with responsive conversation list/thread views, search, unread/starred/pinned/archived organization, compose/new conversation, SMS read/send through Android, send/delivery state, and notification preferences. Demo data must be distinguishable from live SMS. Respect SMS permissions and stable provider message/thread identities. |
| **Colibry Desktop** | External-display workspace and screen-casting utility. Discover Android presentation displays; provide an independent desktop workspace with launcher, taskbar, clock, app windows, browser, scratchpad, and phone touchpad/keyboard controls; provide a separately consented Android screen/single-app capture path with pause, resume, quality selection and a foreground notification. Use one owner for projection and clean up on stop, revocation or disconnect. Device-specific boundaries are documented in [`Colibry Desktop/DESKTOP.md`](Colibry%20Desktop/DESKTOP.md). |
| **Colibry Notes** | Local notebook for rich text/Markdown, checklists, vector ink, folders, labels, pin/archive/trash, search, reminders, templates, attachments, word counts/goals, and PDF/CSV/text export. Autosave notes independently, preserve folder links, and ensure duplicate notes receive independent IDs and mutable data. |
| **Colibry Password Manager** | Local encrypted vault for logins, payment cards, identities, and secure notes. Provide master-password setup/unlock, authenticated encryption, secure password generation, search/folders/favorites, password health checks, clipboard clearing, privacy masking, backup/import, and configurable foreground/background auto-lock. Do not claim cloud sync, account recovery, biometric unlock, autofill, or passkeys unless separately implemented. |
| **Colibry PDF** | Android PDF reader and everyday document workflow. Open local/document-provider PDFs and external PDF intents; provide recents, metadata, page navigation, zoom, outlines, bookmarks, text search/selection, text highlights, ink/signature annotations, comments, AcroForm fields, page rotation/deletion/insertion/reordering, merge/extract, save-copy, flatten forms, and sharing. Keep document edits recoverable until saved. A drawn signature is an annotation, not a cryptographic certificate signature. |
| **Colibry Phone** | Android dialer and contact manager. Provide keypad/speed dial, Telecom call answer/reject/end/mute/speaker/hold/DTMF controls, incoming-call UI/alerts, call history, searchable/favorite/editable contacts, blocked numbers, ringtone/call-background settings, and custom launcher presentation. Preserve active calls during configuration changes and launcher icon changes. |
| **Colibry Player** | Local and network audio/video player using media_kit/libmpv. Provide file/folder/stream opening, queue/library/playlists, seekable playback, volume/speed, shuffle/repeat, subtitles/audio/video tracks, audio effects/EQ, bookmarks, sleep timer, lyrics, notifications/media controls, and configurable spectrum presentation. Bound library/cache work and retain playback ownership across screen changes. |
| **Colibry Weather** | Multi-location weather and forecast app. Provide current conditions, hourly and seven-day forecasts, search/saved cities, local times, AQI, warnings, sunrise/sunset, weather details and maps. Render responsive condition scenes and optional rain/wiper effects. GLB models are separately switchable, default off for new installations, use lightweight fallbacks, and render only while visible. |

## Zenith Suite

- Updated the suite registry and release tooling to cover all 18 apps: Audio, Browser, Calculator, Calendar, Clock, Converter, Files, Game Center, Gallery, Keyboard, Messages, Colibry Desktop, Notes, Password Manager, PDF, Phone, Player, and Weather.
- Added strict app selection, validation-only script paths, all-app manifest checks, and selection tests. Production signing remains explicit.
- Added a shared, lifecycle-aware ambient background and adopted it across nine app backgrounds. Reduced default glass blur, bounded list-entry animation delays, corrected primary-button contrast, cached effective theme colors, and bundled nine Outfit font weights with their OFL license.
- Created canonical artwork and deterministic Android adaptive, round, legacy, and monochrome launcher resources for all 18 apps. Added an icon preview gallery and read-only asset check. Preserved Phone icon presets.
- Added `check_suite.ps1` for source validation, analysis, and tests without invoking app builds.

## App improvements

- **Audio:** Removed unused Android FFI playback initialization; debounced settings persistence; guarded and lifecycle-gated spectrum polling; corrected native EQ band bounds, frequency mapping, and Visualizer lifetime.
- **Browser:** Added real private Gecko sessions and excluded private tabs from persistence; bounded warm tab sessions; debounced tab metadata writes; fixed controller attachment and queued navigation; wired Gecko find, browser settings, site/Android permission prompts, history selection, and history/cookie/cache clearing.
- **Calculator:** Preserved small results with scientific notation so they remain usable in later calculations.
- **Calendar:** Scheduled future recurrence reminders from the current date and bounded the date lookup cache.
- **Clock:** Changed countdowns to independent deadlines with fractional-time-preserving pause/resume behavior.
- **Converter:** Cancelled native download work on timeout and made failed history writes recoverable.
- **Files:** Moved archive extraction to a worker isolate and bounded total cached directory entries.
- **Gallery:** Fixed favorite, album, and paged-filter invalidation; repaired album-selection gestures; gated video playback by active page and foreground state.
- **Game Center:** Fixed Simon rapid-input races and paused/resumed its sequence with app lifecycle changes.
- **Keyboard:** Stopped background clipboard polling, invalidated in-flight reads, bounded stored text and all-pinned history, and made native backspace grapheme-aware.
- **Messages:** Added stable native SMS IDs, a hard inbox-read limit, and cached filtered conversation results.
- **Notes:** Added independent deep-copy note duplication and fixed one-shot reminders that were being scheduled repeatedly.
- **Password Manager:** Added a background auto-lock deadline while retaining resume-time enforcement.
- **Phone:** Removed process termination after icon changes; preserved call timing across hold; released motion sensors after the last call; timed DTMF tones.
- **Player:** Added an immediate startup shell, parallelized startup work, made service teardown wait for queued native commands, fixed stale cover-cache repopulation, and corrected parent-folder paths.
- **PDF:** Stabilized native-reader ownership across layout changes; added Android document-provider Save Copy, dirty-document protection, revision-aware previews, and cancellable search. Added selectable-text highlights, ink/signature annotations, bounded undo/redo, AcroForm filling, comment review/removal, page reordering, merge/extract, and form flattening.
- **Weather:** Set 3D models off for fresh installations; gated GLB validation/rendering by viewport, active route/page, and lifecycle; retained lightweight fallbacks; cached successful validation metadata; corrected AQI endpoint and city-specific card binding; kept painted rain/wiper effects independent from GLB preference.

## Colibry Desktop

- Replaced separate activity/service projection engines with a service-owned session and corrected consent, foreground-service, pause/resume, surface, disconnect, and projection-revocation handling.
- Added an independent external-display desktop workspace with an app launcher, taskbar, clock, browser, scratchpad, bounded movable/resizable windows, and phone touchpad/drag/scroll/text controls.
- Added capture-quality choices, capability explanations, and connection instructions in `Colibry Desktop/DESKTOP.md`.

## Verification completed

- Flutter analysis and unit/widget tests passed across the 17 Flutter apps and `zenith_ui`; informational style/deprecation lints remain.
- Registry validation, Android manifest policy checks, and icon derivative checks passed for all 18 apps.
- All five PowerShell regression tests passed; maintained scripts parsed successfully.
- 61 Kotlin source files passed syntax parsing.
- No Flutter/Gradle app builds, APK/AAB generation, or device installs were performed.
