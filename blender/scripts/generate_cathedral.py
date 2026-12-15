"""
Headless Blender script: a realistic High-Gothic cathedral modelled on
Notre-Dame de Paris, standing on the far horizon of the Arithmetic Fields.

v2 rewrite -- the first version (a pile of boxes, one flat purple material,
laid out Y-up) looked odd. What changed:
  * Proper Blender Z-up, real-world metres. The facade faces +Y, which the
    glTF exporter turns into Godot -Z (Godot's "forward"), so Main.tscn only
    needs a yaw + uniform scale -- no axis-fix rotation any more.
  * Notre-Dame proportions: ~125 m long, 41 m wide facade with flat-topped
    twin towers (66.5 m), 33 m walls under a steep 44.5 m lead roof, slender
    96 m crossing spire (fleche), transept roses, rounded chevet.
  * Gothic vocabulary: pointed (two-centred) arch windows and portals with
    stepped archivolts, rose windows with tracery, single-span flying
    buttresses with curved undersides, pinnacles, Gallery of Kings, Grand
    Gallery colonnade, tall belfry lancets.
  * Five materials instead of one: warm limestone, dark recess stone,
    blue-grey lead roofing, and two emissive stained-glass colours (amber
    lancets, violet-blue roses) so the building glows softly at night.
  * Built straight into one bmesh: one mesh, 5 surfaces = 5 draw calls.

Run with:
  blender --background --python blender/scripts/generate_cathedral.py
Optional preview render (camera ~ where the player sees it from; not exported):
  blender --background --python blender/scripts/generate_cathedral.py -- --preview C:/abs/path/preview.png
"""
import bpy
import bmesh
import math
import os
import sys
from mathutils import Matrix, Vector

# --- Clear the scene.
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)


# ============================================================================
# MATERIALS (exported as glTF PBR; emission strength -> Godot emission energy)
# ============================================================================
def make_mat(name, color, rough, metal=0.0, emit=None, strength=0.0):
    m = bpy.data.materials.new(name)
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = color
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if emit is not None:
        p.inputs["Emission Color"].default_value = emit
        p.inputs["Emission Strength"].default_value = strength
    return m


MATERIALS = [
    # Warm Paris limestone (the reference's sunlit beige).
    make_mat("Limestone", (0.74, 0.66, 0.54, 1.0), 0.85),
    # Deep recesses: doors, belfry openings, gallery backs.
    make_mat("RecessStone", (0.035, 0.03, 0.035, 1.0), 0.95),
    # Blue-grey lead roofing / spire. Barely metallic: a metallic roof would
    # mirror the black night sky and turn black.
    make_mat("LeadRoof", (0.30, 0.34, 0.40, 1.0), 0.5, metal=0.15),
    # Lit-from-inside stained glass: amber lancets, violet-blue roses.
    make_mat("StainedGlassAmber", (0.12, 0.07, 0.04, 1.0), 0.2,
             emit=(1.0, 0.58, 0.24, 1.0), strength=3.0),
    make_mat("StainedGlassRose", (0.06, 0.05, 0.12, 1.0), 0.2,
             emit=(0.50, 0.38, 1.0, 1.0), strength=3.5),
]
STONE, DARK, ROOF, GLASS, ROSE = range(5)

bm = bmesh.new()


# ============================================================================
# PRIMITIVE HELPERS (everything is a closed solid so normals recalc cleanly)
# ============================================================================
def _faces(faces, mi):
    for f in faces:
        f.material_index = mi


def solid(loop_a, loop_b, mi):
    """Closed solid between two matching vertex loops (3-D points), capped."""
    A = [bm.verts.new(p) for p in loop_a]
    B = [bm.verts.new(p) for p in loop_b]
    n = len(A)
    fs = [bm.faces.new(A), bm.faces.new(B[::-1])]
    for i in range(n):
        j = (i + 1) % n
        fs.append(bm.faces.new((A[i], A[j], B[j], B[i])))
    _faces(fs, mi)


def box_b(x0, x1, y0, y1, z0, z1, mi=STONE):
    """Axis-aligned box from bounds (any order)."""
    x0, x1 = sorted((x0, x1))
    y0, y1 = sorted((y0, y1))
    lo = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)]
    solid(lo, [(x, y, z1) for x, y, _ in lo], mi)


def obox(cx, cy, z0, z1, along, across, ang, mi=STONE):
    """Box turned by `ang` (rad) around Z; `along` is measured on that direction."""
    ca, sa = math.cos(ang), math.sin(ang)
    pts = []
    for du, dv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        u, v = du * along / 2.0, dv * across / 2.0
        pts.append((cx + u * ca - v * sa, cy + u * sa + v * ca))
    solid([(x, y, z0) for x, y in pts], [(x, y, z1) for x, y in pts], mi)


