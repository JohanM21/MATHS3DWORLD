"""
Headless Blender script: procedurally builds one stylized floating island
with a floating crystal (stand-in for a math-problem marker), and exports it
as a .glb straight into the Godot project's assets folder.

Run with:
  blender --background --python blender/scripts/generate_test_island.py

This is the first proof-of-concept for the Blender -> Godot asset pipeline:
procedural low-poly generation, no manual sculpting, matching the
"map doesn't need to be full of assets" direction in CLAUDE.md.
"""
import bpy
import os
import random

random.seed(7)

# --- clean slate: remove every default object (cube, camera, light) ---
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

# --- island base: icosphere flattened + noise-displaced for a low-poly rock look ---
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=2.5, location=(0, 0, 0))
island = bpy.context.active_object
island.name = "FloatingIsland"
island.scale = (1.0, 1.0, 0.45)  # flatten into a slab

mod = island.modifiers.new(name="Displace", type="DISPLACE")
tex = bpy.data.textures.new("IslandNoise", type="DISTORTED_NOISE")
tex.noise_scale = 1.4
mod.texture = tex
mod.strength = 0.4

bpy.context.view_layer.objects.active = island
bpy.ops.object.modifier_apply(modifier="Displace")
bpy.ops.object.shade_flat()

island_mat = bpy.data.materials.new("IslandMaterial")
# diffuse_color is viewport-only and does NOT reach the actual shader/export --
# set the Principled BSDF inputs directly so the color/sheen actually renders.
island_bsdf = island_mat.node_tree.nodes["Principled BSDF"]
island_bsdf.inputs["Base Color"].default_value = (0.25, 0.18, 0.4, 1.0)
island_bsdf.inputs["Roughness"].default_value = 0.8
island.data.materials.append(island_mat)

# --- floating crystal: thin stretched icosphere, emissive, stand-in for a math marker ---
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.5, location=(0, 0, 2.2))
crystal = bpy.context.active_object
crystal.name = "FloatingCrystal"
crystal.scale = (0.5, 0.5, 1.6)
bpy.ops.object.shade_flat()

crystal_mat = bpy.data.materials.new("CrystalMaterial")
# use_nodes is True by default on newer Blender versions; setting it explicitly is deprecated.
emission = crystal_mat.node_tree.nodes["Principled BSDF"]
emission.inputs["Base Color"].default_value = (0.75, 0.5, 1.0, 1.0)
emission.inputs["Roughness"].default_value = 0.15  # glassy crystal sheen
emission.inputs["Emission Color"].default_value = (0.6, 0.35, 1.0, 1.0)
emission.inputs["Emission Strength"].default_value = 2.0
crystal.data.materials.append(crystal_mat)

# --- export: lands directly in the Godot project's asset folder ---
# Path is derived from this script's own location so it works regardless of
# Blender's current working directory in headless mode.
script_dir = os.path.dirname(os.path.abspath(__file__))
export_path = os.path.normpath(os.path.join(script_dir, "..", "..", "godot", "assets", "models", "test_island.glb"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=export_path, use_selection=True, export_apply=True)

print(f"Exported test asset to: {export_path}")
