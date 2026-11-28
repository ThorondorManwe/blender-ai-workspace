---
name: blender-rendering
description: Use for setting up a Blender camera and lighting, and rendering a local preview PNG from a procedural scene in the offline Windows Sandbox.
---

# Blender rendering

1. Define the subject, camera framing, lighting, dimensions, and file format. Use Cycles on the CPU for the offline guest preview. Start at a small resolution with a bounded sample count.
2. Build the scene in a standalone `bpy` job. Select the active camera, aim it at the subject, and set the output format and path explicitly. Write the declared PNG under `output_dir` and report the engine, device, samples, and image size.
3. Verify the image decodes at the expected size, then verify the host artifact against the successful job report. Inspect framing, exposure, and visible detail before accepting the preview.
4. Follow the [Phase 4 runbook](../../docs/phase4-skills.md). Start with the [CPU render example](../../scripts/examples/render_preview.py) for a lit sphere on a ground plane.
