# Build Instructions - Zenith Audio

This document describes how to compile and package **Zenith Audio** for both Android and Windows platforms.

---

## 1. Prerequisites

Ensure you have the following installed on your machine:
- **Flutter SDK** (configured in your `%PATH%`)
- **CMake** (for Windows native builds)
- **Visual Studio 2022** with the "Desktop development with C++" workload
- **Android NDK** (configured in your Android SDK manager)
- **Inno Setup 6** (for building the Windows Installer package)

---

## 2. Android Build

To compile the Android App:

1. **Install dependencies**:
   ```bash
   flutter pub get
   ```

2. **Build Release APKs**:
   Run the following command to generate optimized APKs split by target CPU architecture (reducing download size):
   ```bash
   flutter build apk --split-per-abi
   ```
   Alternatively, to build a single fat APK containing all architectures:
   ```bash
   flutter build apk
   ```

3. **Output Artifacts**:
   The output APKs are located at:
   - `build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk`
   - `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
   - `build/app/outputs/flutter-apk/app-x86_64-release.apk`

---

## 3. Windows Build & Packaging

Windows packaging outputs two distribution formats: a standalone **Portable ZIP** package and a single-file **Setup Installer**.

### Step 1: Compile the Release Build
Generate build files and compile the C++ DSP engine and Flutter runner:
```powershell
# 1. Generate MSVC build files
cmake -S windows -B build/windows -G "Visual Studio 17 2022"

# 2. Compile the Release solution
cmake --build build/windows --config Release

# 3. Bundle files to the output directory
cmake --install build/windows --config Release
```

### Step 2: Build the Portable Package (ZIP)
To compress the compiled Release directory into a single, clean `.zip` standalone folder containing all required runtime dependencies (executables, assets, DLLs):
```powershell
powershell -ExecutionPolicy Bypass -File .\pack_portable.ps1
```
- **Output**: `build/windows/runner/zenith_audio_portable.zip`

### Step 3: Build the Installer Package (EXE)
To compile the setup wizard installer:
```powershell
# Run the Inno Setup CLI compiler
& "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe" windows/installer.iss
```
*Note: If `ISCC.exe` is located elsewhere on your machine, adjust the path or open `windows/installer.iss` directly inside the Inno Setup Compiler GUI application and press `F9` (Build -> Compile).*
- **Output**: `build/windows/runner/ZenithAudio_v0.7_Setup.exe`
