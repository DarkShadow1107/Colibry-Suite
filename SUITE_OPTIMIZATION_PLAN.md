# Colibry Suite — Optimization and Desktop Plan

## Scope and agreed constraints

The 24 apps in [`apps.json`](apps.json) are active. Audio and Converter are deprecated. Messages has been removed. [Center](Colibry%20Center/) is app 20, Center WearOS is 21, [Agent](Colibry%20Agent/) is 22, [Dots](Colibry%20Dots/) is 23 and [Coder](Colibry%20Coder/) is 24. Preserve the active apps' numeric selections, Android application IDs, saved preferences, data and release signing identity.

- Do not run app builds, APK/AAB generation, Gradle builds or installs.
- Static analysis and focused unit/widget/script tests are allowed.
- Weather GLB models default **on** when no choice has been saved. Preserve saved choices and load models only when visible.
- PDF targets a full everyday Adobe-style workflow, rather than existing-text reconstruction or OCR.
- Keep this document's implementation status separate from historical build results elsewhere.
- Keep short Android launcher labels and Colibry branding in app interfaces and release artifact names.

## Execution order

1. Record the plan and audit the current source.
2. Fix correctness/resource ownership, then reduce rendering, startup and persistence costs across all apps.
3. Refine launcher icons and registry-driven PowerShell tools.
4. Expand Colibry Desktop into external-display casting, an Android desktop workspace, and an optional app-owned ARM64 Fedora environment with graphical apps and stopped-environment export/import.
5. Run no-app-build checks and document verified results and outstanding work.

## Shared performance and design

- Lifecycle-, visibility- and reduced-motion-aware decorative animation; static themes must not tick.
- Repaint-driven backgrounds, isolated foreground painting and no unnecessary offscreen layers.
- Restrained glass blur, explicit zero-blur surfaces, accessible contrast and consistent controls.
- Narrow state subscriptions; separate transient progress/meters from durable state.
- Debounced writes, bounded caches/concurrency and cancellation-safe asynchronous work.
- Move expensive archive/indexing/parsing/crypto work away from UI execution.
- Render useful shells before optional startup work; consistent offline typography.
- Preserve essential playback, alarms, calls and projection when stopping visual work.

## Weather

Render GLBs only when enabled, foregrounded, on the active page, intersecting the viewport and not covered by another route/sheet. Disabled or hidden models use lightweight artwork, release native renderers and do not load model bytes. Retain the one-renderer coordinator, retries, timeouts and fallbacks. Prefer the visible Cosmos sheet over the underlying Moon. Stabilize renderer identity, cache validation metadata, fix AQI and city-specific state, and test cancellation/visibility transitions.

## PDF

First stabilize native document ownership across layout changes, repair Android Save Copy, protect dirty documents, cancel stale searches and invalidate revision-dependent caches. Then provide contextual Read / Comment / Organize / Fill & Sign workflows:

- Virtualized reading, zoom, thumbnails, outlines, bookmarks and navigation.
- Search geometry/highlights, selection and copy with correct rotation/zoom transforms.
- Highlights, notes, drawing, annotation management and undo/redo.
- AcroForm filling and handwritten signature annotations (not cryptographic signatures).
- Reorder/rotate/delete/insert/extract/merge/split and save/share/flatten.

Existing-text editing and scanned-document OCR require a separate engine decision and are outside the selected scope.

## Per-app work

| App | Correctness and resource priorities |
| --- | --- |
| Calculator | Preserve tiny results; honest currency provenance; bounded/parse-once graphs |
| Calendar | Future recurrence reminder windows; bounded date cache; notification navigation |
| Clock | Independent countdown deadlines and alerts; weekday-aware next alarm; monotonic elapsed time |
| Files | Worker archive processing; streaming directory scans; bounded caches and disposal guards |
| Gallery | Favorite/album invalidation; album selection; hidden-video suspension and temp cleanup |
| Game Center | Simon rapid-tap/state races; lifecycle pause and elapsed-time simulation |
| Desktop | One projection owner, consent-aware service, Windows 11-inspired workspace, and optional app-owned Fedora |
| Notes | Independent duplicate identity; dictation partials; single reminders; efficient persistence |
| Password Manager | Background lock deadlines; visible recovery; safe coalesced encryption work |
| Phone | No process kill on icon change; call/sensor/contact-query lifecycle and timing |
| Player | Service ownership, startup, cache races, folder grouping and bounded libraries |
| Weather | Visible-only GLBs, correct data binding and foreground/repaint gating |
| PDF | Document/save reliability, cache invalidation and everyday document workflows |

## Icons and scripts

