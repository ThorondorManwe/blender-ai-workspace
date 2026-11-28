function Assert-LocalDirectory {
    param([string]$Path)

    $directory = Get-Item -LiteralPath $Path -Force
    while ($null -ne $directory) {
        if ($directory -isnot [IO.DirectoryInfo] -or
            ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "A plain local directory is required: $($directory.FullName)"
        }
        $directory = $directory.Parent
    }
}

function Assert-PlainTree {
    param([string]$Path)

    foreach ($item in (Get-ChildItem -LiteralPath $Path -Force)) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "Links are excluded from the sandbox payload: $($item.FullName)"
        }
        if ($item.PSIsContainer) {
            Assert-PlainTree $item.FullName
        }
    }
}

function New-BlenderSandboxStage {
    param(
        [string]$BlenderDirectory,
        [ValidateSet('phase2', 'phase3')][string]$Phase
    )

    $workspace = (Get-Item -LiteralPath (Join-Path $PSScriptRoot '..\..')).FullName
    if ($BlenderDirectory -notmatch '^[A-Za-z]:\\' -or
        [IO.DriveInfo]::new($BlenderDirectory.Substring(0, 3)).DriveType -ne 'Fixed') {
        throw 'Use an absolute Blender installation path on a fixed local drive.'
    }
    $blenderDirectory = (Get-Item -LiteralPath $BlenderDirectory -Force).FullName
    Assert-LocalDirectory $workspace
    Assert-LocalDirectory $blenderDirectory
    Assert-PlainTree $blenderDirectory

    $blenderPath = Join-Path $blenderDirectory 'blender.exe'
    $signature = Get-AuthenticodeSignature -LiteralPath $blenderPath
    if ($signature.Status -ne 'Valid' -or
        $signature.SignerCertificate.GetNameInfo('SimpleName', $false) -ne 'Blender Foundation') {
        throw 'Use an official Blender installation with a valid Blender Foundation signature.'
    }

    $workPath = Join-Path $workspace 'work'
    [void][IO.Directory]::CreateDirectory($workPath)
    Assert-LocalDirectory $workPath

    $runId = [guid]::NewGuid().ToString('N')
    $runPath = Join-Path $workPath "$Phase-$runId"
    $inputPath = Join-Path $runPath 'input'
    $outputPath = Join-Path $runPath 'output'
    $runtimePath = Join-Path $inputPath 'blender'
    [void][IO.Directory]::CreateDirectory($runtimePath)
    [void][IO.Directory]::CreateDirectory($outputPath)

    $robocopy = Join-Path $env:SystemRoot 'System32\robocopy.exe'
    & $robocopy $blenderDirectory $runtimePath /E /COPY:DAT /XJ /SL /R:0 /W:0 /NFL /NDL /NJH /NJS /NP | Out-Host
    if ($LASTEXITCODE -ge 8) {
        throw "Blender staging failed with Robocopy exit code $LASTEXITCODE."
    }
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Initialize-Phase2Guest.ps1') -Destination $inputPath
    Copy-Item -LiteralPath (Join-Path $workspace 'tests\security\phase2_smoke.py') -Destination $inputPath
    Assert-PlainTree $inputPath

    $canaryPath = Join-Path $runPath 'host-only.txt'
    [IO.File]::WriteAllText($canaryPath, $runId)
    @{ run_id = $runId; host_canary = $canaryPath } | ConvertTo-Json |
        Set-Content -LiteralPath (Join-Path $inputPath 'probe.json') -Encoding UTF8

    [pscustomobject]@{
        Id     = $runId
        Path   = $runPath
        Input  = $inputPath
        Output = $outputPath
    }
}

function Write-BlenderSandboxConfiguration {
    param($Run, [switch]$RunJob)

    $configurationName = 'Blender-Phase2.wsb'
    $jobArgument = ''
    if ($RunJob) {
        $configurationName = 'Blender-Job.wsb'
        $jobArgument = ' -RunJob'
    }
    $configurationPath = Join-Path $Run.Path $configurationName
    $escapedInput = [Security.SecurityElement]::Escape($Run.Input)
    $escapedOutput = [Security.SecurityElement]::Escape($Run.Output)
    $configuration = @"
<Configuration>
  <Networking>Disable</Networking>
  <VGpu>Disable</VGpu>
  <ProtectedClient>Enable</ProtectedClient>
  <ClipboardRedirection>Disable</ClipboardRedirection>
  <PrinterRedirection>Disable</PrinterRedirection>
  <AudioInput>Disable</AudioInput>
  <VideoInput>Disable</VideoInput>
  <MemoryInMB>8192</MemoryInMB>
  <MappedFolders>
    <MappedFolder>
      <HostFolder>$escapedInput</HostFolder>
      <SandboxFolder>C:\BlenderPhase2Input</SandboxFolder>
      <ReadOnly>true</ReadOnly>
    </MappedFolder>
    <MappedFolder>
      <HostFolder>$escapedOutput</HostFolder>
      <SandboxFolder>C:\BlenderPhase2Output</SandboxFolder>
      <ReadOnly>false</ReadOnly>
    </MappedFolder>
  </MappedFolders>
  <LogonCommand>
    <Command>powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File C:\BlenderPhase2Input\Initialize-Phase2Guest.ps1$jobArgument</Command>
  </LogonCommand>
</Configuration>
"@
    [IO.File]::WriteAllText($configurationPath, $configuration, [Text.UTF8Encoding]::new($false))
    $configurationPath
}