def ring_xy(cx, cy, z, r, segs, rot):
    return [(cx + r * math.cos(rot + 2 * math.pi * k / segs),
             cy + r * math.sin(rot + 2 * math.pi * k / segs), z)
            for k in range(segs)]


def drum(cx, cy, z0, z1, r, segs=8, rot=math.pi / 8, mi=STONE):
    """Vertical polygonal prism (turrets, spire stages, collars)."""
    solid(ring_xy(cx, cy, z0, r, segs, rot), ring_xy(cx, cy, z1, r, segs, rot), mi)


def spire(cx, cy, z0, z1, r, segs=8, rot=math.pi / 8, mi=ROOF):
    """Polygonal pyramid: spires and pinnacle caps."""
    base = [bm.verts.new(p) for p in ring_xy(cx, cy, z0, r, segs, rot)]
    apex = bm.verts.new((cx, cy, z1))
    fs = [bm.faces.new(base[::-1])]
    for i in range(segs):
        fs.append(bm.faces.new((base[i], base[(i + 1) % segs], apex)))
    _faces(fs, mi)


def prism_xz(pts, y0, y1, mi):
    """Convex (x, z) profile extruded along Y (nave roof, aisle lean-tos)."""
    solid([(x, y0, z) for x, z in pts], [(x, y1, z) for x, z in pts], mi)


def prism_yz(pts, x0, x1, mi):
    """Convex (y, z) profile extruded along X (transept roof, gables)."""
    solid([(x0, y, z) for y, z in pts], [(x1, y, z) for y, z in pts], mi)


# --- Wall-local helpers. A wall frame M has its origin on the wall surface at
# ground level, local X = "u" along the wall, local Z = height, local +Y =
# outward normal. Every facade ornament is written once in (u, v) and placed
# on any wall (including the angled apse faces) through M.
def wall_M(x, y, normal_deg):
    a = math.radians(normal_deg)
    return Matrix.Translation((x, y, 0.0)) @ Matrix.Rotation(a - math.pi / 2, 4, "Z")


def prism(M, pts, t, mi, off=0.0):
    """Convex (u, v) outline pushed out of the wall by t."""
    solid([M @ Vector((u, off, v)) for u, v in pts],
          [M @ Vector((u, off + t, v)) for u, v in pts], mi)


def strip(M, pairs, t, mi, off=0.0):
    """Band between two (u, v) polylines (outer/inner), extruded by t.
    Used for archivolts, rose rings and flying-buttress arches."""
    F = [(bm.verts.new(M @ Vector((a[0], off, a[1]))),
          bm.verts.new(M @ Vector((b[0], off, b[1])))) for a, b in pairs]
    B = [(bm.verts.new(M @ Vector((a[0], off + t, a[1]))),
          bm.verts.new(M @ Vector((b[0], off + t, b[1])))) for a, b in pairs]
    fs = []
    for i in range(len(pairs) - 1):
        (fa, fb), (fa2, fb2) = F[i], F[i + 1]
        (ba, bb), (ba2, bb2) = B[i], B[i + 1]
        fs += [bm.faces.new((fa, fb, fb2, fa2)), bm.faces.new((ba, ba2, bb2, bb)),
               bm.faces.new((fa, fa2, ba2, ba)), bm.faces.new((fb, bb, bb2, fb2))]
    fs.append(bm.faces.new((F[0][0], B[0][0], B[0][1], F[0][1])))
    fs.append(bm.faces.new((F[-1][0], F[-1][1], B[-1][1], B[-1][0])))
    _faces(fs, mi)


def rect(M, u0, u1, v0, v1, t, mi=STONE, off=0.0):
    prism(M, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], t, mi, off)


def disc(M, u, cz, r, t, mi, n=24, off=0.0):
    prism(M, [(u + r * math.cos(2 * math.pi * k / n),
               cz + r * math.sin(2 * math.pi * k / n)) for k in range(n)], t, mi, off)


def circle_ring(M, u, cz, r0, r1, t, mi=STONE, n=24, off=0.0):
    pairs = []
    for k in range(n + 1):
        a = 2 * math.pi * k / n
        ca, sa = math.cos(a), math.sin(a)
        pairs.append(((u + r0 * ca, cz + r0 * sa), (u + r1 * ca, cz + r1 * sa)))
    strip(M, pairs, t, mi, off)


# --- Pointed (two-centred, equilateral) arch geometry.
def _arch_geom(w, h):
    r = w                      # equilateral arch: radius = span
    c = r - w / 2.0            # each arc centre sits c off the axis
    rise = math.sqrt(r * r - c * c)
    return r, c, h - rise      # radius, centre offset, spring height


