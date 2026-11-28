# Blender AI Automation

A local, AI-assisted Blender development environment for procedural modeling, materials, rendering, animation, and asset exports. The first project is a procedural city block with GLB and glTF exports for Three.js.

Use Codex to draft and review changes. Use official Blender builds and the native `bpy` API to run reviewed automation with Blender's bundled Python.

| Directory | Purpose |
| --- | --- |
| `docs/` | Setup, architecture, security model, roadmap, and verification results |
| `scripts/` | Reviewed Blender automation and PowerShell launchers |
| `skills/` | Project-authored AI skills |
| `tests/` | Automated checks and reviewed fixtures |
| `work/inputs/`, `work/phase3-<id>/output/` | Local job inputs and per-run artifacts, ignored by Git |

Start with [installation and verification](docs/installation.md) and read the [security policy](SECURITY.md) before working with scripts or external `.blend` files. The [development status](docs/development-status.md) records the tested platform and results. The [roadmap](docs/roadmap.md) lists the project phases.

Use the [Blender job guide](docs/run-blender-jobs.md) to stage and run a reviewed script in Windows Sandbox.

See the [Phase 4 examples](docs/phase4-skills.md) for the project skills, reviewed jobs, and manual Blender exercise.

See the [Phase 6 city block](docs/phase6-city-block.md) for the scene specification, isolated export job, and optional offline Three.js preview. The Blender jobs use the local Blender installation and bundled Python. The preview has separate setup steps for Node.js, pnpm, and the pinned Three.js package.

## License

The project-authored source and documentation are licensed under the GNU General Public License, version 3 or later (GPL-3.0-or-later). See the [license text](LICENSE).

The optional browser preview uses Three.js under its own [MIT license](https://github.com/mrdoob/three.js/blob/dev/LICENSE). The preview builder embeds the notice from the pinned Three.js package.
