# Colibry Center — product and implementation plan

**Status: beta source implemented, awaiting the first signed APK and device verification.**
This document records the original product roadmap. The active release workflow is
[RELEASE.md](../RELEASE.md): public `DarkShadow1107/Colibry-Suite`, ARM64 beta
prereleases, separate per-app versions, and a signed catalog per release. The
current client targets phones and tablets. Wear OS assets are linked via GitHub.

Center is the Android home for the Colibry Suite. From one screen, a user can find an app, install it from GitHub Releases, update it or open it. Center checks for its own updates through the same process.

| Decision | Plan |
| --- | --- |
| Project / Android label | Colibry Center / **Center** |
| Android application ID | `com.colibry.center` |
| Build menu | **20**; apps 1-19 keep their original order. |
| Platform | Android phones and tablets. Target Android 8.0+ (API 26), subject to dependency checks. |
| Interface | Flutter with the suite's `packages/zenith_ui` components and a small native Android integration for packages, installation and background work. |
| Distribution | One GitHub repository for the suite, with APKs and a signed catalog published as GitHub Release assets. |

## 1. What the user sees

**Home** opens immediately from local information. The header shows the last successful check, available update count and a **Check for updates** button. Put pending updates first, followed by installed apps and apps available to download. Search and filters make the full collection accessible without scrolling through every section.

Each row uses the official launcher artwork, short name, current version, available version when relevant and one primary action:

| State | Primary action | Other information |
| --- | --- | --- |
| Available | Download | Download size and minimum Android version |
| Downloading | Cancel | Progress, amount transferred and queue position |
| Verified | Install | Android will ask for confirmation |
| Installed and current | Open | Installed version |
| Update available | Update | Installed → available version; Open remains accessible |
| Incompatible | View requirements | Explain the Android, processor or device mismatch |
| Interrupted or failed | Retry | Show the specific problem and preserve the installed app |

**App details** show a short description, release notes, publication date, version, download size, device compatibility and a link to the original GitHub release. When the app is already installed, opening it must work offline. For Keyboard, offer input-method setup and settings. For Center itself, show About or Update instead of an Open button that launches itself.

**Updates** lists only installed apps with compatible newer versions. **Update all** queues the selected downloads and presents one Android installation prompt at a time. If Center is included, update it last so its restart cannot interrupt the other installs.

**Settings** includes automatic daily checks, notification preferences, Wi-Fi-only downloads, release channel, theme previews, last check result, download-cache cleanup and About Center. No GitHub login is required for public releases.

## 2. Shared design and themes

- Reuse the suite's typography, spacing, rounded glass surfaces, accent colors, icon family, buttons, sheets and motion settings. Use the existing theme definitions rather than copying color values.
- Offer **Midnight Aurora**, **Emerald Abyss**, **Solar Flare**, **Cyberpunk Neon** and **Nothing Phone**. Default to Midnight Aurora. Preview changes immediately and persist the choice across restarts. Respect the flat background of Nothing Phone.
- Use a compact list on phones and a list/detail layout on wider screens. Keep progress visible when navigating away from a download. Support large text, screen readers and reduced motion. Never rely on color alone for status.
- Bundle the approved app icons and short descriptions for offline browsing. The catalog supplies version and release information, not arbitrary UI or executable content.

## 3. Catalog coverage and device handling

Start with the 19 active entries in the suite's `apps.json`: Calendar, Calculator, Clock, Files, Gallery, Notes, Player, PDF, Weather, Phone, Game Center, Password Manager, Desktop, Island, Watch, Browser, Keyboard, Files for Wear OS and Health. Include Center itself once it ships. Exclude deleted and deprecated projects.

- Use the exact Android package ID and device target as identity. Names, build numbers and filenames are presentation or release details. Query only the known suite packages through Android package visibility declarations.
- Show Watch's phone companion separately from its watch component, even where they share an Android ID. Distinguish phone Files from Files for Wear OS. A phone cannot directly open or install a watch-only APK on a paired watch. Show **Get on watch** with the correct release and setup instructions. A watch-side installer or companion transfer is a later milestone.
- Match minimum Android version, device type and supported ABIs in device preference order. The suite currently produces `arm64-v8a`, `armeabi-v7a` and `x86_64` APKs. Download one compatible standalone APK per app. Do not assume every app supports every device.
- Read installed versions from Android on launch, on resume after installation and when packages change. Compare numeric `versionCode` values per package, not version labels or the suite version. Never offer a downgrade. Older Zenith IDs are separate installations; explain migration and let the user preserve their old data.

## 4. GitHub repository and release design

**Recommendation: one suite repository.** The current apps already share UI, branding, build numbering, release checks and signing infrastructure. Keep the existing app folders and shared packages together. Store APK binaries in GitHub Releases, outside Git history.