def _head(u, zs, w, n=7):
    """Points of the pointed head only, right spring -> apex -> left spring."""
    r, c, _ = _arch_geom(w, 1e9)
    phi = math.acos(c / r)
    pts = [(u - c + r * math.cos(phi * k / n), zs + r * math.sin(phi * k / n))
           for k in range(n + 1)]
    pts += [(u + c + r * math.cos(math.pi - phi + phi * k / n),
             zs + r * math.sin(math.pi - phi + phi * k / n)) for k in range(1, n + 1)]
    return pts


def arch_pts(u, z0, w, h):
    """Convex outline of a lancet opening: sill at z0, apex at z0 + h."""
    _, _, s = _arch_geom(w, h)
    return [(u - w / 2, z0), (u + w / 2, z0)] + _head(u, z0 + s, w)


def arch_ring(M, u, z0, w, h, b0, b1, t, mi=STONE, n=7, off=0.0):
    """Moulded frame (archivolt) between offsets b0..b1 outside an opening."""
    r, c, s = _arch_geom(w, h)
    ri, ro = r + b0, r + b1
    pi_, po = math.acos(c / ri), math.acos(c / ro)
    left = [((u - w / 2 - b0, z0), (u - w / 2 - b1, z0)),
            ((u - w / 2 - b0, z0 + s), (u - w / 2 - b1, z0 + s))]
    for k in range(1, n + 1):
        ai = math.pi - pi_ * k / n
        ao = math.pi - po * k / n
        left.append(((u + c + ri * math.cos(ai), z0 + s + ri * math.sin(ai)),
                     (u + c + ro * math.cos(ao), z0 + s + ro * math.sin(ao))))
    right = [((2 * u - a[0], a[1]), (2 * u - b[0], b[1])) for a, b in reversed(left[:-1])]
    strip(M, left + right, t, mi, off)


# ============================================================================
# ORNAMENT BUILDERS
# ============================================================================
def lancet(M, u, z0, w, h, glass=GLASS, frame=0.3, depth=0.45, mullion=False):
    """Glazed pointed window: glass slightly recessed inside a stone frame."""
    prism(M, arch_pts(u, z0, w, h), 0.12, glass)
    arch_ring(M, u, z0, w, h, 0.0, frame, depth)
    if mullion:
        _, _, s = _arch_geom(w, h)
        rect(M, u - 0.11, u + 0.11, z0, z0 + s, 0.3)
        # tracery oculus in the head (reads as a two-light Gothic window)
        circle_ring(M, u, z0 + s + (h - s) * 0.42, w * 0.17, w * 0.17 + 0.14, 0.3, n=12)


def rose(M, u, cz, R, glass=ROSE, depth=0.6, spokes=16):
    """Rose window: glowing disc + stone rings + radial tracery."""
    disc(M, u, cz, R, 0.12, glass, n=32)
    circle_ring(M, u, cz, R, R + 0.75, depth, n=32)
    circle_ring(M, u, cz, R * 0.66, R * 0.66 + 0.16, depth * 0.7, n=32)
    circle_ring(M, u, cz, R * 0.3, R * 0.3 + 0.22, depth * 0.8, n=20)
    hw = 0.08 + R * 0.006
    # inner spokes, then twice as many in the outer band
    for count, r0 in ((spokes, R * 0.3), (spokes * 2, R * 0.66)):
        for k in range(count):
            a = 2 * math.pi * (k + 0.5 * (r0 > R * 0.5)) / count
            ca, sa = math.cos(a), math.sin(a)
            pts = [(u + rr * ca - sd * hw * sa, cz + rr * sa + sd * hw * ca)
                   for rr, sd in ((r0, -1), (R, -1), (R, 1), (r0, 1))]
            prism(M, pts, depth * 0.65, STONE)
    disc(M, u, cz, R * 0.12, depth * 0.85, STONE, n=12)


def portal(M, u, w, h, rings=3, step=0.5):
    """Deep Gothic portal: dark doors, lintel, tympanum, stepped archivolts."""
    _, _, s = _arch_geom(w, h)
    prism(M, arch_pts(u, 0.0, w, h), 0.06, DARK)          # doors in shadow
    rect(M, u - w / 2, u + w / 2, s - 0.5, s, 0.3)          # lintel
    prism(M, _head(u, s, w), 0.15, STONE)                   # carved tympanum
    if w > 6.0:
        rect(M, u - 0.3, u + 0.3, 0.0, s - 0.5, 0.35)       # trumeau post
    for i in range(rings):                                  # splayed archivolts
        arch_ring(M, u, 0.0, w, h, i * step, (i + 1) * step, 0.45 + 0.4 * i)


