#requires -Version 7.0
$Root = Split-Path -Parent $PSScriptRoot
. (Join-Path $Root 'release_helpers.ps1')
. (Join-Path $Root 'github_release.ps1')
$Apps = @((Get-Content -LiteralPath (Join-Path $Root 'apps.json') -Raw | ConvertFrom-Json).apps)

Describe 'Independent beta releases' {
  It 'chooses the largest numeric code and rejects ambiguous release notes' {
    $Folder = Join-Path $TestDrive 'releases'
    New-Item -ItemType Directory -Path $Folder | Out-Null
    Set-Content "$Folder/0.9.0+99.md" 'Older'
    Set-Content "$Folder/0.10.0+100.md" 'Newest'
    (Get-ColibryRelease $TestDrive).Notes | Should Be 'Newest'
    Set-Content "$Folder/1.0.0+100.md" 'Duplicate'
    $Failure = ''
    try { Get-ColibryRelease $TestDrive } catch { $Failure = $_.Exception.Message }
    $Failure | Should Match 'duplicate Android build number'
  }
  It 'rejects a changed payload even when the JSON looks valid' {
    $Key = [Security.Cryptography.RSA]::Create(2048)
    try {
      $Envelope = Protect-ColibryCatalog @{schema=1;channel='Beta';revision=1;apps=@()} $Key | ConvertFrom-Json
      (Read-ColibryCatalog $Envelope $Key 'beta-1').revision | Should Be 1
      $Envelope.payload = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('{"revision":2}'))
      $Failure = ''
      try { Read-ColibryCatalog $Envelope $Key 'beta-2' } catch { $Failure = $_.Exception.Message }
      $Failure | Should Match 'signature verification'
    } finally { $Key.Dispose() }
  }
  It 'replaces only changed packages and rejects downgrades' {
    $Registry = @{apps=$Apps}
    $Previous = @{apps=@(
      @{packageName='com.colibry.keyboard';tag='beta-1';versionCode=2095;build=95}
      @{packageName='com.colibry.center';tag='beta-1';versionCode=2095;build=95}
    )}
    $Entry = @{packageName='com.colibry.center';tag='beta-2';versionCode=2096;build=96}
    $Merged = @(Merge-ColibryEntries $Registry $Previous @($Entry))
    $Merged.Count | Should Be 2
    $Merged[0].tag | Should Be 'beta-1'
    $Merged[1].versionCode | Should Be 2096
    $Entry.versionCode = 2094
    $Failure = ''
    try { Merge-ColibryEntries $Registry $Previous @($Entry) } catch { $Failure = $_.Exception.Message }
    $Failure | Should Match 'higher build number'
  }
  It 'simulates a full draft, verified uploads, then publication; a bad digest leaves the draft unpublished' {
    # Isolate all files and functions from the working tree, credentials and GitHub.
    $Sandbox = Join-Path $TestDrive 'publisher'
    $Dist = Join-Path $Sandbox 'dist'
    New-Item -ItemType Directory -Path $Dist -Force | Out-Null
    Copy-Item (Join-Path $Root 'github_release.ps1') $Sandbox
    . (Join-Path $Sandbox 'github_release.ps1')
    $Registry = @{repository='example/fixture'; apps=$Apps}
    $Versions = @{}
    foreach ($App in $Apps) {
      $Versions[$App.Name] = Get-ColibryRelease (Join-Path $Root $App.Dir)
      Set-Content -LiteralPath "$Dist/Colibry-$($App.Name)-arm64-v8a.apk" -Value $App.Package
    }
    $Wear = Join-Path $Sandbox 'Colibry Watch/dist'
    New-Item -ItemType Directory -Path $Wear -Force | Out-Null
    Set-Content -LiteralPath "$Wear/Colibry-Watch-wear.apk" -Value 'com.colibry.watch'
    $Calls = [Collections.Generic.List[string]]::new()
    $Key = [Security.Cryptography.RSA]::Create(2048)
    $Pub = $Key.ExportParameters($false)
    function Get-ColibryGitHubHeaders { @{} }
    function Get-ColibryCatalogKey { $Key }
    function Assert-ZenithApkArtifact {}
    function Get-ZenithApkMetadata($Path) {
      @{PackageName=(Get-Content -LiteralPath $Path); VersionName='0.95.0'; VersionCode=95
        WatchRequired=($Path -match '-wear(os)?-'); NativeCode="native-code: 'arm64-v8a'"; MinSdk=26}
    }
    function Invoke-RestMethod($Uri,$Headers,$Method,$ContentType,$Body,$InFile) {
      if (!$Method) { return @() }
      if ($Method -eq 'Patch') {
        $Calls.Add('publish')
        return @{draft=$false;prerelease=$true;tag_name='beta-1'}
      }
      if (!$InFile) {
        $Details = $Body | ConvertFrom-Json
        if (!$Details.draft -or !$Details.prerelease -or !$Details.body.Contains($Versions['Center'].Notes)) {
          throw 'Missing draft flag, beta flag or release notes'
        }
        $Calls.Add('draft')
        return @{id=10}
      }
      $Name = ($Uri -split 'name=')[-1]
      $Calls.Add($Name)
      $Digest = if ($BadDigest) { 'invalid' } else { (Get-FileHash -LiteralPath $InFile).Hash }
      @{name=$Name;state='uploaded';digest="sha256:$Digest"}
    }
    $BadDigest = $false
    Publish-ColibryRelease $Registry $Apps $Versions ([datetime]::MinValue) 6>$null
    $Calls[0] | Should Be 'draft'
    $Calls.Count | Should Be 24
    $Calls[-2] | Should Be 'colibry-catalog.json'
    $Calls[-1] | Should Be 'publish'
    $Key = [Security.Cryptography.RSA]::Create()
    $Key.ImportParameters($Pub)
    $Catalog = Read-ColibryCatalog (Get-Content "$Dist/colibry-catalog.json" -Raw | ConvertFrom-Json) $Key 'beta-1'
    $Key.Dispose()
    $Catalog.apps.Count | Should Be 20
    $Catalog.apps[14].wearCompanion.target | Should Be 'wear'
    $Catalog.apps[11].asset | Should Be 'Colibry-Password-Manager-arm64-v8a.apk'
    $Calls.Clear()
    $Key = [Security.Cryptography.RSA]::Create(2048)
    $BadDigest = $true
    $Failure = ''
    try { Publish-ColibryRelease $Registry $Apps $Versions ([datetime]::MinValue) 6>$null } catch { $Failure = $_.Exception.Message }
    $Failure | Should Match 'SHA-256'
    $Calls.Count | Should Be 2
    $Calls[0] | Should Be 'draft'
  }
}

Describe 'Registry-driven app selection' {
  It 'includes every app without changing existing numeric selections' {
    @(Resolve-ZenithApps -Apps $Apps -Selection all).Count | Should Be 20
    @(Resolve-ZenithApps -Apps $Apps -Selection '20')[0].Name | Should Be 'Center'
    @(Resolve-ZenithApps -Apps $Apps -Selection '13')[0].Name | Should Be 'Desktop'
    @(Resolve-ZenithApps -Apps $Apps -Selection 'Weather,Island').Count | Should Be 2
    @(Resolve-ZenithApps -Apps $Apps -Selection '0').Count | Should Be 20
    foreach ($Name in @('Audio', 'Converter', 'Messages', '21')) {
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