1. **Publish versioned releases.** Start with one release per suite version. Upload signed, validated APKs, release notes and the catalog. For an app-only fix, publish a new tagged release containing just the changed APKs and a complete refreshed catalog pointing to earlier assets for unchanged apps. Retain all referenced releases.
2. **Use a single discovery point per channel.** For stable releases, use GitHub's latest-release download URL for a fixed asset name such as `colibry-catalog.json`. GitHub's latest endpoint excludes prereleases. Give beta its own explicit feed, for example a dedicated `beta-catalog` release pointing to versioned beta assets. Never mix beta and stable silently. The current suite is Beta; make this clear on first launch if stable is not yet available.
3. **Build the catalog from audited artifacts.** Reuse `apps.json` and the metadata verified by `release_manifest.ps1`. The current audit expects every app and ABI at one suite version. App-only releases will need a per-app audit and independent version tracking before they are enabled. Do not publish the existing local manifest blindly.
4. **Describe every downloadable variant.** Include catalog schema, channel, revision, publication time, package ID, device target, short name, version name, numeric version code, minimum SDK, ABI, asset size, SHA-256, expected signing identity, exact release tag, asset URL and release notes. Use GitHub's actual published asset names and URLs, including any filename normalization.
5. **Publish safely.** Prepare a draft, verify package identities, signatures, hashes, sizes and asset availability, then expose the completed release and catalog. Sign the catalog with a dedicated offline key and distribute the signature in the same file. Pin the verification key and trusted app signing certificates in Center. Keep private keys, credentials and local signing properties out of Git and release assets.

**Example:** if only Keyboard changes, Center reads the refreshed catalog once, compares its Keyboard entry with the installed version, and offers only Keyboard. A user with the latest Keyboard downloads nothing. The other apps still link to their prior verified APKs.

If individual projects eventually need separate maintainers or private source, keep the same central catalog and point entries to approved per-app GitHub releases. If the suite source is private, use a public distribution repository for public APKs and the catalog. Never embed a private GitHub access token in Center.

## 5. Manual and automatic update checks

- **Manual:** Check for updates runs immediately, even when automatic checks are disabled. Repeated taps join the current check. Show checking, up to date, updates found or a clear retryable error.
- **Automatic:** Offer a single **Check every 24 hours** switch. Use one persistent Android WorkManager periodic job with a network requirement. Enabling it schedules the job; disabling it cancels future runs. Android may defer execution while offline, in Doze or under battery restrictions. This is a daily interval, not an exact alarm.
- **Shared behavior:** Fetch one small catalog for the selected channel, validate it, then compare versions locally. Cache the last verified catalog and use conditional requests where supported. Track last attempt and last successful check separately. Avoid duplicate work when a manual check and scheduled job overlap.
- **Notifications:** If allowed, send one summary for newly available versions, including Center. Tapping it opens Updates. Do not repeat the same notice every day. Automatic checks discover updates; downloads and installations start only when the user chooses them.
- **Failure handling:** Preserve the previous verified catalog when offline, rate-limited or presented with an invalid response. Mark cached results with their age. Respect GitHub retry guidance and back off on temporary errors. A failed check must never report “up to date.”

## 6. Download, install and self-update

1. **Bootstrap:** Publish a clearly identified Center APK on the GitHub Releases page with first-install instructions and checksums. Users install Center once from GitHub. All later Center updates appear inside Center.
2. **Download:** Check free space and network preferences. Stream the chosen asset to private temporary storage, show progress, allow cancellation and resume only when the server confirms the asset is unchanged. Follow GitHub's HTTPS release-asset redirects safely.
3. **Verify:** Before installation, verify size and SHA-256, APK signature and trusted signer, package ID, version code and device compatibility. Recheck the installed version in case another installer updated the app meanwhile. Reject and remove a mismatched file without touching the existing installation.
4. **Install:** Use Android's system package installer. Explain and request permission to install from Center only when needed. Handle denied permission, cancellation, insufficient space, mismatched signatures and interrupted installs. Never silently uninstall an app to resolve a conflict.
5. **Finish:** Confirm the resulting installed version through Android, refresh the row, clean temporary files and offer Open. Persist queue state so an interruption can be reconciled on the next launch.
6. **Update Center:** Use the same checks and Android confirmation for `com.colibry.center`. Save pending work before handing off to Android. On the next launch, confirm the updated version, restore preferences and reconcile any unfinished work. Keep the official release page available as a recovery path.

## 7. Delivery milestones and acceptance criteria

| Milestone | Ready when |
| --- | --- |
| 1. Release contract | Repository, channels, trusted signing identities and catalog format are agreed. A sample catalog resolves every supported variant and rejects invalid assets. |
| 2. Catalog and design | All five themes work. Installed apps open offline. Search, device filtering, version states and setup shortcuts work on phones and tablets. |
| 3. Manual updates | A manual check detects a single-app update, selects the right APK, verifies it and completes a user-confirmed install. Equal and newer local versions are left alone. |
| 4. Daily checks | One 24-hour job survives reboot, respects the toggle and network conditions, avoids duplicate notices and recovers after offline or rate-limited checks. |
| 5. Center self-update | An older signed Center updates itself from GitHub, retains settings and resumes cleanly. Cancellation, wrong signer, corrupted APK and process termination are tested. |
| 6. Release readiness | Test each supported ABI, older and current Android versions, phone/watch separation, denied permissions, low storage and concurrent package changes. Register Center as app 20 and publish the verified bootstrap release. |

**Future work:** dedicated Wear OS client, stable channel, interrupted queue restoration, and tablet split view.