# ============================================================================
# LAYOUT (metres). X = width, Y = length (facade at +Y), Z = up.
# ============================================================================
HW = 7.0            # nave half-width (outer wall faces at x = +-7)
WALL_H = 33.0       # nave / choir / transept wall top
RIDGE = 44.5        # roof ridge (steep ~58 deg lead roof)
EAVE = 0.4          # roof overhang past the wall
AISLE_X = 20.5      # outer aisle / chapel wall (flush with the towers)
AISLE_H = 13.0      # outer aisle wall height
AISLE_TOP = 22.2    # where the aisle lean-to roof meets the nave wall
FRONT_Y = 60.0      # west facade plane
TOWER_Y0 = 44.0     # back of the facade block
FAC_HW = 20.5       # facade half-width
FAC_H = 43.0        # facade block top (Grand Gallery cornice)
TWR_TOP = 66.5      # tower terrace level
CROSS_Y0, CROSS_Y1 = 4.0, -10.0           # crossing / transept band
CROSS_YC = (CROSS_Y0 + CROSS_Y1) / 2.0    # -3
APSE_Y = -42.0      # centre of the semicircular chevet
TR_X = 25.0         # transept end walls
NAVE_BAYS = [40.0, 32.0, 24.0, 16.0, 8.0]       # bay centres (8 m bays)
CHOIR_BAYS = [-14.0, -22.0, -30.0, -38.0]
BAY_DIVS = [36.0, 28.0, 20.0, 12.0, -18.0, -26.0, -34.0]  # flyer positions
APSE_ANGS = (180, 216, 252, 288, 324, 360)      # half-decagon chevet vertices
AISLE_SEGS = ((CROSS_Y0, TOWER_Y0), (APSE_Y, CROSS_Y1))  # aisle runs

# ============================================================================
# 1. NAVE + CHOIR VESSEL, AISLES, ROOFS
# ============================================================================
box_b(-HW, HW, APSE_Y, TOWER_Y0 + 1.0, 0, WALL_H)
prism_xz([(-HW - EAVE, WALL_H), (HW + EAVE, WALL_H), (0, RIDGE)],
         TOWER_Y0 + 1.5, APSE_Y, ROOF)
for sx in (-1, 1):
    for y0, y1 in AISLE_SEGS:
        box_b(sx * HW, sx * AISLE_X, y0, y1, 0, AISLE_H)
        # lead lean-to roof from the aisle eave up to the clerestory sill
        prism_xz([(sx * (AISLE_X + 0.6), AISLE_H - 0.2), (sx * (AISLE_X + 0.6), AISLE_H + 0.2),
                  (sx * HW, AISLE_TOP), (sx * HW, AISLE_H - 0.2)], y0, y1, ROOF)
        box_b(sx * (AISLE_X - 0.4), sx * (AISLE_X + 0.7), y0, y1, AISLE_H - 0.6, AISLE_H)
        # clerestory cornice + parapet at the foot of the big roof
        box_b(sx * (HW - 0.2), sx * (HW + 0.8), y0, y1, WALL_H - 0.3, WALL_H + 0.3)
        box_b(sx * (HW + 0.35), sx * (HW + 0.75), y0, y1, WALL_H + 0.3, WALL_H + 1.2)
    # wall pilasters where each flyer lands
    for y in BAY_DIVS:
        box_b(sx * HW, sx * (HW + 0.9), y - 0.7, y + 0.7, AISLE_TOP - 1.0, WALL_H + 0.3)

# Clerestory + aisle windows, one bay at a time
for sx, nd in ((1, 0), (-1, 180)):
    for yc in NAVE_BAYS + CHOIR_BAYS:
        lancet(wall_M(sx * HW, yc, nd), 0.0, 23.2, 3.0, 8.8, mullion=True)
        lancet(wall_M(sx * AISLE_X, yc, nd), 0.0, 2.8, 4.0, 8.0, mullion=True)


# ============================================================================
# 2. FLYING BUTTRESSES (single span, curved underside, pinnacled pier)
# ============================================================================
def flyer(cx, cy, ang_deg):
    a = math.radians(ang_deg)
    pr = AISLE_X + 1.4                       # pier centre, radial distance
    px, py = cx + pr * math.cos(a), cy + pr * math.sin(a)
    # Slim, stepped culee (first pass was 2.6 m wide and read as flat slabs).
    obox(px, py, 0.0, 12.0, 3.6, 2.0, a)
    obox(px, py, 12.0, 28.8, 3.0, 1.6, a)
    obox(px, py, 28.8, 29.6, 3.4, 2.0, a)    # cap moulding
    obox(px, py, 29.6, 32.6, 1.6, 1.6, a)    # pinnacle shaft
    spire(px, py, 32.6, 39.0, 0.95, 8, mi=STONE)
    # arch in the radial plane: straight sloped top, quarter-curve intrados
    M = Matrix.Translation((cx, cy, 0.0)) @ Matrix.Rotation(a, 4, "Z")
    u0, u1, n = pr - 1.4, HW, 12
    pairs = []
    for k in range(n + 1):
        t = k / n
        u = u0 + (u1 - u0) * t
        top = 28.8 + (32.2 - 28.8) * t
        bot = 22.0 + (30.6 - 22.0) * math.sin(t * math.pi / 2)
        pairs.append(((u, top), (u, bot)))
    strip(M, pairs, 1.0, STONE, off=-0.5)


