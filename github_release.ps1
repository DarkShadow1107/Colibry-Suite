#requires -Version 7.2
# Dot-sourced by build_all.ps1, or run directly to recover a collection.
[CmdletBinding()]
param(
  [string[]]$Selection,
  [datetime]$Since,
  [switch]$PublishExisting
)

function Get-ColibryGitHubHeaders {
  $Token = $env:GH_TOKEN ?? $env:GITHUB_TOKEN
  if (!$Token) {
    $Credentials = @("protocol=https`nhost=github.com`nusername=DarkShadow1107`n`n" | git credential fill)
    $Password = $Credentials | Where-Object { $_ -like 'password=*' } | Select-Object -First 1
    if ($Password) { $Token = $Password.Substring(9) }
  }
  if (!$Token) { throw 'Sign in with Git Credential Manager or set GH_TOKEN with Contents:write. Use -LocalOnly to skip publication.' }
  @{ Authorization="Bearer $Token"; Accept='application/vnd.github+json'; 'User-Agent'='Colibry-Suite-Release' }
}

function Invoke-ColibryRead {
  param([string]$Uri, [hashtable]$Headers)
  $Options = @{ Uri=$Uri; TimeoutSec=20; ErrorAction='Stop' }
  if ($Headers) { $Options.Headers = $Headers }
  if ((Get-Command Invoke-RestMethod).Parameters.ContainsKey('OperationTimeoutSeconds')) {
    $Options.OperationTimeoutSeconds = 30
  }
  # Only retry GETs. A lost response to an upload or draft creation can mean it succeeded.
  for ($Attempt = 1; $Attempt -le 3; $Attempt++) {
    try { return Invoke-RestMethod @Options }
    catch {
      $Status = $_.Exception.Response.StatusCode
      if ($Attempt -eq 3 -or ($Status -and [int]$Status -notin 408, 500, 502, 503, 504)) { throw }
      Write-Warning "GitHub read failed (attempt $Attempt of 3). Retrying."
    }
  }
}

function Get-ColibryCatalogKey {
  param([switch]$Private)
  $Key = [Security.Cryptography.RSA]::Create()
  $Public = (Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'Colibry Center/android/app/src/main/assets/catalog-public.txt')).Trim()
  $Read = 0
  if ($Private) {
    $File = Join-Path $PSScriptRoot 'signing/catalog.pk8'
    if (!(Test-Path -LiteralPath $File)) { throw 'Missing private signing/catalog.pk8. Restore it from backup or use -LocalOnly.' }
    $Key.ImportPkcs8PrivateKey([IO.File]::ReadAllBytes($File), [ref]$Read)
    if ([Convert]::ToBase64String($Key.ExportSubjectPublicKeyInfo()) -cne $Public) {
      $Key.Dispose()
      throw 'Catalog key does not match Center.'
    }
  } else {
    $Key.ImportSubjectPublicKeyInfo([Convert]::FromBase64String($Public), [ref]$Read)
  }
  return $Key
}

