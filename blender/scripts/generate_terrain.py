"""
Headless Blender script: ground geometry for the first region
(working name: Arithmetic Fields -- beginner/foundations branch).
Just a gentle, smooth-shaded hill mesh -- the actual "glass window" look
(transparency-like sky-through effect, mirror reflections of the player
and props) is done entirely in Godot by shaders/glass_ground.gdshader,
so this script only needs to produce clean geometry plus a neutral
placeholder material that gets fully overridden there.

Run with:
  blender --background --python blender/scripts/generate_terrain.py
"""
import bpy
import os

# --- clean slate ---
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

# --- base grid, single gentle noise octave: smooth large undulation rather
#     than jagged low-poly hills, so screen-space reflections stay coherent ---
bpy.ops.mesh.primitive_grid_add(x_subdivisions=60, y_subdivisions=60, size=40)
terrain = bpy.context.active_object
terrain.name = "Terrain"

mod = terrain.modifiers.new(name="Displace", type="DISPLACE")
tex = bpy.data.textures.new("DisplaceNoise", type="DISTORTED_NOISE")
tex.noise_scale = 2.2
mod.texture = tex
mod.strength = 0.18

bpy.context.view_layer.objects.active = terrain
bpy.ops.object.modifier_apply(modifier=mod.name)
bpy.ops.object.shade_smooth()

# --- placeholder material, replaced in Godot by ShaderMaterial_GlassGround ---
mat = bpy.data.materials.new("TerrainMaterial")
principled = mat.node_tree.nodes["Principled BSDF"]
principled.inputs["Base Color"].default_value = (0.85, 0.9, 0.95, 1.0)
principled.inputs["Roughness"].default_value = 0.05
terrain.data.materials.append(mat)

# --- export next to the other generated assets ---
script_dir = os.path.dirname(os.path.abspath(__file__))
export_path = os.path.normpath(os.path.join(script_dir, "..", "..", "godot", "assets", "models", "terrain.glb"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=export_path, use_selection=True, export_apply=True)

print(f"Exported terrain to: {export_path}")
