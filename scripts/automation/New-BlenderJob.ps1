[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$JobScript,

    [Parameter(Mandatory)]
    [ValidatePattern('^[0-9a-fA-F]{64}$')]
    [string]$ReviewedSha256,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string[]]$ExpectedOutputs,

    [string]$InputJson,

    [ValidateRange(5, 1800)]
    [int]$TimeoutSeconds = 300,

    [string]$BlenderDirectory = "$env:ProgramFiles\Blender Foundation\Blender 5.1",

    [switch]$Launch
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\security\SandboxHost.ps1')

function Get-JobInput {
    param([string]$Path, [string]$Root, [string]$Extension)

    $file = Get-Item -LiteralPath $Path -Force
    if ($file -isnot [IO.FileInfo] -or $file.Extension -ne $Extension -or
        ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
        -not $file.FullName.StartsWith("$Root\", [StringComparison]::OrdinalIgnoreCase)) {
        throw "Select a regular $Extension file inside $Root."
    }
    Assert-LocalDirectory $file.DirectoryName
    $file
}

$workspace = (Get-Item -LiteralPath (Join-Path $PSScriptRoot '..\..')).FullName
$script = Get-JobInput $JobScript $workspace '.py'
if ((Get-FileHash -LiteralPath $script.FullName).Hash -ne $ReviewedSha256) {
    throw 'The Python file does not match the reviewed SHA-256.'
}
if ($InputJson) {
    $data = Get-JobInput $InputJson (Join-Path $workspace 'work\inputs') '.json'
    if ($data.Length -gt 65536) {
        throw 'The JSON input must fit within 64 KiB.'
    }
}
foreach ($name in $ExpectedOutputs) {
    if ($name -cnotmatch '^[a-z0-9][a-z0-9_-]{0,63}\.(blend|png|glb|gltf|bin|json)$' -or
        $name -match '^(con|prn|aux|nul|com[0-9]|lpt[0-9])\.') {
        throw "Invalid artifact name: $name"
    }
}
if (@($ExpectedOutputs | Select-Object -Unique).Count -ne $ExpectedOutputs.Count) {
    throw 'Expected output names must be unique.'
}

$run = New-BlenderSandboxStage -BlenderDirectory $BlenderDirectory -Phase phase3
$jobPath = Join-Path $run.Input 'job.py'
Copy-Item -LiteralPath $script.FullName -Destination $jobPath
$jobHash = (Get-FileHash -LiteralPath $jobPath).Hash
if ($jobHash -ne $ReviewedSha256) {
    throw 'The staged Python file does not match the reviewed SHA-256.'
}
if ($InputJson) {
    $jsonPath = Join-Path $run.Input 'input.json'
    Copy-Item -LiteralPath $data.FullName -Destination $jsonPath
    if ((Get-Item -LiteralPath $jsonPath).Length -gt 65536) {
        throw 'The staged JSON input exceeds 64 KiB.'
    }
}
foreach ($name in 'Invoke-GuestBlenderJob.ps1', 'run_job.py') {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination $run.Input
}
[ordered]@{
    run_id = $run.Id
    job_sha256 = $jobHash.ToLowerInvariant()
    expected_outputs = @($ExpectedOutputs)
    timeout_seconds = $TimeoutSeconds
} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $run.Input 'job.json') -Encoding UTF8
Assert-PlainTree $run.Input

$configuration = Write-BlenderSandboxConfiguration -Run $run -RunJob
[pscustomobject]@{
    RunId         = $run.Id
    Configuration = $configuration
    Report        = Join-Path $run.Output 'job-report.json'
    Artifacts     = Join-Path $run.Output 'artifacts'
}
if ($Launch) {
    Start-Process -FilePath $configuration
}
