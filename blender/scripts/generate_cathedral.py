"""
Headless Blender script: a fully detailed High-Gothic cathedral meant to sit
on the far horizon (never walked to).

Design program (loosely inspired by Notre-Dame de Paris / Reims / Chartres):
  * Western facade: twin towers with stepped corner buttresses, octagonal
    crocketed spires with lucarnes and cross finials, three recessed portals
    at ground level, a Gallery of Kings arcade, a giant rose window, and a
    gable arcade.
  * Nave: 7 bays. Each bay has a pair of clerestory pointed-arch openings
    framed by vertical piers (so the silhouette reads as a Gothic arcade
    rather than a blank wall). Flanking aisles are lower with their own
    lancet piers. Steep gabled roof.
  * Flying buttresses: one double-arch pair per bay, with an outer pier
    stepped in three tiers and a crocketed pinnacle on top.
  * Transept: two gabled arms crossing the nave, each with a huge rose
    window and a gable arcade.
  * Crossing: a square tower rising above the roof, an octagonal lantern,
    and a very tall crocketed central spire with 4 lucarne dormers.
  * Apse / chevet: 7-sided polygonal east end with an ambulatory ring of
    radiating chapels and radial flying buttresses.
  * Everything joined, flat-shaded, single dusky silhouette material so the
    distance fog + volumetric glow soften it into a horizon landmark.

Run with:
  blender --background --python blender/scripts/generate_cathedral.py
"""
import bpy
import bmesh
import math
import os

# --- Colour: a cold dusk stone, slightly bluer than the castle silhouette.
STONE_COLOR = (0.14, 0.11, 0.24, 1.0)

# --- Clear the scene.
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

mat = bpy.data.materials.new("CathedralStone")
principled = mat.node_tree.nodes["Principled BSDF"]
principled.inputs["Base Color"].default_value = STONE_COLOR
principled.inputs["Roughness"].default_value = 1.0

parts = []

# ----------------------------------------------------------------------------
# Helpers.
# ----------------------------------------------------------------------------
def _reg(obj, name):
    obj.name = name
    parts.append(obj)
    return obj


def box(location, scale, name="Box"):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location)
    obj = bpy.context.active_object
    obj.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return _reg(obj, name)


def rot_box(location, scale, rotation, name="RotBox"):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location)
    obj = bpy.context.active_object
    obj.scale = scale
    obj.rotation_euler = rotation
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    return _reg(obj, name)


def cyl(location, radius, depth, verts=12, name="Cyl"):
    bpy.ops.mesh.primitive_cylinder_add(
        radius=radius, depth=depth, vertices=verts, location=location)
    return _reg(bpy.context.active_object, name)


def cone(location, r1, r2, depth, verts=8, name="Cone"):
    bpy.ops.mesh.primitive_cone_add(
        radius1=r1, radius2=r2, depth=depth, vertices=verts, location=location)
    return _reg(bpy.context.active_object, name)


def torus(location, major, minor, msegs=20, nsegs=6, name="Torus",
          rotation=(math.radians(90), 0, 0)):
    bpy.ops.mesh.primitive_torus_add(
        location=location, major_radius=major, minor_radius=minor,
        major_segments=msegs, minor_segments=nsegs)
    obj = bpy.context.active_object
    obj.rotation_euler = rotation
    bpy.ops.object.transform_apply(rotation=True)
    return _reg(obj, name)


