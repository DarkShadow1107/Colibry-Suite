#requires -Version 7.0
[CmdletBinding()]
param(
  [string]$RegistryPath = (Join-Path $PSScriptRoot 'apps.json'),
  [string]$ExpectedVersion,
  [int]$ExpectedAppCount = 0
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'release_helpers.ps1')

$ValidationErrors = [System.Collections.Generic.List[string]]::new()

function Add-ValidationError {
  param([Parameter(Mandatory = $true)] [string]$Message)
  [void]$ValidationErrors.Add($Message)
}

if (-not (Test-Path -LiteralPath $RegistryPath -PathType Leaf)) {
  throw "App registry not found: $RegistryPath"
}

try {
  $Registry = Get-Content -LiteralPath $RegistryPath -Raw | ConvertFrom-Json
} catch {
  throw "App registry is not valid JSON: $RegistryPath. $($_.Exception.Message)"
}

if ($null -eq $Registry) {
  throw "App registry is empty: $RegistryPath"
}

if ($Registry.PSObject.Properties.Name -notcontains 'schemaVersion' -or
    "$($Registry.schemaVersion)" -ne '1') {
  Add-ValidationError 'schemaVersion must be 1.'
}

$RegistryVersion = [string]$Registry.suiteVersion
if ([string]::IsNullOrWhiteSpace($RegistryVersion) -or
    $RegistryVersion -notmatch '^\d+\.\d+\.\d+\+\d+$') {
  Add-ValidationError 'suiteVersion must use semantic version plus build number, for example 0.95.0+95.'
}

if ([string]::IsNullOrWhiteSpace($ExpectedVersion)) {
  $ExpectedVersion = $RegistryVersion
}
if (-not [string]::IsNullOrWhiteSpace($ExpectedVersion) -and
    $RegistryVersion -ne $ExpectedVersion) {
  Add-ValidationError "suiteVersion '$RegistryVersion' does not match expected version '$ExpectedVersion'."
}

if ([string]::IsNullOrWhiteSpace([string]$Registry.channel)) {
  Add-ValidationError 'channel must not be empty.'
}

$ExpectedAbis = @('armeabi-v7a', 'arm64-v8a', 'x86_64')
$ArtifactAbis = @($Registry.artifactAbis | ForEach-Object { [string]$_ })
if ($ArtifactAbis.Count -ne $ExpectedAbis.Count -or
    (@($ArtifactAbis | Sort-Object) -join ',') -ne (@($ExpectedAbis | Sort-Object) -join ',')) {
  Add-ValidationError 'artifactAbis must contain exactly armeabi-v7a, arm64-v8a, and x86_64.'
}

$Apps = @($Registry.apps)
if ($ExpectedAppCount -gt 0 -and $Apps.Count -ne $ExpectedAppCount) {
  Add-ValidationError "apps must contain exactly $ExpectedAppCount entries; found $($Apps.Count)."
}

$SeenNumbers = @{}
$SeenDirectories = @{}
$SeenNames = @{}
$SeenPackages = @{}
$InvalidFileNameCharacters = [System.IO.Path]::GetInvalidFileNameChars()

