"""
Headless Blender script: a majestic Gothic cathedral silhouette meant to sit
on the far horizon (never walked to). Features a cruciform plan (nave +
transept), twin bell towers at the west facade with tall spires, a massive
central spire rising over the transept crossing, flying buttresses, corner
pinnacles, and a suggested rose window. Flat-shaded single dusky silhouette
color -- distance + fog + glow will soften the shape into a dream silhouette.

Run with:
  blender --background --python blender/scripts/generate_cathedral.py
"""
import bpy
import math
import os

# Slightly bluer/colder dusk than the castle so the two distant landmarks
# read as different silhouettes rather than the same thing twice.
SILHOUETTE_COLOR = (0.15, 0.12, 0.26, 1.0)

# wipe default scene
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

mat = bpy.data.materials.new("CathedralSilhouette")
principled = mat.node_tree.nodes["Principled BSDF"]
principled.inputs["Base Color"].default_value = SILHOUETTE_COLOR
principled.inputs["Roughness"].default_value = 1.0

parts = []

def add_cube(location, scale, name):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location)
    obj = bpy.context.active_object
    obj.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    obj.name = name
    parts.append(obj)
    return obj

def add_cone(location, radius, depth, vertices=8, name="Cone"):
    bpy.ops.mesh.primitive_cone_add(radius1=radius, depth=depth,
                                     vertices=vertices, location=location)
    obj = bpy.context.active_object
    obj.name = name
    parts.append(obj)
    return obj

def add_cylinder(location, radius, depth, vertices=12, name="Cyl"):
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=depth,
                                         vertices=vertices, location=location)
    obj = bpy.context.active_object
    obj.name = name
    parts.append(obj)
    return obj

# ---------- NAVE (long body running along +Z axis) ----------
# cathedral oriented with facade at -Z, apse (back) at +Z
NAVE_LEN = 44.0
NAVE_W = 10.0
NAVE_H = 14.0
add_cube(location=(0, NAVE_H/2, 0),
         scale=(NAVE_W, NAVE_H, NAVE_LEN),
         name="Nave")

# steep gabled roof over the nave (triangular prism via scaled cube rotated)
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, NAVE_H + 3.0, 0))
roof = bpy.context.active_object
roof.scale = (NAVE_W * 0.72, 6.0, NAVE_LEN * 0.5)
# rotate 45 to get a ridge silhouette; two wedges would be better but a
# rotated cube reads fine at horizon distance
roof.rotation_euler = (0, 0, math.radians(45))
bpy.ops.object.transform_apply(scale=True, rotation=True)
roof.name = "NaveRoof"
parts.append(roof)

# ---------- TRANSEPT (cross arm running along X axis, crossing the nave) ----------
TRANSEPT_LEN = 26.0
TRANSEPT_W = 10.0
TRANSEPT_H = 14.0
# crossing is slightly biased toward the apse (back half of cathedral)
CROSSING_Z = 6.0
add_cube(location=(0, TRANSEPT_H/2, CROSSING_Z),
         scale=(TRANSEPT_LEN, TRANSEPT_H, TRANSEPT_W),
         name="Transept")

# transept gabled roof
bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, TRANSEPT_H + 3.0, CROSSING_Z))
tr_roof = bpy.context.active_object
tr_roof.scale = (TRANSEPT_LEN * 0.5, 6.0, TRANSEPT_W * 0.72)
tr_roof.rotation_euler = (math.radians(45), 0, 0)
bpy.ops.object.transform_apply(scale=True, rotation=True)
tr_roof.name = "TranseptRoof"
parts.append(tr_roof)

# ---------- CROSSING TOWER + CENTRAL SPIRE (the big one) ----------
# square tower rising from the crossing
CROSS_TOWER_H = 10.0
CROSS_TOWER_BASE_Y = NAVE_H  # starts at top of nave walls
add_cube(location=(0, CROSS_TOWER_BASE_Y + CROSS_TOWER_H/2, CROSSING_Z),
         scale=(9.0, CROSS_TOWER_H, 9.0),
         name="CrossingTower")

# tall central spire
SPIRE_BASE_Y = CROSS_TOWER_BASE_Y + CROSS_TOWER_H
SPIRE_H = 34.0
add_cone(location=(0, SPIRE_BASE_Y + SPIRE_H/2, CROSSING_Z),
         radius=5.5, depth=SPIRE_H, vertices=8,
         name="CentralSpire")

# small pinnacles at the 4 corners of the crossing tower roof
for sx in (-1, 1):
    for sz in (-1, 1):
        px = sx * 4.2
        pz = CROSSING_Z + sz * 4.2
        py = SPIRE_BASE_Y
        add_cylinder(location=(px, py + 1.5, pz),
                     radius=0.6, depth=3.0, vertices=6,
                     name=f"CrossPinBody_{sx}_{sz}")
        add_cone(location=(px, py + 3.0 + 1.5, pz),
                 radius=0.9, depth=3.0, vertices=6,
                 name=f"CrossPinTip_{sx}_{sz}")

