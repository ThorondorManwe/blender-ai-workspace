# Run the Phase 4 Blender examples

The project skills live under `skills/`. Ask Codex to read the matching `SKILL.md` from the workspace. Use the learning skill to reproduce the plinth in the Blender UI.

| Skill | Example | Output and expected result |
| --- | --- | --- |
| [Modeling](../skills/blender-modeling/SKILL.md) | [model_plinth.py](../scripts/examples/model_plinth.py) | `plinth.blend` reopens with the `Plinth` mesh on Z `0`, applied scale, and an editable `0.08`-wide bevel with three segments. |
| [Materials](../skills/blender-materials/SKILL.md) | [material_swatches.py](../scripts/examples/material_swatches.py) | `material_swatches.blend` reopens with assigned Matte Clay and Satin Brass materials. Their Principled shaders link to Material Output. Metallic and Roughness are `0` and `0.65` for clay and `1` and `0.35` for brass. |
| [Rendering](../skills/blender-rendering/SKILL.md) | [render_preview.py](../scripts/examples/render_preview.py) | `preview.png` decodes at `256 × 192`. Cycles uses the CPU at 16 samples. The image is a teal sphere and its shadow under an area light. |
| [Manual learning](../skills/blender-learning/SKILL.md) | Beveled plinth exercise in the skill | A `2.4 × 1.6 × 0.6` plinth with its base at Z `0`, unit scale, and a three-segment bevel. |

## Review and stage a job

Read the selected Python file and any JSON before calculating the reviewed SHA-256. Each example is a standalone local `bpy` job. The plinth accepts an optional JSON object with numeric `width`, `depth`, and `height` between `0.5` and `10` Blender units. Defaults are `2.4`, `1.6`, and `0.6`. The other examples use fixed settings and accept an empty object.

From the workspace root in regular desktop Windows PowerShell, choose one row by setting `$example` to `model`, `materials`, or `render`. These commands calculate the reviewed file's hash and stage one run. To exercise JSON input, add `InputJson` to `$jobArgs` before staging the model. Point it at a reviewed `.json` file under `work/inputs/`, for example one containing `{"width":3,"depth":1.8,"height":0.7}`.

```powershell
$example = 'model'
$examples = @{
    model     = @{ JobScript = '.\scripts\examples\model_plinth.py'; ExpectedOutputs = 'plinth.blend' }
    materials = @{ JobScript = '.\scripts\examples\material_swatches.py'; ExpectedOutputs = 'material_swatches.blend' }
    render    = @{ JobScript = '.\scripts\examples\render_preview.py'; ExpectedOutputs = 'preview.png' }
}
$jobArgs = $examples[$example]
$jobArgs.ReviewedSha256 = (Get-FileHash -LiteralPath $jobArgs.JobScript -Algorithm SHA256).Hash
# $jobArgs.InputJson = '.\work\inputs\phase4-plinth.json'
$stagedId = '' # Optional ID from an existing staged run on your machine
if ($stagedId) {
    $runPath = (Resolve-Path -LiteralPath ".\work\phase3-$stagedId" -ErrorAction Stop).Path
    $manifest = Get-Content -LiteralPath (Join-Path $runPath 'input\job.json') -Raw -ErrorAction Stop |
        ConvertFrom-Json
    $stagedHash = (Get-FileHash -LiteralPath (Join-Path $runPath 'input\job.py') -Algorithm SHA256).Hash
    if ($manifest.run_id -ne $stagedId -or $manifest.job_sha256 -ne $jobArgs.ReviewedSha256 -or
        @($manifest.expected_outputs).Count -ne 1 -or $manifest.expected_outputs[0] -cne $jobArgs.ExpectedOutputs -or
        $stagedHash -ne $jobArgs.ReviewedSha256) {
        throw 'The staged run differs from the reviewed example. Stage a fresh run.'
    }
    $run = [pscustomobject]@{
        RunId = $stagedId
        Configuration = Join-Path $runPath 'Blender-Job.wsb'
        Report = Join-Path $runPath 'output\job-report.json'
        Artifacts = Join-Path $runPath 'output\artifacts'
    }
} else {
    $run = & .\scripts\automation\New-BlenderJob.ps1 @jobArgs
}
$run | Format-List
Start-Process -FilePath $run.Configuration
```

The launcher retains `work/phase3-<id>/` as its run directory. Each guest runs the existing isolation probe before the example. If the managed shell returns `0x80070057`, open the staged `.wsb` in regular desktop PowerShell or File Explorer. See the [Phase 4 verification results](development-status.md#acceptance-criteria) and the [job guide](run-blender-jobs.md).

## Check the result

After `job-report.json` appears, verify the run IDs, exit codes, isolation probe, and reviewed script hash. The commands below compare the declared artifact's byte count and SHA-256 to the report.

```powershell
$report = Get-Content -LiteralPath $run.Report -Raw -ErrorAction Stop | ConvertFrom-Json
if ($report.status -ne 'passed' -or $report.stage -ne 'complete' -or
    $report.run_id -ne $run.RunId -or $report.blender.status -ne 'passed' -or
    $report.blender_exit_code -ne 0 -or $report.blender.run_id -ne $run.RunId -or
    $report.blender.blender_version -ne '5.1.2' -or $report.blender.python_version -ne '3.13.9' -or
    $report.job.status -ne 'passed' -or $report.job_exit_code -ne 0 -or
    $report.job.run_id -ne $run.RunId -or $report.job_sha256 -ne $jobArgs.ReviewedSha256) {
    throw "Check the run report at $($run.Report)."
}
$probe = $report.blender
if ($report.active_adapters -ne 0 -or $report.default_routes -ne 0 -or
    $report.mapped_input_write_denied -ne $true -or $probe.standard_user -ne $true -or
    $probe.online_access -ne $false -or $probe.auto_run_scripts -ne $false -or
    $probe.ipv4_route_blocked -ne $true -or $probe.ipv6_route_blocked -ne $true -or
    $probe.guest_input_write_denied -ne $true -or $probe.host_canary_inaccessible -ne $true) {
    throw 'The reported isolation checks differ from the expected guest configuration.'
}
$artifact = @($report.artifacts)
if ($artifact.Count -ne 1 -or $artifact[0].name -cne $jobArgs.ExpectedOutputs) {
    throw 'The report has an unexpected artifact list.'
}
$entries = @(Get-ChildItem -LiteralPath $run.Artifacts -Force -ErrorAction Stop)
if ($entries.Count -ne 1 -or $entries[0] -isnot [IO.FileInfo] -or
    ($entries[0].Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'The host artifact folder must contain only the declared file.'
}
$file = Get-Item -LiteralPath (Join-Path $run.Artifacts $jobArgs.ExpectedOutputs) -ErrorAction Stop
$sha256 = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
if ($file.Length -lt 1 -or $file.Length -ne $artifact[0].bytes -or $sha256 -ne $artifact[0].sha256) {
    throw 'The host artifact differs from the guest report.'
}
$report.job.details | ConvertTo-Json -Depth 8
```

Compare the details to the expected result above. If you supplied dimensions in JSON, compare them with `dimensions_xyz`. For the PNG, inspect the sphere, shadow, and framing. Treat the files as guest-generated data and keep script auto-run disabled when inspecting Blender files. Close the guest before opening another run.
