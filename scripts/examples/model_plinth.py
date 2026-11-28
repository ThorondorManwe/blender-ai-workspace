"""Build and verify an editable, ground-aligned beveled plinth."""

from math import isclose

import bpy


DEFAULT_DIMENSIONS = {"width": 2.4, "depth": 1.6, "height": 0.6}


def run(inputs, output_dir):
    if inputs.keys() - DEFAULT_DIMENSIONS.keys():
        raise ValueError("Use only width, depth, and height.")

    dimensions = []
    for name, default in DEFAULT_DIMENSIONS.items():
        value = inputs.get(name, default)
        if type(value) not in (int, float) or not 0.5 <= value <= 10:
            raise ValueError(f"{name} must be a number between 0.5 and 10.")
        dimensions.append(float(value))

    height = dimensions[2]
    path = output_dir / "plinth.blend"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, height / 2))
    plinth = bpy.context.object
    plinth.name = "Plinth"
    plinth.scale = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    bevel = plinth.modifiers.new("Edge Bevel", "BEVEL")
    bevel.affect = "EDGES"
    bevel.limit_method = "NONE"
    bevel.offset_type = "OFFSET"
    bevel.width = 0.08
    bevel.segments = 3
    bpy.ops.wm.save_as_mainfile(filepath=str(path))
    bpy.ops.wm.open_mainfile(filepath=str(path), load_ui=False, use_scripts=False)

    scene = bpy.context.scene
    saved_plinth = scene.objects.get("Plinth")
    if len(scene.objects) != 1 or saved_plinth is None or saved_plinth.type != "MESH":
        raise RuntimeError("The saved scene must contain one plinth mesh.")

    saved_dimensions = list(saved_plinth.dimensions)
    evaluated = saved_plinth.evaluated_get(bpy.context.evaluated_depsgraph_get())
    minimum_z = min((evaluated.matrix_world @ vertex.co).z for vertex in evaluated.data.vertices)
    matches_dimensions = all(
        isclose(actual, expected, abs_tol=1e-5)
        for actual, expected in zip(saved_dimensions, dimensions)
    )
    if list(saved_plinth.scale) != [1.0, 1.0, 1.0] or not matches_dimensions or not isclose(
        minimum_z, 0.0, abs_tol=1e-5
    ):
        raise RuntimeError("The saved plinth has unexpected dimensions, scale, or ground alignment.")

    saved_bevel = saved_plinth.modifiers.get("Edge Bevel")
    if saved_bevel is None or saved_bevel.type != "BEVEL" or not (
        saved_bevel.affect == "EDGES"
        and saved_bevel.limit_method == "NONE"
        and saved_bevel.offset_type == "OFFSET"
        and saved_bevel.segments == 3
        and isclose(saved_bevel.width, 0.08, abs_tol=1e-5)
        and len(evaluated.data.vertices) > len(saved_plinth.data.vertices)
    ):
        raise RuntimeError("The saved bevel settings are incorrect.")

    return {
        "reopened": True,
        "object": saved_plinth.name,
        "dimensions_xyz": saved_dimensions,
        "base_z": minimum_z,
        "bevel_width": saved_bevel.width,
        "bevel_segments": saved_bevel.segments,
    }
