[CmdletBinding()]
param(
    [string]$BlenderDirectory = "$env:ProgramFiles\Blender Foundation\Blender 5.1"
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'SandboxHost.ps1')

$run = New-BlenderSandboxStage -BlenderDirectory $BlenderDirectory -Phase phase2
[pscustomobject]@{
    Configuration = Write-BlenderSandboxConfiguration -Run $run
    Report        = Join-Path $run.Output 'phase2-report.json'
    RunId         = $run.Id
}
