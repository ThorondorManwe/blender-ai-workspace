"""Build and verify two assigned Principled BSDF materials."""

from math import isclose

import bpy


SWATCHES = (
    ("Matte Clay", (0.45, 0.11, 0.07, 1.0), 0.0, 0.65),
    ("Satin Brass", (0.56, 0.33, 0.12, 1.0), 1.0, 0.35),
)


def run(inputs, output_dir):
    if inputs:
        raise ValueError("This example uses fixed swatch settings.")

    path = output_dir / "material_swatches.blend"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for x, (name, rgba, metallic, roughness) in zip((-0.8, 0.8), SWATCHES):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=0.6, location=(x, 0, 0.6))
        swatch = bpy.context.object
        swatch.name = name
        for face in swatch.data.polygons:
            face.use_smooth = True

        material = bpy.data.materials.new(name)
        material.diffuse_color = rgba
        shader = material.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = rgba
        shader.inputs["Metallic"].default_value = metallic
        shader.inputs["Roughness"].default_value = roughness
        swatch.data.materials.append(material)

    bpy.ops.wm.save_as_mainfile(filepath=str(path))
    bpy.ops.wm.open_mainfile(filepath=str(path), load_ui=False, use_scripts=False)

    details = []
    for name, rgba, metallic, roughness in SWATCHES:
        swatch = bpy.context.scene.objects.get(name)
        material = swatch.active_material if swatch is not None else None
        if material is None or material.name != name or material.node_tree is None:
            raise RuntimeError(f"The saved swatch is missing its assigned material: {name}")

        shader = material.node_tree.nodes.get("Principled BSDF")
        output = material.node_tree.nodes.get("Material Output")
        if shader is None or output is None or not any(
            link.from_socket == shader.outputs["BSDF"] for link in output.inputs["Surface"].links
        ):
            raise RuntimeError(f"The saved material is missing its surface shader: {name}")

        actual_rgba = list(shader.inputs["Base Color"].default_value)
        actual_metallic = shader.inputs["Metallic"].default_value
        actual_roughness = shader.inputs["Roughness"].default_value
        actual_values = (*actual_rgba, actual_metallic, actual_roughness)
        expected_values = (*rgba, metallic, roughness)
        if not all(isclose(a, b, abs_tol=1e-5) for a, b in zip(actual_values, expected_values)):
            raise RuntimeError(f"The saved shader values are incorrect: {name}")

        details.append({
            "object": swatch.name,
            "material": material.name,
            "base_color_linear_rgba": actual_rgba,
            "metallic": actual_metallic,
            "roughness": actual_roughness,
        })

    return {"reopened": True, "swatches": details}
