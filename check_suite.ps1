#requires -Version 7.0
[CmdletBinding()]
param(
  [string[]]$Selection = @('all'),
  [switch]$Analyze,
  [switch]$Test,
  [switch]$SkipIcons
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'release_helpers.ps1')
& (Join-Path $PSScriptRoot 'validate_apps.ps1')
& (Join-Path $PSScriptRoot 'audit_android_policies.ps1')
$Registry = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'apps.json') -Raw | ConvertFrom-Json
$Apps = @(Resolve-ZenithApps -Apps @($Registry.apps) -Selection $Selection)
if (-not $SkipIcons) { & (Join-Path $PSScriptRoot 'generate_icons.ps1') -Check }
$Failures = [System.Collections.Generic.List[string]]::new()
$Targets = @($Apps | ForEach-Object { Join-Path $PSScriptRoot $_.Dir })
if ($Selection -contains 'all') { $Targets += Join-Path $PSScriptRoot 'packages/zenith_ui' }
foreach ($Target in $Targets) {
  if (-not (Test-Path -LiteralPath (Join-Path $Target 'pubspec.yaml'))) {
    Write-Host "Native app: $Target (source checks only; no Gradle builds)."
    continue
  }
  if (-not $Analyze -and -not $Test) { continue }
  Push-Location -LiteralPath $Target
  try {
    if ($Analyze) {
      & flutter analyze --no-pub --no-fatal-infos
      if ($LASTEXITCODE -ne 0) { $Failures.Add("Analyze: $Target") }
    }
    if ($Test -and (Test-Path -LiteralPath (Join-Path $Target 'test'))) {
      & flutter test --no-pub
      if ($LASTEXITCODE -ne 0) { $Failures.Add("Tests: $Target") }
    }
  } finally { Pop-Location }
}
if ($Failures.Count) { throw ($Failures -join "`n") }
Write-Host 'Selected no-app-build checks passed. Native runtime behavior requires device verification.'
