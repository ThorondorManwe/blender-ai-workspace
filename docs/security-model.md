# Security model

The working tree holds reviewed project code and documentation. External assets and generated files live in the ignored `work/` directory. Git ignore rules serve version control hygiene. OS controls enforce execution and data access boundaries.

Blender's auto-run setting covers automatic script execution. Its offline setting governs Blender features and extensions that respect the setting. Python code can still act with the privileges and network access of its process. Treat both Blender settings as part of the workflow and verify the OS boundary separately.

## Windows Sandbox for Phase 2

Windows Sandbox provides a disposable Windows guest backed by Microsoft's hypervisor. It has per-session controls for networking and folder mappings. A dedicated Hyper-V VM is the fallback if Sandbox cannot support the standard-user launch or later needs persistent state. A dedicated VM would require a guest OS and a separate offline transfer workflow. See [Windows Sandbox configuration](https://learn.microsoft.com/en-us/windows/security/application-security/application-isolation/windows-sandbox/windows-sandbox-configure-using-wsb-file) and [Hyper-V device sharing](https://learn.microsoft.com/en-us/windows-server/virtualization/hyper-v/enhanced-session-mode).

| Control | Phase 2 configuration |
| --- | --- |
| Network and device access | Disable sandbox networking, clipboard, microphone, camera, printer redirection, and virtualized GPU. Enable Protected Client. |
| Host inputs | Map a fresh staging folder read-only. It contains the signed Blender installation, the reviewed smoke-test scripts, and synthetic probe metadata. |
| Host output | Map one fresh, empty output folder writable. The guest bootstrap returns a JSON report there. Treat the contents of the folder as guest-generated data. |
| Guest worker | The native Sandbox logon account provisions a standard local user. That user can read the guest-local input copy and write to the guest-local output directory. Blender uses factory startup, explicit auto-run and offline flags, and its bundled Python. |
| Unmapped host data | The workspace root, host profile, credentials, and unrelated folders stay outside the mappings. A synthetic file beside the shared folders tests that an unmapped host file is inaccessible. Guest temporary files and the guest profile remain on the disposable guest filesystem. |

The [recorded guest run](development-status.md#phase-2-verification-evidence) exercised the standard-user token, network routes, file boundaries, and report transfer. Protected Client, vGPU, and device redirection were checked against the generated XML. The host test file was synthetic and outside both mappings.

## Run the smoke test

1. Enable the built-in Windows Sandbox optional feature from an administrator PowerShell session if needed. The command leaves restart timing under your control. Restart Windows if the result says `RestartNeeded: True`. See [Microsoft's installation steps](https://learn.microsoft.com/en-us/windows/security/application-security/application-isolation/windows-sandbox/windows-sandbox-install).

   ```powershell
   Enable-WindowsOptionalFeature -Online -FeatureName Containers-DisposableClientVM -All -NoRestart
   ```

2. From regular PowerShell in the workspace, run the staging script. It checks the Blender Foundation signature on `blender.exe`, copies the installed runtime, and creates a fresh configuration and report path under `work/phase2-<id>/`. The execution policy flag applies to the child PowerShell process.

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\security\New-Phase2Sandbox.ps1
   ```

3. Open the `Blender-Phase2.wsb` path from File Explorer or with `Start-Process -FilePath` in regular desktop PowerShell, passing the full path. The reviewed logon script runs the test in the guest. Staging the runtime within the guest can take a few minutes.
4. Read `phase2-report.json` at the printed `Report` path as plain text. Confirm both `status` values are `passed`, both `run_id` values match the host run directory, and the following conditions hold. Confirm the host-only canary still exists and `input/write-probe.txt` is absent. Record the run and close Sandbox to discard the guest.

   | Evidence | Expected result |
   | --- | --- |
   | Mapped host input write | `mapped_input_write_denied: true` |
   | Guest network | `active_adapters: 0`, `default_routes: 0`, and both worker route probes report `true` |
   | Blender run | `blender_exit_code: 0`, version and scene reported, `online_access: false`, and `auto_run_scripts: false` |
   | Worker token and file access | `standard_user: true`, `guest_input_write_denied: true`, and `host_canary_inaccessible: true` |
   | Output | The worker created its report in the guest-local output directory and the bootstrap wrote the host report to the designated share |

If the report shows `failed`, use its `stage` and `error` fields to diagnose the failure. If no report appears, check the Sandbox window for a launch or mapping error. Close the guest and generate a fresh run after changing a script or configuration. Record pending checks in [development status](development-status.md).

## Review inputs and outputs

- Read generated Python before staging it. Review what modules it imports, what files it accesses, and whether it launches processes or uses the network. Use explicit paths for the files the job requires.
- Keep external `.blend` files and their assets in `work/inputs/` until a verified isolated workflow can stage the specific files the job needs. Keep script auto-run disabled and review linked libraries, paths, and embedded scripts inside the guest.
- Output written to the host share persists after the guest closes. Inspect the expected filenames, formats, and sizes as data. Keep outputs there until reviewed. Open `.blend` results with auto-run disabled and validate model exports before importing them into other projects.
- The standalone Phase 2 configuration stages the reviewed smoke test. The Phase 3 launcher uses the same staging helper and bootstrap. Each Phase 3 guest runs the unchanged smoke test before its reviewed job and stops if any isolation check fails.
- Phase 3 binds the staged Python file to its reviewed SHA-256 and accepts an optional JSON object as job data. The job runs under the same standard guest account as the probe. The bootstrap transfers declared, nonempty regular files from guest-local storage and records their hashes. Review Python with its full process privileges in mind, including any subprocesses it starts. See the [job guide](run-blender-jobs.md).

See [Blender scripting and security](https://docs.blender.org/manual/en/latest/advanced/scripting/security.html) and [Blender command-line arguments](https://docs.blender.org/manual/en/5.1/advanced/command_line/arguments.html).
