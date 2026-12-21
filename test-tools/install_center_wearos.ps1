#requires -Version 7.2
# Install the signed Colibry Center Wear OS APK over Android Wireless debugging.
[CmdletBinding()]
param(
  [string]$Serial,
  [string]$PairAddress,
  [string]$ApkPath
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($ApkPath)) {
  $ApkPath = Join-Path $Root 'dist/Colibry-Center-WearOS-armeabi-v7a.apk'
}
$ApkPath = (Resolve-Path -LiteralPath $ApkPath -ErrorAction Stop).Path

$Adb = Join-Path $env:LOCALAPPDATA 'Android/sdk/platform-tools/adb.exe'
if (-not (Test-Path -LiteralPath $Adb -PathType Leaf)) {
  $AdbCommand = Get-Command adb -ErrorAction Stop
  $Adb = $AdbCommand.Source
}

. (Join-Path $Root 'release_helpers.ps1')
$Registry = Get-Content -LiteralPath (Join-Path $Root 'apps.json') -Raw | ConvertFrom-Json
$App = @($Registry.apps | Where-Object Package -CEQ 'com.colibry.center.wear')
if ($App.Count -ne 1 -or $App[0].Target -cne 'wear') {
  throw 'Colibry Center WearOS is not uniquely registered as a Wear OS app in apps.json.'
}
$Version = Get-ColibryRelease (Join-Path $Root $App[0].Dir)

