#requires -Version 7.2
[CmdletBinding()]
param(
  [string]$Selection,
  [string[]]$CollectAbis = @(),
  [string]$FedoraRuntimeCheckout,
  [switch]$SkipFedoraRuntime,
  [switch]$NonInteractive,
  [switch]$AllowDebugSigning,
  [switch]$LocalOnly,
  [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
$Utf8Encoding = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = $Utf8Encoding
$OutputEncoding = $Utf8Encoding

$Root = $PSScriptRoot
$RegistryPath = Join-Path $Root 'apps.json'
$RunStarted = Get-Date
# One log file per failed app: "Crash Report <App> dd-MM-yyyy_HH-mm.log".
$LogDirectory = Join-Path $Root 'logs'
$CrashReportPaths = [System.Collections.Generic.List[string]]::new()

$HelpersPath = Join-Path $Root 'release_helpers.ps1'
$ValidateScript = Join-Path $Root 'validate_apps.ps1'
if (-not (Test-Path -LiteralPath $HelpersPath -PathType Leaf)) {
  throw "Release helpers not found: $HelpersPath"
}
if (-not (Test-Path -LiteralPath $ValidateScript -PathType Leaf)) {
  throw "Registry validator not found: $ValidateScript"
}
. $HelpersPath

& $ValidateScript -RegistryPath $RegistryPath
$Registry = Get-Content -LiteralPath $RegistryPath -Raw | ConvertFrom-Json
$Apps = @($Registry.apps)
$ExpectedAbis = @($Registry.artifactAbis | ForEach-Object { [string]$_ })
$CollectAbis = @($CollectAbis | ForEach-Object { [string]$_ } | Select-Object -Unique)
$UnknownCollectAbis = @($CollectAbis | Where-Object { $ExpectedAbis -notcontains $_ })
if ($UnknownCollectAbis.Count -gt 0) {
  throw "Unknown collection ABI(s): $($UnknownCollectAbis -join ', '). Expected: $($ExpectedAbis -join ', ')."
}
$BuildDir = Join-Path 'build' (Join-Path 'app' (Join-Path 'outputs' 'flutter-apk'))

# Choose which apps to build.
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host '  Colibry Build Script' -ForegroundColor Cyan
Write-Host '========================================' -ForegroundColor Cyan
Write-Host ''
Write-Host '  0  - Build ALL apps' -ForegroundColor Yellow
Write-Host '  A  - Abort (exit)' -ForegroundColor Red
foreach ($App in $Apps) {
  Write-Host ('  {0,-2} - {1}' -f $App.Num, $App.Name)
}
Write-Host ''
$Choice = if ($Selection) {
  $Selection.Trim().ToLowerInvariant()
} elseif ($NonInteractive -or $ValidateOnly) {
  'all'
} else {
  (Read-Host "Select app(s) (number, comma-separated, or 'all')").Trim().ToLowerInvariant()
}

if ($Choice -eq 'a' -or $Choice -eq 'abort') {
  Write-Host '  Aborted by user.' -ForegroundColor Red
  exit 0
}

$Selected = @(Resolve-ZenithApps -Apps $Apps -Selection $Choice)
$Publish = !$LocalOnly -and !$AllowDebugSigning -and !$SkipFedoraRuntime
$Versions = @{}
foreach ($App in $Selected) {
  $Versions[$App.Name] = Get-ColibryRelease (Join-Path $Root $App.Dir)
}
if ($ValidateOnly) {
  $Selected | Select-Object Num, Name, @{Name='Release';Expression={ Split-Path -Leaf $Versions[$_.Name].File }},
    @{Name='Collect';Expression={ (Get-ColibryApks $_ $CollectAbis).Name -join ', ' }}
  Write-Host $(if ($Publish) { "Preview: beta prerelease on $($Registry.repository)" } else { 'Preview: local only' })
  return
}
if ($Publish) {
  foreach ($App in $Selected) {
    $Required = @(Get-ColibryApks $App)
    if ($CollectAbis -and $CollectAbis -notcontains $Required[0].Abi) {
      throw "Publishing $($App.Name) requires $($Required[0].Abi). Omit -CollectAbis for automatic selection."
    }
  }
  . (Join-Path $Root 'github_release.ps1')
  Write-Host "Publishing verified APKs to $($Registry.repository) as a beta prerelease." -ForegroundColor Cyan
  Test-ColibryPublisher -Registry $Registry -Selected $Selected -Versions $Versions
} else {
  Write-Host 'Local build only. GitHub publishing disabled.' -ForegroundColor Yellow
}

# Desktop ships the pinned ARM64 Fedora runtime. An explicit checkout or
# COLIBRY_PROOT_CHECKOUT overrides the vendored copy; otherwise the repository's
# third_party/pr runtime is used so a normal Desktop build is self-contained.
$DesktopSelected = @($Selected | Where-Object { $_.Name -eq 'Desktop' }).Count -gt 0
if ($DesktopSelected) {
  if ($SkipFedoraRuntime -and -not [string]::IsNullOrWhiteSpace($FedoraRuntimeCheckout)) {
    throw 'Use either -FedoraRuntimeCheckout or -SkipFedoraRuntime, not both.'
  }

  if ($SkipFedoraRuntime) {
    Remove-Item Env:COLIBRY_PROOT_CHECKOUT -ErrorAction SilentlyContinue
    Write-Host 'Desktop: building without the Fedora runtime (-SkipFedoraRuntime).' -ForegroundColor Yellow
  } else {
    $RuntimeCheckout = if (-not [string]::IsNullOrWhiteSpace($FedoraRuntimeCheckout)) {
      $FedoraRuntimeCheckout
    } elseif (-not [string]::IsNullOrWhiteSpace($env:COLIBRY_PROOT_CHECKOUT)) {
      $env:COLIBRY_PROOT_CHECKOUT
    } else {
      Join-Path $Root 'third_party\pr'
    }
    $env:COLIBRY_PROOT_CHECKOUT = [IO.Path]::GetFullPath($RuntimeCheckout)
    $FedoraRuntimeBinaries = Assert-ZenithFedoraRuntime -Checkout $env:COLIBRY_PROOT_CHECKOUT
    Write-Host "Desktop: packaging the pinned ARM64 Fedora runtime from $FedoraRuntimeBinaries" -ForegroundColor Cyan
  }
}

# Verify the toolchain each selected app needs. Flutter apps require flutter on
# PATH; native Kotlin apps require a Gradle wrapper in their android directory.
if ($Selected.Name -contains 'Coder') {
  $Python = if ($env:CODER_PYTHON) { $env:CODER_PYTHON } else { 'python' }
  if (!(Get-Command $Python -CommandType Application -ErrorAction SilentlyContinue)) {
    throw 'Coder requires Python 3.9+ on PATH or CODER_PYTHON pointing to its executable.'
  }
  & $Python -B -c 'import sys; sys.exit(sys.version_info < (3,9))'
  if ($LASTEXITCODE -ne 0) { throw 'Coder requires Python 3.9 or newer.' }
  Write-Host 'Coder: Gradle verifies and bundles offline browser tools from tools/packs.lock.' -ForegroundColor Cyan
}
$SelectedFlutterApps = @($Selected | Where-Object { -not (Test-ZenithAppIsNative -Path (Join-Path $Root $_.Dir)) })
$SelectedNativeApps = @($Selected | Where-Object { Test-ZenithAppIsNative -Path (Join-Path $Root $_.Dir) })
if ($SelectedFlutterApps.Count -gt 0 -and -not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  throw 'Flutter was not found on PATH.'
}
foreach ($App in $SelectedNativeApps) {
  $GradleWrapper = Join-Path (Get-ZenithNativeProjectPath -Path (Join-Path $Root $App.Dir)) 'gradlew.bat'
  if (-not (Test-Path -LiteralPath $GradleWrapper -PathType Leaf)) {
    throw "Gradle wrapper missing for native app $($App.Name): $GradleWrapper"
  }
}
if ($SelectedNativeApps.Count -gt 0) {
  $NativeJavaHome = Find-ZenithJavaHome
  $NativeSdkRoot = Find-ZenithSdkRoot
  Write-Host "Native Gradle JDK: $NativeJavaHome" -ForegroundColor Cyan
  Write-Host "Native Android SDK: $NativeSdkRoot" -ForegroundColor Cyan
}

# Load release signing config. Auto-configures from env/file if available;
# does not throw for local development builds (Gradle falls back to debug).
$ProductionSigning = Initialize-ZenithReleaseSigning
if (-not $ProductionSigning -and -not $AllowDebugSigning) {
  throw 'Production signing is not configured. Use -AllowDebugSigning explicitly for local diagnostic artifacts.'
}
if ([string]::IsNullOrWhiteSpace((Find-ZenithSdkTool -Name 'aapt'))) {
  throw 'Android build-tools aapt is required for APK version validation.'
}
$ApkSignerPath = Find-ZenithSdkTool -Name 'apksigner'
$VerifySignatures = $ProductionSigning
if ([string]::IsNullOrWhiteSpace($ApkSignerPath)) {
  if ($AllowDebugSigning -or -not $ProductionSigning) {
    if ($ProductionSigning) {
      Write-Warning 'apksigner was not found; release artifacts will be checked for metadata but not cryptographically verified.'
    }
    $VerifySignatures = $false
  } else {
    throw 'Android build-tools apksigner is required for APK signature validation.'
  }
}
$ExpectedSigner = if ($VerifySignatures) { Get-ZenithConfiguredSignerSha256 }
if ($Publish -and (!$VerifySignatures -or $ExpectedSigner -ne $Registry.signerSha256)) {
  throw 'Production signing certificate does not match the Center trust pin.'
}

$Global:Built = 0
$Global:BuiltApps = [System.Collections.Generic.List[object]]::new()
$Global:FailedApps = [System.Collections.Generic.List[string]]::new()
$Global:CollectionFailure = $null

function Get-CrashReportPath {
  param([Parameter(Mandatory = $true)] [string]$AppName)

  # App failures get the suite brand ("Colibry Island"); collection or
  # tooling failures keep their own label.
  $brand = if (@($Apps | Where-Object { $_.Name -eq $AppName }).Count -gt 0) {
    "Colibry $AppName"
  } else {
    $AppName
  }
  $safe = ($brand -replace '[\\/:*?"<>|]', '-').Trim()
  if ([string]::IsNullOrWhiteSpace($safe)) { $safe = 'Build' }
  return Join-Path $LogDirectory ('Crash Report {0} {1}.log' -f $safe, $RunStarted.ToString('dd-MM-yyyy_HH-mm'))
}

function Write-CrashReport {
  param(
    [Parameter(Mandatory = $true)] [string]$AppName,
    [Parameter(Mandatory = $true)] [string]$AppDir,
    [Parameter(Mandatory = $true)] [string]$FailureReason,
    [string]$BuildCommand = 'flutter build apk --release --split-per-abi',
    [int]$ExitCode = -1,
    [object[]]$Output
  )

  $OutputText = if ($null -ne $Output -and $Output.Count -gt 0) {
    ($Output | Out-String -Width 4096).TrimEnd()
  } else {
    '(no output captured)'
  }

  $ReportEntry = @(
    "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')] $AppName ($AppDir)"
    "Failure: $FailureReason"
    "Exit code: $ExitCode"
    "Version: $(if ($Versions[$AppName]) { Split-Path -Leaf $Versions[$AppName].File } else { 'multiple' })"
    "Command: $BuildCommand"
    'Build output:'
    $OutputText
    ''
    ('-' * 80)
    ''
  )

  $ReportPath = Get-CrashReportPath -AppName $AppName
  if (-not (Test-Path -LiteralPath $ReportPath -PathType Leaf)) {
    if (-not (Test-Path -LiteralPath $LogDirectory -PathType Container)) {
      New-Item -ItemType Directory -Path $LogDirectory -Force | Out-Null
    }
    @(
      'Colibry Build Crash Report'
      "Started: $($RunStarted.ToString('yyyy-MM-dd HH:mm:ss zzz'))"
      'The sections below contain the complete output from every failed build or collection step for this app.'
      ''
    ) | Add-Content -LiteralPath $ReportPath -Encoding UTF8
  }

  Add-Content -LiteralPath $ReportPath -Value $ReportEntry -Encoding UTF8
  if (-not $CrashReportPaths.Contains($ReportPath)) { $CrashReportPaths.Add($ReportPath) }
}

function Build-App {
  param([Parameter(Mandatory = $true)] $App)

  $ExpectedAbis = if ($App.SupportedAbis) { ,@($App.SupportedAbis) } else { ,@($Registry.artifactAbis) }
  $AppPath = Join-Path $Root $App.Dir
  $VersionParts = $Versions[$App.Name]
  $DistPath = Join-Path $AppPath 'dist'
  $IsNative = Test-ZenithAppIsNative -Path $AppPath
  $OutputPath = if ($IsNative) {
    Find-ZenithNativeOutputPath -AppPath $AppPath
  } else {
    Join-Path $AppPath $BuildDir
  }
  $BuildCommand = if ($IsNative) {
    "gradlew assembleRelease -PcolibryName=$($VersionParts.Name) -PcolibryCode=$($VersionParts.Code)"
  } else {
    "flutter build apk --release --split-per-abi --build-name $($VersionParts.Name) --build-number $($VersionParts.Code)"
  }
  $BuildOutput = @()
  $BuildExitCode = -1
  $LocationPushed = $false
  $BuildStarted = Get-Date

  Write-Host "`n========================================" -ForegroundColor Cyan
  Write-Host "  Building $($App.Name)..." -ForegroundColor Cyan
  Write-Host '========================================' -ForegroundColor Cyan

  try {
    Push-Location $AppPath
    $LocationPushed = $true

    # Clear generated Gradle/Flutter outputs; per-app dist APKs are retained
    # until their replacements have passed validation.
    if (Test-Path -LiteralPath $OutputPath -PathType Container) {
      Get-ChildItem -LiteralPath $OutputPath -Filter 'app-*-release.apk' -File -ErrorAction SilentlyContinue |
        Remove-Item -Force -ErrorAction Stop
    }
    $ProjectPath = if ($IsNative) { Get-ZenithNativeProjectPath -Path $AppPath } else { Join-Path $AppPath 'android' }

    # Keep the full merged stdout/stderr stream while still displaying it live.
    if ($IsNative) {
      Push-Location $ProjectPath
      $OldAndroidHome = $env:ANDROID_HOME
      $OldAndroidSdkRoot = $env:ANDROID_SDK_ROOT
      try {
        $env:ANDROID_HOME = $NativeSdkRoot
        $env:ANDROID_SDK_ROOT = $NativeSdkRoot
        if ($App.Name -eq 'Watch') {
          $WearOutput = Join-Path $ProjectPath 'wear/build/outputs/apk/release/wear-release.apk'
          if (Test-Path -LiteralPath $WearOutput) { Remove-Item -LiteralPath $WearOutput -Force }
        }
        & .\gradlew.bat assembleRelease --stacktrace "-Dorg.gradle.java.home=$NativeJavaHome" `
          "-PcolibryName=$($VersionParts.Name)" "-PcolibryCode=$($VersionParts.Code)" 2>&1 |
          Tee-Object -Variable BuildOutput
      } finally {
        $env:ANDROID_HOME = $OldAndroidHome
        $env:ANDROID_SDK_ROOT = $OldAndroidSdkRoot
        Pop-Location
      }
    } else {
      & flutter build apk --release --split-per-abi `
        --build-name $VersionParts.Name --build-number $VersionParts.Code 2>&1 |
        Tee-Object -Variable BuildOutput
    }
    $BuildExitCode = $LASTEXITCODE
    $BuildOutput = @($BuildOutput)
    if ($BuildExitCode -ne 0) {
      throw "Build command failed with exit code $BuildExitCode."
    }

    if (-not (Test-Path -LiteralPath $OutputPath -PathType Container)) {
      throw "Build completed without creating $OutputPath."
    }
    $AllApkFiles = @(Get-ChildItem -LiteralPath $OutputPath -Filter 'app-*-release.apk' -File -ErrorAction Stop)
    $StaleApkFiles = @($AllApkFiles | Where-Object {
        $_.LastWriteTimeUtc -lt $BuildStarted.ToUniversalTime().AddSeconds(-2)
      })
    if ($StaleApkFiles.Count -gt 0) {
      throw "Stale APK output remained after the build: $($StaleApkFiles.Name -join ', ')."
    }
    # Native Gradle with universalApk also emits app-universal-release.apk; it is
    # not part of the per-ABI artifact set this suite produces.
    $AllApkFiles = @($AllApkFiles | Where-Object { $_.BaseName -notmatch '^app-universal-release$' })
    if ($AllApkFiles.Count -eq 0) {
      throw "Build completed without producing APKs in $OutputPath."
    }

    $ArtifactsByAbi = @{}
    foreach ($Apk in $AllApkFiles) {
      if ($Apk.BaseName -notmatch '^app-(.+)-release$') {
        throw "Unexpected APK filename from build: $($Apk.Name)."
      }
      $Abi = $Matches[1]
      if ($ExpectedAbis -notcontains $Abi) {
        throw "Unexpected ABI output '$Abi' for $($App.Name). Expected: $($ExpectedAbis -join ', ')."
      }
      if ($ArtifactsByAbi.ContainsKey($Abi)) {
        throw "Duplicate APK output for ABI '$Abi' in $OutputPath."
      }
      Assert-ZenithApkArtifact `
        -Path $Apk.FullName `
        -ExpectedAbi $Abi `
        -ExpectedVersion $VersionParts.Name `
        -ExpectedVersionCode $VersionParts.Code `
        -ExpectedSignerSha256 $ExpectedSigner `
        -Since $BuildStarted `
         -VerifySignature:$VerifySignatures
      $ArtifactsByAbi[$Abi] = $Apk
    }

    $MissingAbis = @($ExpectedAbis | Where-Object { -not $ArtifactsByAbi.ContainsKey($_) })
    if ($MissingAbis.Count -gt 0 -or $ArtifactsByAbi.Count -ne $ExpectedAbis.Count) {
      throw "Incomplete ABI output for $($App.Name). Missing: $($MissingAbis -join ', ')."
    }

    if (-not (Test-Path -LiteralPath $DistPath -PathType Container)) {
      New-Item -ItemType Directory -Path $DistPath -Force -ErrorAction Stop | Out-Null
    }
    foreach ($Abi in $ExpectedAbis) {
      $Apk = $ArtifactsByAbi[$Abi]
      $Destination = Join-Path $DistPath "Colibry-$($App.Name)-$Abi.apk"
      $TemporaryDestination = "$Destination.$([guid]::NewGuid().ToString('N')).tmp"
      try {
        Copy-Item -LiteralPath $Apk.FullName -Destination $TemporaryDestination -Force -ErrorAction Stop
        Move-Item -LiteralPath $TemporaryDestination -Destination $Destination -Force -ErrorAction Stop
      } finally {
        if (Test-Path -LiteralPath $TemporaryDestination -PathType Leaf) {
          Remove-Item -LiteralPath $TemporaryDestination -Force -ErrorAction SilentlyContinue
        }
      }
      Assert-ZenithApkArtifact `
        -Path $Destination `
        -ExpectedFileName (Split-Path -Leaf $Destination) `
        -ExpectedAbi $Abi `
        -ExpectedVersion $VersionParts.Name `
        -ExpectedVersionCode $VersionParts.Code `
        -ExpectedSignerSha256 $ExpectedSigner `
        -Since $BuildStarted `
         -VerifySignature:$VerifySignatures
      Write-Host "  Copied: $(Split-Path -Leaf $Destination)" -ForegroundColor Green
    }

    $Global:Built++
    $Global:BuiltApps.Add($App)
  } catch {
    $FailureReason = $_.Exception.Message
    $FailureOutput = @($BuildOutput)
    $FailureOutput += $_
    Write-Host "FAILED: $($App.Name)" -ForegroundColor Red
    Write-CrashReport `
      -AppName $App.Name `
      -AppDir $App.Dir `
      -BuildCommand $BuildCommand `
      -FailureReason $FailureReason `
      -ExitCode $BuildExitCode `
      -Output $FailureOutput
    $Global:FailedApps.Add("$($App.Name): $FailureReason")
  } finally {
    if ($LocationPushed) {
      Pop-Location
    }
  }
}

foreach ($App in $Selected) {
  Build-App -App $App
}

$CollectScript = Join-Path $Root 'collect_arm64.ps1'
if ($Global:BuiltApps.Count -eq 0) {
  Write-Host '  Collection skipped: no apps built successfully.' -ForegroundColor Yellow
} elseif (Test-Path -LiteralPath $CollectScript -PathType Leaf) {
  Write-Host "`n========================================" -ForegroundColor Cyan
  Write-Host '  Collecting APKs...' -ForegroundColor Cyan
  Write-Host '========================================' -ForegroundColor Cyan
  $CollectionOutput = @()
  $CollectionExitCode = -1
  try {
    $SelectedNumbers = @($Global:BuiltApps | ForEach-Object { $_.Num.ToString() })
    & $CollectScript `
      -Since $RunStarted `
      -Selection $SelectedNumbers `
      -Abis $CollectAbis `
      -AllowDebugSigning:$AllowDebugSigning 2>&1 |
      Tee-Object -Variable CollectionOutput
    # PowerShell scripts report failure by throwing; LASTEXITCODE may still
    # contain an unrelated native command's status from a previous app.
    $CollectionExitCode = 0
    $CollectionOutput = @($CollectionOutput)
    if ($CollectionExitCode -ne 0) {
      throw "APK collection failed with exit code $CollectionExitCode."
    }
  } catch {
    $FailureReason = $_.Exception.Message
    $CollectionFailureOutput = @($CollectionOutput)
    $CollectionFailureOutput += $_
    Write-CrashReport `
      -AppName 'APK collection' `
      -AppDir $Root `
      -BuildCommand 'collect_arm64.ps1' `
      -FailureReason $FailureReason `
      -ExitCode $CollectionExitCode `
      -Output $CollectionFailureOutput
    $Global:CollectionFailure = $FailureReason
  }
} elseif ($Global:Built -gt 0) {
  Write-CrashReport `
    -AppName 'APK collection' `
    -AppDir $Root `
    -BuildCommand 'collect_arm64.ps1' `
    -FailureReason "Collection script not found: $CollectScript" `
    -ExitCode 1
  $Global:CollectionFailure = "Collection script not found: $CollectScript"
}

Write-Host "`n========================================" -ForegroundColor Cyan
if ($Global:FailedApps.Count -gt 0 -or $null -ne $Global:CollectionFailure) {
  Write-Host "  Apps: $Global:Built built, $($Global:FailedApps.Count) failed." -ForegroundColor Red
  foreach ($Failure in $Global:FailedApps) { Write-Host "  FAILED APP: $Failure" -ForegroundColor Red }
  if ($null -ne $Global:CollectionFailure) {
    Write-Host "  COLLECTION FAILED: $Global:CollectionFailure" -ForegroundColor Red
  }
  Write-Host "  Full failure details:" -ForegroundColor Yellow
  foreach ($ReportPath in $CrashReportPaths) {
    Write-Host "    $ReportPath" -ForegroundColor Yellow
  }
  Write-Host '========================================' -ForegroundColor Cyan
  exit 1
}

Write-Host "  $Global:Built app(s) built successfully!" -ForegroundColor Green
if ($Publish) {
  if ($Global:Built -ne $Selected.Count) { throw 'Incomplete selection; publication cancelled.' }
  Publish-ColibryRelease -Registry $Registry -Selected $Selected -Versions $Versions -Since $RunStarted
}
Write-Host '========================================' -ForegroundColor Cyan
