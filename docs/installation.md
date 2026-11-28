# Installation and verification

Use a supported Windows edition with Windows Sandbox, firmware virtualization enabled, Windows PowerShell 5.1, and an official Blender Foundation installation on a fixed local drive. The verified versions are in [development status](development-status.md). Blender's bundled Python provides the runtime for `bpy` scripts. Git is useful for working on the source. VS Code and Codex are optional for running the documented examples.

1. Use [Microsoft's Windows Sandbox installation guide](https://learn.microsoft.com/en-us/windows/security/application-security/application-isolation/windows-sandbox/windows-sandbox-install) to check prerequisites, enable the feature, and restart if requested. The project sets the guest memory to 8,192 MB and keeps a local copy of the Blender runtime for each staged job. Allow enough host memory and disk space for those copies.
2. Use an official Blender installation that passes the launcher’s Blender Foundation Authenticode check. The launcher defaults to `Blender Foundation\Blender 5.1` under `Program Files`. For another location, pass the absolute installation directory with `-BlenderDirectory` when staging a job.
3. With the source in a regular local directory, follow the smoke test below, then [verify the offline guest](security-model.md#run-the-smoke-test) and [run the create-and-reopen fixture](run-blender-jobs.md#stage-and-run-the-verification-scene) from regular desktop Windows PowerShell.

## Smoke test on Windows

From regular PowerShell, use the absolute path to your trusted Blender executable. The example matches the initial workstation. The probe assumes Blender 4.2 or newer for `--offline-mode`. It prints the Python and Blender API versions, reads the default scene, and prints Blender's online-access state for the process.

```powershell
$blenderExe = 'C:\Program Files\Blender Foundation\Blender 5.1\blender.exe'
& $blenderExe --version | Out-Host

$probe = "import sys, bpy; print('Python:', sys.version.split()[0]); print('bpy:', bpy.app.version_string); print('Scene:', bpy.context.scene.name); print('Online access:', bpy.app.online_access)"
& $blenderExe --background --factory-startup --disable-autoexec --offline-mode `
    --python-exit-code 1 --python-expr $probe | Out-Host
"Blender exit code: $LASTEXITCODE"
```

Expect an exit code of `0`, Python and `bpy` version lines, a scene name, and `Online access: False`. Check the normal Blender session under **Edit → Preferences**. **Save & Load → Auto Run Python Scripts** and **System → Network → Allow Online Access** should both be off.

See [Blender installation on Windows](https://docs.blender.org/manual/en/latest/getting_started/installing/windows.html) and [Blender command-line arguments](https://docs.blender.org/manual/en/5.1/advanced/command_line/arguments.html).

## Optional city block preview

The export verifier uses Node.js. Building the offline browser preview also needs pnpm, Windows `tar.exe`, and the pinned Three.js package. The [city block guide](phase6-city-block.md#build-and-test-the-offline-viewer) covers acquisition and browser requirements.
