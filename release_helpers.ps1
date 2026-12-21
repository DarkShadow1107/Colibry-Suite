#requires -Version 7.0

function Resolve-ZenithApps {
  param([Parameter(Mandatory)] [object[]]$Apps, [string[]]$Selection)
  if (-not $Selection -or ($Selection.Count -eq 1 -and $Selection[0].Trim() -in @('', 'all', '0'))) { return $Apps }
  $Selected = [System.Collections.Generic.List[object]]::new()
  $Seen = @{}
  foreach ($Entry in $Selection) {
    foreach ($Part in ($Entry -split ',')) {
      $Token = $Part.Trim()
      if (-not $Token) { throw 'Empty app selection.' }
      $Tokens = if ($Token -match '^\d+(\s+\d+)+$') { $Token -split '\s+' } else { @($Token) }
      foreach ($Value in $Tokens) {
        $Found = @($Apps | Where-Object { "$($_.Num)" -eq $Value -or $_.Name -eq $Value -or $_.Dir -eq $Value })
        if ($Found.Count -ne 1) { throw "Unknown or ambiguous app selection: $Value" }
        if (-not $Seen.ContainsKey("$($Found[0].Num)")) {
          $Seen["$($Found[0].Num)"] = $true
          $Selected.Add($Found[0])
        }
      }
    }
  }
  return $Selected.ToArray()
}

function Get-ColibryApks {
  param([Parameter(Mandatory)] $App, [string[]]$Abis)
  $Target = if ($App.Target -eq 'wear') { 'wear' } else { 'phone' }
  if (!$Abis) {
    $Abis = if ($Target -eq 'wear') { 'armeabi-v7a' } else { 'arm64-v8a' }
  }
  foreach ($Abi in $Abis) {
    if ($App.SupportedAbis -and $Abi -notin $App.SupportedAbis) { continue }
    [pscustomobject]@{ Name="Colibry-$($App.Name)-$Abi.apk"; Abi=$Abi; Target=$Target }
  }
  # Watch builds a separate companion with the same package ID as the phone app.
  if ($App.Name -eq 'Watch') {
    [pscustomobject]@{ Name='Colibry-Watch-wear-armeabi-v7a.apk'; Abi='armeabi-v7a'; Target='wear' }
  }
}

function Get-ZenithJavaMajor {
  param([Parameter(Mandatory)] [string]$JavaHome)
  $Java = Join-Path $JavaHome 'bin\java.exe'
  if (-not (Test-Path -LiteralPath $Java -PathType Leaf)) { return $null }
  try {
    $Info = [System.Diagnostics.ProcessStartInfo]::new()
    $Info.FileName = $Java
    $Info.ArgumentList.Add('-version')
    $Info.UseShellExecute = $false
    $Info.RedirectStandardError = $true
    $Info.RedirectStandardOutput = $true
    $Process = [System.Diagnostics.Process]::Start($Info)
    $Output = $Process.StandardError.ReadToEnd() + $Process.StandardOutput.ReadToEnd()
    $Process.WaitForExit()
    if ($Process.ExitCode -ne 0) { return $null }
    $Match = [regex]::Match($Output, 'version\s+"(?:1\.)?(\d+)')
    if ($Match.Success) { return [int]$Match.Groups[1].Value }
  } catch { return $null }
  return $null
}

function Find-ZenithJavaHome {
  if (-not [string]::IsNullOrWhiteSpace($env:COLIBRY_JAVA_HOME)) {
    if ((Get-ZenithJavaMajor $env:COLIBRY_JAVA_HOME) -ge 17) { return $env:COLIBRY_JAVA_HOME }
    throw 'COLIBRY_JAVA_HOME must point to a working JDK 17 or newer.'
  }
  $Candidates = @($env:JAVA_HOME)
  if ($env:ProgramFiles) {
    $Candidates += Join-Path $env:ProgramFiles 'Android\Android Studio\jbr'
    foreach ($Folder in @('Java', 'Microsoft', 'Eclipse Adoptium')) {
      $Parent = Join-Path $env:ProgramFiles $Folder
      if (Test-Path -LiteralPath $Parent -PathType Container) {
        $Candidates += @(Get-ChildItem -LiteralPath $Parent -Directory | Sort-Object Name -Descending | ForEach-Object FullName)
      }
    }
  }
  foreach ($Candidate in ($Candidates | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique)) {
    $Major = Get-ZenithJavaMajor $Candidate
    if ($null -ne $Major -and $Major -ge 17) { return $Candidate }
  }
  throw 'JDK 17 or newer is required for native apps. Install one or set COLIBRY_JAVA_HOME to its directory.'
}

