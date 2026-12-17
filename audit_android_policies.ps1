#requires -Version 7.0
[CmdletBinding()]
param(
  [string]$RegistryPath = (Join-Path $PSScriptRoot 'apps.json')
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'release_helpers.ps1')
$AndroidNamespace = 'http://schemas.android.com/apk/res/android'
$SensitiveApps = @('Password Manager', 'Keyboard')

function Read-ZenithAndroidManifest {
  param([Parameter(Mandatory = $true)] [string]$Path)

  $Settings = [System.Xml.XmlReaderSettings]::new()
  $Settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
  $Settings.XmlResolver = $null
  $Document = [System.Xml.XmlDocument]::new()
  $Document.XmlResolver = $null
  $Text = Get-Content -LiteralPath $Path -Raw -ErrorAction Stop
  $TextReader = [System.IO.StringReader]::new($Text)
  $XmlReader = $null
  try {
    $XmlReader = [System.Xml.XmlReader]::Create($TextReader, $Settings)
    $Document.Load($XmlReader)
  } finally {
    if ($null -ne $XmlReader) {
      $XmlReader.Dispose()
    }
    $TextReader.Dispose()
  }

  $Document
}

function Get-ZenithAndroidAttribute {
  param(
    [Parameter(Mandatory = $true)] [System.Xml.XmlElement]$Element,
    [Parameter(Mandatory = $true)] [string]$Name
  )

  $Element.GetAttribute($Name, $AndroidNamespace)
}

if (-not (Test-Path -LiteralPath $RegistryPath -PathType Leaf)) {
  throw "App registry not found: $RegistryPath"
}

try {
  $Registry = Get-Content -LiteralPath $RegistryPath -Raw | ConvertFrom-Json
} catch {
  throw "App registry is not valid JSON: $RegistryPath. $($_.Exception.Message)"
}

$Apps = @($Registry.apps)
& (Join-Path $PSScriptRoot 'validate_apps.ps1') -RegistryPath $RegistryPath

$RegistryRoot = [IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($RegistryPath))
$Failures = [System.Collections.Generic.List[string]]::new()

foreach ($App in $Apps) {
  if ($null -eq $App -or
      [string]::IsNullOrWhiteSpace([string]$App.Dir) -or
      [string]::IsNullOrWhiteSpace([string]$App.Name)) {
    throw 'Each included app must have a non-empty Dir and Name.'
  }

  $AppPath = Join-Path $RegistryRoot ([string]$App.Dir)
  $ProjectPath = if ($App.Type -eq 'native') { Get-ZenithNativeProjectPath -Path $AppPath } else { Join-Path $AppPath 'android' }
  $ManifestPath = Join-Path $ProjectPath 'app\src\main\AndroidManifest.xml'
  $AppIssues = [System.Collections.Generic.List[string]]::new()

  if (-not (Test-Path -LiteralPath $ManifestPath -PathType Leaf)) {
    [void]$AppIssues.Add('manifest missing')
  } else {
    try {
      $Document = Read-ZenithAndroidManifest -Path $ManifestPath
      $Application = $Document.SelectSingleNode('/manifest/application')
      if ($null -eq $Application -or $Application -isnot [System.Xml.XmlElement]) {
        throw 'manifest has no application element'
      }

      $Icon = Get-ZenithAndroidAttribute -Element $Application -Name 'icon'
      $RoundIcon = Get-ZenithAndroidAttribute -Element $Application -Name 'roundIcon'
      $Cleartext = Get-ZenithAndroidAttribute -Element $Application -Name 'usesCleartextTraffic'
      $AllowBackup = Get-ZenithAndroidAttribute -Element $Application -Name 'allowBackup'

      if ([string]::IsNullOrWhiteSpace($Icon)) {
        [void]$AppIssues.Add('missing android:icon')
      }
      if ([string]::IsNullOrWhiteSpace($RoundIcon)) {
        [void]$AppIssues.Add('missing android:roundIcon')
      }
      if ($Cleartext.Trim() -ieq 'true') {
        [void]$AppIssues.Add('android:usesCleartextTraffic=true')
      }
      if ($SensitiveApps -contains [string]$App.Name -and $AllowBackup.Trim() -ine 'false') {
        $BackupValue = if ([string]::IsNullOrWhiteSpace($AllowBackup)) { '<missing>' } else { $AllowBackup.Trim() }
        [void]$AppIssues.Add("android:allowBackup must be false for sensitive app (found $BackupValue)")
      }
    } catch {
      [void]$AppIssues.Add("manifest parse error: $($_.Exception.Message)")
    }
  }

  if ($AppIssues.Count -eq 0) {
    Write-Host ("{0,-20} PASS" -f $App.Name) -ForegroundColor Green
  } else {
    $IssueText = $AppIssues -join '; '
    Write-Host ("{0,-20} FAIL: {1}" -f $App.Name, $IssueText) -ForegroundColor Red
    foreach ($Issue in $AppIssues) {
      [void]$Failures.Add("$($App.Name): $Issue")
    }
  }
}

if ($Failures.Count -gt 0) {
  Write-Error -ErrorAction Continue "Android policy audit failed with $($Failures.Count) issue(s)."
  foreach ($Failure in $Failures) {
    Write-Error -ErrorAction Continue "  $Failure"
  }
  throw 'Fix the Android manifest policy violations before release.'
}

Write-Host "Android policy audit passed: $($Apps.Count) included app manifests checked." -ForegroundColor Cyan
