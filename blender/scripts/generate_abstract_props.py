"""
Headless Blender script: abstract floating props (weirdcore/philosophical set
dressing, not math-problem markers). Four small low-poly shapes, each
exported as its own .glb so Godot can scatter many instances of each:

  FloatingDie    -- flat-shaded cube, each face a different accent color
  FloatingRing   -- thin emissive torus
  FloatingShard  -- stretched, noise-displaced crystal (bigger cousin of the
                    one used on test_island)
  FloatingMonolith -- tall dark slab with a glowing seam (2001 / NGNL vibe)

Run with:
  blender --background --python blender/scripts/generate_abstract_props.py
"""
import bpy
import os

script_dir = os.path.dirname(os.path.abspath(__file__))
out_dir = os.path.normpath(os.path.join(script_dir, "..", "..", "godot", "assets", "models"))


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def export(name):
    bpy.ops.object.select_all(action="SELECT")
    export_path = os.path.join(out_dir, f"{name}.glb")
    bpy.ops.export_scene.gltf(filepath=export_path, use_selection=True, export_apply=True)
    print(f"Exported {name} to: {export_path}")


def unshaded_material(name, color, emission=None, roughness=0.85, metallic=0.0):
    mat = bpy.data.materials.new(name)
    principled = mat.node_tree.nodes["Principled BSDF"]
    principled.inputs["Base Color"].default_value = color
    principled.inputs["Roughness"].default_value = roughness
    principled.inputs["Metallic"].default_value = metallic
    if emission:
        principled.inputs["Emission Color"].default_value = emission
        principled.inputs["Emission Strength"].default_value = 2.0
    return mat


# --- FloatingDie: a cube with a different flat accent color per face ---
clear_scene()
bpy.ops.mesh.primitive_cube_add(size=1.6)
die = bpy.context.active_object
die.name = "FloatingDie"
bpy.ops.object.shade_flat()
face_colors = [
    (0.95, 0.3, 0.45, 1.0),
    (0.3, 0.75, 0.95, 1.0),
    (0.95, 0.85, 0.3, 1.0),
    (0.55, 0.3, 0.95, 1.0),
    (0.3, 0.95, 0.55, 1.0),
    (0.95, 0.55, 0.2, 1.0),
]
for i, c in enumerate(face_colors):
    die.data.materials.append(unshaded_material(f"Die_{i}", c, roughness=0.5))
for i, poly in enumerate(die.data.polygons):
    poly.material_index = i % len(face_colors)
export("abstract_die")

# --- FloatingRing: thin glowing torus ---
clear_scene()
bpy.ops.mesh.primitive_torus_add(major_radius=1.2, minor_radius=0.12, major_segments=24, minor_segments=8)
ring = bpy.context.active_object
ring.name = "FloatingRing"
bpy.ops.object.shade_smooth()
ring.data.materials.append(unshaded_material("RingMat", (0.9, 0.75, 0.3, 1.0), emission=(1.0, 0.8, 0.3, 1.0), roughness=0.2, metallic=0.7))
export("abstract_ring")

# --- FloatingShard: noise-displaced stretched crystal ---
clear_scene()
bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=0.7)
shard = bpy.context.active_object
shard.name = "FloatingShard"
shard.scale = (0.5, 0.5, 2.2)
bpy.ops.object.transform_apply(scale=True)
mod = shard.modifiers.new(name="Displace", type="DISPLACE")
tex = bpy.data.textures.new("ShardNoise", type="DISTORTED_NOISE")
tex.noise_scale = 0.8
mod.texture = tex
mod.strength = 0.12
bpy.context.view_layer.objects.active = shard
bpy.ops.object.modifier_apply(modifier="Displace")
bpy.ops.object.shade_flat()
shard.data.materials.append(unshaded_material("ShardMat", (0.5, 0.25, 0.85, 1.0), emission=(0.65, 0.35, 1.0, 1.0), roughness=0.1, metallic=0.1))
export("abstract_shard")

# --- FloatingMonolith: tall dark slab with a glowing seam ---
clear_scene()
bpy.ops.mesh.primitive_cube_add(size=1.0)
mono = bpy.context.active_object
mono.name = "FloatingMonolith"
mono.scale = (0.5, 0.15, 2.0)
bpy.ops.object.transform_apply(scale=True)
bpy.ops.object.shade_flat()
mono.data.materials.append(unshaded_material("MonolithMat", (0.03, 0.03, 0.05, 1.0), roughness=0.3, metallic=0.2))
bpy.ops.mesh.primitive_cube_add(size=1.0)
seam = bpy.context.active_object
seam.name = "MonolithSeam"
seam.scale = (0.03, 0.17, 1.9)
bpy.ops.object.transform_apply(scale=True)
bpy.ops.object.shade_flat()
seam.data.materials.append(unshaded_material("SeamMat", (0.6, 0.9, 1.0, 1.0), emission=(0.6, 0.9, 1.0, 1.0)))
bpy.ops.object.select_all(action="SELECT")
bpy.context.view_layer.objects.active = mono
bpy.ops.object.join()
mono.name = "FloatingMonolith"
export("abstract_monolith")