function Find-ZenithSdkRoot {
  $Candidates = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT)
  if ($env:LOCALAPPDATA) { $Candidates += Join-Path $env:LOCALAPPDATA 'Android\sdk' }
  if ($env:USERPROFILE) { $Candidates += Join-Path $env:USERPROFILE 'AppData\Local\Android\sdk' }
  foreach ($Candidate in ($Candidates | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Select-Object -Unique)) {
    if (Test-Path -LiteralPath (Join-Path $Candidate 'platforms\android-36\android.jar') -PathType Leaf) {
      return $Candidate
    }
  }
  throw 'Android SDK platform 36 not found. Install it and set ANDROID_HOME to the SDK directory.'
}

function Get-ZenithNativeProjectPath {
  param([Parameter(Mandatory = $true)] [string]$Path)
  if (Test-Path -LiteralPath (Join-Path $Path 'pubspec.yaml') -PathType Leaf) { return $null }
  foreach ($Candidate in @((Join-Path $Path 'android'), $Path)) {
    $Settings = (Test-Path -LiteralPath (Join-Path $Candidate 'settings.gradle.kts') -PathType Leaf) -or
      (Test-Path -LiteralPath (Join-Path $Candidate 'settings.gradle') -PathType Leaf)
    $Build = (Test-Path -LiteralPath (Join-Path $Candidate 'build.gradle.kts') -PathType Leaf) -or
      (Test-Path -LiteralPath (Join-Path $Candidate 'build.gradle') -PathType Leaf)
    if ($Settings -and $Build) { return $Candidate }
  }
  return $null
}

function Test-ZenithAppIsNative {
  param([Parameter(Mandatory = $true)] [string]$Path)
  return $null -ne (Get-ZenithNativeProjectPath -Path $Path)
}

function Find-ZenithNativeOutputPath {
  param([Parameter(Mandatory = $true)] [string]$AppPath)

  $ProjectPath = Get-ZenithNativeProjectPath -Path $AppPath
  if ($ProjectPath -eq $AppPath) {
    return (Join-Path $AppPath 'app\build\outputs\apk\release')
  }
  # Mirror redirects its Gradle buildDir to <appRoot>/build (android/../../build).
  $Candidates = @(
    (Join-Path $AppPath 'build\app\outputs\apk\release'),
    (Join-Path $AppPath 'android\build\app\outputs\apk\release'),
    (Join-Path $AppPath 'android\app\build\outputs\apk\release')
  )
  foreach ($Candidate in $Candidates) {
    if (Test-Path -LiteralPath $Candidate -PathType Container) {
      return $Candidate
    }
  }
  return $Candidates[0]
}

