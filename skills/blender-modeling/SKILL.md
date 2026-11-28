---
name: blender-modeling
description: Use for repeatable Blender modeling from dimensions, primitives, and modifiers, including generating and checking a local .blend scene with bpy.
---

# Blender modeling

1. Define the object names, dimensions, origin, ground plane, and which modifiers should remain editable. Record defaults and any units or assumptions.
2. Build a small standalone `bpy` job with `run(inputs, output_dir)`. Start with a factory-empty scene and validate dimensions before changing the scene. Apply scale before adding modifiers whose widths depend on scale.
3. Save the declared `.blend` under `output_dir`. Reopen it with `load_ui=False` and `use_scripts=False`. Check the saved dimensions, transforms, and modifier settings, and return those values for the job report.
4. Follow the [Phase 4 runbook](../../docs/phase4-skills.md) to review, stage, and verify the job. Start with the [parametric plinth](../../scripts/examples/model_plinth.py) for a ground-aligned solid with editable beveled edges.