for y in BAY_DIVS:
    flyer(0.0, y, 0)
    flyer(0.0, y, 180)
for ang in APSE_ANGS:
    flyer(0.0, APSE_Y, ang)

# ============================================================================
# 3. TRANSEPT (arms, roof, rose-window end facades, turrets, gables)
# ============================================================================
box_b(-TR_X, TR_X, CROSS_Y1, CROSS_Y0, 0, WALL_H)
prism_yz([(CROSS_Y0 + EAVE, WALL_H), (CROSS_Y1 - EAVE, WALL_H), (CROSS_YC, RIDGE)],
         -TR_X - 0.4, TR_X + 0.4, ROOF)
for sx, nd in ((1, 0), (-1, 180)):
    ex = sx * TR_X
    # arm side cornices + one clerestory window per side above the aisle roofs
    box_b(sx * HW, ex, CROSS_Y0 - 0.2, CROSS_Y0 + 0.8, WALL_H - 0.3, WALL_H + 0.3)
    box_b(sx * HW, ex, CROSS_Y1 + 0.2, CROSS_Y1 - 0.8, WALL_H - 0.3, WALL_H + 0.3)
    lancet(wall_M(sx * 15.0, CROSS_Y0, 90), 0.0, 23.2, 3.0, 8.8, mullion=True)
    lancet(wall_M(sx * 15.0, CROSS_Y1, 270), 0.0, 23.2, 3.0, 8.8, mullion=True)

    # end facade
    M = wall_M(ex, CROSS_YC, nd)
    portal(M, 0.0, 5.0, 11.0)
    box_b(ex, ex + sx * 1.0, CROSS_Y1, CROSS_Y0, 13.0, 13.6)
    for k in range(5):
        lancet(M, -4.4 + 2.2 * k, 14.0, 1.5, 5.0, frame=0.18, depth=0.35)
    box_b(ex, ex + sx * 1.0, CROSS_Y1, CROSS_Y0, 19.6, 20.2)
    rose(M, 0.0, 26.3, 5.3)

    # stone gable over the roof end, with a small oculus and a cross
    prism_yz([(CROSS_Y0 + 0.6, WALL_H), (CROSS_Y1 - 0.6, WALL_H), (CROSS_YC, RIDGE + 0.8)],
             ex - sx * 0.5, ex + sx * 0.5, STONE)
    rose(wall_M(ex + sx * 0.5, CROSS_YC, nd), 0.0, 37.2, 1.6, depth=0.4, spokes=8)
    box_b(ex - 0.2, ex + 0.2, CROSS_YC - 0.2, CROSS_YC + 0.2, RIDGE + 0.6, RIDGE + 3.6)
    box_b(ex - 0.2, ex + 0.2, CROSS_YC - 1.0, CROSS_YC + 1.0, RIDGE + 2.4, RIDGE + 2.8)

    # flanking octagonal buttress-turrets with pinnacles
    for ty in (CROSS_Y0 + 1.2, CROSS_Y1 - 1.2):
        tx = ex + sx * 0.4
        drum(tx, ty, 0.0, 46.0, 1.8)
        drum(tx, ty, WALL_H - 0.3, WALL_H + 0.5, 2.1)
        drum(tx, ty, 45.6, 46.4, 2.05)
        spire(tx, ty, 46.4, 54.0, 1.6, mi=STONE)

# ============================================================================
# 4. CROSSING SPIRE (lead-clad fleche, ~96 m to the cross)
# ============================================================================
SY = CROSS_YC
R8 = math.pi / 8   # polygon rotation so the octagon's faces point at 0/45/90.. deg
drum(0.0, SY, 40.5, 51.0, 3.6, rot=R8, mi=ROOF)
rin = 3.6 * math.cos(math.pi / 8)
for k in range(8):
    nd = 45 * k
    a = math.radians(nd)
    M = wall_M(rin * math.cos(a), SY + rin * math.sin(a), nd)
    prism(M, arch_pts(0.0, 43.6, 1.5, 6.4), 0.08, DARK)                # open arcade
    arch_ring(M, 0.0, 43.6, 1.5, 6.4, 0.0, 0.16, 0.2, ROOF)
    prism(M, [(-1.45, 50.6), (1.45, 50.6), (0.0, 54.0)], 0.3, ROOF, off=-0.15)  # gablet
    va = a + math.pi / 8                                                # vertex dir
    spire(3.6 * math.cos(va), SY + 3.6 * math.sin(va), 48.5, 55.5, 0.3, 6)