function Assert-ZenithFedoraRuntime {
  param([Parameter(Mandatory = $true)] [string]$Checkout)

  $Source = [IO.Path]::GetFullPath($Checkout)
  if (-not (Test-Path -LiteralPath $Source -PathType Container)) {
    throw "Fedora runtime checkout not found: $Source"
  }
  if (-not (Test-Path -LiteralPath (Join-Path $Source 'LICENSE') -PathType Leaf)) {
    throw "The Fedora runtime checkout is missing its LICENSE file: $Source"
  }

  $Binaries = Join-Path $Source 'android\proot-engine\src\main\jniLibs\arm64-v8a'
  if (-not (Test-Path -LiteralPath $Binaries -PathType Container)) {
    throw "The Fedora runtime checkout is missing its ARM64 binaries: $Binaries"
  }

  $Expected = [ordered]@{
    'libpr-cli.so' = 'aedcd12ac05b56b9a86357a7fd7a58f80b2fde7786313adf06fe08add3c8d42f'
    'libproot-loader.so' = 'bb6a367bdce77a5778f8462b2f0fb46d03bf3c1ef4779ff463b06339ab08f607'
    'libproot.so' = '7cfa5d44c7b263ce25bf4433cd4911fb2a61a483189b08fffe4dca23f916a9c4'
  }
  $Actual = @(Get-ChildItem -LiteralPath $Binaries -File | Select-Object -ExpandProperty Name)
  $Missing = @($Expected.Keys | Where-Object { $Actual -notcontains $_ })
  $Unexpected = @($Actual | Where-Object { -not $Expected.Contains($_) })
  if ($Missing.Count -gt 0 -or $Unexpected.Count -gt 0) {
    throw "The Fedora runtime checkout does not contain the pinned ARM64 binary set. Missing: $($Missing -join ', '); unexpected: $($Unexpected -join ', ')."
  }

  foreach ($Name in $Expected.Keys) {
    $Digest = (Get-FileHash -LiteralPath (Join-Path $Binaries $Name) -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($Digest -ne $Expected[$Name]) {
      throw "The Fedora runtime binary '$Name' does not match the pinned SHA-256 digest."
    }
  }

  return $Binaries
}

function Get-ZenithVersionParts {
  param([Parameter(Mandatory = $true)] [string]$Version)

  $Match = [regex]::Match($Version, '^(\d+\.\d+\.\d+)\+(\d+)$')
  if (-not $Match.Success) {
    throw "Invalid suite version '$Version'. Expected name+code such as 0.95.0+95."
  }

  [pscustomobject]@{
    Name = $Match.Groups[1].Value
    Code = $Match.Groups[2].Value
  }
}

function Get-ColibryRelease {
  param([Parameter(Mandatory)] [string]$AppPath)
  $Folder = Join-Path $AppPath 'releases'
  $Versions = @{}
  foreach ($File in Get-ChildItem -LiteralPath $Folder -Filter '*.md' -File -ErrorAction Stop) {
    $Version = Get-ZenithVersionParts $File.BaseName
    $Code = [int]$Version.Code
    if ($Code -lt 1 -or $Code -gt 2099996000 -or $Versions.ContainsKey($Code)) {
      throw "Invalid or duplicate Android build number in $($File.FullName)"
    }
    $Versions[$Code] = $File
  }
  if (!$Versions.Count) { throw "Missing $Folder/<version>+<build>.md" }
  $Latest = $Versions[($Versions.Keys | Sort-Object -Descending | Select-Object -First 1)]
  $Notes = ([string](Get-Content -LiteralPath $Latest.FullName -Raw -Encoding utf8)).Trim()
  if (!$Notes -or $Notes.Length -gt 12000) { throw "Release notes must be 1–12000 characters: $Latest" }
  $Version = Get-ZenithVersionParts $Latest.BaseName
  [pscustomobject]@{ Name=$Version.Name; Code=$Version.Code; Notes=$Notes; File=$Latest.FullName }
}

function Find-ZenithSdkTool {
  param([Parameter(Mandatory = $true)] [string]$Name)

  foreach ($CommandName in @("$Name.exe", "$Name.bat", $Name)) {
    $Command = Get-Command $CommandName -ErrorAction SilentlyContinue
    if ($null -ne $Command) {
      return $Command.Path
    }
  }

  $DefaultSdkRoots = @()
  if (-not [string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
    $DefaultSdkRoots += Join-Path $env:LOCALAPPDATA 'Android\sdk'
  }
  if (-not [string]::IsNullOrWhiteSpace($env:USERPROFILE)) {
    $DefaultSdkRoots += Join-Path $env:USERPROFILE 'AppData\Local\Android\sdk'
  }
  $SdkRoots = @($env:ANDROID_SDK_ROOT, $env:ANDROID_HOME) + $DefaultSdkRoots |
    Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
    Select-Object -Unique
  foreach ($SdkRoot in $SdkRoots) {
    $BuildToolsPath = Join-Path $SdkRoot 'build-tools'
    if (-not (Test-Path -LiteralPath $BuildToolsPath -PathType Container)) {
      continue
    }

    $BuildTools = @(Get-ChildItem -LiteralPath $BuildToolsPath -Directory | Sort-Object Name -Descending)
    foreach ($BuildTool in $BuildTools) {
      foreach ($ToolName in @("$Name.exe", "$Name.bat", $Name)) {
        $ToolPath = Join-Path $BuildTool.FullName $ToolName
        if (Test-Path -LiteralPath $ToolPath -PathType Leaf) {
          return $ToolPath
        }
      }
    }
  }

  return $null
}

function Assert-ColibryDotsPermissions {
  param([Parameter(Mandatory)] [string[]]$Badging)
  # Verify the packaged manifest, including permissions added by dependencies.
  $Required = @('android.permission.SYSTEM_ALERT_WINDOW', 'android.permission.POST_NOTIFICATIONS',
    'android.permission.FOREGROUND_SERVICE', 'android.permission.FOREGROUND_SERVICE_SPECIAL_USE')
  $Allowed = $Required + 'com.colibry.dots.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION'
  $Permissions = @(foreach ($Line in $Badging) {
    if ($Line -match "^uses-permission(?:-sdk-\d+)?: name='([^']+)'") { $Matches[1] }
  })
  if ($Badging -cnotcontains "sdkVersion:'31'" -or
      @($Required | Where-Object { $_ -cnotin $Permissions }).Count -or
      @($Permissions | Where-Object { $_ -cnotin $Allowed }).Count) {
    throw 'Dots requires Android 12 and only the approved offline ride permissions. Check the merged APK manifest.'
  }
}

function Assert-ColibryCoderPermissions {
  param([Parameter(Mandatory)] [string[]]$Badging)
  if ($Badging -cnotcontains "sdkVersion:'31'") { throw 'Coder requires Android 12.' }
  foreach ($Line in $Badging) {
    if ($Line -match "^uses-permission(?:-sdk-\d+)?: name='([^']+)'" -and
        $Matches[1] -cnotin @('com.colibry.coder.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION',
                              'com.colibry.browser.permission.CODER_PREVIEW')) {
      throw "Unexpected Coder permission: $($Matches[1]). The IDE must work offline."
    }
  }
}

function Assert-ColibryCoderAssets {
  param([Parameter(Mandatory)] [string]$Path)
  $Archive = [IO.Compression.ZipFile]::OpenRead((Get-Item -LiteralPath $Path).FullName)
  try {
    $Required = @('editor/index.html','editor/editor.js','editor/templates.js',
      'runner/index.html','runner/run.js','runner/web.js','runner/runtime.js','runner/rust.js')
    $Tools = @('packs.lock','codemirror/lib/codemirror.js','sql.js/dist/sql-wasm.wasm',
      'pyodide/pyodide.asm.wasm','pyodide/python_stdlib.zip','typescript/lib/typescript.js',
      'react/umd/react.production.min.js','react-dom/umd/react-dom.production.min.js',
      'common/decorators/core/controller.decorator.js','reflect-metadata/Reflect.js',
      'clang-wasm/assets/bin/clang.wasm.gz','java-wasm/dist/teavm/compiler.wasm',
      'kotlin-wasm/assets/kotlin-compiler-worker.js.wasm.gz.0','go2js/build/go2js-compile.js',
      'browser_wasi_shim/dist/index.js','wasm-rustc/libraries.json','wasm-rustc/bin/miri.opt.1718474653.wasm.gz',
      'blazor-wasm/framework/dotnet.js','blazor-wasm/refs.zip','browser-elixir/runtime/wasm/AtomVM.wasm',
      'dart-wasm/dist/dart/worker.wasm.gz','dart-wasm/dist/flutter/worker.wasm.gz','canvas/canvaskit.wasm')
    foreach ($Entry in $Required + @($Tools | ForEach-Object { "tools/$_.asset" })) {
      if (!$Archive.GetEntry("assets/$Entry").Length) { throw "Missing Coder offline asset: $Entry" }
    }
  } finally { $Archive.Dispose() }
}

function Get-ZenithApkMetadata {
  param([Parameter(Mandatory = $true)] [string]$Path)

  $Aapt = Find-ZenithSdkTool -Name 'aapt'
  if ([string]::IsNullOrWhiteSpace($Aapt)) {
    throw 'Android build-tools aapt was not found. Install Android SDK build-tools or add aapt to PATH before validating APKs.'
  }

  $Badging = @(& $Aapt dump badging $Path 2>&1)
  $ExitCode = $LASTEXITCODE
  if ($ExitCode -ne 0) {
    throw "aapt could not inspect APK '$Path' (exit code $ExitCode)."
  }

  $PackageLine = $null
  foreach ($Line in $Badging) {
    if ([string]$Line -match '^package:') {
      $PackageLine = [string]$Line
      break
    }
  }
  if ($null -eq $PackageLine) {
    throw "aapt returned no package metadata for '$Path'."
  }

  $NameMatch = [regex]::Match($PackageLine, "name='([^']+)'")
  $VersionNameMatch = [regex]::Match($PackageLine, "versionName='([^']+)'")
  $VersionCodeMatch = [regex]::Match($PackageLine, "versionCode='([^']+)'")
  if (-not $NameMatch.Success -or
      -not $VersionNameMatch.Success -or
      -not $VersionCodeMatch.Success) {
    throw "aapt returned incomplete package metadata for '$Path'."
  }

  $MinSdkLine = $Badging | Where-Object { [string]$_ -match "^sdkVersion:'\d+'$" } | Select-Object -First 1
  if ($null -eq $MinSdkLine) {
    throw "aapt returned no numeric minimum Android SDK for '$Path'."
  }
  if ($NameMatch.Groups[1].Value -ceq 'com.colibry.dots') {
    Assert-ColibryDotsPermissions -Badging $Badging
  }
  if ($NameMatch.Groups[1].Value -ceq 'com.colibry.coder') {
    Assert-ColibryCoderPermissions -Badging $Badging
    Assert-ColibryCoderAssets -Path $Path
  }

  [pscustomobject]@{
    PackageName = $NameMatch.Groups[1].Value
    VersionName = $VersionNameMatch.Groups[1].Value
    VersionCode = $VersionCodeMatch.Groups[1].Value
    NativeCode = [string]($Badging | Where-Object { [string]$_ -match '^native-code:' } | Select-Object -First 1)
    WatchRequired = [bool]($Badging -match "^\s*uses-feature: name='android\.hardware\.type\.watch'")
    MinSdk = [int]([regex]::Match([string]$MinSdkLine, '\d+').Value)
  }
}

function Assert-ColibryCenterStartup {
  param([Parameter(Mandatory)] [string]$Path)

  # Verify the packaged bytecode: a class name in R8's mapping does not prove
  # that Room can construct it. Windows dexdump needs an uncompressed DEX file.
  $Dexdump = Find-ZenithSdkTool -Name 'dexdump'
  if (!$Dexdump) { throw 'Android build-tools dexdump is required to verify Center WearOS startup.' }
  $TempDex = Join-Path ([IO.Path]::GetTempPath()) "$([guid]::NewGuid()).dex"
  $Archive = [IO.Compression.ZipFile]::OpenRead((Get-Item -LiteralPath $Path).FullName)
  try {
    foreach ($Entry in $Archive.Entries) {
      if ($Entry.FullName -cnotmatch '^classes\d*\.dex$') { continue }
      [IO.Compression.ZipFileExtensions]::ExtractToFile($Entry, $TempDex, $true)
      $Dump = (& $Dexdump -l xml $TempDex 2>&1) -join "`n"
      if ($LASTEXITCODE -ne 0) { throw "dexdump failed to read $($Entry.FullName) in $Path." }
      if ($Dump -cmatch '<constructor name="WorkDatabase_Impl"\s+type="androidx\.work\.impl\.WorkDatabase_Impl"[^>]*visibility="public"\s*>\s*</constructor>') {
        return
      }
    }
    throw "Center WearOS cannot start: missing public WorkDatabase_Impl() in $Path. Check the release R8 rules."
  } finally {
    $Archive.Dispose()
    [IO.File]::Delete($TempDex)
  }
}

function Assert-ZenithApkArtifact {
  param(
    [Parameter(Mandatory = $true)] [string]$Path,
    [string]$ExpectedFileName,
    [string]$ExpectedAbi,
    [string]$ExpectedVersion,
    [string]$ExpectedVersionCode,
    [string]$ExpectedSignerSha256,
    [DateTime]$Since = [DateTime]::MinValue,
    [switch]$VerifySignature
  )

  if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
    throw "APK artifact is missing: $Path"
  }
  $Artifact = Get-Item -LiteralPath $Path
  if ($Artifact.Length -le 0) {
    throw "APK artifact is empty: $Path"
  }
  if (-not [string]::IsNullOrWhiteSpace($ExpectedFileName) -and
      $Artifact.Name -ne $ExpectedFileName) {
    throw "Unexpected APK filename '$($Artifact.Name)'; expected '$ExpectedFileName'."
  }
  if (-not [string]::IsNullOrWhiteSpace($ExpectedAbi)) {
    $EscapedAbi = [regex]::Escape($ExpectedAbi)
    $AbiPattern = "(^|-)${EscapedAbi}(-release)?\.apk$"
    if ($Artifact.Name -notmatch $AbiPattern) {
      throw "APK '$($Artifact.Name)' does not contain expected ABI '$ExpectedAbi'."
    }
  }
  if ($Since -ne [DateTime]::MinValue -and
      $Artifact.LastWriteTimeUtc -lt $Since.ToUniversalTime().AddSeconds(-2)) {
    throw "APK artifact is stale: $Path (last write $($Artifact.LastWriteTimeUtc.ToString('u')))."
  }

  if (-not [string]::IsNullOrWhiteSpace($ExpectedVersion) -or
      -not [string]::IsNullOrWhiteSpace($ExpectedVersionCode)) {
    $Metadata = Get-ZenithApkMetadata -Path $Path
    if (-not [string]::IsNullOrWhiteSpace($ExpectedVersion) -and
        $Metadata.VersionName -ne $ExpectedVersion) {
      throw "APK '$Path' has versionName $($Metadata.VersionName), expected $ExpectedVersion."
    }
    if (-not [string]::IsNullOrWhiteSpace($ExpectedVersionCode)) {
      $ExpectedVersionCodes = @($ExpectedVersionCode)
      $AbiVersionOffsets = @{
        'armeabi-v7a' = 1
        'arm64-v8a' = 2
        'x86' = 3
        'x86_64' = 4
      }
      $BaseVersionCode = 0
      if ($AbiVersionOffsets.ContainsKey($ExpectedAbi) -and
          [int]::TryParse($ExpectedVersionCode, [ref]$BaseVersionCode)) {
        $ExpectedVersionCodes += [string]($BaseVersionCode + ($AbiVersionOffsets[$ExpectedAbi] * 1000))
      }
      if ($ExpectedVersionCodes -notcontains $Metadata.VersionCode) {
        throw "APK '$Path' has versionCode $($Metadata.VersionCode), expected one of $($ExpectedVersionCodes -join ', ')."
      }
    }
    if ($Metadata.PackageName -ceq 'com.colibry.center.wear') {
      Assert-ColibryCenterStartup -Path $Path
    }
    if ($Metadata.PackageName -ceq 'com.colibry.agent') {
      # Shared by the build, collection and standalone GitHub recovery paths.
      $Archive = [IO.Compression.ZipFile]::OpenRead($Artifact.FullName)
      try {
        if ($Archive.Entries.FullName -match '(?i)(\.gguf($|\.)|(^|/)mmproj[^/]*$)' -or
            !$Archive.GetEntry('lib/arm64-v8a/libagent.so')) {
          throw 'Agent must contain its ARM64 runtime and no GGUF weights or projectors.'
        }
      } finally { $Archive.Dispose() }
    }
  }

  if ($VerifySignature) {
    $ApkSigner = Find-ZenithSdkTool -Name 'apksigner'
    if ([string]::IsNullOrWhiteSpace($ApkSigner)) {
      throw 'Android build-tools apksigner was not found. Install Android SDK build-tools or add apksigner to PATH before validating signatures.'
    }
    $VerificationOutput = @(& $ApkSigner verify --verbose --print-certs $Path 2>&1)
    $VerificationExitCode = $LASTEXITCODE
    if ($VerificationExitCode -ne 0) {
      throw "apksigner rejected '$Path' (exit code $VerificationExitCode): $($VerificationOutput -join ' ')"
    }
    if ($ExpectedSignerSha256) {
      $SignerDigests = @($VerificationOutput | ForEach-Object {
        if ([string]$_ -match '^Signer #\d+ certificate SHA-256 digest:\s*([0-9a-fA-F]{64})\s*$') { $Matches[1] }
      })
      if ($SignerDigests.Count -ne 1 -or $SignerDigests[0] -ne $ExpectedSignerSha256) {
        throw "APK '$Path' is not signed solely by the configured release certificate."
      }
    }
  }
}

function Get-ZenithReleaseSigningConfig {
  # Release signing is intentionally not committed. This helper resolves it from:
  # 1) Environment variables: ZENITH_KEYSTORE_PATH, ZENITH_KEYSTORE_PASSWORD, ZENITH_KEY_ALIAS, ZENITH_KEY_PASSWORD
  # 2) Local properties file: $PSScriptRoot/signing/zenith-release.properties (gitignored) or $PSScriptRoot/zenith-release.properties
  # 3) CI-injected Gradle properties: android/keystore.properties per app
  $Config = [ordered]@{}
  $Candidates = @(
    (Join-Path $PSScriptRoot 'signing\zenith-release.properties'),
    (Join-Path $PSScriptRoot 'zenith-release.properties'),
    (Join-Path $env:USERPROFILE '.zenith\release.properties')
  )
  $PropsPath = $null
  foreach ($P in $Candidates) {
    if (Test-Path -LiteralPath $P -PathType Leaf) { $PropsPath = $P; break }
  }

  if ($null -ne $PropsPath) {
    try {
      $Lines = Get-Content -LiteralPath $PropsPath -ErrorAction Stop
      foreach ($Line in $Lines) {
        $T = $Line.Trim()
        if ($T -eq '' -or $T.StartsWith('#')) { continue }
        $Eq = $T.IndexOf('=')
        if ($Eq -lt 1) { continue }
        $K = $T.Substring(0, $Eq).Trim()
        $V = $T.Substring($Eq + 1).Trim()
        $Config[$K] = $V
      }
    } catch { }
  }

  # Env overrides file
  if (-not [string]::IsNullOrWhiteSpace($env:ZENITH_KEYSTORE_PATH)) { $Config['storeFile'] = $env:ZENITH_KEYSTORE_PATH }
  elseif (-not [string]::IsNullOrWhiteSpace($Config['storeFile']) -and -not [IO.Path]::IsPathRooted($Config['storeFile']) -and $null -ne $PropsPath) {
    $Config['storeFile'] = Join-Path (Split-Path -Parent $PropsPath) $Config['storeFile']
  }
  if (-not [string]::IsNullOrWhiteSpace($env:ZENITH_KEYSTORE_PASSWORD)) { $Config['storePassword'] = $env:ZENITH_KEYSTORE_PASSWORD }
  if (-not [string]::IsNullOrWhiteSpace($env:ZENITH_KEY_ALIAS)) { $Config['keyAlias'] = $env:ZENITH_KEY_ALIAS }
  if (-not [string]::IsNullOrWhiteSpace($env:ZENITH_KEY_PASSWORD)) { $Config['keyPassword'] = $env:ZENITH_KEY_PASSWORD }

  # Normalize keys: allow both camelCase and dot notation
  $Aliases = @{
    'storeFile' = @('storeFile', 'ZENITH_KEYSTORE_PATH', 'keystore', 'store.file')
    'storePassword' = @('storePassword', 'ZENITH_KEYSTORE_PASSWORD', 'store.password')
    'keyAlias' = @('keyAlias', 'ZENITH_KEY_ALIAS', 'key.alias')
    'keyPassword' = @('keyPassword', 'ZENITH_KEY_PASSWORD', 'key.password')
  }
  $Normalized = [ordered]@{}
  foreach ($Std in $Aliases.Keys) {
    foreach ($Alt in $Aliases[$Std]) {
      if ($Config.Contains($Alt) -and -not [string]::IsNullOrWhiteSpace([string]$Config[$Alt])) {
        $Normalized[$Std] = [string]$Config[$Alt]
        break
      }
      if ($Config.Contains($Std) -and -not $Normalized.Contains($Std)) {
        # already set above via env handling
      }
    }
    if (-not $Normalized.Contains($Std) -and $Config.Contains($Std)) {
      $Normalized[$Std] = [string]$Config[$Std]
    }
  }

  # Also accept plain env if file had different keys
  if (-not $Normalized.Contains('storeFile') -and -not [string]::IsNullOrWhiteSpace($env:ZENITH_KEYSTORE_PATH)) { $Normalized['storeFile'] = $env:ZENITH_KEYSTORE_PATH }

  return [pscustomobject]@{
    PropsPath = $PropsPath
    StoreFile = $Normalized['storeFile']
    StorePassword = $Normalized['storePassword']
    KeyAlias = $Normalized['keyAlias']
    KeyPassword = $Normalized['keyPassword']
    HasAll = (-not [string]::IsNullOrWhiteSpace($Normalized['storeFile']) -and -not [string]::IsNullOrWhiteSpace($Normalized['storePassword']) -and -not [string]::IsNullOrWhiteSpace($Normalized['keyAlias']) -and -not [string]::IsNullOrWhiteSpace($Normalized['keyPassword']))
  }
}

function Initialize-ZenithReleaseSigning {
  # Idempotent: if already ready, do nothing
  if ($env:ZENITH_RELEASE_SIGNING_READY -eq '1') { return $true }

  $Cfg = Get-ZenithReleaseSigningConfig
  if (-not $Cfg.HasAll) { return $false }
  if (-not (Test-Path -LiteralPath $Cfg.StoreFile -PathType Leaf)) {
    Write-Warning "Release keystore not found at '$($Cfg.StoreFile)' (from $($Cfg.PropsPath ?? 'environment'))."
    return $false
  }

  # Validate keystore is readable (basic size check)
  try {
    $Item = Get-Item -LiteralPath $Cfg.StoreFile -ErrorAction Stop
    if ($Item.Length -le 0) { Write-Warning "Release keystore is empty: $($Cfg.StoreFile)"; return $false }
  } catch {
    Write-Warning "Cannot access release keystore '$($Cfg.StoreFile)': $($_.Exception.Message)"
    return $false
  }

  # Export for Gradle: both env and gradle.properties injection is done per-app by build_all.ps1
  $env:ZENITH_KEYSTORE_PATH = $Cfg.StoreFile
  $env:ZENITH_KEYSTORE_PASSWORD = $Cfg.StorePassword
  $env:ZENITH_KEY_ALIAS = $Cfg.KeyAlias
  $env:ZENITH_KEY_PASSWORD = $Cfg.KeyPassword
  $env:ZENITH_RELEASE_SIGNING_READY = '1'
  Write-Host "Release signing configured from $($Cfg.PropsPath ?? 'environment') -> $($Cfg.StoreFile) [alias $($Cfg.KeyAlias)]" -ForegroundColor Green

  # Materialize per-app Gradle keystore.properties so each android/app/build can pick it up
  # (Gradle reads rootProject.file('keystore.properties') per app). This keeps secrets out of VCS
  # and works for both Flutter and native Mirror.
  try {
    $RegistryPath = Join-Path $PSScriptRoot 'apps.json'
    if (Test-Path -LiteralPath $RegistryPath -PathType Leaf) {
      $Reg = Get-Content -LiteralPath $RegistryPath -Raw | ConvertFrom-Json
      foreach ($App in @($Reg.apps)) {
        $AppRoot = Join-Path $PSScriptRoot ([string]$App.Dir)
        $AppKeystoreDir = if ($App.Type -eq 'native') { Get-ZenithNativeProjectPath -Path $AppRoot } else { Join-Path $AppRoot 'android' }
        if (-not (Test-Path -LiteralPath $AppKeystoreDir -PathType Container)) { continue }
        $PropsContent = @(
          "# Generated by release_helpers.ps1 — do not commit. Local release signing."
          "storeFile=$($Cfg.StoreFile.Replace('\','/'))"
          "storePassword=$($Cfg.StorePassword.Replace('\','\\'))"
          "keyAlias=$($Cfg.KeyAlias)"
          "keyPassword=$($Cfg.KeyPassword.Replace('\','\\'))"
        ) -join "`r`n"
        $Dest = Join-Path $AppKeystoreDir 'keystore.properties'
        # Atomic write
        $Tmp = "$Dest.$([guid]::NewGuid().ToString('N')).tmp"
        Set-Content -LiteralPath $Tmp -Value $PropsContent -Encoding UTF8 -ErrorAction Stop
        Move-Item -LiteralPath $Tmp -Destination $Dest -Force -ErrorAction Stop
      }
    }
  } catch {
    Write-Warning "Release signing ready but could not materialize keystore.properties: $($_.Exception.Message)"
  }

  return $true
}

function Clear-ZenithReleaseSigningArtifacts {
  # Remove generated per-app keystore.properties and env flag (useful for CI cleanup / switching back to debug)
  $env:ZENITH_RELEASE_SIGNING_READY = $null
  try {
    $RegistryPath = Join-Path $PSScriptRoot 'apps.json'
    if (Test-Path -LiteralPath $RegistryPath -PathType Leaf) {
      $Reg = Get-Content -LiteralPath $RegistryPath -Raw | ConvertFrom-Json
      foreach ($App in @($Reg.apps)) {
        $AppRoot = Join-Path $PSScriptRoot ([string]$App.Dir)
        $ProjectPath = if ($App.Type -eq 'native') { Get-ZenithNativeProjectPath -Path $AppRoot } else { Join-Path $AppRoot 'android' }
        $P = Join-Path $ProjectPath 'keystore.properties'
        if (Test-Path -LiteralPath $P -PathType Leaf) { Remove-Item -LiteralPath $P -Force -ErrorAction SilentlyContinue }
      }
    }
  } catch { }
}

function Assert-ZenithProductionSigning {
  param([switch]$AllowDebugSigning)

  if ($AllowDebugSigning) {
    Write-Warning 'Debug signing explicitly allowed. These artifacts are for local diagnostics only and must not be published.'
    return
  }
  if ($env:ZENITH_RELEASE_SIGNING_READY -eq '1') { return }

  # Try to auto-configure from local signing properties / env before failing
  if (Initialize-ZenithReleaseSigning) { return }

  throw @"
Production signing is not configured. No keystore will be committed to this repository.

Configure ONE of:
  1) Environment variables (CI):
     ZENITH_KEYSTORE_PATH=C:\secure\zenith-release.jks
     ZENITH_KEYSTORE_PASSWORD=...
     ZENITH_KEY_ALIAS=zenith
     ZENITH_KEY_PASSWORD=...

  2) Local file (gitignored, never commit):
     signing/zenith-release.properties  (or zenith-release.properties in repo root)
     ---
     storeFile=C:\\secure\\zenith-release.jks
     storePassword=...
     keyAlias=zenith
     keyPassword=...
     ---