Use recognizable app-specific silhouettes with consistent optical weight/safe zones. Supply adaptive foreground/background, round/legacy and monochrome resources. Preserve Phone aliases/custom icon choices. Make generation reproducible and avoid overwriting unrelated resources.

Drive release selection and icon previews from `apps.json`. Preserve numeric IDs, resolve the two native Android project layouts, accept names/paths with spaces, reject invalid selections and provide a non-mutating validation mode. Preserve version/ABI/signature checks and separate inspection from signing preparation.

## Colibry Desktop — external display and Linux userland

### Public Android implementation targets

- Discover connected displays and provide system wireless-display/route setup entry points.
- Choose **Mirror screen** (user-consented MediaProjection) or **Desktop** (independent Presentation workspace).
- One foreground-service-owned projection session; notification Stop acts on that same session.
- Correct Android 14+ consent/service sequencing, projection revocation, display disconnect and surface teardown.
- Pause capture by detaching its surface, not by creating another virtual display from the same token.
- Desktop launcher, clock/status, taskbar, app search, workspace windows and display settings.
- Launch installed launchable apps on a selected external display when the OS permits; report refusals.
- Phone touchpad, pointer movement/click/scroll and keyboard input for Zenith-owned workspace surfaces.
- Optional on-demand ARM64 Fedora userland hosted with app-packaged PRoot and its loader, using Android's kernel. Stage a verified Fedora image in app-private storage, establish package management and session teardown, then integrate a graphical session, keyboard/pointer input, and explicit backup/restore while the environment is stopped. This design requires no separate terminal app.
- Lifecycle-aware discovery/state collection, bounded work and deterministic Presentation cleanup.
- Clear capability states, useful connection help and persisted non-sensitive preferences.

### Platform boundary

An ordinary app cannot install Samsung/Huawei system desktop shells, implement universal Miracast transport, inject global input into arbitrary apps, force unsupported freeform windows, bypass secure-content capture or guarantee per-app launch on every display. Use supported APIs, system connection UI and capability-specific explanations; do not present simulated controls as functioning system features. Full vendor parity requires OEM/system privileges or supported receiver/protocol integration.

## Verification and acceptance

- Run focused regression tests for data identity, lifecycle/cancellation, caches, privacy/session storage, recurrence and native-channel contracts.
- Run Flutter analysis/tests without dependency upgrades or app builds where installed dependencies permit.
- Parse PowerShell and Android XML; validate the 14-app registry, version/ABI metadata and launcher references.
- Keep untested native/device behavior explicitly identified; unit tests do not establish projection, Gecko, codec, call or alarm behavior on hardware.
- Report code changes, checks actually run, failures/blockers and remaining work. Do not claim measured CPU/battery/FPS improvements without profiling.

## Implementation record

Implementation and no-build verification results will be recorded here as work completes.

### Refinement in progress — December 2026

- Follow-up workflow pass: Calculator and Password Manager narrow root-level subscriptions; Notes and Files parallelize independent startup work; Phone subscribes to call events before permission dialogs; Calendar avoids notifying after disposal during a storage retry; PDF no longer waits for a refresh-rate request before opening; Weather uses a lifecycle observer instead of replacing Flutter's global brightness callback; Game Center can clear empty-result filters; Player gives a clearer startup retry; Clock improves navigation semantics and narrow-width handling; Gallery's high-contrast and zero-blur surfaces avoid unnecessary filters; Island labels granted permissions as manageable. Shared primary buttons visually distinguish disabled actions.
- Host tests passed for all 12 active Flutter apps and the shared UI package. These changes do not constitute a complete per-screen review, performance measurement or native-device certification. Desktop retains its Fedora presentation work from the preceding pass and has not been built or device-tested during this pass.
- Regenerated the 13 registry-driven icon families with richer gradients and accent strokes, retained the native Island artwork with a brighter background, and inset adaptive foregrounds. Added a circular safe-zone geometry check for the 13 generated marks; launcher/device appearance and Island's independently authored geometry still need visual validation.
- Weather's current-conditions widget has a reorganized layout and an explicit per-widget edit action. Other forecast widgets retain their existing editable preferences and layouts; a full redesign of all widget types is not complete.
- Gallery displays a fresh library before the album enumeration finishes, reuses equivalent Android native thumbnail cache keys across quality settings, and clears previously displayed media when access is revoked. Host tests cover early rendering and cache behavior; no device profiling has been done.
- This is a partial suite pass, not a complete review or functional/UI improvement of every app. No APKs were rebuilt.

### Current refinement — November 29, 2026

