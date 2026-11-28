"""Build and export the Phase 6 city block inside the reviewed Blender job."""

import bpy


BUILDINGS = (
    ("Market", -9, -6, 8, 7, "Brick"),
    ("Studio", 9, -6, 9, 8, "Ochre"),
    ("Library", -9, 6, 10, 7, "Teal"),
)
DEFAULT_HEIGHTS = (8, 12, 6)
PALETTE = {
    "BaseStone": ("333c42", 0.88),
    "Asphalt": ("424951", 0.92),
    "Concrete": ("dfccb1", 0.87),
    "Paint": ("fff0cc", 0.75),
    "Brick": ("ac5f49", 0.81),
    "Ochre": ("d39b59", 0.79),
    "Teal": ("5d9790", 0.76),
    "Roof": ("58646c", 0.82),
    "Glass": ("315b70", 0.3),
    "PlazaStone": ("c2ad91", 0.9),
    "Wood": ("815846", 0.81),
    "Leaves": ("67884e", 0.88),
}


def building_heights(inputs):
    if inputs.keys() - {"building_heights_m"}:
        raise ValueError("The only city input is building_heights_m.")
    heights = inputs.get("building_heights_m", list(DEFAULT_HEIGHTS))
    if not isinstance(heights, list) or len(heights) != len(BUILDINGS) or any(
        type(height) is not int or not 4 <= height <= 16 for height in heights
    ):
        raise ValueError("Supply three integer building heights from 4 to 16 meters.")
    return heights


def linear_channel(hex_value):
    value = int(hex_value, 16) / 255
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def create_materials():
    materials = {}
    for name, (color, roughness) in PALETTE.items():
        rgba = tuple(linear_channel(color[index : index + 2]) for index in (0, 2, 4)) + (1.0,)
        material = bpy.data.materials.new(name)
        material.use_nodes = True
        material.diffuse_color = rgba
        shader = material.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = rgba
        shader.inputs["Metallic"].default_value = 0.0
        shader.inputs["Roughness"].default_value = roughness
        materials[name] = material
    return materials


def create_boxes(scene, name, material, boxes, building=None):
    """Each box is represented by center X/Y, base Z, width, depth, and height."""
    origin_x, origin_y, origin_z, *_ = boxes[0]
    vertices = []
    faces = []
    for x, y, z, width, depth, height in boxes:
        left, right = x - origin_x - width / 2, x - origin_x + width / 2
        front, back = y - origin_y - depth / 2, y - origin_y + depth / 2
        bottom, top = z - origin_z, z - origin_z + height
        offset = len(vertices)
        vertices.extend([
            (left, front, bottom), (right, front, bottom), (right, back, bottom), (left, back, bottom),
            (left, front, top), (right, front, top), (right, back, top), (left, back, top),
        ])
        faces.extend(tuple(offset + index for index in face) for face in (
            (3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4),
            (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7),
        ))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    obj.location = (origin_x, origin_y, origin_z)
    obj.data.materials.append(material)
    if building:
        obj["building"] = building


def create_streets(scene, materials):
    parts = (
        ("Base", "BaseStone", [(0, 0, -0.55, 44, 36, 0.55)]),
        ("Roads", "Asphalt", [(0, y, 0, 44, 6, 0.06) for y in (-15, 15)] +
         [(x, 0, 0, 6, 24, 0.06) for x in (-19, 19)]),
        ("Sidewalk", "Concrete", [(0, 0, 0, 32, 24, 0.2)]),
        ("LaneMarkings", "Paint", [(x, y, 0.06, 2, 0.16, 0.012)
         for y in (-15, 15) for x in range(-8, 9, 4)] +
         [(x, y, 0.06, 0.16, 2, 0.012) for x in (-19, 19) for y in range(-8, 9, 4)]),
        ("Crosswalks", "Paint", [(x + step * 0.58, y, 0.06, 0.3, 4, 0.012)
         for x in (-12, 12) for y in (-15, 15) for step in range(-3, 4)]),
    )
    for name, material, boxes in parts:
        create_boxes(scene, name, materials[material], boxes)


