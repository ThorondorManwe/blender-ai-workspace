---
name: blender-learning
description: Use when the user wants to learn Blender manually, reproduce a project example in the UI, or understand how a bpy operation maps to an editor or tool.
---

# Manual Blender learning

1. Start with one visible outcome. Name the editor and mode, give menu labels and shortcuts, and include a checkpoint the learner can compare against the viewport or Properties editor.
2. Use a fresh scene in Blender 5.1.2. Keep **Auto Run Python Scripts** and **Allow Online Access** off. Give UI steps for the exercise and explain the matching `bpy` operations when helpful.
3. End with a small variation and a way to check the result. Use the automated example for comparison when its matching host report and artifact hash have been checked.

## Exercise: beveled plinth

1. From the default scene, select the cube in the 3D Viewport in Object Mode. Press `N` and open **Item**. Set **Dimensions** X, Y, Z to `2.4`, `1.6`, `0.6` and **Location** Z to `0.3`.
2. With the pointer over the 3D Viewport, use **Object > Apply > Scale**. Check that the Scale values are `1` on all three axes and the Dimensions stayed the same. Applying scale keeps the bevel width consistent across axes.
3. In **Modifier Properties**, add a **Bevel** modifier. Set **Affect** to **Edges**, **Width Type** to **Offset**, **Width** to `0.08`, **Segments** to `3`, and **Limit Method** to **None**.
4. Orbit to check the rounded corners. In side view (`Numpad 3`), check that the base meets the ground at Z `0`. Try setting **Segments** to `1` and compare the flatter edge profile, then undo the change.

The cube, applied scale, and modifier correspond to the [parametric plinth job](../../scripts/examples/model_plinth.py).
