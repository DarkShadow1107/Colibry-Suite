#requires -Version 7.0
[CmdletBinding()]
param([switch]$Check)
$ErrorActionPreference = 'Stop'
$Generator = Join-Path $PSScriptRoot 'branding/generate_icons.py'
if (-not (Test-Path -LiteralPath (Split-Path -Parent $Generator) -PathType Container)) { throw 'Branding directory is missing.' }
if (-not (Get-Command python -ErrorAction SilentlyContinue)) { throw 'Python and Pillow are required for icon generation.' }
$Arguments = @($Generator)
if ($Check) { $Arguments += '--check' }
& python @Arguments
if ($LASTEXITCODE -ne 0) { throw "Icon generation/check failed with exit code $LASTEXITCODE" }
