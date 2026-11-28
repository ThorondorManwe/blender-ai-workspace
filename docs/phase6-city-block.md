# Phase 6 city block

## Three.js dependency review

| Item | Decision for Phase 6 |
| --- | --- |
| Candidate | Three.js `0.185.1` from the official `three` npm package. Use its WebGL renderer, `GLTFLoader`, and `OrbitControls` to check both Blender formats. Node.js is already available for the local checks and viewer build. |
| Source and license | [Official Three.js repository](https://github.com/mrdoob/three.js), [npm version list](https://www.npmjs.com/package/three?activeTab=versions), and [MIT license](https://github.com/mrdoob/three.js/blob/dev/LICENSE). Retain the pinned package's bundled license with the generated viewer. |
| Acquisition | `Get-ThreePackage.ps1` uses `pnpm view` for the official registry metadata, downloads that exact archive, and checks SHA-512 against `dist.integrity`. It extracts only selected files into ignored `work/`. Review the extracted dependencies before the first browser run. The script skips installation and package lifecycle scripts. |
| Runtime boundary | Third-party JavaScript and browser parsing of model files add supply-chain and input handling risks. Use the viewer locally with verified files selected by the user, a blocked network policy, no CDN, and no listener. Reject unexpected resource references before passing a model to the loader. The viewer runs on the host, outside the Windows Sandbox used by Blender. |
| Alternatives | Blender re-import or offline container inspection can check exports without a browser dependency. Babylon.js is a separate viewer dependency that would require its own review. Neither runs the requested Three.js loader. |

## Scene and repeatable input

Save `{"building_heights_m":[8,12,6]}` as UTF-8 in `work/inputs/phase6-city-block.json`. The three values set Market, Studio, and Library wall heights in that order. Each must be an integer from `4` to `16`. An empty object uses the same defaults. Window course count follows wall height. Each box uses Blender mesh geometry and one opaque Principled material. One Blender unit is one meter. The map plane is Blender X/Y with `+Z` up. The glTF exports use `[x, z, -y]` with `+Y` up. [Blender 5.1 exporter API](https://docs.blender.org/api/5.1/bpy.ops.export_scene.html) · [Khronos glTF 2.0 specification](https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html)

| Mesh names | Location and dimensions in Blender meters | Materials |
| --- | --- | --- |
| `Base` | Center `(0, 0)`. Footprint `44 × 36`, from `(-22, -18)` to `(22, 18)`. Z `-0.55` to `0`. | `BaseStone` |
| `Roads`, `LaneMarkings`, `Crosswalks` | Perimeter roads `6` wide at Z `0` to `0.06`. East/west strips centered at X `±19`. North/south strips centered at Y `±15`. Dashed center lines and four crossings rise to Z `0.072`. | `Asphalt`, `Paint` |
| `Sidewalk` | Center `(0, 0)`, `32 × 24`, Z `0` to `0.2`. | `Concrete` |
| `Market`, `Studio`, `Library` | Wall centers `(-9, -6)`, `(9, -6)`, and `(-9, 6)`. Footprints `8 × 7`, `9 × 8`, and `10 × 7`. Each starts at Z `0.2`. Default wall tops are `8.2`, `12.2`, and `6.2`. | `Brick`, `Ochre`, `Teal` respectively |
| `<name>_Roof`, `<name>_Windows`, `<name>_Door` | Each roof extends `0.14` beyond each wall, rises `0.24` above it, and covers its full footprint. Windows repeat on south and east walls. Doors are centered on south walls. | `Roof`, `Glass`, `Glass` |
| `Plaza`, `Planters`, `Trunks`, `Canopies`, `Benches` | Plaza centered at `(8.5, 6)`, footprint `10 × 8`, Z `0.2` to `0.26`. Four trees at the combinations of X `5.5` and `11.5` with Y `4` and `8`. Benches at `(8.5, 3.25)` and `(8.5, 8.75)`. | `PlazaStone`, `Concrete`, `Wood`, `Leaves`, `Wood` |

All 22 mesh names are stable for the fixture. The 12 materials use fixed colors, metallic `0`, and per-material roughness. Exact linear PBR values, triangle counts, object bounds, and selection IDs are in the guest job details. The `building` custom property groups the body, glass, and roof for each building, and the trees, seating, and surface for the plaza.

## Run the reviewed Blender job

From the workspace root, create the fixture if it is missing. Review `scripts/examples/city_block.py` and the input JSON before running the staging block. The final command opens the configuration in regular desktop PowerShell. Wait for the report before closing that guest. Use the same input for a repeat run and open one Sandbox at a time.

```powershell
$inputJson = 'work/inputs/phase6-city-block.json'
if (-not (Test-Path -LiteralPath $inputJson)) {
    [void][IO.Directory]::CreateDirectory((Join-Path $PWD.Path 'work/inputs'))
    '{"building_heights_m":[8,12,6]}' | Set-Content -LiteralPath $inputJson -Encoding Ascii -NoNewline
}
```

```powershell
$job = 'scripts/examples/city_block.py'
$inputJson = 'work/inputs/phase6-city-block.json'
$reviewedHash = (Get-FileHash -LiteralPath $job -Algorithm SHA256).Hash
$run = & .\scripts\automation\New-BlenderJob.ps1 -JobScript $job -ReviewedSha256 $reviewedHash `
    -InputJson $inputJson -ExpectedOutputs 'city-block.glb','city-block.gltf','city-block.bin'
$run | Format-List
Start-Process -FilePath $run.Configuration
```

Use `node .\scripts\city-block\verify-exports.mjs $run.RunId` to check the report, build, isolation results, and host file size and SHA-256. The verifier reads both containers as data. It requires one embedded GLB BIN chunk and the exact `city-block.bin` sibling for the JSON glTF. It checks position, normal, and index accessors, object names and bounds, triangle counts, material assignments, and linear PBR factors. Pass both run IDs to compare decoded scene properties across fresh runs.

## Build and test the offline viewer

From the workspace root in regular desktop Windows PowerShell with Node.js, pnpm, and Windows `tar.exe` available, the first command downloads the pinned package from the official npm registry. Confirm you have permission for the download before running it. Review the extracted module imports and resource access before the first browser run. The second command verifies that the selected extracted files match the checked archive and assembles an offline HTML file under `work/`. The page embeds the MIT notice and the required modules. It selects files through the browser file picker and blocks network connections. Only the temporary local buffer URL is permitted for the separate glTF.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\scripts\city-block\Get-ThreePackage.ps1
node .\scripts\city-block\build-viewer.mjs
```

1. Open `work/city-block-viewer.html` in a current desktop browser with WebGL 2 and import maps. Pick the verified `city-block.glb` from `work/phase3-<run-id>/output/artifacts/`.
2. Confirm that the model fits the viewport and shows the three distinct walls, glazing, plaza, and painted streets. Drag to orbit, right-drag to pan, scroll to zoom, and reset the view. Click a building or tree and check that its named group is selected. Choose another group from the location selector and clear it with **None**.
3. Select `city-block.gltf` and `city-block.bin` together from the same verified run. Repeat the view and interaction checks. Confirm the same geometry, appearance, and group names in both formats. Select the `.gltf` alone once and verify the message asks for its `.bin` pair.
4. Record the browser and version, run ID, both load results, navigation and selection observations, and any visual defects in [development status](development-status.md#phase-6-first-project).