| Area | Implemented in source |
| --- | --- |
| Release | 14 active apps, unchanged numeric IDs, registry-driven excluded-artifact notices, and a 14-app icon preview. |
| Weather | Cache-first forecasts with freshness, coalesced requests, lazy forecast cards, and foreground-only refresh timer. Responsive widget rendering and live configuration previews share the launcher layout; settings include city, units, palette, opacity, clock format and available metrics. One network job refreshes the cities used by installed forecast widgets. |
| Phone | Separate call task with notifications and actions tied to Telecom state and call identity, stale-action checks, missed-call cards, a phone-account chooser, and Telecom-owned routing. |
| Desktop | Searchable Start panel, persistent pins, centered taskbar, and workspace half/quarter snap controls usable from the phone touchpad. |
| Files | Bounded, cancellable folder reads, streaming search, buffered FTP replies, cancel/reconnect, staged transfers and local collision handling. FTPS certificate verification and private data-channel protection remain required. |
| PDF | Visible page work is queued ahead of previews; queued previews are bounded and revision-aware. Split exports multiple PDFs, imports retain page resources, and file saves no longer delete the previous output before a replacement succeeds. |
| Gallery | Square grid previews, aspect-preserving viewer decode, and Android 11+ Trash/restore for indexed media. |
| Password Manager | Android sensitive clipboard metadata and ownership checks, lifecycle guards, and verified backup recovery before further writes. Existing vault formats are retained. |
| Game Center, Calendar, Clock, Calculator | Offscreen games pause; Calendar startup has an empty-install regression; Clock's next alarm follows weekday and wall-clock rules; Calculator records the displayed percent result in history and repairs unfinished operator replacement. |

Verification: 123 Flutter tests across all 12 active Flutter apps, nine PowerShell release regressions, four Python branding/icon tests, and registry, manifest and icon checks passed. Build, collection and manifest scripts ran in validation-only mode. Syntax checks covered 52 Kotlin sources, including Island, and the Fedora core passed frontend checking against Android 14 without code generation. No app builds or installs were run. Device verification remains pending for launcher widgets, multi-call/audio/lock screens, USB and wireless handoff, MediaStore trash, PDF interoperability, alarms, and Island overlays. Weather power and thermal changes were not measured.

Fedora source integration uses pinned standalone PRoot/loader/`pr-cli` executables without importing the upstream Android Gradle modules. It adds app-private installation, shell commands, DNF updates, an Openbox/xterm desktop over private Unix-socket RFB, and stopped-environment backup/restore. The official Fedora 44 ARM64 OCI manifest, config and layer matched their pinned digests. Native packaging is opt-in; no runtime-enabled APK or Android device was used, so the preview is not release-verified. See [`Colibry Desktop/FEDORA.md`](Colibry%20Desktop/FEDORA.md).

### Historical source implementation — October 21, 2026

This record describes the implemented source changes, not completion of every roadmap feature or certification of native behavior. Historical scope decisions below are superseded by the current scope above.

| Area | Implemented |
| --- | --- |
| Shared/UI | Repaint-only lifecycle-aware ambient background adopted by nine local app wrappers and the shared shell; static/reduced-motion suspension; separated paint boundaries; lower glass blur and an explicit shared zero-blur path; capped entrance delays; theme palette caching/high-contrast resolution; licensed bundled Outfit weights |
| Audio | Removed unused Android FFI playback startup; debounced/serialized preferences; metering suspension/in-flight guard; native variable-band bounds, FFT mapping and milliHz conversion; on-demand Visualizer permission/lifetime |
| Browser | Actual private Gecko sessions and private-tab persistence exclusion; debounced durable tab state; two bounded warm tab views with native activity gating; queued initial navigation/attachment; link restriction bridge; site/Android permission prompts; native find; basic JavaScript/tracking/desktop/UA settings; real history/cookie/cache clearing; last-tab/start-page/history-result fixes |
| Calculator | Tiny/large results retain scientific notation and can be reused without rounding to zero |
| Calendar | Recurring reminder windows start with future fire times; date-cache retention bounded to 186 days |
| Clock | Independent countdown deadlines and fractional pause/resume retention |
| Converter | Native cancellation on download timeout; history-write queue recovers after failures |
| Files | Archive extraction moved to a worker isolate with existing containment/size protections; bounded total cached metadata; disposed-operation invalidation |
| Gallery | Favorite/album/paged-filter invalidation; album picker gesture repair; current-page/foreground video gating |
| Game Center | Simon rapid-tap and delayed-sequence races repaired; lifecycle replay; hidden/detached lifecycle states pause games |
| Keyboard | Foreground-only clipboard polling, stale-read invalidation, all-pinned storage cap, payload limit; native grapheme-aware deletion |
| Messages | Native stable message IDs, a hard inbox cursor limit and cached filtered conversation lists |
| Notes | New independent duplicate IDs/deep copies; one-shot reminders no longer schedule the same notification 24 times |
| Password Manager | Background auto-lock deadline timer plus resume-time enforcement |
| Phone | No process kill on icon changes; call duration preserved across hold; sensors released after the last call; DTMF tones have a real duration |
| Player | Immediate bootstrap shell and parallel independent startup work; owned teardown/serialized native shutdown; stale cover loads cannot repopulate cache; correct parent-folder paths |
| PDF | Stable native-reader slot, Android create-document save destination, dirty-close protection and revisioned previews; bounded operation undo/redo; text-based highlights/search geometry, selectable extracted text, ink/signature annotations, AcroForm filling, comment review/removal, page movement, merge/extract and form flattening; asynchronous native disposal and nonblocking gesture updates |
| Weather | GLBs off by default on fresh installs; scroll/viewport, route, lifecycle and ticker visibility gates; stable loading/ready subtree; successful validation metadata cache; corrected AQI host and active-city card binding; model setting separated from painted rain/wiper effects |
| Colibry Desktop | Service-owned capture and desktop sessions, consent-aware foreground startup, same-virtual-display pause/resume, disconnect/revocation cleanup; independent native desktop with launcher/taskbar/clock, bounded windows, browser and scratchpad; phone pointer/drag/scroll/text controls; capture-quality preferences and capability explanations. Linux userland remains planned. See `Colibry Desktop/DESKTOP.md`. |
| Icons | Canonical source plus deterministic adaptive/round/legacy/monochrome derivatives for all 18 apps; preview gallery in `branding/index.html`; Phone presets preserved |
| Tooling | All-18 registry and version/ABI alignment for Audio/Browser; strict shared selection parsing; native output discovery; non-mutating `-ValidateOnly` branches; explicit debug-signing opt-in; `check_suite.ps1` and icon/check entry points |