drum(0.0, SY, 51.0, 55.6, 2.9, rot=R8, mi=ROOF)
SPIRE_Z0, SPIRE_Z1 = 55.6, 93.0
spire(0.0, SY, SPIRE_Z0, SPIRE_Z1, 2.9, rot=R8)
for z in (63.0, 71.0, 79.0):          # collars
    r = 2.9 * (1 - (z - SPIRE_Z0) / (SPIRE_Z1 - SPIRE_Z0)) + 0.18
    drum(0.0, SY, z, z + 0.5, r, rot=R8, mi=ROOF)
for k in range(8):                    # crockets climbing the 8 edges
    va = R8 + k * math.pi / 4
    for i in range(1, 8):
        t = i / 8.5
        r = 2.9 * (1 - t) + 0.12
        x, y, z = r * math.cos(va), SY + r * math.sin(va), SPIRE_Z0 + t * (SPIRE_Z1 - SPIRE_Z0)
        box_b(x - 0.16, x + 0.16, y - 0.16, y + 0.16, z, z + 0.45, ROOF)
box_b(-0.1, 0.1, SY - 0.1, SY + 0.1, SPIRE_Z1 - 1.0, SPIRE_Z1 + 3.5, ROOF)   # finial
box_b(-0.7, 0.7, SY - 0.08, SY + 0.08, SPIRE_Z1 + 2.0, SPIRE_Z1 + 2.3, ROOF)

# ============================================================================
# 5. WEST FACADE + TWIN TOWERS
# ============================================================================
box_b(-FAC_HW, FAC_HW, TOWER_Y0, FRONT_Y, 0, FAC_H)
MF = wall_M(0.0, FRONT_Y, 90)          # u = world x, outward = +Y

# four buttresses split the front into three bays
for bx in (-19.4, -6.5, 6.5, 19.4):
    box_b(bx - 1.1, bx + 1.1, FRONT_Y, FRONT_Y + 2.4, 0.0, 15.2)
    box_b(bx - 1.0, bx + 1.0, FRONT_Y, FRONT_Y + 1.5, 20.0, 33.0)

# three portals
portal(MF, 0.0, 6.4, 12.5)
portal(MF, -12.95, 5.0, 11.0)
portal(MF, 12.95, 5.0, 11.0)

# Gallery of Kings: dark niche band, columns, statues
box_b(-FAC_HW - 0.1, FAC_HW + 0.1, FRONT_Y - 0.5, FRONT_Y + 1.6, 15.2, 15.9)
box_b(-FAC_HW, FAC_HW, FRONT_Y - 0.5, FRONT_Y + 0.08, 15.9, 19.4, DARK)
for k in range(29):
    x = -19.6 + 1.4 * k
    box_b(x - 0.2, x + 0.2, FRONT_Y, FRONT_Y + 0.8, 15.9, 19.4)
    if k < 28:
        xm = x + 0.7
        box_b(xm - 0.25, xm + 0.25, FRONT_Y, FRONT_Y + 0.5, 16.1, 18.6)
box_b(-FAC_HW - 0.1, FAC_HW + 0.1, FRONT_Y - 0.5, FRONT_Y + 1.4, 19.4, 20.0)

# rose level: great west rose + twin blind lancets under relieving arches
rose(MF, 0.0, 26.6, 4.6)
for side in (-1, 1):
    cx = side * 12.95
    arch_ring(MF, cx, 21.0, 6.6, 11.4, 0.0, 0.45, 0.5)
    for du in (-1.65, 1.65):
        prism(MF, arch_pts(cx + du, 21.6, 2.3, 9.4), 0.08, DARK)
        arch_ring(MF, cx + du, 21.6, 2.3, 9.4, 0.0, 0.28, 0.4)
box_b(-FAC_HW - 0.1, FAC_HW + 0.1, FRONT_Y - 0.5, FRONT_Y + 1.5, 33.0, 33.7)

# Grand Gallery: open colonnade of slim pointed arches across the whole front
box_b(-FAC_HW, FAC_HW, FRONT_Y - 0.5, FRONT_Y + 0.08, 33.7, 41.2, DARK)
N_COLS = 33
for k in range(N_COLS):
    x = -20.0 + 40.0 * k / (N_COLS - 1)
    box_b(x - 0.17, x + 0.17, FRONT_Y, FRONT_Y + 0.55, 33.7, 41.2)
    if k < N_COLS - 1:
        arch_ring(MF, x + 0.625, 33.7, 0.91, 7.0, 0.0, 0.16, 0.5)
box_b(-FAC_HW, FAC_HW, FRONT_Y - 0.5, FRONT_Y + 0.55, 41.2, 42.3)
box_b(-FAC_HW - 0.2, FAC_HW + 0.2, FRONT_Y - 0.6, FRONT_Y + 1.1, 42.3, FAC_H)
# balustrade round the terrace between / in front of the towers
box_b(-FAC_HW, FAC_HW, FRONT_Y - 0.4, FRONT_Y, FAC_H, FAC_H + 1.2)
for sx in (-1, 1):
    box_b(sx * (FAC_HW - 0.4), sx * FAC_HW, TOWER_Y0, FRONT_Y, FAC_H, FAC_H + 1.2)

