---
name: blender-materials
description: Use for creating, assigning, or checking Blender materials built with native shader nodes from colors, metallic values, and roughness.
---

# Blender materials

1. Define the target objects and surface intent. Specify Base Color in scene-linear RGB, and set Metallic and Roughness between 0 and 1. Record any conversion from sRGB values. Keep shader graphs self-contained for the JSON-only job launcher.
2. Use a Principled BSDF linked to Material Output. Assign materials to the intended object slots. Keep viewport display color and shader color in sync when a viewport comparison is useful.
3. Save the declared `.blend` and reopen it with script execution disabled. Check each saved assignment, the link to Material Output, and the shader values. Use a render when the appearance under lighting is part of the request.
4. Follow the [Phase 4 runbook](../../docs/phase4-skills.md). Start with the [material swatches](../../scripts/examples/material_swatches.py) to compare two editable surfaces without texture files.