### Verification performed

- All **17 Flutter apps and `zenith_ui`** passed `flutter analyze --no-pub --no-fatal-infos`: no analyzer errors or warnings; informational style/deprecation lints remain.
- All 17 Flutter app test suites plus shared-package tests passed: **137 tests total**, including the new lifecycle, persistence, identity, timing, clipboard, Browser attachment and PDF-controller regressions. Calendar/native-plugin fallback messages in host tests are expected; these tests do not prove Android delivery/rendering.
- Registry validation and Android manifest policy audit passed for **18 apps**.
- Canonical icon derivative checks passed for **18 apps**.
- PowerShell regression suite passed **5 tests**, including maintained-script parsing, names with spaces, deduplication and invalid-selection rejection.
- Build/collect/manifest scripts were exercised **only with `-ValidateOnly`**. Those branches returned before toolchain execution, signing preparation or artifact publication.
- **61 Kotlin source files** passed a tree-sitter syntax parse. This is not Kotlin type checking, native compilation or on-device verification.
- No Flutter/Gradle app builds, APK/AAB generation, installs or device data operations were performed. Offline dependency resolution was used for Audio/Browser's new shared-package dependency; no dependency upgrades were requested.
- One long aggregate check hit the terminal timeout after Messages analysis; the remaining selected targets were resumed separately and passed. Failed regression runs during development were corrected before recording the passing results above.

### Remaining roadmap / platform verification

- Physical-device validation and profiling remain necessary for resource measurements and all Android engines/services: Gecko permissions and site behavior, PDF geometry/forms/save interoperability, video/audio/calls/alarms, and Colibry Desktop projection/external-display behavior. No measured CPU, battery, memory, startup or frame-rate gains are claimed.
- Browser still needs broader external-protocol coverage and an audit/removal of dormant legacy preferences. The visible engine controls are intentionally limited to settings currently applied; device testing is still needed for the native transfer and intent paths.
- PDF still needs virtualized continuous/dual-page reading, direct in-page selection handles, broader annotation editing/flattening and full edit-history coverage. Current text appending and form flattening are explicit undo-history boundaries. Text selection currently uses extracted text and maps highlights back to page glyphs; complex scripts, arbitrary text orientation and unusual PDFs need device/document fixtures.
- Broader database/paging migrations, native process-death timer/notification verification, SMS default-role/MMS completeness, Notes dictation refinements and other feature-expansion items in the per-app table remain subsequent work; passing host tests does not mean every application workflow has been exercised.
- Colibry Desktop does not provide universal Chromecast/Miracast transport, global input injection into third-party apps, OEM freeform/system desktop privileges, protected-content capture or application-level screen-audio streaming. These require supported device/system APIs or a separate sender/receiver integration. DeX/Huawei feature parity is therefore not claimed.

### Follow-up — October 27, 2026