# Outer side faces of the tower bases (seen in the 3/4 view, were blank):
# the front's registers wrap round -- blind lancets, rose-level twin lancets
# under a relieving arch, Grand Gallery colonnade, string courses, cornice.
for sx, nd in ((1, 0), (-1, 180)):
    MS = wall_M(sx * FAC_HW, (TOWER_Y0 + FRONT_Y) / 2.0, nd)
    for du in (-2.2, 2.2):
        prism(MS, arch_pts(du, 3.0, 2.4, 9.0), 0.08, DARK)
        arch_ring(MS, du, 3.0, 2.4, 9.0, 0.0, 0.3, 0.4)
    rect(MS, -8.0, 8.0, 15.2, 15.9, 1.2)
    arch_ring(MS, 0.0, 21.0, 6.6, 11.4, 0.0, 0.45, 0.5)
    for du in (-1.65, 1.65):
        prism(MS, arch_pts(du, 21.6, 2.3, 9.4), 0.08, DARK)
        arch_ring(MS, du, 21.6, 2.3, 9.4, 0.0, 0.28, 0.4)
    rect(MS, -8.0, 8.0, 33.0, 33.7, 1.2)
    rect(MS, -8.0, 8.0, 33.7, 41.2, 0.08, DARK)
    for k in range(13):
        u = -7.5 + 1.25 * k
        rect(MS, u - 0.17, u + 0.17, 33.7, 41.2, 0.55)
        if k < 12:
            arch_ring(MS, u + 0.625, 33.7, 0.91, 7.0, 0.0, 0.16, 0.5)
    rect(MS, -8.0, 8.0, 41.2, 42.3, 0.55)
    box_b(sx * FAC_HW, sx * (FAC_HW + 0.7), TOWER_Y0, FRONT_Y + 1.1, 42.3, FAC_H)

# towers: flat-topped, tall twin belfry lancets on every face
T_HW = 6.75
for sx in (-1, 1):
    tcx, tcy = sx * 13.75, 52.0
    x0, x1, y0, y1 = tcx - T_HW, tcx + T_HW, tcy - T_HW, tcy + T_HW
    box_b(x0, x1, y0, y1, FAC_H, TWR_TOP)
    for nd, fx, fy in ((90, tcx, y1), (270, tcx, y0), (0, x1, tcy), (180, x0, tcy)):
        M = wall_M(fx, fy, nd)
        for du in (-2.55, 2.55):
            prism(M, arch_pts(du, 46.0, 3.0, 15.5), 0.08, DARK)
            arch_ring(M, du, 46.0, 3.0, 15.5, 0.0, 0.35, 0.45)
            arch_ring(M, du, 46.0, 3.0, 15.5, 0.35, 0.7, 0.25)
        rect(M, -T_HW, T_HW, 62.6, 63.2, 0.5)
    # corner buttresses + small corner pinnacles above the terrace
    for cx_ in (x0, x1):
        for cy_ in (y0, y1):
            ox = cx_ + (0.3 if cx_ == x1 else -0.3)
            oy = cy_ + (0.3 if cy_ == y1 else -0.3)
            box_b(ox - 0.85, ox + 0.85, oy - 0.85, oy + 0.85, FAC_H, TWR_TOP)
            box_b(ox - 0.6, ox + 0.6, oy - 0.6, oy + 0.6, TWR_TOP + 0.8, TWR_TOP + 3.0)
            spire(ox, oy, TWR_TOP + 3.0, TWR_TOP + 7.5, 0.75, mi=STONE)
    box_b(x0 - 0.45, x1 + 0.45, y0 - 0.45, y1 + 0.45, TWR_TOP, TWR_TOP + 0.8)
    for bx0, bx1, by0, by1 in ((x0, x1, y0, y0 + 0.35), (x0, x1, y1 - 0.35, y1),
                               (x0, x0 + 0.35, y0, y1), (x1 - 0.35, x1, y0, y1)):
        box_b(bx0, bx1, by0, by1, TWR_TOP + 0.8, TWR_TOP + 2.0)


# ============================================================================
# 6. CHEVET (semicircular apse + ambulatory, radiating flyers)
# ============================================================================
def half_poly(r, z):
    return [(r * math.cos(math.radians(a)), APSE_Y + r * math.sin(math.radians(a)), z)
            for a in APSE_ANGS]


