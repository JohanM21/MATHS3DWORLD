"""
Headless Blender script: procedural ground terrain for the first region
(working name: Arithmetic Fields -- beginner/foundations branch).
Gentle noise-displaced low-poly hills, height-based vertex-color gradient
(deep violet lows -> pastel pink/lavender highs), matching the floating
island's weirdcore/dreamcore palette.

Run with:
  blender --background --python blender/scripts/generate_terrain.py
"""
import bpy
import os

LOW_COLOR = (0.12, 0.07, 0.22, 1.0)   # deep violet, valleys
HIGH_COLOR = (0.95, 0.65, 0.85, 1.0)  # pastel pink, peaks

# --- clean slate ---
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

# --- base grid, displaced with two noise octaves for a rolling, organic look ---
bpy.ops.mesh.primitive_grid_add(x_subdivisions=60, y_subdivisions=60, size=40)
terrain = bpy.context.active_object
terrain.name = "Terrain"

for scale, strength, name in [(1.1, 0.5, "DisplaceA"), (3.0, 0.2, "DisplaceB")]:
    mod = terrain.modifiers.new(name=name, type="DISPLACE")
    tex = bpy.data.textures.new(name, type="DISTORTED_NOISE")
    tex.noise_scale = scale
    mod.texture = tex
    mod.strength = strength

bpy.context.view_layer.objects.active = terrain
for mod in list(terrain.modifiers):
    bpy.ops.object.modifier_apply(modifier=mod.name)
bpy.ops.object.shade_flat()

# --- height-based vertex color gradient ---
mesh = terrain.data
color_attr = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="POINT")

zs = [v.co.z for v in mesh.vertices]
z_min, z_max = min(zs), max(zs)
z_range = max(z_max - z_min, 1e-6)

for v in mesh.vertices:
    t = (v.co.z - z_min) / z_range
    color_attr.data[v.index].color = (
        LOW_COLOR[0] + (HIGH_COLOR[0] - LOW_COLOR[0]) * t,
        LOW_COLOR[1] + (HIGH_COLOR[1] - LOW_COLOR[1]) * t,
        LOW_COLOR[2] + (HIGH_COLOR[2] - LOW_COLOR[2]) * t,
        1.0,
    )

# --- material: base color driven by the vertex color attribute ---
mat = bpy.data.materials.new("TerrainMaterial")
nodes = mat.node_tree.nodes
links = mat.node_tree.links
principled = nodes["Principled BSDF"]
attr_node = nodes.new("ShaderNodeAttribute")
attr_node.attribute_name = "Col"
links.new(attr_node.outputs["Color"], principled.inputs["Base Color"])
principled.inputs["Roughness"].default_value = 0.75  # slight sheen to catch sun highlights
terrain.data.materials.append(mat)

# --- export next to the other generated assets ---
script_dir = os.path.dirname(os.path.abspath(__file__))
export_path = os.path.normpath(os.path.join(script_dir, "..", "..", "godot", "assets", "models", "terrain.glb"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=export_path, use_selection=True, export_apply=True)

print(f"Exported terrain to: {export_path}")
