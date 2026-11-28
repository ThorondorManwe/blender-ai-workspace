# Architecture

The workflow starts in VS Code and Codex, where scripts are written and reviewed. Phase 2 verified an offline Windows Sandbox with a fixed Blender smoke test. Phase 3 uses that boundary to run reviewed modeling jobs and return their declared artifacts to a designated output folder.

## Implemented in Phase 2

| Component | Responsibility |
| --- | --- |
| Host PowerShell staging | Check the installed Blender executable's signature, stage the trusted runtime and probe, and generate a custom `.wsb` with read-only input and writable output mappings for that run. |
| Guest PowerShell bootstrap | Create a disposable standard user, configure guest-local directory permissions, launch Blender under that account, and write the smoke-test report to the host output share. |
| Blender Python probe | Check the process token, network routes, Blender preferences, and file boundaries. Write the worker result to the designated guest-local output. |

The run directories and generated payloads are under ignored `work/`. The workspace root remains outside the guest mappings. See the [Phase 2 verification](development-status.md#phase-2-verification-evidence) and [security model](security-model.md).

## Implemented in Phase 3

| Component | Responsibility |
| --- | --- |
| `New-BlenderJob.ps1` | Stage a reviewed Python file, optional JSON data, and a manifest of declared output names. Return the configuration, report, and artifact paths. |
| `SandboxHost.ps1` and `Initialize-Phase2Guest.ps1` | Share the Phase 2 staging and guest controls. Run the original smoke test in the same guest before the modeling job. |
| `Invoke-GuestBlenderJob.ps1` | Verify the staged job hash, run Blender under the same standard account with a timeout, check the declared names and nonempty regular files, and transfer the results. |
| `run_job.py` | Load the JSON input and invoke the reviewed job through Blender's bundled Python. Record job details or the Python error. |

The [job guide](run-blender-jobs.md) defines the inputs, outputs, and report fields. The [Phase 3 final review](development-status.md#phase-3-final-review) records the verified `.blend` transfer, controlled failure, and Sandbox isolation checks.

## Implemented in Phase 4

| Component | Responsibility |
| --- | --- |
| `skills/` | Describe repeatable modeling, materials, rendering, and manual learning workflows. |
| `scripts/examples/` | Provide standalone `bpy` jobs for a plinth, material swatches, and a CPU preview PNG. Each example uses the Phase 3 job contract. |
| [Phase 4 runbook](phase4-skills.md) | Map each skill to its example and show how to stage it and verify its report and artifact. |

## Phase 6 city block

`scripts/examples/city_block.py` builds an editable procedural scene from a small height input and uses the native Blender exporter to return GLB and separate glTF plus BIN. The existing Sandbox job launcher handles execution, probing, and declared artifact transfer. The host checker reads both exports as data and compares their geometry and materials with the guest report. A separate offline Three.js page on the host loads checked exports through a file picker. See the [city block runbook](phase6-city-block.md) and [verification record](development-status.md#phase-6-first-project).

Keep paths relative to the project or pass them to the launcher so scripts can run on other machines. Use Blender-native functionality first and make new dependencies explicit.

See the [roadmap](roadmap.md) for implementation order.
