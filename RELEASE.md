# Colibry Suite Release Workflow

**`build_all.ps1` publishes by default** to the public
[Colibry-Suite releases](https://github.com/DarkShadow1107/Colibry-Suite/releases).
`apps.json` lists apps 1–24, including Center at 20, Center WearOS at 21, Agent at 22, Dots at 23 and Coder at 24. Audio and Converter are deprecated.

Coder `0.1.0+1`, Android Center `0.98.0+102` and Browser `0.98.0+105` use
selection `16,20,24`. Sign Coder and Browser with the same certificate to
enable the private GeckoView preview. Also check standalone operation with
Browser absent and under **Settings → Preview → System WebView**.
Coder produces `Colibry-Coder-arm64-v8a.apk` only. Python 3.9+ (`python` or
`CODER_PYTHON`) is required. Gradle stages verified compiler assets from the
[pinned sources](Colibry%20Coder/tools/packs.lock). Allow space for the tool
archives and extracted assets. See the [Coder guide](Colibry%20Coder/README.md)
for cache locations, offline operation, licensing and device checks before
publication. The release checker rejects unexpected permissions or missing
compiler payloads. Include Android Center for first discovery.

Dots `0.3.0+3` and Android Center `0.98.0+102` can be built together with
`./build_all.ps1 -Selection '20,23' -LocalOnly`. The phone catalog uses
`Colibry-Dots-arm64-v8a.apk`. Include the updated Android Center with the
first Dots publication after the [passenger safety checks](Colibry%20Dots/PLAN.md)
and foreground service policy review. The Wear OS library stays unchanged.

Browser `0.98.0+105` and Agent `0.73.0+82` require matching signing certificates for Ask Agent and open-tab reading. Page chat requires Omni. The Browser IPC minimum remains Agent build 81.
Watch `0.96.1+101` uses the same version for the companion, receiver and face APKs.
Agent produces only `Colibry-Agent-arm64-v8a.apk`.
Phone is at `0.96.3+103` and produces `Colibry-Phone-arm64-v8a.apk`.
Agent's native runtime needs NDK `28.2.13676358` and CMake `3.22.1`. CMake retrieves
the pinned llama.cpp, WebRTC VAD, KleidiAI and Khronos OpenCL header sources and verifies their hashes. Python 3 is required to embed OpenCL kernels. Release checks
require `libagent.so` and reject bundled model or projector files. Publish
Center with Agent for first-time discovery in the bundled phone catalog.

## Publishing a beta

1. Review the initial `releases/0.95.0+95.md` in each app. For subsequent releases,
   add a Markdown file in each changed app, for example
   `Colibry Keyboard/releases/0.95.1+96.md`. Put the user-facing changes in the body.
   The highest **numeric build** wins. Every selected app must have a higher
   build than its last published build. Keep previous files. `suiteVersion` and
   project defaults do not select the release version.
2. Commit and push your source and notes to `main` before publishing. The release
   script uploads binaries and a catalog; it does not push source changes.
3. Use PowerShell 7.2+, Git Credential Manager signed in as the maintainer, or
   `GH_TOKEN` / `GITHUB_TOKEN` with repository Contents write access. Keep the
   Android release keystore, its properties and **`signing/catalog.pk8`**
   backed up privately. The catalog key is a separate RSA private key. Only its
   public half (`Colibry Center/android/app/src/main/assets/catalog-public.txt`)
   and the Android certificate fingerprint belong in Git.
4. Choose one command:

```powershell
./build_all.ps1 -Selection all -ValidateOnly   # offline preview
./build_all.ps1 -Selection all                 # first complete public beta
./build_all.ps1 -Selection '17,20'             # later Keyboard + Center beta
./build_all.ps1 -Selection 20 -LocalOnly       # signed local build only
```

The script checks publishing access, keys, and selected build numbers before
building. It passes the selected version to Flutter or native Gradle. Flutter
split APKs can add an ABI offset to Android's version code. The catalog records
both the source build number and the actual APK code; Center compares actual codes.

After **every selected app** builds and collection succeeds, `github_release.ps1`
creates a draft `beta-N` with combined Markdown notes. It uploads only verified
phone (`arm64-v8a`) and watch (`armeabi-v7a`) APKs from this run, including Watch's separate Wear OS companion when selected,
and `colibry-catalog.json`. It checks GitHub's SHA-256 digests before publishing
as a prerelease. If upload fails, inspect the draft on GitHub and remove the
incomplete draft before retrying. Do not publish it manually.

The catalog envelope holds a Base64 UTF-8 payload and an RSA/SHA-256 signature.
Partial releases reuse the verified entries for unchanged apps. Keep referenced
releases and assets available. Center discovers `beta-N` via the public releases
API (GitHub's `/latest` skips prereleases), validates the catalog and checks each
download against size, hash, package, version and pinned Android signer.
The signed `apps` list serves phones and tablets. `wearApps` serves watches,
including the companion that shares Watch's phone package ID. Sideload each
Center on its own device first. Successful installs remove the verified cache
file. Automatic checks use WorkManager and may be deferred by Android.

After changes to the registry or icons run `python branding/generate_icons.py`
to refresh both Centers' bundled offline libraries, then `./check_suite.ps1`.
Use `-LocalOnly` to skip GitHub. `-SkipFedoraRuntime` and `-AllowDebugSigning`
also disable publication.

## Recover a failed batch without rebuilding successful apps

Run `.\github_release.ps1` without arguments for the interactive menu. Select
`0` or `all` for the whole suite, or enter numbers or names such as `17,20`.
The menu shows APK timestamps and flags missing files. Check the suggested
start time against your original run. It uses the latest crash report when
its start matches the oldest selected APK's day, otherwise midnight on the
newest selected APK's day.

- **V** or **Enter** verifies the selection without uploading.
- **P** verifies and publishes one public beta.
- **T** changes the build start time.
- **A** exits.

The menu only appears on a standalone run without arguments. `build_all.ps1`
continues directly to publication after a successful signed build.

The collector retains successful APKs even if another app fails. A failed
batch publishes nothing. Rebuild only the failed selections with `-LocalOnly`,
then use the original batch's `Started:` timestamp from its crash report
in `logs/`. For example, if only Center failed:

```powershell
./build_all.ps1 -Selection 20 -LocalOnly
$start = '2026-12-17T02:35:27+02:00'   # replace with your original run's start
./github_release.ps1 -Selection all -Since $start
./github_release.ps1 -Selection all -Since $start -PublishExisting
```

The first `github_release.ps1` command verifies the selected files without
uploading. The second repeats the checks and publishes one beta. Use the same
selection for both commands. The root and per-app release APKs must match, be
from the specified run or later, and pass package, device, signing and version
checks. Watch's companion comes from `Colibry Watch/dist/`. A selection
containing any missing or invalid app fails before draft creation. If some
apps were already released, select only the remaining apps instead of `all`.

## Toolchain

- Flutter 3.38.5
- Dart 3.10.4
- Android SDK build-tools with `aapt`, `apksigner` and `dexdump` (Center WearOS startup check)
- Java 17 or newer

The root `.fvmrc` pins the Flutter release used by the shared package and
release checks. `validate_apps.ps1` checks registry shape, unique app entries,
app folders, and Flutter or native Gradle versions before either
release script proceeds.

## Build and collect

```powershell
./validate_apps.ps1
./build_all.ps1 -LocalOnly
# Automatic collection uses ARM64 for phones and ARMv7 for watches.
# To collect already-built, validated artifacts separately:
./collect_arm64.ps1
# To collect every split ABI in the same run:
./build_all.ps1 -LocalOnly -CollectAbis armeabi-v7a,arm64-v8a,x86_64
./collect_arm64.ps1 -Abis armeabi-v7a,arm64-v8a,x86_64
```

`build_all.ps1` removes prior per-app release APKs before building, passes the
individual release versions to Flutter or Gradle, requires the exact local ABI set, validates APK
versionName/versionCode with `aapt`, and verifies signatures with `apksigner`.
`collect_arm64.ps1` rejects missing/stale/invalid source APKs and reports which
apps failed. It preserves an existing destination when its source fails
validation; that existing APK may be from an older run and must not be treated
as current. `build_all.ps1` passes its selected app set to the collector so a
partial build does not falsely require unselected apps.
New artifacts use `Colibry-<app>-<abi>.apk`; existing `Zenith-*.apk` files
are left untouched and are not collected as current artifacts.
For a preview without building, run `./build_all.ps1 -ValidateOnly` or
`./collect_arm64.ps1 -ValidateOnly`. If excluded app APKs
remain in the root `dist/` from an older run, collection warns but does not
delete them. Do not distribute these stale files as part of the current suite.

Desktop builds package the pinned ARM64 PRoot, loader and `pr-cli` binaries
from the vendored `third_party/pr` runtime by default. To build from a
different verified checkout, pass its directory explicitly:

```powershell
./build_all.ps1 -LocalOnly -Selection Desktop -FedoraRuntimeCheckout C:\path\to\colibry-pr-pinned
# or set COLIBRY_PROOT_CHECKOUT in the environment
```

Use `-SkipFedoraRuntime` only for a diagnostic Desktop APK whose Fedora
preview will be unavailable. The build script validates the checkout license,
exact binary set and SHA-256 digests before Gradle runs. The resulting Desktop
APK still builds all three ABIs, but only the ARM64 APK can start Fedora. See
[`Colibry Desktop/FEDORA.md`](Colibry%20Desktop/FEDORA.md).

Native Gradle apps use a detected JDK 17 or newer. To choose a specific JDK,
set `$env:COLIBRY_JAVA_HOME` to its installation directory before building.
The build script also locates Android SDK platform 36 via `ANDROID_HOME`,
`ANDROID_SDK_ROOT`, or the standard Windows SDK directory and supplies it to
native Gradle for the duration of the build. An existing project
`local.properties` may override those environment settings.

The final build summary lists failed apps by name and reports APK collection
problems separately. The build validates newly produced APKs before replacing
the previous per-app copies. Only successfully built apps are passed to
collection.

## Android compatibility

| Minimum Android | Apps |
| --- | --- |
| Android 7.0 (API 24) | Phone, Player, Game Center |
| Android 8.0 (API 26) | Calendar, Calculator, Clock, Files, Gallery, Notes, PDF, Weather, Password Manager, Island, Center, Watch (phone), Health, Browser |
| Android 12 (API 31) | Agent, Dots, Coder |
| Android 14 (API 34) | Desktop |

Android 14 is the minimum for the complete suite. Island's camera-cutout
placement additionally needs Android 11 or later and a cutout reported by the
device. Desktop's Fedora runtime requires an ARM64 APK.

Neither script performs a full build during validation. The package-only
checks are:

```powershell
Push-Location packages/zenith_ui
flutter analyze
flutter test
Pop-Location
```

## Signing hook

Release signing credentials are local secrets and are not part of the source
repository. The release scripts automatically load the four signing values
from `signing/zenith-release.properties` or the `ZENITH_KEYSTORE_PATH`,
`ZENITH_KEYSTORE_PASSWORD`, `ZENITH_KEY_ALIAS`, and `ZENITH_KEY_PASSWORD`
environment variables. On this machine the locally created Colibry keystore
and properties file live in `signing/`.

The production release checks compare each APK's signing certificate with the
certificate exported from the configured keystore alias. The release manifest
also records the minimum Android SDK declared by each APK.

Keep secure backups of **both** the keystore and its password/configuration in
a separate location. The same key is required to update existing installations;
a replacement key cannot ordinarily update an app signed by the old key.
The scripts fail if release signing is not configured. `-AllowDebugSigning` is
only for local diagnostics and must not be used for release publication.

Do not commit keystores, passwords, signing properties, or certificate
material.
