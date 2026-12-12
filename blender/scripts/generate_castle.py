"""
Headless Blender script: a low-poly castle silhouette meant to be seen only
far away on the horizon (never walked to) -- a keep, four corner towers with
cone roofs, and low connecting walls. Flat-shaded, single dusky silhouette
color; detail doesn't matter since distance + fog will soften it.

Run with:
  blender --background --python blender/scripts/generate_castle.py
"""
import bpy
import os

SILHOUETTE_COLOR = (0.18, 0.14, 0.28, 1.0)

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

mat = bpy.data.materials.new("CastleSilhouette")
principled = mat.node_tree.nodes["Principled BSDF"]
principled.inputs["Base Color"].default_value = SILHOUETTE_COLOR
principled.inputs["Roughness"].default_value = 1.0

parts = []

# central keep
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 4, 0))
keep = bpy.context.active_object
keep.scale = (6.0, 8.0, 6.0)
bpy.ops.object.transform_apply(scale=True)
parts.append(keep)

# corner towers (cylinder body + cone roof)
tower_positions = [(-9, 0, -9), (9, 0, -9), (-9, 0, 9), (9, 0, 9)]
for i, (x, _, z) in enumerate(tower_positions):
    bpy.ops.mesh.primitive_cylinder_add(radius=2.2, depth=12.0, vertices=8, location=(x, 6.0, z))
    body = bpy.context.active_object
    body.name = f"Tower_{i}"
    parts.append(body)

    bpy.ops.mesh.primitive_cone_add(radius1=3.0, depth=5.0, vertices=8, location=(x, 14.5, z))
    roof = bpy.context.active_object
    roof.name = f"TowerRoof_{i}"
    parts.append(roof)

# low connecting curtain walls between towers
wall_spans = [
    ((-9, -9), (9, -9)),
    ((9, -9), (9, 9)),
    ((9, 9), (-9, 9)),
    ((-9, 9), (-9, -9)),
]
for i, ((x1, z1), (x2, z2)) in enumerate(wall_spans):
    cx, cz = (x1 + x2) / 2.0, (z1 + z2) / 2.0
    length = max(abs(x2 - x1), abs(z2 - z1))
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(cx, 3.0, cz))
    wall = bpy.context.active_object
    wall.name = f"Wall_{i}"
    if abs(x2 - x1) > abs(z2 - z1):
        wall.scale = (length * 0.5, 4.0, 1.0)
    else:
        wall.scale = (1.0, 4.0, length * 0.5)
    bpy.ops.object.transform_apply(scale=True)
    parts.append(wall)

for part in parts:
    part.data.materials.append(mat)

bpy.ops.object.select_all(action="SELECT")
bpy.context.view_layer.objects.active = keep
bpy.ops.object.join()
keep.name = "Castle"
bpy.ops.object.shade_flat()

script_dir = os.path.dirname(os.path.abspath(__file__))
export_path = os.path.normpath(os.path.join(script_dir, "..", "..", "godot", "assets", "models", "castle.glb"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=export_path, use_selection=True, export_apply=True)
print(f"Exported castle to: {export_path}")