def gable(location, width, depth, peak_rise, name="Gable"):
    """A triangular prism (gable roof section) built in bmesh and placed."""
    mesh = bpy.data.meshes.new(name + "_mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    hx, hd = width / 2.0, depth / 2.0
    # 6 verts: triangle front/back extruded along X -> but we want gable along
    # a given axis; here Z is gable length, X is width, Y is up.
    v = [
        bm.verts.new((-hx, 0,   -hd)),
        bm.verts.new(( hx, 0,   -hd)),
        bm.verts.new(( 0,  peak_rise, -hd)),
        bm.verts.new((-hx, 0,    hd)),
        bm.verts.new(( hx, 0,    hd)),
        bm.verts.new(( 0,  peak_rise,  hd)),
    ]
    bm.faces.new([v[0], v[1], v[2]])          # front triangle
    bm.faces.new([v[5], v[4], v[3]])          # back triangle (reversed)
    bm.faces.new([v[0], v[3], v[4], v[1]])    # bottom
    bm.faces.new([v[0], v[2], v[5], v[3]])    # left slope
    bm.faces.new([v[1], v[4], v[5], v[2]])    # right slope
    bm.to_mesh(mesh)
    bm.free()
    obj.location = location
    return _reg(obj, name)


def gable_rot(location, width, depth, peak_rise, rot_y, name="GableRot"):
    g = gable(location, width, depth, peak_rise, name)
    g.rotation_euler = (0, rot_y, 0)
    bpy.ops.object.select_all(action="DESELECT")
    g.select_set(True)
    bpy.context.view_layer.objects.active = g
    bpy.ops.object.transform_apply(rotation=True)
    return g


def finial_cross(location, size, name="Cross"):
    """Small cross on top of a spire: two thin boxes."""
    s = size
    box((location[0], location[1] + s * 0.6, location[2]),
        (s * 0.12, s * 1.6, s * 0.12), name + "_V")
    box((location[0], location[1] + s * 0.5, location[2]),
        (s * 0.7, s * 0.12, s * 0.12), name + "_H")


def pinnacle(base_loc, base_size, body_h, spire_h, name="Pin",
             with_crockets=True, with_cross=True):
    """A Gothic pinnacle: square body, pointed octagonal spire, crockets."""
    bx, by, bz = base_loc
    # square body with slight chamfer suggestion via a slightly wider plinth
    box((bx, by + 0.15, bz), (base_size * 1.25, 0.3, base_size * 1.25),
        name + "_Plinth")
    box((bx, by + body_h * 0.5 + 0.3, bz), (base_size, body_h, base_size),
        name + "_Body")
    # a small gablet on each face of the body (Gothic cap)
    half = base_size * 0.5
    for sign, axis in ((1, "x"), (-1, "x"), (1, "z"), (-1, "z")):
        if axis == "x":
            loc = (bx + sign * half, by + body_h + 0.4, bz)
            scale = (0.25, 0.35, base_size * 0.8)
            rot = (0, 0, math.radians(45))
        else:
            loc = (bx, by + body_h + 0.4, bz + sign * half)
            scale = (base_size * 0.8, 0.35, 0.25)
            rot = (math.radians(45), 0, 0)
        rot_box(loc, scale, rot, name + f"_Gab_{axis}{sign}")
    # octagonal spire
    spire_top_y = by + 0.3 + body_h + 0.7 + spire_h * 0.5
    cone((bx, spire_top_y, bz), base_size * 0.55, 0.0, spire_h, 8,
         name + "_Spire")
    # crockets: small bumps along the spire ridge (approx via tiny cubes)
    if with_crockets:
        for i in range(1, 4):
            t = i / 4.0
            y = by + 0.3 + body_h + 0.7 + t * spire_h
            r = base_size * 0.55 * (1 - t) * 1.05
            for k in range(4):
                ang = k * math.pi / 2.0 + math.pi / 4.0
                px = bx + r * math.cos(ang)
                pz = bz + r * math.sin(ang)
                box((px, y, pz), (0.18, 0.28, 0.18),
                    name + f"_Crocket_{i}_{k}")
    if with_cross:
        finial_cross((bx, by + 0.3 + body_h + 0.7 + spire_h, bz), 0.9,
                     name + "_Cross")


def arcade_wall(x_center, y_base, z_center, length_axis, length,
                height, pier_w, bay_count, depth,
                tall_openings=True, name="Arcade"):
    """Build a band of piers + top rail reading as an open arcade.

    length_axis: 'x' or 'z' -- direction along which bays repeat.
    Piers are solid; the bay gap between them reads as a pointed opening
    because we also add a short top cap with a gabled silhouette per bay.
    """
    bay = length / bay_count
    for i in range(bay_count + 1):
        t = (i - bay_count / 2.0) * bay
        if length_axis == "x":
            px = x_center + t
            pz = z_center
            sc = (pier_w, height, depth)
        else:
            px = x_center
            pz = z_center + t
            sc = (depth, height, pier_w)
        box((px, y_base + height / 2.0, pz), sc, name + f"_Pier_{i}")
    # top string course (horizontal band on top of piers)
    if length_axis == "x":
        box((x_center, y_base + height + 0.25, z_center),
            (length + pier_w, 0.5, depth * 0.9), name + "_String")
    else:
        box((x_center, y_base + height + 0.25, z_center),
            (depth * 0.9, 0.5, length + pier_w), name + "_String")
    # small pointed cap per bay to suggest arches
    if tall_openings:
        for i in range(bay_count):
            t = (i - (bay_count - 1) / 2.0) * bay
            if length_axis == "x":
                cx = x_center + t
                cz = z_center
                sc = (bay * 0.4, 0.6, depth * 0.95)
                rot = (0, 0, math.radians(45))
            else:
                cx = x_center
                cz = z_center + t
                sc = (depth * 0.95, 0.6, bay * 0.4)
                rot = (math.radians(45), 0, 0)
            rot_box((cx, y_base + height - 0.5, cz), sc, rot,
                    name + f"_Cap_{i}")


def rose_window(location, radius, name="Rose"):
    """Rose window = outer torus ring + inner torus + radial mullions."""
    torus(location, radius, radius * 0.08, 24, 6, name + "_Outer")
    torus(location, radius * 0.5, radius * 0.06, 20, 6, name + "_Mid")
    # radial mullions (spokes)
    for i in range(12):
        ang = i * math.pi / 6.0
        dx = math.cos(ang) * radius * 0.5
        dy = math.sin(ang) * radius * 0.5
        rot_box((location[0] + dx, location[1] + dy, location[2]),
                (radius, 0.08, 0.1),
                (0, 0, ang),
                name + f"_Mull_{i}")
    # small central boss
    cyl((location[0], location[1], location[2]), radius * 0.1, 0.3, 12,
        name=name + "_Boss")


def pointed_portal(location, width, height, depth, name="Portal"):
    """Recessed pointed-arch portal: outer frame rings (archivolts)."""
    x, y, z = location
    # three stepped archivolts: concentric 'C' shapes approximated as frames
    for i, (w_mul, h_mul, d_off) in enumerate([
        (1.00, 1.00, 0.0),
        (0.85, 0.90, 0.3),
        (0.70, 0.80, 0.6),
    ]):
        fw = width * w_mul
        fh = height * h_mul
        fz = z + d_off * (1.0 if depth >= 0 else -1.0)
        # two side jambs
        box((x - fw / 2.0 + 0.2, y + fh * 0.4, fz),
            (0.4, fh * 0.8, 0.5), name + f"_JambL_{i}")
        box((x + fw / 2.0 - 0.2, y + fh * 0.4, fz),
            (0.4, fh * 0.8, 0.5), name + f"_JambR_{i}")
        # pointed top: two rotated boxes meeting at a peak
        peak_rise = fw * 0.6
        rot_box((x - fw * 0.22, y + fh * 0.8 + peak_rise * 0.3, fz),
                (fw * 0.55, 0.5, 0.5),
                (0, 0, math.radians(30)),
                name + f"_ArcL_{i}")
        rot_box((x + fw * 0.22, y + fh * 0.8 + peak_rise * 0.3, fz),
                (fw * 0.55, 0.5, 0.5),
                (0, 0, math.radians(-30)),
                name + f"_ArcR_{i}")
    # tympanum back wall (closes the recess)
    box((x, y + height * 0.5, z + 0.8),
        (width * 0.6, height * 0.9, 0.3), name + "_Tympanum")


# ============================================================================
# GLOBAL LAYOUT CONSTANTS (meters -- Blender units).
# ============================================================================
NAVE_LEN   = 60.0   # Z axis
NAVE_W     = 12.0   # X axis (main nave width)
NAVE_H     = 20.0   # Y axis (height to clerestory top)
AISLE_W    = 5.0    # extra width on each side
AISLE_H    = 11.0
BAY_COUNT  = 7

TRANSEPT_LEN = 36.0
TRANSEPT_W   = 12.0
TRANSEPT_H   = NAVE_H
CROSSING_Z   = 10.0  # crossing is biased toward the apse

FACADE_Z = -NAVE_LEN / 2.0
APSE_Z   = NAVE_LEN / 2.0

TOWER_W = 8.0
TOWER_H = 30.0
TOWER_X = (NAVE_W / 2.0) + AISLE_W - TOWER_W / 2.0 + 0.5

# ============================================================================
# 1. NAVE + AISLES
# ============================================================================
# Main nave outer shell (will be hidden behind the pier arcades but gives
# the silhouette its continuous mass).
box((0, NAVE_H / 2.0, 0), (NAVE_W, NAVE_H, NAVE_LEN), "NaveMass")

# Aisles -- two lower volumes flanking the nave
for sign in (-1, 1):
    box((sign * (NAVE_W / 2.0 + AISLE_W / 2.0), AISLE_H / 2.0, 0),
        (AISLE_W, AISLE_H, NAVE_LEN), f"Aisle_{sign}")

# Aisle lean-to roofs (sloped boxes)
for sign in (-1, 1):
    rot_box((sign * (NAVE_W / 2.0 + AISLE_W / 2.0 + 0.2),
             AISLE_H + 0.8, 0),
            (AISLE_W, 0.6, NAVE_LEN),
            (0, 0, math.radians(sign * -10)),
            f"AisleRoof_{sign}")

# Clerestory pier arcade on each side (top band of the nave wall)
CLERESTORY_H = 7.0
for sign in (-1, 1):
    arcade_wall(x_center=sign * (NAVE_W / 2.0 + 0.3),
                y_base=NAVE_H - CLERESTORY_H,
                z_center=0,
                length_axis="z",
                length=NAVE_LEN - 6,
                height=CLERESTORY_H,
                pier_w=1.0,
                bay_count=BAY_COUNT,
                depth=1.2,
                name=f"Clerestory_{sign}")

# Aisle lancet pier arcade
AISLE_WIN_H = 6.0
for sign in (-1, 1):
    arcade_wall(x_center=sign * (NAVE_W / 2.0 + AISLE_W + 0.0),
                y_base=AISLE_H - AISLE_WIN_H,
                z_center=0,
                length_axis="z",
                length=NAVE_LEN - 4,
                height=AISLE_WIN_H,
                pier_w=0.8,
                bay_count=BAY_COUNT,
                depth=1.0,
                name=f"AisleWin_{sign}")

# Nave gabled roof (triangular prism along Z)
NAVE_ROOF_PEAK = 7.0
NAVE_ROOF_Z_LEN = NAVE_LEN
mesh = bpy.data.meshes.new("NaveRoof_mesh")
obj = bpy.data.objects.new("NaveRoof", mesh)
bpy.context.collection.objects.link(obj)
bm = bmesh.new()
hx = NAVE_W / 2.0
hd = NAVE_ROOF_Z_LEN / 2.0
v = [
    bm.verts.new((-hx, 0, -hd)),
    bm.verts.new(( hx, 0, -hd)),
    bm.verts.new(( 0,  NAVE_ROOF_PEAK, -hd)),
    bm.verts.new((-hx, 0,  hd)),
    bm.verts.new(( hx, 0,  hd)),
    bm.verts.new(( 0,  NAVE_ROOF_PEAK,  hd)),
]
bm.faces.new([v[0], v[1], v[2]])
bm.faces.new([v[5], v[4], v[3]])
bm.faces.new([v[0], v[3], v[4], v[1]])
bm.faces.new([v[0], v[2], v[5], v[3]])
bm.faces.new([v[1], v[4], v[5], v[2]])
bm.to_mesh(mesh)
bm.free()
obj.location = (0, NAVE_H, 0)
_reg(obj, "NaveRoof")

# ============================================================================
# 2. FLYING BUTTRESSES (one pair per bay along the nave)
# ============================================================================
BAY = NAVE_LEN / BAY_COUNT
for i in range(BAY_COUNT):
    z = -NAVE_LEN / 2.0 + BAY * (i + 0.5)
    for sign in (-1, 1):
        # stepped outer pier (3 tiers)
        pier_x = sign * (NAVE_W / 2.0 + AISLE_W + 3.0)
        box((pier_x, 3.0, z), (2.0, 6.0, 2.0),
            f"FBpier1_{sign}_{i}")
        box((pier_x, 7.5, z), (1.5, 3.0, 1.5),
            f"FBpier2_{sign}_{i}")
        box((pier_x, 10.5, z), (1.2, 3.0, 1.2),
            f"FBpier3_{sign}_{i}")
        # pinnacle on top
        pinnacle(base_loc=(pier_x, 12.0, z),
                 base_size=1.0, body_h=2.5, spire_h=4.5,
                 name=f"FBpin_{sign}_{i}")
        # lower flying arch
        flyer_cx = sign * (NAVE_W / 2.0 + AISLE_W * 0.7)
        rot_box((flyer_cx, AISLE_H + 2.0, z),
                (AISLE_W + 3.5, 0.9, 1.2),
                (0, 0, math.radians(sign * 15)),
                f"FBlow_{sign}_{i}")
        # upper flying arch (shorter, steeper, reaches up to clerestory)
        rot_box((flyer_cx, AISLE_H + 5.5, z),
                (AISLE_W + 3.5, 0.7, 1.0),
                (0, 0, math.radians(sign * 22)),
                f"FBhigh_{sign}_{i}")
        # small arch impost block where flyer meets pier
        box((pier_x - sign * 0.3, AISLE_H + 2.0, z),
            (0.8, 1.8, 1.2),
            f"FBimp_{sign}_{i}")

# ============================================================================
# 3. TRANSEPT
# ============================================================================
# Two transept arms meeting at the crossing
TR_ARM_LEN = (TRANSEPT_LEN - NAVE_W) / 2.0  # length of each arm beyond nave
for sign in (-1, 1):
    arm_cx = sign * (NAVE_W / 2.0 + TR_ARM_LEN / 2.0)
    # main mass
    box((arm_cx, TRANSEPT_H / 2.0, CROSSING_Z),
        (TR_ARM_LEN, TRANSEPT_H, TRANSEPT_W), f"TransArm_{sign}")
    # gabled roof on each arm
    mesh = bpy.data.meshes.new(f"TransRoof_{sign}_mesh")
    obj = bpy.data.objects.new(f"TransRoof_{sign}", mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    hx = TR_ARM_LEN / 2.0
    hd = TRANSEPT_W / 2.0
    peak = NAVE_ROOF_PEAK
    v = [
        bm.verts.new((-hd, 0, -hx)),
        bm.verts.new(( hd, 0, -hx)),
        bm.verts.new(( 0,  peak, -hx)),
        bm.verts.new((-hd, 0,  hx)),
        bm.verts.new(( hd, 0,  hx)),
        bm.verts.new(( 0,  peak,  hx)),
    ]
    bm.faces.new([v[0], v[1], v[2]])
    bm.faces.new([v[5], v[4], v[3]])
    bm.faces.new([v[0], v[3], v[4], v[1]])
    bm.faces.new([v[0], v[2], v[5], v[3]])
    bm.faces.new([v[1], v[4], v[5], v[2]])
    bm.to_mesh(mesh)
    bm.free()
    obj.location = (arm_cx, TRANSEPT_H, CROSSING_Z)
    obj.rotation_euler = (0, math.radians(90), 0)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(rotation=True)
    _reg(obj, f"TransRoof_{sign}")

    # Transept end wall: gable with rose window and lancet arcade
    end_x = sign * (NAVE_W / 2.0 + TR_ARM_LEN)
    # lower lancet arcade
    arcade_wall(x_center=end_x,
                y_base=2.0, z_center=CROSSING_Z,
                length_axis="z", length=TRANSEPT_W - 2.0,
                height=8.0, pier_w=0.8, bay_count=3,
                depth=1.0, name=f"TransArcade_{sign}")
    # rose window centered on the end wall, above arcade
    rose_window(
        (end_x + sign * 0.6, TRANSEPT_H * 0.65, CROSSING_Z),
        radius=TRANSEPT_W * 0.28,
        name=f"TransRose_{sign}")
    # gable above
    rot_box((end_x, TRANSEPT_H + 2.5, CROSSING_Z),
            (0.6, 5.0, TRANSEPT_W * 0.72),
            (math.radians(45), 0, 0),
            f"TransGable_{sign}")
    # pinnacles at the gable corners
    for g_sign in (-1, 1):
        pinnacle(base_loc=(end_x, TRANSEPT_H,
                           CROSSING_Z + g_sign * TRANSEPT_W / 2.0),
                 base_size=1.0, body_h=2.5, spire_h=4.0,
                 name=f"TransGPin_{sign}_{g_sign}")

# ============================================================================
# 4. CROSSING TOWER + CENTRAL SPIRE (the big one)
# ============================================================================
CROSS_TOWER_BASE_Y = NAVE_H + NAVE_ROOF_PEAK * 0.8
CROSS_TOWER_H = 8.0
# square base
box((0, CROSS_TOWER_BASE_Y + CROSS_TOWER_H / 2.0, CROSSING_Z),
    (NAVE_W + 1.5, CROSS_TOWER_H, NAVE_W + 1.5),
    "CrossingTowerBase")
# corner pinnacles at base of tower
for sx in (-1, 1):
    for sz in (-1, 1):
        px = sx * (NAVE_W / 2.0 + 0.75)
        pz = CROSSING_Z + sz * (NAVE_W / 2.0 + 0.75)
        pinnacle(base_loc=(px, CROSS_TOWER_BASE_Y, pz),
                 base_size=1.3, body_h=3.5, spire_h=6.0,
                 name=f"CrossBasePin_{sx}_{sz}")

# octagonal lantern
LANTERN_Y = CROSS_TOWER_BASE_Y + CROSS_TOWER_H
LANTERN_H = 6.0
cyl((0, LANTERN_Y + LANTERN_H / 2.0, CROSSING_Z),
    radius=NAVE_W * 0.42, depth=LANTERN_H, verts=8,
    name="Lantern")

# central spire -- very tall, octagonal, crocketed
SPIRE_BASE_Y = LANTERN_Y + LANTERN_H
SPIRE_H = 46.0
cone((0, SPIRE_BASE_Y + SPIRE_H / 2.0, CROSSING_Z),
     r1=NAVE_W * 0.42, r2=0.0, depth=SPIRE_H, verts=8,
     name="CentralSpire")

# 4 lucarne dormers on the spire (little gabled windows at base)
for k in range(4):
    ang = k * math.pi / 2.0 + math.pi / 4.0
    dx = math.cos(ang) * NAVE_W * 0.42 * 0.85
    dz = math.sin(ang) * NAVE_W * 0.42 * 0.85
    luc = rot_box(
        (dx, SPIRE_BASE_Y + 3.5, CROSSING_Z + dz),
        (2.2, 2.0, 1.5),
        (0, ang, math.radians(20)),
        f"Lucarne_{k}")
    # gabled cap
    rot_box((dx, SPIRE_BASE_Y + 5.0, CROSSING_Z + dz),
            (2.2, 1.8, 0.4),
            (0, ang, math.radians(45)),
            f"LucarneCap_{k}")

# crockets along central spire
for i in range(1, 6):
    t = i / 7.0
    y = SPIRE_BASE_Y + t * SPIRE_H
    r = NAVE_W * 0.42 * (1 - t) * 1.05
    for k in range(8):
        ang = k * math.pi / 4.0 + math.pi / 8.0
        px = r * math.cos(ang)
        pz = CROSSING_Z + r * math.sin(ang)
        box((px, y, pz), (0.3, 0.45, 0.3),
            f"SpireCrock_{i}_{k}")

finial_cross((0, SPIRE_BASE_Y + SPIRE_H + 0.1, CROSSING_Z), 1.6,
             "CentralCross")

# ============================================================================
# 5. WESTERN FACADE (twin towers + central wall)
# ============================================================================
for sign, label in ((-1, "L"), (1, "R")):
    tx = sign * TOWER_X
    tz = FACADE_Z - 1.0  # slight extrusion forward from nave front

    # Tower body with slight setbacks at 2 vertical tiers
    box((tx, TOWER_H * 0.3, tz), (TOWER_W, TOWER_H * 0.6, TOWER_W),
        f"Tower_{label}_L1")
    box((tx, TOWER_H * 0.75, tz),
        (TOWER_W * 0.92, TOWER_H * 0.3, TOWER_W * 0.92),
        f"Tower_{label}_L2")

    # Stepped corner buttresses: 4 corners, 3 steps each
    for sx in (-1, 1):
        for sz in (-1, 1):
            bx = tx + sx * (TOWER_W / 2.0 + 0.4)
            bz = tz + sz * (TOWER_W / 2.0 + 0.4)
            box((bx, 4.0, bz), (1.5, 8.0, 1.5),
                f"TowerBut_{label}_{sx}{sz}_1")
            box((bx, 11.0, bz), (1.2, 6.0, 1.2),
                f"TowerBut_{label}_{sx}{sz}_2")
            box((bx, 18.5, bz), (1.0, 7.0, 1.0),
                f"TowerBut_{label}_{sx}{sz}_3")
            # small pinnacle at top of each corner buttress
            pinnacle(base_loc=(bx, 22.0, bz),
                     base_size=0.7, body_h=1.5, spire_h=2.5,
                     name=f"TowerButPin_{label}_{sx}{sz}",
                     with_cross=False)

    # Lancet window band around tower body -- rows at 3 levels
    for level, y_base in enumerate([5.0, 13.0, 20.0]):
        for face in ("front", "back", "left", "right"):
            if face == "front":
                ax, ay, az = tx, y_base, tz - TOWER_W / 2.0 + 0.1
                arcade_wall(ax, ay, az, "x", TOWER_W - 1.5,
                            height=4.0, pier_w=0.5, bay_count=3,
                            depth=0.3, name=f"TwrWin_{label}_{level}_F")
            elif face == "back":
                ax, ay, az = tx, y_base, tz + TOWER_W / 2.0 - 0.1
                arcade_wall(ax, ay, az, "x", TOWER_W - 1.5,
                            height=4.0, pier_w=0.5, bay_count=3,
                            depth=0.3, name=f"TwrWin_{label}_{level}_B")
            elif face == "left":
                ax, ay, az = tx - TOWER_W / 2.0 + 0.1, y_base, tz
                arcade_wall(ax, ay, az, "z", TOWER_W - 1.5,
                            height=4.0, pier_w=0.5, bay_count=3,
                            depth=0.3, name=f"TwrWin_{label}_{level}_L")
            else:
                ax, ay, az = tx + TOWER_W / 2.0 - 0.1, y_base, tz
                arcade_wall(ax, ay, az, "z", TOWER_W - 1.5,
                            height=4.0, pier_w=0.5, bay_count=3,
                            depth=0.3, name=f"TwrWin_{label}_{level}_R")

    # Bell chamber: taller open lancets at the top
    BELL_Y = TOWER_H - 3.5
    # (already covered by 'level=2' row above; we add tall peak piers)
    # Octagonal spire + lucarnes + crockets + cross
    SPIRE_BASE = TOWER_H
    SPIRE_L = 20.0
    cone((tx, SPIRE_BASE + SPIRE_L / 2.0, tz),
         r1=TOWER_W * 0.48, r2=0.0, depth=SPIRE_L, verts=8,
         name=f"TowerSpire_{label}")
    # lucarnes
    for k in range(4):
        ang = k * math.pi / 2.0 + math.pi / 4.0
        dx_ = math.cos(ang) * TOWER_W * 0.48 * 0.85
        dz_ = math.sin(ang) * TOWER_W * 0.48 * 0.85
        rot_box(
            (tx + dx_, SPIRE_BASE + 2.5, tz + dz_),
            (1.5, 1.4, 1.0),
            (0, ang, math.radians(20)),
            f"TwrLuc_{label}_{k}")
        rot_box((tx + dx_, SPIRE_BASE + 3.5, tz + dz_),
                (1.5, 1.2, 0.35),
                (0, ang, math.radians(45)),
                f"TwrLucCap_{label}_{k}")
    # crockets
    for i in range(1, 5):
        t = i / 6.0
        y = SPIRE_BASE + t * SPIRE_L
        r = TOWER_W * 0.48 * (1 - t) * 1.05
        for k in range(8):
            ang = k * math.pi / 4.0 + math.pi / 8.0
            px = tx + r * math.cos(ang)
            pz = tz + r * math.sin(ang)
            box((px, y, pz), (0.22, 0.32, 0.22),
                f"TwrCrock_{label}_{i}_{k}")
    finial_cross((tx, SPIRE_BASE + SPIRE_L + 0.1, tz), 1.2,
                 f"TwrCross_{label}")

# --- Central facade (between the twin towers)
CENT_W = 2 * TOWER_X - TOWER_W - 0.5
CENT_Y = NAVE_H
# main wall
box((0, CENT_Y * 0.5, FACADE_Z - 1.5),
    (CENT_W + 1.0, CENT_Y, 1.5), "FacadeCenter")

# Three recessed pointed portals at ground level
pointed_portal((0, 0.5, FACADE_Z - 2.6), width=5.5, height=7.0,
               depth=-0.7, name="PortalCenter")
pointed_portal((-6.5, 0.5, FACADE_Z - 2.5), width=3.8, height=5.5,
               depth=-0.5, name="PortalLeft")
pointed_portal(( 6.5, 0.5, FACADE_Z - 2.5), width=3.8, height=5.5,
               depth=-0.5, name="PortalRight")

# Gallery of Kings arcade (a row of small arches above the portals)
arcade_wall(x_center=0, y_base=8.0, z_center=FACADE_Z - 2.3,
            length_axis="x", length=CENT_W - 1.0, height=2.5,
            pier_w=0.5, bay_count=9, depth=0.6, name="GalleryKings")

# Giant rose window above the gallery
rose_window((0, 14.5, FACADE_Z - 2.3), radius=4.2, name="FacadeRose")

# Upper gable arcade (just below the central gable)
arcade_wall(x_center=0, y_base=18.5, z_center=FACADE_Z - 2.3,
            length_axis="x", length=CENT_W - 1.5, height=1.8,
            pier_w=0.4, bay_count=7, depth=0.5, name="GableArcade")

# Central gable above the rose (triangular, with a small lantern turret)
rot_box((0, NAVE_H + 2.5, FACADE_Z - 2.0),
        (CENT_W, 5.0, 1.6),
        (0, 0, math.radians(45)),
        "FacadeGable")
# tiny turret / fleche in the center of the gable
cone((0, NAVE_H + 6.5, FACADE_Z - 2.0), 1.2, 0, 3.5, 6,
     name="FacadeTurret")
finial_cross((0, NAVE_H + 8.3, FACADE_Z - 2.0), 0.8, "FacadeTurretCross")

# ============================================================================
# 6. APSE / CHEVET (polygonal east end, 7-sided)
# ============================================================================
APSE_SIDES = 7
APSE_RADIUS = NAVE_W / 2.0 + 1.0
APSE_CENTER_Z = APSE_Z + APSE_RADIUS * 0.6
# apse main drum (half-cylinder flavor using 7-sided polygon of a cylinder)
cyl((0, NAVE_H * 0.5, APSE_CENTER_Z),
    radius=APSE_RADIUS, depth=NAVE_H, verts=14, name="ApseDrum")
# ambulatory ring around the apse -- a bigger shorter drum
AMB_R = APSE_RADIUS + AISLE_W
cyl((0, AISLE_H * 0.5, APSE_CENTER_Z),
    radius=AMB_R, depth=AISLE_H, verts=14, name="ApseAmbulatory")
# half-cone roof over the main apse
cone((0, NAVE_H + 2.0, APSE_CENTER_Z),
     r1=APSE_RADIUS, r2=0.2, depth=4.0, verts=14, name="ApseRoofCone")

# radiating chapels around the back half of the ambulatory
NUM_CHAPELS = 5
for k in range(NUM_CHAPELS):
    # distribute between -70deg and +70deg around the back of the apse
    ang = math.radians(-70 + (140.0 / (NUM_CHAPELS - 1)) * k)
    cx = math.sin(ang) * (AMB_R + 1.5)
    cz = APSE_CENTER_Z + math.cos(ang) * (AMB_R + 1.5)
    # chapel body: small cylinder half
    cyl((cx, AISLE_H * 0.4, cz), radius=1.8, depth=AISLE_H * 0.8,
        verts=10, name=f"Chapel_{k}")
    # chapel conical roof
    cone((cx, AISLE_H * 0.8 + 1.0, cz), 1.9, 0.1, 2.2, 10,
         name=f"ChapelRoof_{k}")
    # tiny finial cross on each chapel
    finial_cross((cx, AISLE_H * 0.8 + 2.2, cz), 0.5,
                 f"ChapelCross_{k}")

# radial flying buttresses + pinnacles around the back of the apse
for k in range(NUM_CHAPELS + 2):
    ang = math.radians(-100 + (200.0 / (NUM_CHAPELS + 1)) * k)
    # outer pier
    px = math.sin(ang) * (AMB_R + 3.5)
    pz = APSE_CENTER_Z + math.cos(ang) * (AMB_R + 3.5)
    box((px, 4.0, pz), (1.5, 8.0, 1.5), f"ApseBut_{k}")
    pinnacle(base_loc=(px, 8.0, pz),
             base_size=0.9, body_h=2.2, spire_h=4.0,
             name=f"ApseButPin_{k}", with_cross=False)
    # flyer back to apse wall
    fx = math.sin(ang) * (AMB_R * 0.5 + 1.5)
    fz = APSE_CENTER_Z + math.cos(ang) * (AMB_R * 0.5 + 1.5)
    rot_box((fx, AISLE_H + 2.0, fz),
            (3.5, 0.8, 1.0),
            (math.radians(-ang * 0.0),
             math.radians(90 - math.degrees(ang)),
             math.radians(15)),
            f"ApseFlyer_{k}")

# ============================================================================
# 7. BASE PLINTH + ENTRANCE STAIRS
# ============================================================================
box((0, -0.6, 0),
    (NAVE_W + 2 * AISLE_W + 10.0, 1.2, NAVE_LEN + 18.0), "Plinth")
# stairs in front of central portal
for i in range(5):
    box((0, -0.05 + i * 0.25, FACADE_Z - 4.5 - i * 0.6),
        (12.0 - i * 1.5, 0.3, 1.0), f"Step_{i}")

# ============================================================================
# 8. FINAL -- material + join + bevel + export
# ============================================================================
# Assign material to every mesh part
for p in parts:
    if p.type != "MESH":
        continue
    if p.data.materials:
        p.data.materials[0] = mat
    else:
        p.data.materials.append(mat)

# Join everything into one object
bpy.ops.object.select_all(action="DESELECT")
mesh_parts = [p for p in parts if p.type == "MESH"]
for p in mesh_parts:
    p.select_set(True)
bpy.context.view_layer.objects.active = mesh_parts[0]
bpy.ops.object.join()
root = bpy.context.active_object
root.name = "Cathedral"

# Shade flat for the silhouette look
bpy.ops.object.shade_flat()

# Gentle bevel to soften harsh edges at distance
bevel = root.modifiers.new(name="Bevel", type="BEVEL")
bevel.width = 0.03
bevel.segments = 1
bpy.ops.object.modifier_apply(modifier="Bevel")

print(f"Final mesh: {len(root.data.vertices)} verts, "
      f"{len(root.data.polygons)} polys")

# Export GLB alongside the castle
script_dir = os.path.dirname(os.path.abspath(__file__))
export_path = os.path.normpath(os.path.join(
    script_dir, "..", "..", "godot", "assets", "models", "cathedral.glb"))
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=export_path, use_selection=True,
                          export_apply=True)
print(f"Exported cathedral to: {export_path}")