- Files now has saved FTP and explicit-FTPS profiles, secure credential storage, remote listing/file operations and transfers. The vendored MIT `ftpconnect` 3.0.0 dependency removes unconditional certificate acceptance and validates the configured hostname during explicit TLS upgrade. Plain FTP remains labeled unencrypted. A local-server integration test covers listing, download, upload, rename, delete and directory operations.
- Browser now routes GeckoView external responses into a real download transfer, writes to app-scoped Downloads storage, reports progress/completion/failure, and supports cancellation from the download list. Private-download metadata remains memory-only; interrupted transfers are recovered on startup. Pop-up/new-window requests create restricted new tabs, and user-gesture `tel:`, `mailto:`, `sms:` and `geo:` links route to installed apps. Inert advanced settings were removed from the visible settings UI while their stored preference fields remain intact.
- Colibry Desktop's README was reconciled with the current implementation and now identifies the optional ARM64 PRoot runtime as unimplemented. No Fedora rootfs, PRoot launcher, or Linux-session UI is present yet.
- Latest checks: Browser and Files `flutter analyze --no-pub --no-fatal-infos` reported no issues; targeted Browser regression tests and Files FTP/location/file/widget tests passed; `check_suite.ps1 -Selection 'Files,Browser,Desktop' -SkipIcons` passed registry/manifest/source checks. Files host tests log expected archive-traversal and unavailable-device-path diagnostics while passing.
- No Flutter/Gradle app builds, installs or device tests were run. Native download streaming, Gecko callbacks, external intents, FTP FTPS handshakes and projection/workspace behavior still need Android device verification; source parsing is not native type checking.

### Follow-up — November 6, 2026

- Clock suspends its display and stopwatch UI tickers when the app is not resumed, refreshes the clock on resume, and accounts for elapsed stopwatch time while backgrounded. Countdown and alarm behavior is unchanged. Focused lifecycle and countdown tests passed, and Clock analysis found no issues.
- Notes keeps decoded attachment bytes in the mounted thumbnail instead of decoding on every editor rebuild, and requests a display-sized image decode. Invalid thumbnails show a fallback; speech callbacks guard against disposed editor state. Notes targeted widget/tests and targeted Dart analysis passed; the full `flutter analyze` command timed out, so a full-app analysis pass remains outstanding.
- Island avoids rebuilding its overlay when a progress notification repeatedly posts identical displayed content and actions. This source change has not been built or device-tested.
- This is an incremental optimization pass, not a new complete audit or measured performance certification for every app. Converter remains excluded from source changes. All-app device profiling and uncompleted roadmap items remain open.

### Historical scope — November 7, 2026

- Browser and Messages are excluded from source and design changes; Converter and Island are included. No app or Gradle builds or installs.
- Prioritize Phone call reliability and a distinct call task, Converter correctness, shared glass design and cohesive One UI-inspired icon styling, then feature and performance work across the remaining apps.
- Keep Desktop's external-display limitations explicit: USB video requires compatible hardware, wireless display requires a supported connection/receiver, and Bluetooth alone is not an external-display video transport. Gboard, Samsung/Huawei Notes, One UI and iOS Island are inspirations, not guarantees of proprietary platform parity.
- Each change requires focused host tests or static checks where possible. Telecom, codecs, external displays, input methods, and visual performance require later device verification; no claim of perfect behavior or measured speedup without it.

#### First implementation pass

- Phone's call activity has a distinct task affinity from the dialer, and the call-notification chronometer uses the elapsed-realtime clock. Deferred call notifications now check the originating call is still current and use its current ringing state. Native call/task behavior remains unbuilt and untested on Android devices.
- Converter cancels superseded metadata requests and prevents stale responses from mutating the newer selection. It validates YouTube URL schemes/user-info and refuses non-YouTube media paths; its README now describes its real audio-conversion purpose. Format support still depends on device codecs and native tooling; actual media conversion needs device testing.
- Gallery reuses storage-stat futures until the library changes and displays proportional storage segments. Notes dictation replaces interim recognition hypotheses rather than appending each partial result.
- The icon generator now produces consistent colored, rounded-mark One UI-inspired assets for the 16 in-scope registered apps; Browser and Messages retain their existing assets, and Phone's selectable aliases are preserved. Island has a matching standalone adaptive icon with a monochrome variant.
- Desktop explains that Bluetooth is input-only and handles devices with no Cast or display settings activity; the wired/wireless transport limitations described above remain.
- Verification: Converter focused tests and Flutter analysis passed; Notes dictation/thumbnail tests and targeted Dart analysis passed; Gallery focused tests passed and analysis had informational lints only; Phone Flutter smoke test and analysis passed with informational lints only. Registry, Android manifest policy and icon derivative checks passed. These are host/source checks, not native compilation or device verification.
- This pass does not complete the requested redesign or feature work for every app. Further work remains on Phone multi-call/recovery, Converter native conversion, Keyboard, PDF, Password Manager, Files, Clock, Island, Desktop and the rest of the in-scope suite; performance still requires profiling.

