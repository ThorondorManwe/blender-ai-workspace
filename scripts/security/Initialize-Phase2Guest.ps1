param([switch]$RunJob)

$ErrorActionPreference = 'Stop'

$mappedInput = 'C:\BlenderPhase2Input'
$mappedOutput = 'C:\BlenderPhase2Output'
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
if (($identity.Name -split '\\')[-1] -ne 'WDAGUtilityAccount' -or
    $PSScriptRoot -ne $mappedInput -or
    -not (Test-Path -LiteralPath $mappedOutput -PathType Container)) {
    throw 'Run this bootstrap only from the generated Windows Sandbox configuration.'
}

function Set-GuestAccess {
    param([string[]]$Arguments)

    & (Join-Path $env:SystemRoot 'System32\icacls.exe') @Arguments | Out-Host
    if ($LASTEXITCODE -ne 0) {
        throw "Could not configure guest permissions (icacls exit code $LASTEXITCODE)."
    }
}

$evidence = [ordered]@{ status = 'failed'; stage = 'sandbox-provisioning' }
$reportName = 'phase2-report.json'
if ($RunJob) {
    $reportName = 'job-report.json'
}
try {
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'The Windows Sandbox bootstrap needs guest administrator permissions to create the standard user.'
    }

    $probePath = Join-Path $mappedInput 'probe.json'
    $probe = Get-Content -LiteralPath $probePath -Raw | ConvertFrom-Json
    $evidence.run_id = $probe.run_id
    try {
        $file = [IO.File]::Open((Join-Path $mappedInput 'write-probe.txt'), 'CreateNew', 'Write')
        $file.Dispose()
        throw 'The read-only host input share accepted a write.'
    }
    catch {
        $code = $_.Exception.GetBaseException().HResult -band 0xffff
        if ($code -notin 5, 19, 65) {
            throw
        }
    }
    $evidence.mapped_input_write_denied = $true

    $evidence.stage = 'guest-network'
    $evidence.active_adapters = @(Get-NetAdapter | Where-Object Status -eq 'Up').Count
    $evidence.default_routes = @(Get-NetRoute | Where-Object DestinationPrefix -in '0.0.0.0/0', '::/0').Count
    if ($evidence.active_adapters -ne 0 -or $evidence.default_routes -ne 0) {
        throw 'The Windows Sandbox guest has an active network adapter or default route.'
    }

    $evidence.stage = 'standard-user-setup'
    # The password exists only in this disposable guest and is never written to a file.
    $password = ConvertTo-SecureString ("Aa9!" + [guid]::NewGuid().ToString('N')) -AsPlainText -Force
    $account = New-LocalUser -Name 'BlenderPhase2' -Password $password
    $usersGroupSid = 'S-1-5-32-545'
    $members = Get-LocalGroupMember -SID $usersGroupSid
    if ($account.SID -notin $members.SID) {
        Add-LocalGroupMember -SID $usersGroupSid -Member $account
    }
    $credential = [pscredential]::new(".\$($account.Name)", $password)

    # Copy into guest-local folders so the worker can use a separate logon session.
    $guestRoot = 'C:\BlenderPhase2Local'
    $guestInput = Join-Path $guestRoot 'input'
    $guestOutput = Join-Path $guestRoot 'output'
    [void][IO.Directory]::CreateDirectory($guestInput)
    [void][IO.Directory]::CreateDirectory($guestOutput)
    $userSid = "*$($account.SID.Value)"
    Set-GuestAccess @($guestRoot, '/inheritance:r', '/grant:r', '*S-1-5-18:(OI)(CI)(F)',
        '*S-1-5-32-544:(OI)(CI)(F)', "${userSid}:(OI)(CI)(RX)")
    Set-GuestAccess @($guestOutput, '/grant:r', "${userSid}:(OI)(CI)(M)")

    & (Join-Path $env:SystemRoot 'System32\robocopy.exe') $mappedInput $guestInput /E /COPY:DAT /XJ /SL /R:0 /W:0 /NFL /NDL /NJH /NJS /NP | Out-Host
    if ($LASTEXITCODE -ge 8) {
        throw "Could not stage Blender in the guest (Robocopy exit code $LASTEXITCODE)."
    }

    $evidence.stage = 'blender-smoke-test'
    $blenderPath = Join-Path $guestInput 'blender\blender.exe'
    $pythonPath = Join-Path $guestInput 'phase2_smoke.py'
    $arguments = @('--background', '--factory-startup', '--disable-autoexec', '--offline-mode',
        '--python-exit-code', '1', '--python', $pythonPath, '--', $account.SID.Value)
    $process = Start-Process -FilePath $blenderPath -ArgumentList $arguments -WorkingDirectory $guestOutput `
        -Credential $credential -LoadUserProfile -Wait -PassThru
    $evidence.blender_exit_code = $process.ExitCode

    $workerReport = Join-Path $guestOutput 'blender-checks.json'
    if (Test-Path -LiteralPath $workerReport -PathType Leaf) {
        $evidence.blender = Get-Content -LiteralPath $workerReport -Raw | ConvertFrom-Json
    }
    if ($process.ExitCode -ne 0 -or $evidence.blender.status -ne 'passed') {
        throw 'Blender or one of the worker checks failed inside Windows Sandbox.'
    }

    if ($RunJob) {
        if ($evidence.blender.run_id -cne $evidence.run_id) {
            throw 'The isolation probe report belongs to a different run.'
        }
        $evidence.stage = 'job-setup'
        . (Join-Path $guestInput 'Invoke-GuestBlenderJob.ps1')
        Invoke-GuestBlenderJob -GuestInput $guestInput -GuestOutput $guestOutput -MappedOutput $mappedOutput -Credential $credential -Evidence $evidence
    }

    $evidence.stage = 'complete'
    $evidence.status = 'passed'
}
catch {
    $evidence.error = $_.Exception.GetBaseException().Message
}
finally {
    $report = Join-Path $mappedOutput $reportName
    if ($RunJob) {
        $pending = Join-Path $mappedOutput '.pending-job-report.json'
        $evidence | ConvertTo-Json -Depth 16 | Set-Content -LiteralPath $pending -Encoding UTF8
        [IO.File]::Move($pending, $report)
    }
    else {
        $evidence | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $report -Encoding UTF8
    }
}
