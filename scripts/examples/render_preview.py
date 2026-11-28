"""Render and verify a small PNG using Cycles on the CPU."""

import bpy
from mathutils import Vector


def run(inputs, output_dir):
    if inputs:
        raise ValueError("This example uses fixed camera and render settings.")

    path = output_dir / "preview.png"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=0.8, location=(0, 0, 0.8))
    subject = bpy.context.object
    subject.name = "Preview Sphere"
    for face in subject.data.polygons:
        face.use_smooth = True

    material = bpy.data.materials.new("Teal Ceramic")
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (0.04, 0.32, 0.30, 1.0)
    shader.inputs["Roughness"].default_value = 0.24
    subject.data.materials.append(material)
    bpy.ops.mesh.primitive_plane_add(size=200)
    bpy.context.object.name = "Ground"

    target = Vector((0, 0, 0.65))
    bpy.ops.object.camera_add(location=(3, -5, 2.8))
    camera = bpy.context.object
    camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 3.0
    scene.camera = camera

    bpy.ops.object.light_add(type="AREA", location=(-3, -4, 5))
    light = bpy.context.object
    light.rotation_euler = (target - light.location).to_track_quat("-Z", "Y").to_euler()
    light.data.energy = 900
    light.data.shape = "DISK"
    light.data.size = 4
    scene.world = bpy.data.worlds.new("Preview World")
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.3

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.seed = 0
    scene.cycles.use_adaptive_sampling = False
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2
    scene.render.resolution_x = 256
    scene.render.resolution_y = 192
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)

    image = bpy.data.images.load(str(path), check_existing=False)
    size = list(image.size)
    if size != [256, 192] or image.file_format != "PNG":
        raise RuntimeError("The written preview must decode as a 256 by 192 PNG.")

    return {
        "engine": scene.render.engine,
        "device": scene.cycles.device,
        "samples": scene.cycles.samples,
        "image_size": size,
        "format": image.file_format,
    }
