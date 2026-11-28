# Phase 5 validation runbook

Finish [Phase 4 acceptance](development-status.md#acceptance-criteria) before starting these guest runs. Use the reviewed local launcher with official Blender 5.1.2 and bundled Python 3.13.9. Stage each case in a fresh run directory and open one Windows Sandbox guest at a time. Use regular desktop PowerShell or File Explorer to open the configuration if the managed shell returns `0x80070057`.

All eight guest runs passed their acceptance checks on November 28, 2026, including the live timeout. See the [Phase 5 review](development-status.md#phase-5-testing-and-validation) for the observed results. For a fresh comparison, use the artifacts from your own Phase 4 runs with the same scripts, inputs, and Blender build.

## Cases

| Case | Reviewed Python file | Input JSON | Declared output | Expected result |
| --- | --- | --- | --- | --- |
| `default-plinth` | `scripts/examples/model_plinth.py` | Omit | `plinth.blend` | Two fresh runs. Each reopens with the `2.4 × 1.6 × 0.6` plinth. |
| `custom-plinth` | `scripts/examples/model_plinth.py` | `work/inputs/phase4-plinth.json` | `plinth.blend` | One fresh run. Compare the reopened `3 × 1.8 × 0.7` plinth with the accepted Phase 4 result. |
| `swatches` | `scripts/examples/material_swatches.py` | Omit | `material_swatches.blend` | Compare one fresh run with the accepted Phase 4 swatches. |
| `preview` | `scripts/examples/render_preview.py` | Omit | `preview.png` | Compare one fresh run with the accepted Phase 4 render. |
| `controlled-failure` | `tests/automation/controlled_failure.py` | Omit | `verification.blend` | `failed` at `blender-job`, job exit code `1`, and `RuntimeError` after the fixture writes a partial file. |
| `output-rejection` | `tests/automation/create_reopen.py` | Omit | `expected.blend` | The fixture saves and reopens `verification.blend`. The worker passes with exit code `0`, then the launcher reports `failed` at `artifact-validation` for the unexpected name. |
| `timeout` | `tests/automation/job_timeout.py` | Omit | `verification.blend` | A 30-second deadline stops the job. Expect `failed` at `blender-job-timeout` with the deadline in the error. |

Review each selected Python file before hashing it. For the custom plinth, create `work/inputs/phase4-plinth.json` with `{"width":3,"depth":1.8,"height":0.7}` as UTF-8 text. The following commands stage one selected case and print the run ID and output paths. The final line opens that guest from regular desktop PowerShell. Set `$case` and repeat the staging commands to get a new ID for each run.

```powershell
$case = 'default-plinth'
$cases = @{
    'default-plinth'     = @{ JobScript = 'scripts/examples/model_plinth.py'; ExpectedOutputs = 'plinth.blend' }
    'custom-plinth'      = @{ JobScript = 'scripts/examples/model_plinth.py'; ExpectedOutputs = 'plinth.blend'; InputJson = 'work/inputs/phase4-plinth.json' }
    'swatches'           = @{ JobScript = 'scripts/examples/material_swatches.py'; ExpectedOutputs = 'material_swatches.blend' }
    'preview'            = @{ JobScript = 'scripts/examples/render_preview.py'; ExpectedOutputs = 'preview.png' }
    'controlled-failure' = @{ JobScript = 'tests/automation/controlled_failure.py'; ExpectedOutputs = 'verification.blend' }
    'output-rejection'   = @{ JobScript = 'tests/automation/create_reopen.py'; ExpectedOutputs = 'expected.blend' }
    'timeout'            = @{ JobScript = 'tests/automation/job_timeout.py'; ExpectedOutputs = 'verification.blend'; TimeoutSeconds = 30 }
}
$jobArgs = $cases[$case]
$jobArgs.ReviewedSha256 = (Get-FileHash -LiteralPath $jobArgs.JobScript -Algorithm SHA256 -ErrorAction Stop).Hash
$run = & .\scripts\automation\New-BlenderJob.ps1 @jobArgs
$run | Format-List
Start-Process -FilePath $run.Configuration
```

## Verify and record the evidence

For every run, check the final `job-report.json`, matching run IDs and reviewed SHA-256, the manifest's declared filename, and the passing isolation probe. Use the full [Phase 4 report checker](phase4-skills.md#check-the-result) for success cases. For negative cases, use its isolation checks and verify the expected failure stage and host output below. Close each guest after gathering the evidence. Compare saved scene properties and visible render quality across runs. The verified renders differed in PNG text metadata and matched in every decoded pixel. Use each file's own report to verify transfer integrity.

- **Plinth.** Confirm the JSON or default dimensions, one mesh at base Z `0`, unit scale, and an editable bevel with width `0.08` and three segments. The example checks the saved scene after reopening it. Use a tolerance of `0.00001` for dimensions, ground alignment, and bevel width.
- **Swatches.** Confirm both object and material names and assignments, the Principled-to-Surface links, and saved Base Color, Metallic, and Roughness. The expected linear RGBA values are `(0.45, 0.11, 0.07, 1.0)` for Matte Clay and `(0.56, 0.33, 0.12, 1.0)` for Satin Brass. Expected Metallic and Roughness are `0` and `0.65` for clay and `1` and `0.35` for brass. Use a tolerance of `0.00001` for numeric values.
- **Preview.** Verify the guest reports Cycles CPU at 16 samples. Decode both PNGs at `256 × 192` on the host. Inspect the teal sphere, visible contact shadow, and edge clearance. Record visible defects such as clipping, a blank frame, or noise that obscures the subject.
- **Failure, rejection, and timeout.** Verify the expected stage and worker result in the table. The report must be the only entry in the host `output/` folder for each case. For timeout, confirm `timeout_seconds` is `30`. If the guest cannot launch, record the launch error and leave live timeout verification pending.

Record each case, run ID, observed result, and any gap in [development status](development-status.md#phase-5-testing-and-validation). Generated run folders belong under ignored `work/`.
