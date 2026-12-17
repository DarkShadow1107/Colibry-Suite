# Colibry Suite Release Workflow

`apps.json` is the authoritative registry for the 19 included apps, the
`0.95.0+95` suite version, and the expected split APK ABIs. Audio and Converter
are deprecated. Selection numbers are continuous from 1 to 19. Center is a
[plan](Colibry%20Center/PLAN.md) and has no build or release artifacts.

## Toolchain

- Flutter 3.38.5
- Dart 3.10.4
- Android SDK build-tools with `aapt` and `apksigner`
- Java 17 or newer

The root `.fvmrc` pins the Flutter release used by the shared package and
release checks. `validate_apps.ps1` checks registry shape, unique app entries,
app folders, and Flutter or native Gradle versions before either
release script proceeds.

## Build and collect

```powershell
./validate_apps.ps1
./build_all.ps1
# build_all.ps1 automatically collects the selected ARM64 outputs.
# To collect already-built, validated artifacts separately:
./collect_arm64.ps1
# To collect every split ABI in the same run:
./build_all.ps1 -CollectAbis armeabi-v7a,arm64-v8a,x86_64
./collect_arm64.ps1 -Abis armeabi-v7a,arm64-v8a,x86_64
```

`build_all.ps1` removes prior per-app release APKs before building, passes the
registry version to Flutter, requires the exact ABI set, validates APK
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
./build_all.ps1 -Selection Desktop -FedoraRuntimeCheckout C:\path\to\colibry-pr-pinned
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
| Android 8.0 (API 26) | Calendar, Calculator, Clock, Files, Gallery, Notes, PDF, Weather, Password Manager, Island |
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
