# Download the approved official package with pnpm metadata, without installing it.
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$version = '0.185.1'
$registry = 'https://registry.npmjs.org/'
$url = "${registry}three/-/three-$version.tgz"
$pnpmCommands = @(Get-Command pnpm.cmd -CommandType Application -ErrorAction Stop)
$pnpm = $pnpmCommands | Where-Object Source -Like "$env:USERPROFILE\*" | Select-Object -First 1
if (!$pnpm) { $pnpm = $pnpmCommands[0] }
$tar = Join-Path $env:SystemRoot 'System32\tar.exe'
$workspace = (Get-Item -LiteralPath (Join-Path $PSScriptRoot '..\..')).FullName
. (Join-Path $workspace 'scripts\security\SandboxHost.ps1')
$work = Join-Path $workspace 'work'
[void][IO.Directory]::CreateDirectory($work)
Assert-LocalDirectory $work
$destination = Join-Path $work "three-$version"
if (Test-Path -LiteralPath $destination) {
    throw "Package workspace already exists: $destination. Use the previously verified package or move the folder before retrying."
}

$response = & $pnpm.Source view "three@$version" dist --registry=$registry --json
if ($LASTEXITCODE -ne 0) {
    $detail = ($response | Out-String).Trim()
    throw "pnpm could not read the pinned Three.js metadata. $detail"
}
$dist = $response | Out-String | ConvertFrom-Json
if ($dist.tarball -cne $url -or $dist.integrity -cnotmatch '^sha512-[A-Za-z0-9+/]{86}==$') {
    throw 'The registry response did not provide the expected official archive and SHA-512.'
}
$staging = Join-Path $work "three-$version-staging-$([guid]::NewGuid().ToString('N'))"
[void][IO.Directory]::CreateDirectory($staging)
$archiveName = "three-$version.tgz"
$archive = Join-Path $staging $archiveName
Invoke-WebRequest -Uri $url -UseBasicParsing -MaximumRedirection 0 -OutFile $archive
$digest = Get-FileHash -LiteralPath $archive -Algorithm SHA512
$octets = @(for ($i = 0; $i -lt $digest.Hash.Length; $i += 2) {
    [Convert]::ToByte($digest.Hash.Substring($i, 2), 16)
})
$integrity = 'sha512-' + [Convert]::ToBase64String([byte[]]$octets)
if ($integrity -cne $dist.integrity) { throw 'Three.js archive integrity check failed.' }

$entries = 'package/LICENSE', 'package/package.json', 'package/build/three.core.js',
    'package/build/three.module.js', 'package/examples/jsm/controls/OrbitControls.js',
    'package/examples/jsm/loaders/GLTFLoader.js', 'package/examples/jsm/utils/BufferGeometryUtils.js',
    'package/examples/jsm/utils/SkeletonUtils.js'
& $tar -xf $archive -C $staging @entries
if ($LASTEXITCODE -ne 0) { throw 'Could not extract the selected Three.js modules.' }
Assert-PlainTree $staging
foreach ($entry in $entries) {
    if ((Get-Item -LiteralPath (Join-Path $staging $entry)).Length -lt 1) {
        throw "Missing or empty package entry: $entry"
    }
}
$package = Get-Content -LiteralPath (Join-Path $staging 'package\package.json') -Raw | ConvertFrom-Json
if ($package.name -cne 'three' -or $package.version -cne $version -or $package.license -cne 'MIT') {
    throw 'Unexpected package identity or license.'
}
[IO.File]::WriteAllText((Join-Path $staging 'integrity.txt'), $integrity + "`n", [Text.UTF8Encoding]::new($false))
$staging = (Get-Item -LiteralPath $staging).FullName
$destination = [IO.Path]::GetFullPath($destination)
if ((Split-Path -Parent $staging) -ne $work -or (Split-Path -Parent $destination) -ne $work) {
    throw 'Package folders must stay inside the workspace work directory.'
}
[IO.Directory]::Move($staging, $destination)
[pscustomobject]@{
    Package = Join-Path $destination 'package'
    Archive = Join-Path $destination $archiveName
    Integrity = $integrity
}
