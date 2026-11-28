"""Create a fixed scene, reopen it, and check the saved data inside the guest."""

import bpy


def run(inputs, output_dir):
    name = inputs.get("scene_name", "Phase3Verification")
    path = output_dir / "verification.blend"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.name = name
    bpy.ops.mesh.primitive_cube_add(size=2, location=(1, 2, 3))
    cube = bpy.context.object
    cube.name = "VerificationCube"
    bpy.ops.wm.save_as_mainfile(filepath=str(path))

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.open_mainfile(filepath=str(path), load_ui=False, use_scripts=False)
    scene = bpy.context.scene
    loaded_cube = scene.objects.get("VerificationCube")
    if scene.name != name or len(scene.objects) != 1 or loaded_cube is None:
        raise RuntimeError("The reopened file does not contain the expected scene and cube.")
    location = list(loaded_cube.location)
    vertices = len(loaded_cube.data.vertices)
    if location != [1.0, 2.0, 3.0] or vertices != 8:
        raise RuntimeError("The reopened cube has unexpected geometry or location.")
    return {
        "reopened": True,
        "scene": scene.name,
        "object": loaded_cube.name,
        "location": location,
        "vertices": vertices,
    }
