#requires -Version 7.0
[CmdletBinding()]
param(
  [DateTime]$Since = [DateTime]::MinValue,
  [string[]]$Selection,
  [string[]]$Abis = @('arm64-v8a'),
  [switch]$AllowDebugSigning,
  [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
$RegistryPath = Join-Path $Root 'apps.json'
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
$AllApps = @($Registry.apps)
$ExpectedAbis = @($Registry.artifactAbis | ForEach-Object { [string]$_ })
$Abis = @($Abis | ForEach-Object { [string]$_ } | Select-Object -Unique)
$UnknownAbis = @($Abis | Where-Object { $ExpectedAbis -notcontains $_ })
if ($UnknownAbis.Count -gt 0) {
  throw "Unknown collection ABI(s): $($UnknownAbis -join ', '). Expected: $($ExpectedAbis -join ', ')."
}
$VersionParts = Get-ZenithVersionParts -Version ([string]$Registry.suiteVersion)
$DistPath = Join-Path $Root 'dist'
$ResolvedApps = @(Resolve-ZenithApps -Apps $AllApps -Selection $Selection)
if ($ValidateOnly) {
  $ResolvedApps | Select-Object Num, Name, Dir
  Write-Host "ABIs: $($Abis -join ', ')"
  return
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
$Apps = $ResolvedApps
if (Test-Path -LiteralPath $DistPath -PathType Container) {
  $LegacyArtifacts = @(Get-ChildItem -LiteralPath $DistPath -Filter 'Zenith-*.apk' -File)
  if ($LegacyArtifacts.Count -gt 0) {
    Write-Warning "Old Zenith-named APKs remain in $DistPath; they were not deleted or collected and are not current Colibry artifacts."
  }
}
foreach ($Directory in $Registry.excludedDirectories) {
  $ExcludedName = (Split-Path -Leaf $Directory) -replace '^Colibry ', ''
  foreach ($Abi in $Abis) {
    $OldArtifact = Join-Path $DistPath "Colibry-$ExcludedName-$Abi.apk"
    if (Test-Path -LiteralPath $OldArtifact -PathType Leaf) {
      Write-Warning "Excluded app artifact remains from an earlier run: $OldArtifact. It was not collected or deleted; do not treat it as current."
    }
  }
}
if (-not (Test-Path -LiteralPath $DistPath -PathType Container)) {
  New-Item -ItemType Directory -Path $DistPath -Force -ErrorAction Stop | Out-Null
}
$FailureMessages = [System.Collections.Generic.List[string]]::new()
foreach ($App in $Apps) {
  $AppPath = Join-Path $Root $App.Dir
  foreach ($Abi in $Abis) {
    $SourceName = "Colibry-$($App.Name)-$Abi.apk"
    $SourceApk = Join-Path (Join-Path $AppPath 'dist') $SourceName
    $Destination = Join-Path $DistPath $SourceName
    $TemporaryDestination = "$Destination.$([guid]::NewGuid().ToString('N')).tmp"

    try {
      Assert-ZenithApkArtifact `
        -Path $SourceApk `
        -ExpectedFileName $SourceName `
        -ExpectedAbi $Abi `
        -ExpectedVersion $VersionParts.Name `
        -ExpectedVersionCode $VersionParts.Code `
        -ExpectedSignerSha256 $ExpectedSigner `
        -Since $Since `
         -VerifySignature:$VerifySignatures

      Copy-Item -LiteralPath $SourceApk -Destination $TemporaryDestination -Force -ErrorAction Stop
      Move-Item -LiteralPath $TemporaryDestination -Destination $Destination -Force -ErrorAction Stop
      Assert-ZenithApkArtifact `
        -Path $Destination `
        -ExpectedFileName $SourceName `
        -ExpectedAbi $Abi `
        -ExpectedVersion $VersionParts.Name `
        -ExpectedVersionCode $VersionParts.Code `
        -ExpectedSignerSha256 $ExpectedSigner `
        -Since $Since `
         -VerifySignature:$VerifySignatures
      Write-Host "  Copied: $SourceName" -ForegroundColor Green
    } catch {
      if (Test-Path -LiteralPath $TemporaryDestination -PathType Leaf) {
        Remove-Item -LiteralPath $TemporaryDestination -Force -ErrorAction SilentlyContinue
      }
      [void]$FailureMessages.Add("$($App.Name) / ${Abi}: $($_.Exception.Message)")
      Write-Host "  MISSING, STALE, OR INVALID: $($App.Name) / $Abi. Any previous destination is unchanged unless replacement already began." -ForegroundColor Yellow
    }
  }
}

if ($FailureMessages.Count -gt 0) {
  throw "Collection failed for $($FailureMessages.Count) artifact(s): $($FailureMessages -join '; '). Existing files may be from an earlier run; verify them before use."
}

Write-Host "`nDone. APKs in: $DistPath" -ForegroundColor Cyan