foreach ($App in $Apps) {
  if ($null -eq $App) {
    Add-ValidationError 'apps contains a null entry.'
    continue
  }

  $Properties = @($App.PSObject.Properties.Name)
  $AppLabel = if ($Properties -contains 'Name') { [string]$App.Name } else { 'unnamed' }
  $DirectoryLabel = if ($Properties -contains 'Dir') { [string]$App.Dir } else { 'missing directory' }
  if ($Properties -contains 'Target' -and $App.Target -cnotin 'phone','wear') {
    Add-ValidationError "Invalid target for $AppLabel. Expected phone or wear."
  }
  foreach ($RequiredProperty in @('Num', 'Dir', 'Name')) {
    if ($Properties -notcontains $RequiredProperty) {
      Add-ValidationError "App entry is missing '$RequiredProperty'."
    }
  }
  if ($Properties -notcontains 'Num' -or
      $Properties -notcontains 'Dir' -or
      $Properties -notcontains 'Name') {
    continue
  }

  if ($App.Num -isnot [int] -and $App.Num -isnot [long]) {
    Add-ValidationError "App '$AppLabel' Num must be an integer."
  } else {
    $NumberKey = [string]$App.Num
    if ($SeenNumbers.ContainsKey($NumberKey)) {
      Add-ValidationError "Duplicate app Num: $NumberKey."
    } else {
      $SeenNumbers[$NumberKey] = $true
    }
    if ([int64]$App.Num -lt 1) {
      Add-ValidationError "App '$AppLabel' Num must be positive."
    }
  }

  if ($App.Dir -isnot [string] -or [string]::IsNullOrWhiteSpace($App.Dir)) {
    Add-ValidationError "App '$AppLabel' Dir must be a non-empty relative path."
    continue
  }
  if ([System.IO.Path]::IsPathRooted($App.Dir) -or
      $App.Dir -match '(^|[\\/])\.\.([\\/]|$)') {
    Add-ValidationError "App '$AppLabel' Dir must not be rooted or escape the workspace."
    continue
  }
  if ($App.Dir -match '[\\/]') {
    Add-ValidationError "App '$AppLabel' Dir must identify one workspace folder."
  }

  $DirectoryKey = $App.Dir.ToLowerInvariant()
  if ($SeenDirectories.ContainsKey($DirectoryKey)) {
    Add-ValidationError "Duplicate app directory: $DirectoryLabel."
  } else {
    $SeenDirectories[$DirectoryKey] = $true
  }

  if ($App.Name -isnot [string] -or [string]::IsNullOrWhiteSpace($App.Name)) {
    Add-ValidationError "App '$DirectoryLabel' Name must be a non-empty string."
    continue
  }
  if ($App.Name.IndexOfAny($InvalidFileNameCharacters) -ge 0) {
    Add-ValidationError "App '$DirectoryLabel' Name contains a filename character that cannot be used in artifacts."
  }

  $NameKey = $App.Name.ToLowerInvariant()
  if ($SeenNames.ContainsKey($NameKey)) {
    Add-ValidationError "Duplicate app Name: $AppLabel."
  } else {
    $SeenNames[$NameKey] = $true
  }

  $AppPath = Join-Path (Split-Path -Parent $RegistryPath) $App.Dir
  if (-not (Test-Path -LiteralPath $AppPath -PathType Container)) {
    Add-ValidationError "App directory does not exist: $DirectoryLabel."
    continue
  }

  if ($App.Package -cnotmatch '^com\.colibry\.[a-z][a-z0-9]*(\.[a-z][a-z0-9]*)*$' -or
      $SeenPackages.ContainsKey([string]$App.Package)) {
    Add-ValidationError "Invalid or duplicate package for $DirectoryLabel."
  } else { $SeenPackages[$App.Package] = $true }
  try { $null = Get-ColibryRelease $AppPath } catch { Add-ValidationError $_.Exception.Message }
  if ($App.Type -eq 'native') {
    if ($App.SupportedAbis -and ($App.SupportedAbis -join ',') -cne 'arm64-v8a') {
      Add-ValidationError "Unsupported ABI override for $DirectoryLabel."
    }
    $ProjectPath = Get-ZenithNativeProjectPath -Path $AppPath
    if (-not $ProjectPath) {
      Add-ValidationError "Native Gradle project missing for $DirectoryLabel."
      continue
    }
    $GradlePath = Join-Path $ProjectPath 'app\build.gradle.kts'
    if (-not (Test-Path -LiteralPath $GradlePath -PathType Leaf)) {
      Add-ValidationError "Native build file missing for $DirectoryLabel."
      continue
    }
    $Gradle = Get-Content -LiteralPath $GradlePath -Raw
    if ($Gradle -notmatch 'gradleProperty\("colibryCode"\)' -or $Gradle -notmatch 'gradleProperty\("colibryName"\)') {
      Add-ValidationError "Missing per-app release version overrides in $GradlePath."
    }
    continue
  }

  $PubspecPath = Join-Path $AppPath 'pubspec.yaml'
  if (-not (Test-Path -LiteralPath $PubspecPath -PathType Leaf)) {
    Add-ValidationError "pubspec.yaml is missing for $DirectoryLabel."
    continue
  }

  $Pubspec = Get-Content -LiteralPath $PubspecPath -Raw
  $VersionMatches = [regex]::Matches($Pubspec, '(?m)^\s*version:\s*([^\s#]+)')
  if ($VersionMatches.Count -ne 1) {
    Add-ValidationError "Could not find exactly one application version in $DirectoryLabel/pubspec.yaml."
  } elseif ($VersionMatches[0].Groups[1].Value -notmatch '^\d+\.\d+\.\d+\+\d+$') {
    Add-ValidationError "Invalid fallback version in $DirectoryLabel/pubspec.yaml."
  }
}

$ExcludedDirectories = @($Registry.excludedDirectories | ForEach-Object { [string]$_ })
foreach ($Excluded in $ExcludedDirectories) {
  if ($Excluded -notmatch '^(?:deprecated/)?Colibry [^\\/]+$' -or $Excluded -match '\.\.' -or
      $SeenDirectories.ContainsKey($Excluded.ToLowerInvariant())) {
    Add-ValidationError "Invalid or registered excluded directory: $Excluded."
  }
}
foreach ($Directory in Get-ChildItem -LiteralPath (Split-Path -Parent $RegistryPath) -Directory -Filter 'Colibry *') {
  if (-not $SeenDirectories.ContainsKey($Directory.Name.ToLowerInvariant()) -and $ExcludedDirectories -notcontains $Directory.Name) {
    # A proposal can include launcher artwork. Any project files or subfolders
    # still require registration before release.
    $Contents = @(Get-ChildItem -LiteralPath $Directory.FullName -Force)
    $ProjectFiles = @($Contents | Where-Object {
      $_.PSIsContainer -or $_.Name -notin @('PLAN.md', 'icon.svg', 'icon.png')
    })
    if ($Contents.Name -contains 'PLAN.md' -and $ProjectFiles.Count -eq 0) { continue }
    Add-ValidationError "App directory missing from registry: $($Directory.Name)."
  }
}

if ($ValidationErrors.Count -gt 0) {
  Write-Error -ErrorAction Continue "apps.json validation failed with $($ValidationErrors.Count) error(s)."
  foreach ($ValidationError in $ValidationErrors) {
    Write-Error -ErrorAction Continue "  $ValidationError"
  }
  throw 'Fix the registry before building or collecting release artifacts.'
}

Write-Host "apps.json validated: $($Apps.Count) apps with individual release versions; ABIs: $($ArtifactAbis -join ', ')." -ForegroundColor Green