Then either set ZENITH_RELEASE_SIGNING_READY=1 after Gradle release signingConfig is active, or let helpers auto-set it when the 4 fields + keystore are valid.

For local diagnostics only: use -AllowDebugSigning (debug keystore, not publishable).
"@
}

function Get-ZenithConfiguredSignerSha256 {
  $Config = Get-ZenithReleaseSigningConfig
  if (-not $Config.HasAll) {
    throw 'A release keystore and alias are required to verify the Colibry signing identity.'
  }
  $Keytool = Join-Path (Find-ZenithJavaHome) 'bin\keytool.exe'
  $PreviousPassword = $env:COLIBRY_KEYTOOL_STORE_PASS
  try {
    $env:COLIBRY_KEYTOOL_STORE_PASS = $Config.StorePassword
    $Certificate = @(& $Keytool -exportcert -rfc -keystore $Config.StoreFile -alias $Config.KeyAlias `
      -storepass:env COLIBRY_KEYTOOL_STORE_PASS 2>&1)
    if ($LASTEXITCODE -ne 0) {
      throw "Could not export the public release certificate for alias '$($Config.KeyAlias)'."
    }
  } finally {
    $env:COLIBRY_KEYTOOL_STORE_PASS = $PreviousPassword
  }
  $Pem = [regex]::Match(($Certificate -join "`n"), '(?s)-----BEGIN CERTIFICATE-----(.*?)-----END CERTIFICATE-----')
  if (-not $Pem.Success) { throw 'The release keystore did not return a public certificate.' }
  $EncodedCertificate = [Convert]::FromBase64String($Pem.Groups[1].Value)
  $CertificateStream = [IO.MemoryStream]::new($EncodedCertificate, $false)
  try {
    return (Get-FileHash -InputStream $CertificateStream -Algorithm SHA256).Hash.ToLowerInvariant()
  } finally {
    $CertificateStream.Dispose()
  }
}