#### Second implementation pass

- Files' vendored FTPS client now refuses to authenticate when `PBSZ 0` or `PROT P` is rejected. Command-level tests cover acceptance and rejection; full certificate-handshake and Android device coverage remain outstanding.
- Password Manager invalidates in-flight unlock/setup operations when the app leaves the foreground, when a lock or delete is requested, or when the controller is disposed. A host regression verifies that a delayed decrypt cannot unlock a backgrounded vault.
- PDF now treats a reader disappearing during a save or edit as a failure rather than falsely reporting a successful write or incrementing its dirty revision. Host tests cover cancelled edits and saves; device/document interoperability remains unverified.
- Keyboard's Flutter preview deletes selected text or an entire Unicode grapheme, including joined emoji and combining sequences. The Android IME is a separate implementation and still needs device testing. The existing cached `characters` dependency was made direct using offline dependency resolution, without an upgrade.
- Focused tests for Files FTP/FTPS, Password Manager crypto/lifecycle, PDF controller/navigation/storage, and Keyboard editing/prediction/clipboard passed. Files and Keyboard Flutter analysis found no issues; PDF and Password Manager analysis completed with informational lints. No app builds or device tests were performed.

#### Weather visibility follow-up

- Fresh installs keep GLB models off; existing user choices are preserved. At most one model viewer owns the renderer lease. Backgrounded, scrolled-out, offstage, clipped and covered-route models are intended to release their viewer and show a lightweight fallback.
- Resume now recalculates current visibility before restarting a model. Visibility also accounts for offstage and clipping ancestors, and checks already-scheduled frames without requesting a continuous frame loop. Interactive weather/planet rotation starts off and can be enabled by the user; the main moon model no longer spins automatically.
- Weather's targeted visibility, asset validation, data and API tests passed (15 tests); Flutter analysis reported informational lints only. These host tests do not instantiate and profile the real Android GPU/WebView renderer. Device testing with thermal, CPU, GPU, memory and battery measurements is required; avoiding overheating cannot be guaranteed from source changes alone.
- Colibry Desktop's Android workspace/capture remains independent of Linux. The optional ARM64 PRoot userland is not implemented; it is not required for the existing desktop or casting paths and is not a full Fedora/Debian OS replacement.

#### Desktop workspace pass — November 7, 2026

- Desktop windows now snap to the left or right workspace half when a finished drag releases near that edge, and double-tapping the window title bar toggles maximize/restore. Snap geometry is validated against workspace bounds and remembered as the window's restore frame; these paths need device verification because no Kotlin compiler or Gradle build was run.
- With a physical keyboard, `Alt+Tab`/`Ctrl+Tab` cycles workspace windows by consuming those key combinations in the presentation's key dispatch; plain Tab and unmodified typing are unchanged. Actual delivery of hardware-key input to the external display's presentation window depends on Android and the device.
- The web window's URL field reflects the loaded page after navigation, and back/forward/reload controls were added. The scratchpad debounces saves (600 ms) and also saves on window close and workspace release, removing the previous save-only-on-close possibility of data loss.
- Workspace resize and phone backspace were made robust: the resize handle clamps to on-screen bounds with correct drag deltas, and backspace deletes the selection or one extended grapheme via ICU break iteration.
- An opt-in Fedora-terminal bridge (`linux/FedoraTermux.kt`) requests a fixed `proot-distro login fedora` command through a separately installed Termux with its `RUN_COMMAND` permission, `queries` package entry, setup-command copy buttons and permission shortcuts on the phone UI. Fedora, PRoot and Termux are not bundled; the request only reaches a configured Termux, cannot verify installation or success, and opens a Termux terminal, not Zenith-hosted Linux windows. See `FEDORA.md`; the launch path and permission handling are unverified without devices.
- Verification: manifest XML parsed; no native compilation or app builds (policy, and no `kotlinc` is installed). Desktop changes remain device-verification pending, including Termux service acceptance and external-display input behavior.

#### Desktop direction correction

- The user explicitly rejected reliance on a separate terminal app. The Termux bridge, permission, package query and setup controls have been removed. Historical references above describe superseded work, not current functionality.
- An app-owned Fedora runtime and graphical application integration are not yet implemented; `Colibry Desktop/FEDORA.md` records the necessary components and verification boundaries. Android workspace and external-display restrictions remain.
- Corrected touchpad drag state after clicks/session stop and account for the workspace's screen offset when snapping windows. These native changes require device verification.

