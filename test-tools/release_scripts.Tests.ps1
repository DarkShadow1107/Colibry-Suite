#requires -Version 7.0
$Root = Split-Path -Parent $PSScriptRoot
. (Join-Path $Root 'release_helpers.ps1')
. (Join-Path $Root 'github_release.ps1')
$Apps = @((Get-Content -LiteralPath (Join-Path $Root 'apps.json') -Raw | ConvertFrom-Json).apps)

Describe 'Independent beta releases' {
  It 'offers verification by default and publishes only the chosen apps from the interactive menu' {
    $Sandbox = Join-Path $TestDrive 'menu'
    $Dist = Join-Path $Sandbox 'dist'
    New-Item -ItemType Directory -Path $Dist -Force | Out-Null
    Copy-Item (Join-Path $Root 'github_release.ps1') $Sandbox
    . (Join-Path $Sandbox 'github_release.ps1')
    $Registry = @{apps=$Apps}
    foreach ($Name in 'Keyboard','Center') {
      Set-Content -LiteralPath "$Dist/Colibry-$Name-arm64-v8a.apk" -Value 'fixture'
    }
    $Answers = [Collections.Generic.Queue[string]]::new([string[]]@(
      '0', '17,20', '', 'Center', 'T', '2025-01-02T03:04:05', 'P', 'A'
    ))
    function Read-Host { $Answers.Dequeue() }
    # All includes missing artifacts; re-prompt rather than releasing a subset.
    $Preview = Read-ColibryReleaseMenu $Registry 3>$null 6>$null
    ($Preview.Apps.Name -join ',') | Should Be 'Keyboard,Center'
    $Preview.Publish | Should Be $false
    $Publish = Read-ColibryReleaseMenu $Registry 6>$null
    $Publish.Apps.Count | Should Be 1
    $Publish.Apps[0].Name | Should Be 'Center'
    $Publish.Since.ToString('s') | Should Be '2025-01-02T03:04:05'
    $Publish.Publish | Should Be $true
    $Aborted = Read-ColibryReleaseMenu $Registry 6>$null
    ($null -eq $Aborted) | Should Be $true
  }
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
    function Read-Host { throw 'The build script must never see a release prompt.' }
    . (Join-Path $Sandbox 'github_release.ps1')
    $Registry = @{repository='example/fixture'; apps=$Apps}
    $Versions = @{}
    foreach ($App in $Apps) {
      $Versions[$App.Name] = Get-ColibryRelease (Join-Path $Root $App.Dir)
      $Abi = if ($App.Num -in 18,21) { 'armeabi-v7a' } else { 'arm64-v8a' }
      Set-Content -LiteralPath "$Dist/Colibry-$($App.Name)-$Abi.apk" -Value $App.Package
    }
    Set-Content -LiteralPath "$Dist/Colibry-Watch-wear-armeabi-v7a.apk" -Value 'com.colibry.watch'
    $Calls = [Collections.Generic.List[string]]::new()
    $Key = [Security.Cryptography.RSA]::Create(2048)
    function Get-ColibryGitHubHeaders { @{} }
    function Get-ColibryCatalogKey { $Key }
    function Assert-ZenithApkArtifact {}
    function Get-ZenithApkMetadata($Path) {
      $Watch = $Path -match '-wear(os)?-'
      $Native = if ($Watch) { "native-code: 'armeabi-v7a'" } else { "native-code: 'arm64-v8a'" }
      @{PackageName=(Get-Content -LiteralPath $Path); VersionName=$Version.Name; VersionCode=$Version.Code
        WatchRequired=$Watch; NativeCode=$Native; MinSdk=26}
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
    Publish-ColibryRelease $Registry $Apps $Versions ([datetime]::MinValue) -VerifyOnly 6>$null
    $Calls.Count | Should Be 0
    (Test-Path "$Dist/colibry-catalog.json") | Should Be $false
    (Test-Path "$Dist/Colibry-Watch-wear-arm64-v8a.apk") | Should Be $false
    $Key = [Security.Cryptography.RSA]::Create(2048)
    $Pub = $Key.ExportParameters($false)
    Publish-ColibryRelease $Registry $Apps $Versions ([datetime]::MinValue) 6>$null
    $Calls[0] | Should Be 'draft'
    $Calls.Count | Should Be 29
    $Calls[-2] | Should Be 'colibry-catalog.json'
    $Calls[-1] | Should Be 'publish'
    $Key = [Security.Cryptography.RSA]::Create()
    $Key.ImportParameters($Pub)
    $Catalog = Read-ColibryCatalog (Get-Content "$Dist/colibry-catalog.json" -Raw | ConvertFrom-Json) $Key 'beta-1'
    $Key.Dispose()
    $Catalog.apps.Count | Should Be 23
    $Catalog.apps[-4].asset | Should Be 'Colibry-Agent-arm64-v8a.apk'
    $Catalog.apps[-4].versionName | Should Be $Versions['Agent'].Name
    $Catalog.apps[-3].asset | Should Be 'Colibry-Dots-arm64-v8a.apk'
    $Catalog.apps[-3].versionName | Should Be $Versions['Dots'].Name
    $Catalog.apps[-3].packageName | Should Be 'com.colibry.dots'
    $Catalog.apps[-2].asset | Should Be 'Colibry-Coder-arm64-v8a.apk'
    $Catalog.apps[-2].versionName | Should Be $Versions['Coder'].Name
    $Catalog.apps[-2].packageName | Should Be 'com.colibry.coder'
    $Catalog.apps[-1].asset | Should Be 'Colibry-UI-arm64-v8a.apk'
    $Catalog.apps[-1].versionName | Should Be $Versions['UI'].Name
    $Catalog.apps[-1].packageName | Should Be 'com.colibry.ui'
    $Catalog.apps[14].asset | Should Be 'Colibry-Watch-arm64-v8a.apk'
    $Catalog.wearApps.Count | Should Be 3
    $Catalog.wearApps[0].asset | Should Be 'Colibry-Watch-wear-armeabi-v7a.apk'
    $Catalog.wearApps[1].asset | Should Be 'Colibry-Files-WearOS-armeabi-v7a.apk'
    $Catalog.wearApps[2].asset | Should Be 'Colibry-Center-WearOS-armeabi-v7a.apk'
    ($Catalog.wearApps.abi -join ',') | Should Be 'armeabi-v7a,armeabi-v7a,armeabi-v7a'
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
  It 'checks offline permissions in the packaged Dots manifest' {
    $Lines = @("sdkVersion:'31'") + @('SYSTEM_ALERT_WINDOW','POST_NOTIFICATIONS','FOREGROUND_SERVICE',
      'FOREGROUND_SERVICE_SPECIAL_USE' | ForEach-Object { "uses-permission: name='android.permission.$_'" })
    Assert-ColibryDotsPermissions $Lines
    foreach ($Invalid in @(($Lines + "uses-permission: name='android.permission.INTERNET'"),
                            ($Lines + "uses-permission-sdk-23: name='android.permission.CAMERA'"),
                            ($Lines + "uses-permission: name='android.permission.ACCESS_FINE_LOCATION'"),
                            ($Lines + "uses-permission: name='android.permission.ACTIVITY_RECOGNITION'"),
                            $Lines[0..3])) {
      $Failure = ''
      try { Assert-ColibryDotsPermissions $Invalid } catch { $Failure = $_.Exception.Message }
      $Failure | Should Match 'approved offline ride permissions'
    }
  }
  It 'rejects network permissions and missing runtime assets in Coder' {
    $Lines = @("sdkVersion:'31'", "uses-permission: name='com.colibry.coder.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION'",
               "uses-permission: name='com.colibry.browser.permission.CODER_PREVIEW'")
    Assert-ColibryCoderPermissions $Lines
    foreach ($Permission in @("uses-permission: name='android.permission.INTERNET'",
                              "uses-permission-sdk-23: name='android.permission.CAMERA'")) {
      $Failure = ''
      try { Assert-ColibryCoderPermissions ($Lines + $Permission) } catch { $Failure = $_.Exception.Message }
      $Failure | Should Match 'Unexpected Coder permission'
    }
    $Fixture = Join-Path $TestDrive 'incomplete.zip'
    [IO.Compression.ZipFile]::Open($Fixture, 'Create').Dispose()
    $Failure = ''
    try { Assert-ColibryCoderAssets $Fixture } catch { $Failure = $_.Exception.Message }
    $Failure | Should Match 'Missing Coder offline asset'
  }
  It 'includes every app without changing existing numeric selections' {
    @(Resolve-ZenithApps -Apps $Apps -Selection all).Count | Should Be 25
    @(Resolve-ZenithApps -Apps $Apps -Selection '20')[0].Name | Should Be 'Center'
    @(Resolve-ZenithApps -Apps $Apps -Selection '13')[0].Name | Should Be 'Desktop'
    @(Resolve-ZenithApps -Apps $Apps -Selection 'Weather,Island').Count | Should Be 2
    @(Resolve-ZenithApps -Apps $Apps -Selection '0').Count | Should Be 25
    @(Resolve-ZenithApps -Apps $Apps -Selection '21')[0].Name | Should Be 'Center-WearOS'
    $Agent = @(Resolve-ZenithApps -Apps $Apps -Selection '22')[0]
    $Agent.Name | Should Be 'Agent'
    @(Get-ColibryApks $Agent @('armeabi-v7a','arm64-v8a','x86_64')).Count | Should Be 1
    (Get-ColibryApks $Agent).Name | Should Be 'Colibry-Agent-arm64-v8a.apk'
    $Dots = @(Resolve-ZenithApps -Apps $Apps -Selection '23')[0]
    $Dots.Name | Should Be 'Dots'
    $Dots.Type | Should Be 'native'
    (Get-ColibryApks $Dots).Name | Should Be 'Colibry-Dots-arm64-v8a.apk'
    $Coder = @(Resolve-ZenithApps -Apps $Apps -Selection '24')[0]
    $Coder.Name | Should Be 'Coder'
    $Coder.Type | Should Be 'native'
    @(Get-ColibryApks $Coder @('armeabi-v7a','arm64-v8a','x86_64')).Count | Should Be 1
    (Get-ColibryApks $Coder).Name | Should Be 'Colibry-Coder-arm64-v8a.apk'
    $Ui = @(Resolve-ZenithApps -Apps $Apps -Selection '25')[0]
    $Ui.Name | Should Be 'UI'
    $Ui.Type | Should Be 'native'
    @(Get-ColibryApks $Ui @('armeabi-v7a','arm64-v8a','x86_64')).Count | Should Be 3
    (Get-ColibryApks $Ui).Name | Should Be 'Colibry-UI-arm64-v8a.apk'
    foreach ($Name in @('Audio', 'Converter', 'Messages')) {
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
  It 'registers Colibry UI as a multi-ABI HOME launcher' {
    $Ui = Join-Path $Root 'Colibry UI'
    $Manifest = [xml](Get-Content (Join-Path $Ui 'app/src/main/AndroidManifest.xml') -Raw)
    $HomeCategory = $Manifest.SelectSingleNode("//*[local-name()='activity' and @*[local-name()='name' and .='.MainActivity']]//*[local-name()='category' and @*[local-name()='name' and .='android.intent.category.HOME']]")
    $Studio = $Manifest.SelectSingleNode("//*[local-name()='activity' and @*[local-name()='name' and .='.StudioActivity']]//*[local-name()='category' and @*[local-name()='name' and .='android.intent.category.LAUNCHER']]")
    $HomeCategory | Should Not BeNullOrEmpty
    $Studio | Should Not BeNullOrEmpty
    (Get-ZenithNativeProjectPath -Path $Ui) | Should Be $Ui
    (Get-ColibryRelease $Ui).Code | Should Be 1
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