$Metadata = Get-ZenithApkMetadata -Path $ApkPath
if ($Metadata.PackageName -cne $App[0].Package) {
  throw "Wrong APK package '$($Metadata.PackageName)'; expected Colibry Center WearOS ($($App[0].Package))."
}
if (-not $Metadata.WatchRequired) {
  throw 'This is not a Wear OS APK; the watch feature is missing.'
}
if ($Metadata.NativeCode -and $Metadata.NativeCode.Trim() -ne "native-code: 'armeabi-v7a'") {
  throw "Expected an armeabi-v7a watch APK, found $($Metadata.NativeCode)."
}
Assert-ZenithApkArtifact -Path $ApkPath `
  -ExpectedFileName 'Colibry-Center-WearOS-armeabi-v7a.apk' -ExpectedAbi 'armeabi-v7a' `
  -ExpectedVersion $Version.Name -ExpectedVersionCode $Version.Code `
  -ExpectedSignerSha256 ([string]$Registry.signerSha256) -VerifySignature

$ApkHash = (Get-FileHash -LiteralPath $ApkPath -Algorithm SHA256).Hash.ToLowerInvariant()
$ApkBytes = (Get-Item -LiteralPath $ApkPath).Length
Write-Host "Verified: $($Metadata.PackageName) $($Metadata.VersionName) (API $($Metadata.MinSdk)+, $([math]::Round($ApkBytes / 1KB)) KB)"
Write-Host "SHA-256: $ApkHash"

function Test-AdbAddress {
  param([Parameter(Mandatory)] [string]$Address, [Parameter(Mandatory)] [string]$Label)
  if ($Address -notmatch '^(?<host>.+):(?<port>\d{1,5})$' -or
      [int]$Matches.port -lt 1 -or [int]$Matches.port -gt 65535) {
    throw "$Label must look like an IP address and port, for example 192.168.1.25:37123."
  }
}

if ([string]::IsNullOrWhiteSpace($Serial)) {
  if ([string]::IsNullOrWhiteSpace($PairAddress)) {
    Write-Host 'On the watch: Settings > Developer options > Wireless debugging > Pair new device.'
    $PairAddress = (Read-Host 'Pairing IP:port (press Enter if the watch is already paired)').Trim()
  }
  if ($PairAddress) {
    Test-AdbAddress -Address $PairAddress -Label 'Pairing address'
    Write-Host 'Enter the pairing code shown on the watch if ADB asks for it.'
    & $Adb pair $PairAddress
    if ($LASTEXITCODE -ne 0) { throw 'ADB pairing failed.' }
  }
  $Serial = (Read-Host 'Connection IP:port from the main Wireless debugging screen').Trim()
}

Test-AdbAddress -Address $Serial -Label 'Connection address'
& $Adb connect $Serial
if ($LASTEXITCODE -ne 0) { throw "ADB could not connect to $Serial." }
$Device = @('-s', $Serial)

$State = (& $Adb @Device get-state 2>&1 | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $State -ne 'device') {
  throw "Watch $Serial is not connected. Recheck Wireless debugging and enter its main-screen IP:port."
}

function Get-WearProperty {
  param([Parameter(Mandatory)] [string]$Name)
  $Value = (& $Adb @Device shell getprop $Name 2>&1 | Out-String).Trim()
  if ($LASTEXITCODE -ne 0) { throw "Could not read the watch's $Name." }
  return $Value
}

$Model = Get-WearProperty -Name 'ro.product.model'
$AndroidVersion = Get-WearProperty -Name 'ro.build.version.release'
$SdkText = Get-WearProperty -Name 'ro.build.version.sdk'
$Abis = Get-WearProperty -Name 'ro.product.cpu.abilist'
if ($SdkText -notmatch '^\d+$') { throw 'Could not read the watch Android API level.' }
$Sdk = [int]$SdkText
if ($Sdk -lt $Metadata.MinSdk) {
  throw "This watch uses Android API $Sdk; the APK requires API $($Metadata.MinSdk) or newer."
}
if (($Abis -split ',') -notcontains 'armeabi-v7a') {
  throw "The watch does not report armeabi-v7a support (reported: $Abis)."
}

$Features = (& $Adb @Device shell pm list features 2>&1 | Out-String)
if ($LASTEXITCODE -ne 0) { throw 'Could not read the watch hardware features.' }
if ($Features -notmatch '(?m)^\s*feature:android\.hardware\.type\.watch\s*$') {
  throw 'The connected device does not report the required Wear OS watch feature.'
}
Write-Host "Connected: $Model | Android $AndroidVersion (API $Sdk) | $Abis"

$Existing = @(& $Adb @Device shell pm list packages --show-versioncode $App[0].Package 2>&1)
if ($LASTEXITCODE -ne 0) { throw 'Could not check the installed Colibry Center WearOS version.' }
$ExistingLine = $Existing | Where-Object { [string]$_ -match 'versionCode:\s*\d+' } | Select-Object -First 1
if ($ExistingLine -and [string]$ExistingLine -match 'versionCode:\s*(\d+)') {
  Write-Host "Existing Center WearOS version code: $($Matches[1]). The script will try an in-place update; it will not uninstall the existing app."
}

Write-Host 'Installing Colibry Center WearOS…' -ForegroundColor Cyan
& $Adb @Device install --no-streaming -r $ApkPath
$InstallExitCode = $LASTEXITCODE
if ($InstallExitCode -ne 0) {
  throw "Watch installation failed with ADB exit code $InstallExitCode. The existing app was not uninstalled."
}

$Installed = @(& $Adb @Device shell pm list packages --show-versioncode $App[0].Package 2>&1)
if ($LASTEXITCODE -ne 0 -or -not ($Installed -match [regex]::Escape($App[0].Package))) {
  throw 'ADB reported success but Colibry Center WearOS was not listed as installed.'
}
$InstalledLine = $Installed | Where-Object { [string]$_ -match 'versionCode:\s*\d+' } | Select-Object -First 1
if ($InstalledLine -and [string]$InstalledLine -match 'versionCode:\s*(\d+)' -and
    [long]$Matches[1] -ne [long]$Metadata.VersionCode) {
  throw "The watch reports version code $($Matches[1]) after installation; expected $($Metadata.VersionCode)."
}
Write-Host "Installed Colibry Center WearOS successfully on ${Model}: $($Installed -join ' ')" -ForegroundColor Green