function Protect-ColibryCatalog {
  param($Catalog, [Security.Cryptography.RSA]$Key)
  $Bytes = [Text.Encoding]::UTF8.GetBytes(($Catalog | ConvertTo-Json -Depth 10 -Compress))
  if ($Bytes.Length -gt 700000) { throw 'Catalog too large. Shorten the release notes.' }
  $Signature = $Key.SignData($Bytes, [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1)
  @{payload=[Convert]::ToBase64String($Bytes); signature=[Convert]::ToBase64String($Signature)} | ConvertTo-Json -Compress
}

function Read-ColibryCatalog {
  param($Envelope, [Security.Cryptography.RSA]$Key, [string]$Tag)
  $Bytes = [Convert]::FromBase64String($Envelope.payload)
  $Signature = [Convert]::FromBase64String($Envelope.signature)
  if (!$Key.VerifyData($Bytes, $Signature, [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1)) {
    throw 'Previous release catalog failed signature verification.'
  }
  $Catalog = [Text.Encoding]::UTF8.GetString($Bytes) | ConvertFrom-Json
  if ($Catalog.schema -ne 1 -or $Catalog.channel -cne 'Beta' -or "beta-$($Catalog.revision)" -cne $Tag) {
    throw 'Inconsistent previous beta catalog.'
  }
  # Beta 1 mixed watch-only packages and nested companions into the phone list.
  if ($null -eq $Catalog.wearApps) {
    $WearApps = @(foreach ($Entry in $Catalog.apps) {
      if ($Entry.target -eq 'wear') { $Entry }
      if ($Entry.wearCompanion) {
        $Entry.wearCompanion
        $Entry.PSObject.Properties.Remove('wearCompanion')
      }
    })
    $Catalog | Add-Member -NotePropertyName wearApps -NotePropertyValue $WearApps
    $Catalog.apps = @($Catalog.apps | Where-Object target -ne 'wear')
  }
  return $Catalog
}

function Test-ColibryPublisher {
  param($Registry, [object[]]$Selected, $Versions)
  if ($Registry.repository -cne 'DarkShadow1107/Colibry-Suite' -or $Registry.channel -cne 'Beta') {
    throw 'Unexpected publication destination or channel.'
  }
  $Bundled = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Colibry Center/android/app/src/main/assets/suite.json') -Raw | ConvertFrom-Json
  $PhoneApps = @($Registry.apps | Where-Object Target -ne 'wear')
  $WatchAssets = Join-Path $PSScriptRoot 'Colibry Center WearOS/app/src/main/assets'
  $WatchSuite = Get-Content -LiteralPath (Join-Path $WatchAssets 'suite.json') -Raw | ConvertFrom-Json
  $WatchApps = @($Registry.apps | Where-Object { $_.Target -eq 'wear' -or $_.Name -eq 'Watch' })
  $WatchKey = (Get-Content -Raw -LiteralPath (Join-Path $WatchAssets 'catalog-public.txt')).Trim()
  $PhoneKey = (Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'Colibry Center/android/app/src/main/assets/catalog-public.txt')).Trim()
  if ($Registry.signerSha256 -cne $Bundled.signerSha256 -or $Registry.repository -cne $Bundled.repository -or
      $Registry.signerSha256 -cne $WatchSuite.signerSha256 -or $Registry.repository -cne $WatchSuite.repository -or
      $WatchKey -cne $PhoneKey -or ($WatchApps.Package -join ',') -cne ($WatchSuite.apps.Package -join ',') -or
      ($PhoneApps.Package -join ',') -cne ($Bundled.apps.Package -join ',')) {
    throw 'Center registry out of date. Run python branding/generate_icons.py.'
  }
  (Get-ColibryCatalogKey -Private).Dispose()
  $Headers = Get-ColibryGitHubHeaders
  $Repo = Invoke-ColibryRead "https://api.github.com/repos/$($Registry.repository)" -Headers $Headers
  if (!$Repo.permissions.push -or $Repo.full_name -cne $Registry.repository -or $Repo.private) {
    throw 'Expected write access to the public Colibry-Suite repository.'
  }
  $Previous = Get-ColibryPrevious $Registry $Headers
  foreach ($App in $Selected) {
    $Prior = @($Previous.apps + $Previous.wearApps) | Where-Object packageName -CEQ $App.Package |
      Sort-Object { [long]$_.build } -Descending | Select-Object -First 1
    if ($Prior -and [long]$Prior.build -ge [long]$Versions[$App.Name].Code) {
      throw "$($App.Name) build $($Prior.build) already published. Add a higher releases/<version>+<build>.md or use -LocalOnly."
    }
  }
}

function Get-ColibryPrevious {
  param($Registry, $Headers)
  $Api = "https://api.github.com/repos/$($Registry.repository)"
  for ($Page=1; ; $Page++) {
    $Batch = Invoke-ColibryRead "$Api/releases?per_page=30&page=$Page" -Headers $Headers
    $Release = $Batch | Where-Object { !$_.draft -and $_.prerelease -and $_.tag_name -cmatch '^beta-[1-9]\d*$' } |
      Sort-Object { [long]$_.tag_name.Substring(5) } -Descending | Select-Object -First 1
    if ($Release) {
      $Asset = $Release.assets | Where-Object name -CEQ 'colibry-catalog.json'
      if (!$Asset -or $Asset.size -gt 1000000) { throw "Missing or invalid catalog on $($Release.tag_name)" }
      # Use the public URL; never forward publishing credentials to a CDN.
      $Envelope = Invoke-ColibryRead "https://github.com/$($Registry.repository)/releases/download/$($Release.tag_name)/colibry-catalog.json"
      if ($Envelope -is [string]) { $Envelope = $Envelope | ConvertFrom-Json }
      $Key = Get-ColibryCatalogKey
      try { return Read-ColibryCatalog $Envelope $Key $Release.tag_name } finally { $Key.Dispose() }
    }
    if ($Batch.Count -lt 30) { return [pscustomobject]@{revision=0; apps=@(); wearApps=@()} }
  }
}

function Merge-ColibryEntries {
  param($Registry, $Previous, [object[]]$Changes, [switch]$Wear)
  $Entries = @{}
  $PriorEntries = if ($Wear) { $Previous.wearApps } else { $Previous.apps }
  foreach ($Entry in $PriorEntries) {
    if ($Registry.apps.Package -ccontains $Entry.packageName) {
      if ($Entries.ContainsKey($Entry.packageName)) { throw 'Duplicate package in previous catalog.' }
      $Entries[$Entry.packageName] = $Entry
    }
  }
  foreach ($Entry in $Changes) {
    if (($Entry.target -eq 'wear') -ne $Wear.IsPresent) { continue }
    $Prior = $Entries[$Entry.packageName]
    if ($Prior -and ([long]$Prior.versionCode -ge [long]$Entry.versionCode -or [long]$Prior.build -ge [long]$Entry.build)) {
      throw "$($Entry.packageName) needs a higher build number. Add a new releases/<version>+<build>.md or select only updated apps."
    }
    $Entries[$Entry.packageName] = $Entry
  }
  foreach ($App in $Registry.apps) {
    if ($Entries.ContainsKey($App.Package)) { $Entries[$App.Package] }
  }
}

function Get-ColibryArtifact {
  param($Registry, $App, $Version, $Since, $Tag, $Files, $Apk)
  $LocalName = $Apk.Name
  $Path = Join-Path $PSScriptRoot "dist/$LocalName"
  $File = Get-Item -LiteralPath $Path
  $AssetName = $LocalName.Replace(' ', '-')
  $Hash = (Get-FileHash -LiteralPath $File.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
  Assert-ZenithApkArtifact -Path $File.FullName -ExpectedFileName $LocalName -ExpectedAbi $Apk.Abi `
    -ExpectedVersion $Version.Name -ExpectedVersionCode $Version.Code -Since $Since `
    -VerifySignature -ExpectedSignerSha256 $Registry.signerSha256
  $Meta = Get-ZenithApkMetadata $File.FullName
  if ($Meta.PackageName -cne $App.Package -or ($Meta.NativeCode -and $Meta.NativeCode.Trim() -ne "native-code: '$($Apk.Abi)'") -or
      $Meta.WatchRequired -ne ($Apk.Target -eq 'wear') -or $File.Length -gt 2147483647) {
    throw "Package, target, ABI or size mismatch: $LocalName"
  }
  $Files[$AssetName] = @{Path=$File.FullName; Hash=$Hash}
  [ordered]@{
    packageName=$App.Package; versionName=$Meta.VersionName; versionCode=[long]$Meta.VersionCode
    build=[int]$Version.Code; target=$Apk.Target; minSdk=$Meta.MinSdk; abi=$Apk.Abi; tag=$Tag; asset=$AssetName
    sha256=$Hash; sizeBytes=$File.Length; notes=$Version.Notes
  }
}

function Publish-ColibryRelease {
  [CmdletBinding()]
  param($Registry, [object[]]$Selected, $Versions, [datetime]$Since, [switch]$VerifyOnly)
  $ErrorActionPreference = 'Stop'
  $Headers = Get-ColibryGitHubHeaders
  $Previous = Get-ColibryPrevious $Registry $Headers
  $Revision = [long]$Previous.revision + 1
  $Tag = "beta-$Revision"
  $Api = "https://api.github.com/repos/$($Registry.repository)"
  $Files = [ordered]@{}
  $Sections = foreach ($App in $Selected) {
    $Version = $Versions[$App.Name]
    "## $($App.Name) $($Version.Name) (+$($Version.Code))`n`n$($Version.Notes)"
  }
  $Body = "Android (ARM64) · Wear OS (ARMv7) · [All releases](https://github.com/$($Registry.repository)/releases)`n`n" + ($Sections -join "`n`n")
  if ($Body.Length -gt 120000) { throw 'Combined GitHub release notes too long.' }
  $Changes = foreach ($App in $Selected) {
    $Version = $Versions[$App.Name]
    foreach ($Apk in Get-ColibryApks $App) {
      $Entry = Get-ColibryArtifact $Registry $App $Version $Since $Tag $Files $Apk
      if ($VerifyOnly) { Write-Host "Verified $($Apk.Name) $($Entry.versionName) ($($Entry.versionCode))" }
      $Entry
    }
  }
  $Catalog = [ordered]@{
    schema=1; channel='Beta'; revision=$Revision; publishedAt=[datetime]::UtcNow.ToString('o')
    apps=@(Merge-ColibryEntries $Registry $Previous $Changes)
    wearApps=@(Merge-ColibryEntries $Registry $Previous $Changes -Wear)
  }
  $Key = Get-ColibryCatalogKey -Private
  try { $Signed = Protect-ColibryCatalog $Catalog $Key } finally { $Key.Dispose() }
  if ($VerifyOnly) {
    Write-Host "Ready for ${Tag}: $($Selected.Count) apps, $($Files.Count) APKs and one signed catalog. Nothing uploaded."
    return
  }
  $Path = Join-Path $PSScriptRoot 'dist/colibry-catalog.json'
  [IO.File]::WriteAllText($Path, $Signed)
  $Files['colibry-catalog.json'] = @{Path=$Path; Hash=(Get-FileHash -LiteralPath $Path).Hash}
  $Draft = @{
    tag_name=$Tag; name="Colibry Suite · Beta $Revision"; body=$Body
    prerelease=$true; draft=$true; make_latest='false'
  } | ConvertTo-Json
  $Release = Invoke-RestMethod "$Api/releases" -Headers $Headers -Method Post -ContentType 'application/json; charset=utf-8' -Body $Draft
  try {
    foreach ($Name in $Files.Keys) {
      $Upload = "https://uploads.github.com/repos/$($Registry.repository)/releases/$($Release.id)/assets?name=$Name"
      $Mime = if ($Name.EndsWith('.apk')) { 'application/vnd.android.package-archive' } else { 'application/json' }
      Write-Host "  Uploading $Name"
      $Asset = Invoke-RestMethod $Upload -Method Post -Headers $Headers -ContentType $Mime -InFile $Files[$Name].Path
      if ($Asset.state -ne 'uploaded' -or $Asset.name -cne $Name -or $Asset.digest -ne "sha256:$($Files[$Name].Hash)") {
        throw "GitHub did not confirm the expected name and SHA-256 for $Name."
      }
    }
    $Latest = Get-ColibryPrevious $Registry $Headers
    if ($Latest.revision -ne $Previous.revision) { throw 'Another publisher advanced the catalog; retry.' }
    $Published = Invoke-RestMethod "$Api/releases/$($Release.id)" -Method Patch -Headers $Headers `
      -ContentType 'application/json' -Body '{"draft":false,"prerelease":true,"make_latest":"false"}'
    if ($Published.draft -or !$Published.prerelease -or $Published.tag_name -cne $Tag) { throw 'Unexpected release state.' }
    Write-Host "Published: $($Published.html_url)" -ForegroundColor Green
  } catch {
    throw "Publication failed. Check draft $($Release.id) on GitHub before retrying. $($_.Exception.Message)"
  }
}

function Read-ColibryReleaseMenu {
  param($Registry)
  Write-Host "`n========================================" -ForegroundColor Cyan
  Write-Host '  Colibry GitHub Release' -ForegroundColor Cyan
  Write-Host '========================================' -ForegroundColor Cyan
  Write-Host "  $($Registry.repository)  |  Beta  |  Android ARM64 / Wear OS ARMv7"
  Write-Host '  0  - Select ALL apps' -ForegroundColor Yellow
  Write-Host '  A  - Abort (exit)' -ForegroundColor Red
  Write-Host ('  {0,-2}   {1,-20} {2}' -f '#', 'App', 'Collected APK (local time)')
  $Artifacts = @{}
  foreach ($App in $Registry.apps) {
    $Apks = @(Get-ColibryApks $App)
    $Files = @(foreach ($Apk in $Apks) {
      Get-Item -LiteralPath (Join-Path $PSScriptRoot "dist/$($Apk.Name)") -ErrorAction SilentlyContinue
    })
    $Date = if ($Files.Count -eq $Apks.Count) {
      $Artifacts[$App.Name] = $Files
      $Files[0].LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')
    } else { 'Missing' }
    Write-Host ('  {0,-2} - {1,-20} {2}' -f $App.Num, $App.Name, $Date)
  }
  while ($true) {
    $Choice = Read-Host 'Select app(s) by number or name (e.g. 17,20), 0 for all, A to abort'
    if ($null -eq $Choice -or $Choice.Trim() -in 'a','abort') { return }
    if (!$Choice.Trim()) { continue }
    try { $Apps = @(Resolve-ZenithApps -Apps $Registry.apps -Selection $Choice) }
    catch { Write-Warning $_.Exception.Message; continue }
    $Missing = @($Apps | Where-Object { !$Artifacts.ContainsKey($_.Name) })
    if (!$Missing.Count) { break }
    Write-Warning "Missing APKs for: $($Missing.Name -join ', '). Build them with -LocalOnly or select other apps."
  }

  $Dates = @($Apps | ForEach-Object { $Artifacts[$_.Name].LastWriteTime } | Sort-Object)
  # Default to the most recent build day. For a failed batch, prefer its logged start.
  $Start = $Dates[-1].Date
  $Report = Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'logs') -Filter 'Crash Report *.log' -File -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if ($Report -and (Get-Content -LiteralPath $Report.FullName -TotalCount 2)[1] -match '^Started: (.+)$') {
    $Logged = [datetime]::MinValue
    if ([datetime]::TryParse($Matches[1], [ref]$Logged) -and $Logged.Date -eq $Dates[0].Date -and $Logged -le $Dates[0]) {
      $Start = $Logged
    }
  }
  Write-Host "`nSelected $($Apps.Count) apps ($($Dates.Count) APKs): $($Apps.Name -join ', ')" -ForegroundColor Cyan
  while ($true) {
    Write-Host "Build start: $($Start.ToString('yyyy-MM-dd HH:mm:ss zzz'))"
    if ($Dates[0] -lt $Start.AddSeconds(-2)) {
      Write-Warning "Oldest selected APK: $($Dates[0].ToString('yyyy-MM-dd HH:mm:ss')). Use T to specify the original batch start."
    }
    $Action = Read-Host '[V] Verify only (default)  [P] Verify and publish public beta  [T] Change start time  [A] Abort'
    if ($null -eq $Action) { return }
    switch ($Action.Trim()) {
      { $_ -in '', 'v', 'verify', 'p', 'publish' } {
        return @{ Apps=$Apps; Since=$Start; Publish=($_ -in 'p','publish') }
      }
      { $_ -in 'a','abort' } { return }
      't' {
        $Text = Read-Host 'Original build start (yyyy-MM-dd HH:mm:ss or ISO 8601)'
        $Parsed = [datetime]::MinValue
        if ([datetime]::TryParse($Text, [ref]$Parsed) -and $Parsed -gt [datetime]::MinValue -and $Parsed -le (Get-Date)) {
          $Start = $Parsed
        } else { Write-Warning 'Enter a valid build start time in the past.' }
      }
      default { Write-Warning 'Choose V, P, T or A.' }
    }
  }
}

# build_all.ps1 dot-sources this file and calls the publisher itself.
if ($MyInvocation.InvocationName -ne '.') {
  $ErrorActionPreference = 'Stop'
  . (Join-Path $PSScriptRoot 'release_helpers.ps1')
  & (Join-Path $PSScriptRoot 'validate_apps.ps1')
  $Registry = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'apps.json') -Raw | ConvertFrom-Json
  if ($PSBoundParameters.Count -eq 0) {
    $Menu = Read-ColibryReleaseMenu $Registry
    if (!$Menu) { Write-Host 'Aborted. Nothing uploaded.'; return }
    $Selected = $Menu.Apps
    $Since = $Menu.Since
    $PublishExisting = $Menu.Publish
  } else {
    if (!$Selection -or !$PSBoundParameters.ContainsKey('Since') -or $Since -eq [datetime]::MinValue) {
      throw 'Run without arguments for the menu, or specify -Selection and -Since. Add -PublishExisting to upload after verification.'
    }
    $Selected = @(Resolve-ZenithApps -Apps $Registry.apps -Selection $Selection)
  }
  $Versions = @{}
  foreach ($App in $Selected) {
    $AppPath = Join-Path $PSScriptRoot $App.Dir
    $Versions[$App.Name] = Get-ColibryRelease $AppPath
    foreach ($Apk in Get-ColibryApks $App) {
      $Relative = "dist/$($Apk.Name)"
      $Collected = Get-FileHash -LiteralPath (Join-Path $PSScriptRoot $Relative)
      $Original = Get-FileHash -LiteralPath (Join-Path $AppPath $Relative)
      if ($Collected.Hash -ne $Original.Hash) { throw "Collected APK differs from $($App.Dir)/$Relative" }
    }
  }
  Test-ColibryPublisher -Registry $Registry -Selected $Selected -Versions $Versions
  Publish-ColibryRelease -Registry $Registry -Selected $Selected -Versions $Versions -Since $Since -VerifyOnly:(!$PublishExisting)
}
