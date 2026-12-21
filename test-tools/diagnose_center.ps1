#requires -Version 7.2
# Read the phone's installation result over Wireless debugging.
[CmdletBinding()]
param([string]$Serial, [switch]$Install)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Apk = Join-Path $Root 'dist/Colibry-Center-arm64-v8a.apk'
$Adb = Join-Path $env:LOCALAPPDATA 'Android/sdk/platform-tools/adb.exe'
if (!(Test-Path -LiteralPath $Adb)) { $Adb = (Get-Command adb -ErrorAction Stop).Source }
$Hash = (Get-FileHash -LiteralPath $Apk -Algorithm SHA256).Hash

function Get-CenterInstallFailure {
  # Android 16 retains the installer result even when Files only showed "invalid".
  # Keep unrelated sessions out of the report.
  $Dump = (& $Adb @Device shell dumpsys package installs) -join "`n"
  $Sessions = $Dump -split '(?m)^[ \t]*Session \d+:'
  for ($i = $Sessions.Count - 1; $i -gt 0; $i--) {
    $Session = $Sessions[$i] -replace '\r?\n[ \t]*', ' '
    if ($Session -notmatch '\bmAppPackageName=com\.colibry\.center(?:\s|$)') { continue }
    if ($Session -match 'mFinalStatus=(-\d+)\s+mFinalMessage=(.*?)\s+mParentSessionId=') {
      return "Center installer result $($Matches[1]): $($Matches[2])"
    }
    if ($Session -match 'mFinalStatus=1\s') { return }
  }
}

if (!$Serial) {
  Write-Host 'On the phone, open Developer options > Wireless debugging > Pair device with pairing code.'
  $Pair = Read-Host 'Pairing IP:port (Enter if already paired)'
  if ($Pair) {
    & $Adb pair $Pair.Trim()
    if ($LASTEXITCODE) { throw 'Pairing failed. Use the IP and port shown with the pairing code.' }
  }
  $Serial = (Read-Host 'IP:port on the main Wireless debugging screen (different from the pairing port)').Trim()
  if (!$Serial) { throw 'A device address is required.' }
  & $Adb connect $Serial
}
$Device = @('-s', $Serial)
if ((& $Adb @Device get-state) -ne 'device') { throw 'Phone not connected. Check the main Wireless debugging address.' }
$Model = & $Adb @Device shell getprop ro.product.model
$Android = & $Adb @Device shell getprop ro.build.version.release
$Abis = & $Adb @Device shell getprop ro.product.cpu.abilist
Write-Host "$Model | Android $Android | $Abis"
& $Adb @Device shell pm list packages -u --show-versioncode com.colibry.center

$Downloads = & $Adb @Device shell 'sha256sum /sdcard/Download/Colibry-Center-arm64-v8a*.apk 2>/dev/null'
if (!$Downloads) { Write-Host 'No Center APK found under its original name in Downloads.' }
foreach ($Line in $Downloads) {
  if ($Line -match '^([a-fA-F0-9]{64})\s+(.+)$') {
    $Status = if ($Matches[1] -eq $Hash) { 'matches the local APK' } else { 'DIFFERS from the local APK' }
    Write-Host "$($Matches[2]): $Status"
  }
}

if ($Install) {
  . (Join-Path $Root 'release_helpers.ps1')
  $Registry = Get-Content -LiteralPath (Join-Path $Root 'apps.json') -Raw | ConvertFrom-Json
  Assert-ZenithApkArtifact -Path $Apk -ExpectedAbi 'arm64-v8a' -VerifySignature -ExpectedSignerSha256 $Registry.signerSha256
  if ((Get-ZenithApkMetadata $Apk).PackageName -cne 'com.colibry.center') { throw 'Unexpected APK package.' }
  & $Adb @Device install --no-streaming -r $Apk
  if ($LASTEXITCODE) { throw 'Installation failed. Copy the Failure [...] line above.' }
  return
}

$Failure = Get-CenterInstallFailure
if ($Failure) { Write-Host $Failure; return }
$Start = & $Adb @Device shell 'date +%s'
if ($Start -notmatch '^\d+$') { throw 'Could not read the phone clock.' }
$null = Read-Host 'Retry installing Center in Files now. When the result appears, press Enter here'
$Failure = Get-CenterInstallFailure
if ($Failure) { Write-Host $Failure; return }
$Lines = @(& $Adb @Device logcat -d -b system -b main -v tag -T "${Start}.000" |
  Where-Object { $_ -match 'INSTALL_(FAILED|PARSE_FAILED)_|com\.colibry\.center' -and
    $_ -match 'PackageManager|PackageInstaller|PackageParser|INSTALL_(FAILED|PARSE_FAILED)_' } |
  Select-Object -Last 15)
if ($Lines) { $Lines }
else { Write-Host 'No matching installer messages. Retry with -Install to get a direct package manager result.' }
