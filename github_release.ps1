#requires -Version 7.2
# Dot-sourced by build_all.ps1. Loading this file never publishes anything.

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
  return $Catalog
}

function Test-ColibryPublisher {
  param($Registry, [object[]]$Selected, $Versions)
  if ($Registry.repository -cne 'DarkShadow1107/Colibry-Suite' -or $Registry.channel -cne 'Beta') {
    throw 'Unexpected publication destination or channel.'
  }
  $Bundled = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Colibry Center/android/app/src/main/assets/suite.json') -Raw | ConvertFrom-Json
  if ($Registry.signerSha256 -cne $Bundled.signerSha256 -or $Registry.repository -cne $Bundled.repository -or
      ($Registry.apps.Package -join ',') -cne ($Bundled.apps.Package -join ',')) {
    throw 'Center registry out of date. Run python branding/generate_icons.py.'
  }
  (Get-ColibryCatalogKey -Private).Dispose()
  $Headers = Get-ColibryGitHubHeaders
  $Repo = Invoke-RestMethod "https://api.github.com/repos/$($Registry.repository)" -Headers $Headers
  if (!$Repo.permissions.push -or $Repo.full_name -cne $Registry.repository -or $Repo.private) {
    throw 'Expected write access to the public Colibry-Suite repository.'
  }
  $Previous = Get-ColibryPrevious $Registry $Headers
  foreach ($App in $Selected) {
    $Prior = $Previous.apps | Where-Object packageName -CEQ $App.Package
    if ($Prior -and [long]$Prior.build -ge [long]$Versions[$App.Name].Code) {
      throw "$($App.Name) build $($Prior.build) already published. Add a higher releases/<version>+<build>.md or use -LocalOnly."
    }
  }
}

function Get-ColibryPrevious {
  param($Registry, $Headers)
  $Api = "https://api.github.com/repos/$($Registry.repository)"
  for ($Page=1; ; $Page++) {
    $Batch = Invoke-RestMethod "$Api/releases?per_page=30&page=$Page" -Headers $Headers
    $Release = $Batch | Where-Object { !$_.draft -and $_.prerelease -and $_.tag_name -cmatch '^beta-[1-9]\d*$' } |
      Sort-Object { [long]$_.tag_name.Substring(5) } -Descending | Select-Object -First 1
    if ($Release) {
      $Asset = $Release.assets | Where-Object name -CEQ 'colibry-catalog.json'
      if (!$Asset -or $Asset.size -gt 1000000) { throw "Missing or invalid catalog on $($Release.tag_name)" }
      # Use the public URL; never forward publishing credentials to a CDN.
      $Envelope = Invoke-RestMethod "https://github.com/$($Registry.repository)/releases/download/$($Release.tag_name)/colibry-catalog.json"
      if ($Envelope -is [string]) { $Envelope = $Envelope | ConvertFrom-Json }
      $Key = Get-ColibryCatalogKey
      try { return Read-ColibryCatalog $Envelope $Key $Release.tag_name } finally { $Key.Dispose() }
    }
    if ($Batch.Count -lt 30) { return [pscustomobject]@{revision=0; apps=@()} }
  }
}

function Merge-ColibryEntries {
  param($Registry, $Previous, [object[]]$Changes)
  $Entries = @{}
  foreach ($Entry in $Previous.apps) {
    if ($Registry.apps.Package -ccontains $Entry.packageName) {
      if ($Entries.ContainsKey($Entry.packageName)) { throw 'Duplicate package in previous catalog.' }
      $Entries[$Entry.packageName] = $Entry
    }
  }
  foreach ($Entry in $Changes) {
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
  param($Registry, $App, $Version, $Since, $Tag, $Files, [switch]$Wear)
  $LocalName = if ($Wear) { 'Colibry-Watch-wear-arm64-v8a.apk' } else { "Colibry-$($App.Name)-arm64-v8a.apk" }
  $Path = Join-Path $PSScriptRoot "dist/$LocalName"
  if ($Wear) {
    $Source = Join-Path $PSScriptRoot "$($App.Dir)/dist/Colibry-Watch-wear.apk"
    Copy-Item -LiteralPath $Source -Destination $Path -Force
  }
  $File = Get-Item -LiteralPath $Path
  $AssetName = $LocalName.Replace(' ', '-')
  $Hash = (Get-FileHash -LiteralPath $File.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
  Assert-ZenithApkArtifact -Path $File.FullName -ExpectedFileName $LocalName -ExpectedAbi 'arm64-v8a' `
    -ExpectedVersion $Version.Name -ExpectedVersionCode $Version.Code -Since $Since `
    -VerifySignature -ExpectedSignerSha256 $Registry.signerSha256
  $Meta = Get-ZenithApkMetadata $File.FullName
  $Target = if ($Wear -or $App.Name -eq 'Files-WearOS') { 'wear' } else { 'phone' }
  if ($Meta.PackageName -cne $App.Package -or ($Meta.NativeCode -and $Meta.NativeCode.Trim() -ne "native-code: 'arm64-v8a'") -or
      $Meta.WatchRequired -ne ($Target -eq 'wear') -or $File.Length -gt 2147483647) {
    throw "Package, target, ABI or size mismatch: $LocalName"
  }
  $Files[$AssetName] = @{Path=$File.FullName; Hash=$Hash}
  [ordered]@{
    packageName=$App.Package; versionName=$Meta.VersionName; versionCode=[long]$Meta.VersionCode
    build=[int]$Version.Code; target=$Target; minSdk=$Meta.MinSdk; abi='arm64-v8a'; tag=$Tag; asset=$AssetName
    sha256=$Hash; sizeBytes=$File.Length; notes=$Version.Notes
  }
}

function Publish-ColibryRelease {
  [CmdletBinding()]
  param($Registry, [object[]]$Selected, $Versions, [datetime]$Since)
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
  $Body = "ARM64 Android beta · [All releases](https://github.com/$($Registry.repository)/releases)`n`n" + ($Sections -join "`n`n")
  if ($Body.Length -gt 120000) { throw 'Combined GitHub release notes too long.' }
  $Changes = foreach ($App in $Selected) {
    $Version = $Versions[$App.Name]
    $Entry = Get-ColibryArtifact $Registry $App $Version $Since $Tag $Files
    if ($App.Name -eq 'Watch') {
      $Entry.wearCompanion = Get-ColibryArtifact $Registry $App $Version $Since $Tag $Files -Wear
    }
    $Entry
  }
  $Catalog = [ordered]@{
    schema=1; channel='Beta'; revision=$Revision; publishedAt=[datetime]::UtcNow.ToString('o')
    apps=@(Merge-ColibryEntries $Registry $Previous $Changes)
  }
  $Key = Get-ColibryCatalogKey -Private
  try { $Signed = Protect-ColibryCatalog $Catalog $Key } finally { $Key.Dispose() }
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