# ---------- WEST FACADE: twin bell towers with tall spires ----------
FACADE_Z = -NAVE_LEN / 2.0  # front of nave
TOWER_W = 6.0
TOWER_H = 22.0
TOWER_X = (NAVE_W / 2.0) + (TOWER_W / 2.0) - 0.5  # tuck slightly into nave line
for sign, label in ((-1, "L"), (1, "R")):
    tx = sign * TOWER_X
    # tower body (square)
    add_cube(location=(tx, TOWER_H/2, FACADE_Z - 1.0),
             scale=(TOWER_W, TOWER_H, TOWER_W),
             name=f"BellTower_{label}")
    # bell-chamber: slightly narrower upper block (reads as cornice)
    add_cube(location=(tx, TOWER_H + 1.5, FACADE_Z - 1.0),
             scale=(TOWER_W + 0.8, 3.0, TOWER_W + 0.8),
             name=f"BellCornice_{label}")
    # tall octagonal spire on top
    add_cone(location=(tx, TOWER_H + 3.0 + 11.0, FACADE_Z - 1.0),
             radius=TOWER_W * 0.55, depth=22.0, vertices=8,
             name=f"BellSpire_{label}")
    # 4 corner pinnacles around the base of each tower spire
    for sx in (-1, 1):
        for sz in (-1, 1):
            px = tx + sx * (TOWER_W / 2.0 - 0.4)
            pz = (FACADE_Z - 1.0) + sz * (TOWER_W / 2.0 - 0.4)
            py = TOWER_H + 3.0
            add_cylinder(location=(px, py + 1.0, pz),
                         radius=0.5, depth=2.0, vertices=6,
                         name=f"TowerPinBody_{label}_{sx}_{sz}")
            add_cone(location=(px, py + 2.0 + 1.2, pz),
                     radius=0.7, depth=2.4, vertices=6,
                     name=f"TowerPinTip_{label}_{sx}_{sz}")

# facade wall between the twin towers (a tall gable with rose window plane)
FACADE_W = 2 * TOWER_X - TOWER_W  # gap between towers
add_cube(location=(0, NAVE_H / 2.0, FACADE_Z - 1.2),
         scale=(FACADE_W + 1.0, NAVE_H, 1.5),
         name="FacadeWall")
# upper gable triangle (rotated cube wedge) above facade
bpy.ops.mesh.primitive_cube_add(size=1.0,
                                 location=(0, NAVE_H + 2.5, FACADE_Z - 1.2))
gable = bpy.context.active_object
gable.scale = (FACADE_W + 1.0, 5.0, 1.5)
gable.rotation_euler = (0, 0, math.radians(45))
bpy.ops.object.transform_apply(scale=True, rotation=True)
gable.name = "FacadeGable"
parts.append(gable)

# suggested rose window: a torus disc inset on the facade
bpy.ops.mesh.primitive_torus_add(location=(0, NAVE_H * 0.62, FACADE_Z - 2.05),
                                  major_radius=2.3, minor_radius=0.25,
                                  major_segments=16, minor_segments=6)
rose = bpy.context.active_object
rose.rotation_euler = (math.radians(90), 0, 0)
bpy.ops.object.transform_apply(rotation=True)
rose.name = "RoseWindow"
parts.append(rose)

# ---------- APSE (semi-rounded eastern end) ----------
APSE_Z = NAVE_LEN / 2.0
add_cylinder(location=(0, NAVE_H / 2.0, APSE_Z + 1.0),
             radius=NAVE_W * 0.55, depth=NAVE_H, vertices=10,
             name="Apse")
# apse half-cone roof cap
add_cone(location=(0, NAVE_H + 2.5, APSE_Z + 1.0),
         radius=NAVE_W * 0.55, depth=5.0, vertices=10,
         name="ApseRoof")

# ---------- FLYING BUTTRESSES (angled supports along the nave sides) ----------
# cheap read: short square piers connected by a sloped bar to the clerestory
BUTTRESS_ZS = [-14.0, -4.0, 14.0]
for z in BUTTRESS_ZS:
    for side in (-1, 1):
        # outer pier
        pier_x = side * (NAVE_W / 2.0 + 4.0)
        add_cube(location=(pier_x, 4.0, z),
                 scale=(1.6, 8.0, 1.6),
                 name=f"ButtressPier_{side}_{int(z)}")
        # small pinnacle on top of pier
        add_cone(location=(pier_x, 9.0, z),
                 radius=1.0, depth=2.5, vertices=6,
                 name=f"ButtressPin_{side}_{int(z)}")
        # sloped flyer: tilted thin cube from pier up to nave wall
        bpy.ops.mesh.primitive_cube_add(size=1.0,
                                         location=(side * (NAVE_W / 2.0 + 2.0), 9.5, z))
        flyer = bpy.context.active_object
        flyer.scale = (4.5, 0.6, 1.0)
        # tilt flyer so its outer end is lower
        flyer.rotation_euler = (0, 0, math.radians(side * 22))
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        flyer.name = f"ButtressFlyer_{side}_{int(z)}"
        parts.append(flyer)

# ---------- BASE PLINTH (so the whole thing reads as sitting on a platform) ----------
add_cube(location=(0, -0.5, 0),
         scale=(NAVE_W + 14.0, 1.0, NAVE_LEN + 10.0),
         name="Plinth")

# ---------- assign material, join, export ----------
for part in parts:
    if part.data.materials:
        part.data.materials[0] = mat
    else:
        part.data.materials.append(mat)

bpy.ops.object.select_all(action="DESELECT")
for p in parts:
    p.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
root = bpy.context.active_object
root.name = "Cathedral"
bpy.ops.object.shade_flat()

script_dir = os.path.dirname(os.path.abspath(__file__))
export_path = os.path.normpath(os.path.join(
    script_dir, "..", "..", "godot", "assets", "models", "cathedral.glb"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=export_path, use_selection=True, export_apply=True)
print(f"Exported cathedral to: {export_path}")