#### Release registry follow-up

- Browser and Messages are excluded from the build registry without removing their source or previous artifacts. The registry is numbered continuously from 1 (Island is 14, Watch is 15). Native project discovery, manifest auditing, release signing, ABI output paths and Island's Gradle split/version configuration were updated for its root-level project layout.
- Collection warns about any old excluded APKs still in the root dist directory rather than deleting user artifacts. Validation-only mode and PowerShell host tests do not compile Android apps or verify produced APKs; a real build and device testing remain necessary.

#### Desktop compilation follow-up

- The user subsequently authorized compilation and builds. Desktop's `:app:compileDebugKotlin` exposed an incorrect static call to `ActivityManager.isActivityStartAllowedOnDisplay`; the call now uses the system service. Kotlin compilation and `:app:assembleDebug` passed. No Android installation or device test was performed.
- Desktop's existing minimum is Android 14/API 34. This is not a validated minimum for the unimplemented Fedora runtime. Public-app access to the Android virtualization framework is restricted; software emulation and PRoot are possible routes requiring further native integration and testing, not completed features.

#### Desktop projection follow-up

- Capture keeps the chosen display ID across the Android consent picker and reports picker launch failures. It retains captured-content size updates that arrive before the output surface, starts from phone window dimensions rather than external-display dimensions, and centers the output at the content aspect ratio. Stale surface callbacks from a dismissed presentation no longer attach to a later session; an initially paused session does not attach its capture surface.
- This revision has not been compiled or tested on USB/wireless devices. Miracast and USB video support remain device-controlled; a Chromecast sender/receiver is not implemented. Fedora integration remains unimplemented.

#### Island privacy and media follow-up

- An update to a currently shown notification that becomes secret or a group summary now hides the existing overlay immediately. Media sessions that advertise only a play/pause toggle now receive a toggle key event rather than an unsupported individual play or pause command; control is blocked when the device is locked.
- These native changes have not been compiled or verified on an Android device. The Island README now reflects its inclusion in the suite registry.

#### Calendar startup safety follow-up

- Event mutations now wait for the initial event load before reading or saving the list, preventing an edit during startup from overwriting events that were still loading. A regression exercises a delayed load containing an existing event and verifies that both it and the new event are persisted.
- Calendar's 24 event/storage tests passed and targeted Dart analysis found no issues. The host tests reported expected missing native notification/timezone plugins; real notification delivery remains unverified.

#### Calendar storage protection

- Failed or malformed event reads and newer, unsupported storage schemas now block editing and clearing rather than saving an empty or partial snapshot over existing data. A visible warning explains that saved data was preserved; failed writes are also surfaced.
- All 26 focused Calendar tests passed, including corrupt-data and future-schema regressions. Notification and timezone plugins are unavailable in host tests; Android behavior remains device-verification pending.

#### Icon, Island and Desktop refinement

- The in-scope icon generator now produces accent gradients and mark shadows while retaining monochrome adaptive icons. Island's standalone icon received a matching gradient; Browser and Messages remain excluded and Phone's alternate aliases remain untouched.
- Island adds media-only filtering, an option to hide notification details (not titles), a 4–20 second timeout and a scrollable settings screen. Android overlay and notification access are still required.
- Desktop-owned windows raise on touch. After an Android app launch is accepted, the desktop presentation yields and can be restored using the phone's Return to Desktop button. Android still controls third-party activity placement and does not provide universal DeX-style freeform windows or touchpad injection.
- Icon gradient tests, branding tests, registry and manifest/icon checks passed. Island and Desktop native changes have not been compiled or exercised on a device; external app visibility, overlays, and visual quality require real-device validation. Fedora support and deeper feature work across other apps remain incomplete.

#### PNG-inspired shared visual pass

- Existing app PNG artwork informed deeper violet glass surfaces and accent shading, with more app-specific calendar, calculator, gallery and notes marks. Original PNG source art, Phone aliases, and Browser/Messages assets are preserved; launcher derivatives remain generated from the icon definitions.
- The shared `GlassContainer` adds a subtle surface highlight, uses an opaque blur-free fallback for high-contrast accessibility, and treats `maxWidth` as a maximum rather than a forced width. This affects screens using that shared widget, not every local glass implementation.
- Focused shared UI tests (16), icon gradient tests (2), targeted Dart analysis and generated icon checks passed. No app builds or device performance measurements were performed; further app-specific UI, animation and stability work remains.

#### Desktop and Island interaction pass

