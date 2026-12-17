#requires -Version 7.0
$Root = Split-Path -Parent $PSScriptRoot
. (Join-Path $Root 'release_helpers.ps1')
$Apps = @((Get-Content -LiteralPath (Join-Path $Root 'apps.json') -Raw | ConvertFrom-Json).apps)

Describe 'Registry-driven app selection' {
  It 'includes every app without changing existing numeric selections' {
    @(Resolve-ZenithApps -Apps $Apps -Selection all).Count | Should Be 19
    @(Resolve-ZenithApps -Apps $Apps -Selection '13')[0].Name | Should Be 'Desktop'
    @(Resolve-ZenithApps -Apps $Apps -Selection 'Weather,Island').Count | Should Be 2
    @(Resolve-ZenithApps -Apps $Apps -Selection '0').Count | Should Be 19
    foreach ($Name in @('Audio', 'Converter', 'Messages', '20')) {
      $Rejected = $false
      try { $null = Resolve-ZenithApps -Apps $Apps -Selection $Name -ErrorAction Stop }
      catch { $Rejected = $true }
      $Rejected | Should Be $true
    }
  }
  It 'preserves names and paths with spaces and deduplicates selections' {
    $Selected = @(Resolve-ZenithApps -Apps $Apps -Selection @('Password Manager', 'Colibry Calendar', '1'))
    $Selected.Count | Should Be 2
    $Selected[0].Name | Should Be 'Password Manager'
    $Selected[1].Name | Should Be 'Calendar'
  }
  It 'accepts numeric whitespace lists' {
    @(Resolve-ZenithApps -Apps $Apps -Selection '1 16 19').Count | Should Be 3
  }
  It 'locates both native Gradle project layouts and Island outputs' {
    (Get-ZenithNativeProjectPath -Path (Join-Path $Root 'Colibry Island')) | Should Be (Join-Path $Root 'Colibry Island')
    (Get-ZenithNativeProjectPath -Path (Join-Path $Root 'Colibry Desktop')) | Should Be (Join-Path $Root 'Colibry Desktop/android')
    (Find-ZenithNativeOutputPath -AppPath (Join-Path $Root 'Colibry Island')) | Should Be (Join-Path $Root 'Colibry Island/app/build/outputs/apk/release')
  }
  It 'uses Colibry artifact filenames in build, collection, and manifest scripts' {
    foreach ($Script in @('build_all.ps1', 'collect_arm64.ps1', 'release_manifest.ps1')) {
      (Get-Content -LiteralPath (Join-Path $Root $Script) -Raw) | Should Match 'Colibry-'
    }
  }
  It 'rejects an invalid explicit native JDK override' {
    $Previous = $env:COLIBRY_JAVA_HOME
    try {
      $env:COLIBRY_JAVA_HOME = Join-Path $TestDrive 'missing-jdk'
      $Rejected = $false
      try { $null = Find-ZenithJavaHome } catch { $Rejected = $true }
      $Rejected | Should Be $true
    } finally { $env:COLIBRY_JAVA_HOME = $Previous }
  }
  It 'finds the SDK from ANDROID_HOME when platform 36 is present' {
    $Previous = $env:ANDROID_HOME
    try {
      $Sdk = Join-Path $TestDrive 'android-sdk'
      $Platform = Join-Path $Sdk 'platforms/android-36'
      New-Item -ItemType Directory -Path $Platform -Force | Out-Null
      New-Item -ItemType File -Path (Join-Path $Platform 'android.jar') -Force | Out-Null
      $env:ANDROID_HOME = $Sdk
      (Find-ZenithSdkRoot) | Should Be $Sdk
    } finally { $env:ANDROID_HOME = $Previous }
  }
  It 'rejects an invalid mixed selections rather than running a partial set' {
    $Rejected = $false
    try { $null = Resolve-ZenithApps -Apps $Apps -Selection 'Weather,Unknown' -ErrorAction Stop }
    catch { $Rejected = $true }
    $Rejected | Should Be $true
  }
  It 'rejects an incomplete Fedora runtime before packaging' {
    $Missing = Join-Path $TestDrive 'missing-runtime'
    $MissingThrew = $false
    try { $null = Assert-ZenithFedoraRuntime -Checkout $Missing } catch { $MissingThrew = $true }
    $MissingThrew | Should Be $true

    $Bad = Join-Path $TestDrive 'bad-runtime'
    $Binaries = Join-Path $Bad 'android/proot-engine/src/main/jniLibs/arm64-v8a'
    New-Item -ItemType Directory -Path $Binaries -Force | Out-Null
    New-Item -ItemType File -Path (Join-Path $Bad 'LICENSE') -Force | Out-Null
    foreach ($Name in @('libpr-cli.so', 'libproot-loader.so', 'libproot.so')) {
      Set-Content -LiteralPath (Join-Path $Binaries $Name) -Value 'not-the-pinned-binary'
    }
    $HashThrew = $false
    try { $null = Assert-ZenithFedoraRuntime -Checkout $Bad } catch { $HashThrew = $true }
    $HashThrew | Should Be $true
  }
  It 'ships the pinned Fedora runtime for self-contained Desktop builds' {
    $Bundled = Assert-ZenithFedoraRuntime -Checkout (Join-Path $Root 'third_party/pr')
    (Split-Path -Leaf $Bundled) | Should Be 'arm64-v8a'
    @(Get-ChildItem -LiteralPath $Bundled -File).Count | Should Be 3
  }
  It 'rejects an ABI outside the registry before collecting' {
    $CollectThrew = $false
    try { & (Join-Path $Root 'collect_arm64.ps1') -Abis x86 -ValidateOnly } catch { $CollectThrew = $true }
    $CollectThrew | Should Be $true

    $BuildThrew = $false
    try { & (Join-Path $Root 'build_all.ps1') -CollectAbis x86 -ValidateOnly } catch { $BuildThrew = $true }
    $BuildThrew | Should Be $true
  }
  It 'parses every maintained PowerShell entry point' {
    $Scripts = @(Get-ChildItem -LiteralPath $Root -Filter '*.ps1' -File)
    $Scripts += Get-Item -LiteralPath (Join-Path $Root 'Colibry Browser/tools/generate_icons.ps1')
    foreach ($Script in $Scripts) {
      $Tokens = $null; $Errors = $null
      $null = [System.Management.Automation.Language.Parser]::ParseFile($Script.FullName, [ref]$Tokens, [ref]$Errors)
      @($Errors).Count | Should Be 0
    }
  }
}