def create_building(scene, materials, building, height):
    name, x, y, width, depth, wall = building
    base = 0.2
    front, east = y - depth / 2, x + width / 2
    windows = []
    for floor in range(1, height - 1, 2):
        z = base + floor + 0.65
        windows.extend((x + offset, front - 0.04, z, 1, 0.08, 0.85) for offset in (-2, 0, 2))
        windows.extend((east + 0.04, y + offset, z, 0.08, 1, 0.85) for offset in (-2, 0, 2))
    parts = (
        ("", wall, [(x, y, base, width, depth, height)]),
        ("_Roof", "Roof", [(x, y, base + height, width + 0.28, depth + 0.28, 0.24)]),
        ("_Windows", "Glass", windows),
        ("_Door", "Glass", [(x, front - 0.07, base, 1.4, 0.14, 2.15)]),
    )
    for suffix, material, boxes in parts:
        create_boxes(scene, name + suffix, materials[material], boxes, name)


def create_plaza(scene, materials):
    tree_centers = [(5.5, 4), (5.5, 8), (11.5, 4), (11.5, 8)]
    parts = (
        ("Plaza", "PlazaStone", [(8.5, 6, 0.2, 10, 8, 0.06)]),
        ("Planters", "Concrete", [(x, y, 0.26, 1.15, 1.15, 0.32) for x, y in tree_centers]),
        ("Trunks", "Wood", [(x, y, 0.58, 0.25, 0.25, 1.7) for x, y in tree_centers]),
        ("Canopies", "Leaves", [(x, y, 1.92, 1.6, 1.6, 1.32) for x, y in tree_centers] +
         [(x + 0.25, y + 0.12, 3.24, 0.95, 0.95, 0.44) for x, y in tree_centers]),
        ("Benches", "Wood", [(8.5, y, 0.26, 2.4, 0.5, 0.48) for y in (3.25, 8.75)]),
    )
    for name, material, boxes in parts:
        create_boxes(scene, name, materials[material], boxes, "Plaza")


def scene_details(scene, materials, heights):
    scene.view_layers[0].update()
    objects = {}
    for obj in sorted(scene.objects, key=lambda item: item.name):
        corners = [obj.matrix_world @ vertex.co for vertex in obj.data.vertices]
        obj.data.calc_loop_triangles()
        objects[obj.name] = {
            "min": [min(point[axis] for point in corners) for axis in range(3)],
            "max": [max(point[axis] for point in corners) for axis in range(3)],
            "material": obj.data.materials[0].name,
            "triangles": len(obj.data.loop_triangles),
            "building": obj.get("building"),
        }
    return {
        "blender_build": bpy.app.build_hash.decode("ascii"),
        "building_heights_m": heights,
        "objects": objects,
        "materials": {
            name: {
                "baseColorFactor": list(shader.inputs["Base Color"].default_value),
                "metallicFactor": shader.inputs["Metallic"].default_value,
                "roughnessFactor": shader.inputs["Roughness"].default_value,
            }
            for name, material in materials.items()
            for shader in [material.node_tree.nodes.get("Principled BSDF")]
        },
    }


def run(inputs, output_dir):
    heights = building_heights(inputs)
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    scene = bpy.context.scene
    scene.name = "CityBlock"
    scene.unit_settings.system = "METRIC"
    materials = create_materials()
    create_streets(scene, materials)
    for building, height in zip(BUILDINGS, heights, strict=True):
        create_building(scene, materials, building, height)
    create_plaza(scene, materials)
    details = scene_details(scene, materials, heights)
    for extension, mode in (("glb", "GLB"), ("gltf", "GLTF_SEPARATE")):
        result = bpy.ops.export_scene.gltf(
            filepath=str(output_dir / f"city-block.{extension}"),
            export_format=mode,
            export_yup=True,
            export_extras=True,
            export_texcoords=False,
            export_animations=False,
        )
        if result != {"FINISHED"}:
            raise RuntimeError(f"Blender did not finish the {extension} export.")
    return details
