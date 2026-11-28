function Get-RegularJobFile {
    param([string]$Path, [long]$MaxBytes = [long]::MaxValue)

    $file = Get-Item -LiteralPath $Path -Force
    if ($file -isnot [IO.FileInfo] -or
        ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
        $file.Length -le 0 -or $file.Length -gt $MaxBytes) {
        throw "Empty or invalid job output: $Path"
    }
    $file
}

function Invoke-GuestBlenderJob {
    param(
        [string]$GuestInput,
        [string]$GuestOutput,
        [string]$MappedOutput,
        [pscredential]$Credential,
        [System.Collections.IDictionary]$Evidence
    )

    $Evidence.stage = 'job-setup'
    $manifest = Get-Content -LiteralPath (Join-Path $GuestInput 'job.json') -Raw | ConvertFrom-Json
    $jobPath = Join-Path $GuestInput 'job.py'
    $jobHash = (Get-FileHash -LiteralPath $jobPath).Hash.ToLowerInvariant()
    if ($manifest.run_id -cne $Evidence.run_id -or $manifest.job_sha256 -cne $jobHash) {
        throw 'The staged job manifest does not match the run ID and reviewed Python hash.'
    }
    $Evidence.job_sha256 = $jobHash
    $Evidence.expected_outputs = @($manifest.expected_outputs)
    $Evidence.timeout_seconds = $manifest.timeout_seconds

    $artifactPath = Join-Path $GuestOutput 'artifacts'
    [void][IO.Directory]::CreateDirectory($artifactPath)
    $account = $Credential.GetNetworkCredential()
    $blender = [Diagnostics.ProcessStartInfo]::new()
    $blender.FileName = Join-Path $GuestInput 'blender\blender.exe'
    $runner = Join-Path $GuestInput 'run_job.py'
    $blender.Arguments = '--background --factory-startup --disable-autoexec --offline-mode --python-exit-code 1 --python "{0}"' -f $runner
    $blender.WorkingDirectory = $GuestOutput
    $blender.UseShellExecute = $false
    $blender.UserName = $account.UserName
    $blender.Domain = $account.Domain
    $blender.Password = $Credential.Password
    $blender.LoadUserProfile = $true
    $Evidence.stage = 'blender-job'
    # Keep the handle returned by process creation so the exit code survives a fast exit.
    $process = [Diagnostics.Process]::Start($blender)
    try {
        if (-not $process.WaitForExit($manifest.timeout_seconds * 1000)) {
            $Evidence.stage = 'blender-job-timeout'
            $process.Kill()
            throw "Blender exceeded the $($manifest.timeout_seconds)-second job timeout."
        }
        $Evidence.job_exit_code = $process.ExitCode
    }
    finally {
        $process.Dispose()
    }

    $directory = Get-Item -LiteralPath $GuestOutput -Force
    if ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw 'The worker output directory is a link.'
    }
    $workerReport = Join-Path $GuestOutput 'job-result.json'
    if (Test-Path -LiteralPath $workerReport) {
        $file = Get-RegularJobFile $workerReport -MaxBytes 65536
        $Evidence.job = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
    }
    if ($Evidence.job_exit_code -ne 0 -or $Evidence.job.status -cne 'passed' -or
        $Evidence.job.run_id -cne $Evidence.run_id) {
        throw 'Blender did not return a successful result for this run.'
    }

    $Evidence.stage = 'artifact-validation'
    $directory = Get-Item -LiteralPath $artifactPath -Force
    if (-not $directory.PSIsContainer -or ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'The artifact directory must be a regular directory.'
    }
    $items = @(Get-ChildItem -LiteralPath $artifactPath -Force)
    if ($items.Count -ne $manifest.expected_outputs.Count -or
        (Compare-Object -ReferenceObject @($manifest.expected_outputs) -DifferenceObject @($items.Name) -CaseSensitive)) {
        throw 'The job did not produce exactly the declared artifact names.'
    }
    $files = foreach ($name in $manifest.expected_outputs) {
        Get-RegularJobFile (Join-Path $artifactPath $name)
    }
    $Evidence.stage = 'artifact-transfer'
    $pending = Join-Path $MappedOutput '.pending-artifacts'
    [void][IO.Directory]::CreateDirectory($pending)
    $artifacts = foreach ($file in $files) {
        $destination = Join-Path $pending $file.Name
        [IO.File]::Copy($file.FullName, $destination)
        $hash = (Get-FileHash -LiteralPath $destination).Hash.ToLowerInvariant()
        [ordered]@{ name = $file.Name; bytes = (Get-Item -LiteralPath $destination).Length; sha256 = $hash }
    }
    [IO.Directory]::Move($pending, (Join-Path $MappedOutput 'artifacts'))
    $Evidence.artifacts = @($artifacts)
}
