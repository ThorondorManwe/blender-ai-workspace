# Development status

The project runs reviewed Blender jobs in an offline Windows Sandbox and returns declared artifacts for local inspection. The procedural city block is the first verified export example.

## Verified environment

| Component | Tested configuration |
| --- | --- |
| Host | Windows 11 Pro 26H2, build `26300.10075`, on x64. Windows Sandbox launcher `10.0.26100.9949`. |
| Tooling | Windows PowerShell `5.1.26100.10068` and Git `2.54.0.windows.1`. |
| Blender | Official Blender `5.1.2` build `ec6e62d40fa9` with bundled Python `3.13.9`. |
| Optional preview | Node.js `24.15.0`, pnpm `11.6.0`, Three.js `0.185.1`, and a desktop WebGL 2 browser. The browser build was unrecorded. |

These versions describe the test workstation. Compatibility with other host configurations remains to be verified.

## Phase 2 verification evidence

The guest probe verified the standard user token, offline mode, disabled script auto-run, zero active adapters or default routes, blocked route probes, denied writes to both input locations, and an inaccessible unmapped host test file. The host received the JSON report in the designated output folder. The generated configuration was checked for Protected Client, disabled networking, vGPU and device redirection, and the two scoped mappings. See the [security model](security-model.md).

## Phase 3 final review

The create-and-reopen fixture saved a cube, reopened its `.blend` file in the guest, and returned the declared artifact. The host matched its size and SHA-256 to the report. The controlled failure returned a report with the expected exception and exit code and withheld the partial output. See the [job guide](run-blender-jobs.md).

## Acceptance criteria

Phase 4 verified the manual plinth exercise and three isolated examples. The model reopened with editable bevel geometry, the material swatches reopened with their assigned shaders and values, and the CPU preview produced a 256 × 192 PNG. See the [Phase 4 examples](phase4-skills.md) for the expected results.

## Phase 5 testing and validation

Eight fresh guest runs verified repeatable plinth geometry, saved material values, a 16-sample Cycles CPU preview, controlled failure, unexpected output rejection, and the live timeout. Each returned artifact matched its report. Equivalent `.blend` files differed in bytes and matched on the reopened properties. The equivalent PNGs differed in text metadata and matched on every decoded pixel. See the [validation runbook](phase5-validation.md).

## Phase 6 first project

Two isolated runs of the 44 × 36 m city block produced byte-identical GLB, glTF, and BIN artifacts. The host verifier decoded 22 meshes, 12 materials, and 1,704 triangles in both formats. Three.js loaded both formats and raycasting selected Market, Studio, Library, and Plaza. Desktop verification confirmed rendering with shadows and orbit, pan, zoom, and reset. The exact desktop load messages were unrecorded. See the [city block guide](phase6-city-block.md) to reproduce the exports and preview.

GPU rendering in the guest, external linked assets, and the Hyper-V fallback remain unverified.