- Desktop tracks its active workspace window, highlights taskbar state, lets a task button minimize/restore the selected window, and adds Show desktop. Window cycling uses tracked activation; the launcher retains separate launcher activities instead of discarding all but one per package and reuses tile views. External apps remain Android tasks, not Linux or embedded freeform windows.
- Island uses a compact black pill, a platform-animation-aware expand/collapse transition and a minimum touch area. Notifications are ignored while the screen is non-interactive, malformed notification content is guarded, and unavailable system-settings activities do not crash the settings screen.
- These native changes have not been built or device-tested. Fedora PRoot installation and graphical application integration remain unimplemented, and actual external-display behavior, overlays and animations require device verification.

#### Colibry branding

- Renamed the included suite's visible branding to Colibry while retaining historical package IDs, source directories, preference keys, channel identifiers and existing output/storage paths. Launcher labels use short app names; Browser and Messages remain excluded.
- Release artifact filenames now use the `Colibry-` prefix; old `Zenith-` artifacts are not deleted or treated as current. Build and collection still use the existing registry numbers and directories.
- Launcher-label/registry tests and release-script tests passed. Further full-app and Android device verification is needed for visual fit and native labels. Fedora remains unimplemented.

#### Island live-activity rehaul

- Replaced the notification-only overlay with a reusable `IslandOverlayView`, typed preferences, and a service coordinator that handles a live queue, expanded actions, swipe navigation, and long-press settings. The compact pill expands in place; expanded media adds album art, a seek bar, and previous/play-pause/next controls.
- Added media-session callbacks and active-session discovery, notification progress/chronometer/large-icon/action parsing, call-category cards, charging broadcasts, a persistent idle clock with battery, and an optional persistent now-playing state. Notifications are filtered by app rules, ongoing/low-priority settings, group summaries, secret visibility, and media-only mode.
- Added four themes, seven accents, width/offset/corner-radius/animation controls, queue length, display duration, haptics, blocklist/allowlist app rules populated from recently seen notifications, a live in-app preview using the real overlay view, a Quick Settings tile, and boot-time listener rebind. Original keys (`enabled`, `media_only`, `show_content`, `duration_seconds`) and the package identity are preserved; new keys are additive.
- `:app:assembleDebug` and `:app:assembleRelease` pass with the shared Colibry signing identity. The release APK reports `com.zenith.island`, version `0.95.0`/`95`, label `Island`, and the expected certificate. `check_suite.ps1`, all 11 PowerShell release regressions, and all four Python branding/icon tests pass.
- Device verification remains pending for overlay placement and touch behavior, queue transitions, media-session controls, call cards, charging broadcasts, idle-clock updates, Quick Settings, boot rebind, lock/screen-off hiding, screenshot exclusion, and OEM restrictions.

#### Cutout, reader history and launcher refinement

- Weather keeps its GLBs enabled unless the user opted out. The viewport gate skips brief scroll passes and releases the renderer when the model leaves view.
- Gallery uses set-based favorite lookups and lazily filters the library; invalidating one thumbnail no longer prevents other in-flight thumbnails from being cached. Desktop coalesces display updates and retains the capture target across activity recreation.
- Island can align its glass pill with Android's reported top cutout, including off-center cutouts. Added a queue button and explicit notification app shortcuts. Dismissal hides the Island card and leaves the original Android notification available.
- PDF uses Android's document picker to obtain durable access where supported and remembers the last page for recent PDFs. Phone no longer exposes games; Game Center adds saved favorites and an Unplayed filter. Notes searches tasks and attachment names. Vault health checks reuse aggregate results across rebuilds.
- Regenerated the active 14-app launcher art with colored glass depth and specular highlights. The release script no longer stops Gradle between apps and validates new APKs before replacing per-app release copies.
- Seven affected Flutter test suites, the 14-app registry/manifest/icon checks, 11 PowerShell release tests and four Python branding tests passed. Island's release APK metadata and signing certificate were verified. Android behavior, including cutout alignment and PDF provider grants, remains unverified on hardware.

#### Stability and signing follow-up

- PDF prevents overlapping document loads and duplicate unsaved-edit prompts; a failed reading-position write no longer interferes with navigation. Weather ignores callbacks from retired 3D viewers and bounds its readiness polling. Island binds callbacks to the active media controller so a previous session cannot dismiss the current one.
- Release build, collection and manifest checks now require the configured Colibry certificate in production. The manifest records the minimum SDK from each APK. The currently collected 14 ARM64 APKs passed the certificate check, and a debug-signed APK was correctly rejected.
- The APKs declare Android 7.0 for Phone, Player and Game Center; Android 8.0 for the other apps except Desktop; and Android 14 for Desktop. These are install requirements from the manifests, not claims of device testing.