solid(half_poly(HW, 0.0), half_poly(HW, WALL_H), STONE)
solid(half_poly(HW + 0.8, WALL_H - 0.3), half_poly(HW + 0.8, WALL_H + 0.3), STONE)
# half-cone roof: meets the nave roof's ridge and eaves exactly
base = [bm.verts.new(p) for p in half_poly(HW + EAVE, WALL_H)]
apex = bm.verts.new((0.0, APSE_Y, RIDGE))
fs = [bm.faces.new(base[::-1]), bm.faces.new((base[-1], base[0], apex))]
fs += [bm.faces.new((base[i], base[i + 1], apex)) for i in range(len(base) - 1)]
_faces(fs, ROOF)

solid(half_poly(AISLE_X, 0.0), half_poly(AISLE_X, AISLE_H), STONE)
solid(half_poly(AISLE_X + 0.7, AISLE_H - 0.6), half_poly(AISLE_X + 0.7, AISLE_H), STONE)
prof = [(AISLE_X + 0.6, AISLE_H - 0.2), (AISLE_X + 0.6, AISLE_H + 0.2),
        (HW, AISLE_TOP), (HW, AISLE_H - 0.2)]
for a0, a1 in zip(APSE_ANGS, APSE_ANGS[1:]):
    c0, s0 = math.cos(math.radians(a0)), math.sin(math.radians(a0))
    c1, s1 = math.cos(math.radians(a1)), math.sin(math.radians(a1))
    solid([(r * c0, APSE_Y + r * s0, z) for r, z in prof],
          [(r * c1, APSE_Y + r * s1, z) for r, z in prof], ROOF)

r_in_apse = HW * math.cos(math.radians(18))
r_in_amb = AISLE_X * math.cos(math.radians(18))
for nd in (198, 234, 270, 306, 342):      # the five faces of the half-decagon
    a = math.radians(nd)
    lancet(wall_M(r_in_apse * math.cos(a), APSE_Y + r_in_apse * math.sin(a), nd),
           0.0, 23.2, 2.2, 8.8)
    M = wall_M(r_in_amb * math.cos(a), APSE_Y + r_in_amb * math.sin(a), nd)
    for du in (-3.1, 3.1):
        lancet(M, du, 3.0, 3.4, 7.6, mullion=True)

# ============================================================================
# 7. STEPPED STONE PLATFORM (the cathedral floats in the starfield on it)
# ============================================================================
box_b(-32.0, 32.0, -72.0, 82.0, -1.2, 0.0)
box_b(-33.4, 33.4, -73.4, 83.4, -2.4, -1.2)
box_b(-34.8, 34.8, -74.8, 84.8, -3.6, -2.4)
box_b(-33.5, 33.5, -73.5, 83.5, -8.0, -3.6)

# ============================================================================
# 8. BUILD MESH + EXPORT
# ============================================================================
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
mesh = bpy.data.meshes.new("Cathedral_mesh")
bm.to_mesh(mesh)
bm.free()
for m in MATERIALS:
    mesh.materials.append(m)
root = bpy.data.objects.new("Cathedral", mesh)
bpy.context.collection.objects.link(root)
print(f"Final mesh: {len(mesh.vertices)} verts, {len(mesh.polygons)} polys")

script_dir = os.path.dirname(os.path.abspath(__file__))
export_path = os.path.normpath(os.path.join(
    script_dir, "..", "..", "godot", "assets", "models", "cathedral.glb"))
bpy.ops.object.select_all(action="DESELECT")
root.select_set(True)
bpy.context.view_layer.objects.active = root
bpy.ops.export_scene.gltf(filepath=export_path, use_selection=True, export_apply=True)
print(f"Exported cathedral to: {export_path}")

# ============================================================================
# 9. OPTIONAL PREVIEW RENDER (after export, so nothing here is exported)
# ============================================================================
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if "--preview" in argv:
    out = argv[argv.index("--preview") + 1]
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 35
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    # Same viewing angle as in-game: 55 deg off the facade axis, on the -X side.
    ang = math.radians(90 + 55)
    cam.location = (184.0 * math.cos(ang), -3.0 + 184.0 * math.sin(ang), 2.0)
    cam.rotation_euler = (Vector((0.0, -3.0, 38.0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    sun = bpy.data.lights.new("PreviewSun", "SUN")
    sun.energy = 3.0
    sun.color = (1.0, 0.82, 0.65)
    sun_obj = bpy.data.objects.new("PreviewSun", sun)
    scene.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = (math.radians(65), 0.0, math.radians(-120))
    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    try:
        bg = world.node_tree.nodes["Background"]
        bg.inputs["Color"].default_value = (0.35, 0.42, 0.6, 1.0)
        bg.inputs["Strength"].default_value = 0.6
    except (AttributeError, KeyError):
        world.color = (0.35, 0.42, 0.6)
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            pass
    scene.render.resolution_x, scene.render.resolution_y = 1280, 720
    scene.render.filepath = out
    bpy.ops.render.render(write_still=True)
    print(f"Preview written to: {out}")
