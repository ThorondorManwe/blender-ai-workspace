# Run reviewed Blender jobs

Use regular Windows PowerShell 5.1 from the workspace root. Review the Python source and optional data before staging. The launcher checks the official Blender executable, creates a fresh run under ignored `work/`, and prints the paths you need. Open the generated `.wsb` to start the offline guest.

## Job inputs and outputs

| Input | Requirement |
| --- | --- |
| `-JobScript` | One regular local `.py` file inside the workspace. Define `run(inputs, output_dir)` and return a JSON-serializable dictionary. Keep report keys distinct regardless of case and use at most 64 KiB of serialized report data. Use `bpy` and Blender's bundled Python libraries. |
| `-ReviewedSha256` | SHA-256 of the reviewed Python file. The launcher checks the source and staged copy. The guest checks the staged copy before execution. |
| `-InputJson` | Optional UTF-8 JSON object up to 64 KiB in `work/inputs/`. The job receives the parsed dictionary or an empty dictionary. |
| `-ExpectedOutputs` | One or more distinct, lowercase basenames. Use letters, digits, underscores, and hyphens in the stem and one of `.blend`, `.png`, `.glb`, `.gltf`, `.bin`, or `.json`. Start the stem with a letter or digit and use up to 64 characters. |
| `-TimeoutSeconds` | Seconds allowed for the modeling Blender process. Default 300, range 5–1,800. |
| `-BlenderDirectory` | Optional absolute path to an official Blender installation on a fixed local drive. Defaults to the verified Blender 5.1 installation. |
| `-Launch` | Optional switch that opens the generated configuration from PowerShell after staging. Wait for the guest report to confirm completion. |

Write the declared nonempty files directly to `output_dir`, a `pathlib.Path` in guest-local storage. The launcher checks the full filename set before transfer. Only the Python file and optional JSON are accepted as job-specific inputs. Workflows that require linked assets, input `.blend` files, or additional Python modules need their own reviewed staging design.

## Stage and run the verification scene

The commands calculate the hash of the reviewed fixture, stage it, and open its configuration. The guest checks isolation, creates a cube, saves the scene, reopens it with script execution disabled, and verifies the cube's location and geometry.

```powershell
$job = '.\tests\automation\create_reopen.py'
$hash = (Get-FileHash -LiteralPath $job -Algorithm SHA256).Hash
$run = & .\scripts\automation\New-BlenderJob.ps1 -JobScript $job -ReviewedSha256 $hash -ExpectedOutputs 'verification.blend'
$run | Format-List
Start-Process -FilePath $run.Configuration
```

After `job-report.json` appears, read it as data. Confirm the run ID matches `$run.RunId`, the top-level status is `passed`, `job_exit_code` is `0`, and `job.details.reopened` is true. Confirm the declared artifact is in `$run.Artifacts` and its host SHA-256 matches `artifacts[0].sha256`. Close the guest to discard its local state.

```powershell
$report = Get-Content -LiteralPath $run.Report -Raw | ConvertFrom-Json
$report | ConvertTo-Json -Depth 16
Get-FileHash -LiteralPath (Join-Path $run.Artifacts 'verification.blend') -Algorithm SHA256
```

For the controlled failure, close the first guest and repeat the staging commands with `tests/automation/controlled_failure.py`. Keep `verification.blend` as the declared output. The fixture writes a partial file and raises an exception. Expect a `failed` report at stage `blender-job`, a nonzero `job_exit_code`, the exception type and message under `job`, and no returned artifact.

## Diagnose failures

| Result | What to check |
| --- | --- |
| Staging throws an error | Check the reported input, reviewed hash, installation path, or copy error. |
| The guest report shows `failed` | Read `stage`, `error`, and any nested `blender` or `job` result. `blender_exit_code` is for the isolation probe. `job_exit_code` is for the modeling job. |
| The report shows `blender-job-timeout` | The bootstrap attempts to stop the modeling Blender process. Close the Sandbox to discard the guest, including any remaining processes. |
| No final report appears | Check the Sandbox window for startup, mapping, or bootstrap errors. If the guest stalls during setup or verification, close it and stage a fresh run. |
| The output contains `.pending-artifacts` or `.pending-job-report.json` | Transfer was interrupted. Accept artifacts only when the matching final report shows `passed`. |

Each run stages a copy of Blender and retains it under `work/`. Inspect returned files as guest-generated data and keep auto-run disabled when opening them. See the [security model](security-model.md).
