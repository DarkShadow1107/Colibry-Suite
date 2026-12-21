#requires -Version 7.0
[CmdletBinding()]
param(
  [string]$OutputPath = (Join-Path $PSScriptRoot 'release-manifest.json'),
  [DateTime]$Since = [DateTime]::MinValue,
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

try {
  $Registry = Get-Content -LiteralPath $RegistryPath -Raw | ConvertFrom-Json
} catch {
  throw "Could not read validated app registry '$RegistryPath'. $($_.Exception.Message)"
}

$Apps = @($Registry.apps)
$ExpectedAbis = @($Registry.artifactAbis | ForEach-Object { [string]$_ })
if ($ExpectedAbis.Count -ne 3) {
  throw "The validated registry must define exactly three artifact ABIs; found $($ExpectedAbis.Count)."
}

$SigningMode = if ($AllowDebugSigning) { 'debug-diagnostic' } else { 'production' }
if ($ValidateOnly) {
  $Apps | Select-Object Num, Name, Dir
  return
}

# This check intentionally runs even when no APKs are present. A release audit
# must not silently become a publishable run without the private signing hook.
Assert-ZenithProductionSigning -AllowDebugSigning:$AllowDebugSigning
$ExpectedSigner = if (-not $AllowDebugSigning) { Get-ZenithConfiguredSignerSha256 }

$AaptPath = Find-ZenithSdkTool -Name 'aapt'
if ([string]::IsNullOrWhiteSpace($AaptPath)) {
  throw 'Android build-tools aapt is required for APK metadata validation.'
}

$ApkSignerPath = Find-ZenithSdkTool -Name 'apksigner'
$VerifySignatures = $true
if ([string]::IsNullOrWhiteSpace($ApkSignerPath)) {
  if ($AllowDebugSigning) {
    Write-Warning 'apksigner was not found; local diagnostic artifacts will be checked for metadata but not cryptographically verified.'
    $VerifySignatures = $false
  } else {
    throw 'Android build-tools apksigner is required for release APK signature validation.'
  }
}

function Format-ZenithUtc {
  param([Parameter(Mandatory = $true)] [DateTime]$Value)

  $Value.ToUniversalTime().ToString('o', [Globalization.CultureInfo]::InvariantCulture)
}

function Get-ZenithSigningCertificateSummary {
  param(
    [Parameter(Mandatory = $true)] [string]$SignerPath,
    [Parameter(Mandatory = $true)] [string]$ApkPath
  )

  $VerificationOutput = @(& $SignerPath verify --print-certs --verbose $ApkPath 2>&1)
  $VerificationExitCode = $LASTEXITCODE
  if ($VerificationExitCode -ne 0) {
    throw "apksigner rejected '$ApkPath' (exit code $VerificationExitCode): $($VerificationOutput -join ' ')"
  }

  $Summary = [ordered]@{}
  $SignerCount = 0
  foreach ($Line in $VerificationOutput) {
    $Text = ([string]$Line).Trim()
    if ($Text -match '^Signer #\d+ certificate DN:\s*(.+)$' -and
        -not $Summary.Contains('distinguishedName')) {
      $Summary['distinguishedName'] = $Matches[1].Trim()
    } elseif ($Text -match '^Signer #\d+ certificate SHA-256 digest:\s*([0-9a-fA-F]{64})$') {
      $SignerCount++
      if (-not $Summary.Contains('sha256Digest')) {
        $Summary['sha256Digest'] = $Matches[1]
      }
    } elseif ($Text -match '^Signer #\d+ certificate SHA-1 digest:\s*(.+)$' -and
        -not $Summary.Contains('sha1Digest')) {
      $Summary['sha1Digest'] = $Matches[1].Trim()
    } elseif ($Text -match '^Signer #\d+ certificate MD5 digest:\s*(.+)$' -and
        -not $Summary.Contains('md5Digest')) {
      $Summary['md5Digest'] = $Matches[1].Trim()
    }
  }

  if ($SignerCount -ne 1) {
    throw "Expected one signing certificate for '$ApkPath'; found $SignerCount."
  }

  [pscustomobject]$Summary
}

$Failures = [System.Collections.Generic.List[string]]::new()
$Entries = [System.Collections.Generic.List[object]]::new()
$PackageNames = @{}
$MinimumSdks = @{}

$ExpectedEntryCount = 0
foreach ($App in $Apps) {
  $AppPath = Join-Path $Root ([string]$App.Dir)
  $VersionParts = Get-ColibryRelease $AppPath
  $DistPath = Join-Path $AppPath 'dist'
  $AppKey = [string]$App.Num

  foreach ($Abi in $ExpectedAbis) {
    if ($App.SupportedAbis -and $Abi -notin $App.SupportedAbis) { continue }
    $ExpectedEntryCount++
    $ExpectedFileName = "Colibry-$($App.Name)-$Abi.apk"
    $ArtifactPath = Join-Path $DistPath $ExpectedFileName

    try {
      Assert-ZenithApkArtifact `
        -Path $ArtifactPath `
        -ExpectedFileName $ExpectedFileName `
        -ExpectedAbi $Abi `
        -ExpectedVersion $VersionParts.Name `
        -ExpectedVersionCode $VersionParts.Code `
        -Since $Since

      $ArtifactBefore = Get-Item -LiteralPath $ArtifactPath -ErrorAction Stop
      $Metadata = Get-ZenithApkMetadata -Path $ArtifactPath
      if ($Metadata.PackageName -cne $App.Package) { throw "Unexpected package in $ArtifactPath" }
      if ($PackageNames.ContainsKey($AppKey)) {
        if ($PackageNames[$AppKey] -ne $Metadata.PackageName) {
          throw "APK '$ArtifactPath' has packageName $($Metadata.PackageName), expected $($PackageNames[$AppKey]) for all $($App.Name) ABIs."
        }
      } else {
        $PackageNames[$AppKey] = $Metadata.PackageName
      }
      if ($MinimumSdks.ContainsKey($AppKey) -and $MinimumSdks[$AppKey] -ne $Metadata.MinSdk) {
        throw "APK '$ArtifactPath' has minimum SDK $($Metadata.MinSdk), expected $($MinimumSdks[$AppKey]) for all $($App.Name) ABIs."
      }
      $MinimumSdks[$AppKey] = $Metadata.MinSdk

      $Hash = Get-FileHash -LiteralPath $ArtifactPath -Algorithm SHA256
      $CertificateSummary = $null
      if ($VerifySignatures) {
        $CertificateSummary = Get-ZenithSigningCertificateSummary `
          -SignerPath $ApkSignerPath `
          -ApkPath $ArtifactPath
        if ($ExpectedSigner -and $CertificateSummary.sha256Digest -ne $ExpectedSigner) {
          throw "APK '$ArtifactPath' is signed by a different certificate than the configured release key."
        }
      }

      $ArtifactAfter = Get-Item -LiteralPath $ArtifactPath -ErrorAction Stop
      if ($ArtifactBefore.Length -ne $ArtifactAfter.Length -or
          $ArtifactBefore.LastWriteTimeUtc.Ticks -ne $ArtifactAfter.LastWriteTimeUtc.Ticks) {
        throw "APK changed while it was being audited: $ArtifactPath"
      }

      $Entry = [ordered]@{
        appName = [string]$App.Name
        directory = [string]$App.Dir
        packageName = [string]$Metadata.PackageName
        versionName = [string]$Metadata.VersionName
        versionCode = [string]$Metadata.VersionCode
        minSdk = [int]$Metadata.MinSdk
        abi = [string]$Abi
        sizeBytes = [int64]$ArtifactAfter.Length
        sha256 = [string]$Hash.Hash
        lastWriteTimeUtc = Format-ZenithUtc -Value $ArtifactAfter.LastWriteTimeUtc
      }
      if ($null -ne $CertificateSummary) {
        $Entry['signingCertificateSummary'] = $CertificateSummary
      }

      [void]$Entries.Add([pscustomobject]$Entry)
      Write-Host "Validated: $($App.Name) / $Abi" -ForegroundColor Green
    } catch {
      [void]$Failures.Add("$($App.Name) / ${Abi}: $($_.Exception.Message)")
    }
  }
}

if ($Failures.Count -gt 0 -or $Entries.Count -ne $ExpectedEntryCount) {
  Write-Error -ErrorAction Continue "Release manifest audit failed for $($Failures.Count) artifact(s)."
  foreach ($Failure in $Failures) {
    Write-Error -ErrorAction Continue "  $Failure"
  }
  throw 'No release manifest was written because the artifact set is incomplete or invalid.'
}

if ([string]::IsNullOrWhiteSpace($OutputPath)) {
  throw 'OutputPath must not be empty.'
}

$ResolvedOutputPath = if ([IO.Path]::IsPathRooted($OutputPath)) {
  [IO.Path]::GetFullPath($OutputPath)
} else {
  [IO.Path]::GetFullPath((Join-Path $Root $OutputPath))
}
$OutputDirectory = Split-Path -Parent $ResolvedOutputPath
if (Test-Path -LiteralPath $ResolvedOutputPath -PathType Container) {
  throw "OutputPath is a directory, not a file: $ResolvedOutputPath"
}
if (-not (Test-Path -LiteralPath $OutputDirectory -PathType Container)) {
  New-Item -ItemType Directory -Path $OutputDirectory -Force -ErrorAction Stop | Out-Null
}

$Manifest = [ordered]@{
  generatedAtUtc = Format-ZenithUtc -Value ([DateTime]::UtcNow)
  suiteVersion = [string]$Registry.suiteVersion
  channel = [string]$Registry.channel
  signingMode = $SigningMode
  artifacts = @($Entries.ToArray())
}
$Json = $Manifest | ConvertTo-Json -Depth 8 -EscapeHandling EscapeNonAscii
$TemporaryOutputPath = Join-Path $OutputDirectory ".release-manifest.$([guid]::NewGuid().ToString('N')).tmp"
$Utf8NoBom = [System.Text.UTF8Encoding]::new($false)

try {
  [IO.File]::WriteAllText($TemporaryOutputPath, $Json, $Utf8NoBom)
  [IO.File]::Move($TemporaryOutputPath, $ResolvedOutputPath, $true)
} finally {
  if (Test-Path -LiteralPath $TemporaryOutputPath -PathType Leaf) {
    Remove-Item -LiteralPath $TemporaryOutputPath -Force -ErrorAction SilentlyContinue
  }
}

Write-Host "Release manifest written atomically: $ResolvedOutputPath" -ForegroundColor Cyan
Write-Host "  $($Entries.Count) artifacts; signing mode: $SigningMode" -ForegroundColor Cyan
