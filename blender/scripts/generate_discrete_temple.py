"""
Headless Blender script: the DISCRETE MATHEMATICS region, "the Buried Temple".
Out on the Analysis black sea a dry stone well with a pylon gate stands in the
water; a monumental staircase goes DOWN through it, under the sea, into a vast
underground desert: rolling sand dunes in a rock cave, and a half-buried
hypostyle temple whose giant painted columns are covered in alien glyphs
(reference: the user's two "torch in a buried Egyptian hall" images).

Reuses generate_castle_hall.py as a module (materials table, mesh builder,
primitives, export). Everything is authored in GODOT WORLD coordinates through
G()/gbox()/gext() (Blender = (x, -z, y)), so the numbers below are the ones
the Godot scene uses (scenes/regions/discrete/Discrete.tscn: root at origin).

Layout (Godot world, metres):
  sea          surface y 33.08, bed top 33.0 / bottom 32.0 (Algebra.tscn >
               Analysis/BlackWater); the sea's water + bed are cut over the
               platform by water_holes.gd (hole = platform footprint)
  platform     x +-16, z 174..200, top y 33.45 (dry rim 37 cm over the water),
               3 low steps up from the sea at z 171.6; pylon gate z 177..183
               (two battered towers x +-7.2..16, 17 m, lintel over the gate)
  staircase    12 m wide (x +-6.4, parapets inside), rise 0.2 / tread 0.4,
               from z 186 y 33.45: 45 + 45 + 45 + 20 risers, 4.4 m landings,
               down to the plaza (z 259.6, y 2.45). z 186..200 open well,
               z 200..214 roofed shaft under the sea bed, then into the cave
               on a solid masonry embankment with parapets
  cave         x +-88, z 214..470, rock ceiling y <= 31.6 (stays under the
               sea bed), sand dunes y ~0..9 (walkable heightfield)
  temple       ruined front pylon z 276..284 (gate x +-11), hypostyle hall:
               8 x 12 columns (nave x +-9: r 2.7, 21.5 m shaft, open papyrus
               capital; aisles x +-23/37/51: r 2.2, 16.5 m, bud capital), rows
               z 292 + 13k, buried floor y -1; architraves, side walls x +-62,
               back wall z 444 with a glowing sanctum door; one column leaning
               on its neighbour, one lying in the sand, a fallen capital, rubble

Materials (Godot material_swap.gd -> shaders/alien_glyphs.gdshader modes,
sand_dunes / cave_rock / temple_stone): "GlyphColumn" (UV.x = glyph cells
around, UV.y = metres up, UV2.x = shaft height), "LotusCapital" (UV.x = ribs,
UV.y = 0..1 up the capital), "GlyphWall" / "GlyphWallSea" / "GlyphWallText"
(world-mapped), "DuneStone", "Sand", "CaveRock"; "CrackGlow", "SanctumGlow",
"Gold", "Bronze", "TorchWood", "DuneEmbers" ship as glTF PBR.

Collision ("-colonly" -> Godot StaticBody3D trimesh): flights are smooth ramps
along the nosings (player.gd stair clips; the stairs glb goes in group
"stairs"), sand = 3 m heightfield facing UP (trimesh is one-sided), cave walls
= boxes 7 m inside the rock, columns / walls / blocks = boxes or prisms.

Outputs (godot/assets/models/discrete/):
  discrete_gate.glb      ABOVE the water (the sea mirror reflects it): platform
                         slab, steps, parapets, pylon gate + collision
  discrete_stairs.glb    UNDER the water (hidden from the mirror): staircase,
                         landings, shaft walls + roof, parapets + collision
  discrete_cave.glb      rock walls, ceiling (+ glowing cracks), sand + collision
  discrete_temple.glb    hypostyle temple, obelisks, plaza, rubble + collision
  dune_torch.glb         standing wooden torch (Godot adds FireOrange.tscn at
                         TORCH_FLAME_BASE)
  dune_brazier.glb       bronze tripod fire bowl (fire at BRAZIER_FLAME_BASE)

Run with:
  blender --background --python blender/scripts/generate_discrete_temple.py
Optional check renders (ceiling hidden, flat PBR colours, not exported):
  ... generate_discrete_temple.py -- --preview C:/abs/path/preview.png
"""
import bpy
import math
import os
import random
import sys
from mathutils import Matrix, Vector, noise

sys.dont_write_bytecode = True   # importing the castle script must not leave a __pycache__ behind
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_castle_hall as C  # noqa: E402  (only defines things: its builds are __main__-guarded)
from generate_castle_hall import solid, tbox, lathe, export  # noqa: E402

# export() reads C.OUT_DIR at call time: this region gets its own folder
C.OUT_DIR = os.path.normpath(os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "assets", "models", "discrete"))
os.makedirs(C.OUT_DIR, exist_ok=True)


# ============================================================================
# MATERIALS (added to the castle's shared table, assigned by name)
# ============================================================================
def add_mat(name, col, rough, metal=0.0, emit=None, strength=0.0):
    m = bpy.data.materials.new(name)
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = col
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if emit is not None:
        p.inputs["Emission Color"].default_value = emit
        p.inputs["Emission Strength"].default_value = strength
    C.MATS[name] = m


add_mat("DuneStone", (0.62, 0.47, 0.32, 1.0), 0.90)
add_mat("GlyphColumn", (0.80, 0.73, 0.60, 1.0), 0.85)
add_mat("LotusCapital", (0.30, 0.48, 0.58, 1.0), 0.70)
add_mat("GlyphWall", (0.76, 0.68, 0.55, 1.0), 0.85)
add_mat("GlyphWallSea", (0.74, 0.66, 0.54, 1.0), 0.85)
add_mat("GlyphWallText", (0.72, 0.64, 0.52, 1.0), 0.85)
add_mat("Sand", (0.70, 0.45, 0.25, 1.0), 0.95)
add_mat("CaveRock", (0.20, 0.13, 0.09, 1.0), 0.95)
add_mat("CrackGlow", (1.0, 0.85, 0.6, 1.0), 0.5, 0.0, (1.0, 0.78, 0.5, 1.0), 6.0)
add_mat("SanctumGlow", (1.0, 0.6, 0.25, 1.0), 0.5, 0.0, (1.0, 0.55, 0.2, 1.0), 4.0)
add_mat("TorchWood", (0.16, 0.09, 0.05, 1.0), 0.80)
add_mat("Bronze", (0.75, 0.45, 0.22, 1.0), 0.35, 0.85)
add_mat("DuneEmbers", (0.08, 0.03, 0.01, 1.0), 0.90, 0.0, (1.0, 0.35, 0.08, 1.0), 1.2)


# ============================================================================
# LAYOUT (Godot world coordinates)
# ============================================================================
RISE, TREAD = 0.2, 0.4
WATER_BED = 33.0
PT = 33.45                       # platform top
PX0, PZ0, PZ1 = 16.0, 174.0, 200.0
SW = 6.4                         # stair half width (parapets / shaft walls start here)
PAR_T, PAR_H, PAR_COL = 0.45, 1.0, 1.7
STAIR_Z0 = 186.0                 # top edge of the first flight
PYL_Z0, PYL_Z1, PYL_IN = 177.0, 183.0, 1.4   # sea pylon depth + batter
SHAFT_Z1 = 214.0                 # shaft ends = cave near wall
ROOF_Y0, ROOF_Y1 = 30.6, 32.0    # shaft roof (top = sea bed bottom)
GATE_Y0 = 32.9                   # the above-water glb starts 18 cm under the surface
STAIR_BASE = -4.0                # the staircase is solid down to here
LAND_L = 4.4

TF = -1.0                        # buried temple floor (column bases)
CELL = 0.95                      # glyph cell size (m), = alien_glyphs.gdshader `cell`
CX, CZ0, CZ1 = 88.0, SHAFT_Z1, 470.0
CEIL = 31.6                      # highest cave ceiling (sea bed bottom is 32.0)

ROW_Z = [292.0 + 13.0 * k for k in range(12)]
COL_X = [-51.0, -37.0, -23.0, -9.0, 9.0, 23.0, 37.0, 51.0]
R_NAVE, R_SIDE = 2.7, 2.2
H_NAVE, H_SIDE = 21.5, 16.5
CAP_OPEN_H, CAP_BUD_H = 4.15, 2.85
H_ARCH_NAVE, H_ARCH_SIDE = 2.0, 1.8
LEANING = (-23.0, 3)             # (x, row) leaning onto its nave neighbour
LYING = (37.0, 7)                # lying half-buried in the sand
BROKEN_NAVE = (9.0, 9)           # snapped; its capital lies next to it
WALL_X0, WALL_X1 = 62.0, 65.0    # temple side walls
BACK_Z0, BACK_Z1 = 444.0, 448.0  # temple back wall (sanctum door x +-5)
PYLON_Z0, PYLON_Z1 = 276.0, 284.0
TORCH_FLAME_BASE = 2.45          # keep in sync with Discrete.tscn
BRAZIER_FLAME_BASE = 1.35


def make_flights():
    """[(z_top, y_top, n)], [(z0, z1, y)], plaza (z, y): descending toward +z."""
    fl, la = [], []
    z, y = STAIR_Z0, PT
    for i, n in enumerate((45, 45, 45, 20)):
        fl.append((z, y, n))
        z += (n - 1) * TREAD
        y = round(y - n * RISE, 4)
        if i < 3:
            la.append((z, z + LAND_L, y))
            z += LAND_L
    return fl, la, z, y


FLIGHTS, LANDINGS, PLAZA_Z, PLAZA_Y = make_flights()
assert abs(PLAZA_Y - 2.45) < 1e-6, PLAZA_Y


def stair_y(z):
    """Height of the nosing line (= collision ramp / landing) at z."""
    if z <= STAIR_Z0:
        return PT
    for (zt, yt, n), nxt in zip(FLIGHTS, LANDINGS + [None]):
        ze = zt + n * TREAD
        if z <= ze:
            return yt - (z - zt) / TREAD * RISE
        if nxt is not None and z <= nxt[1]:
            return nxt[2]
    return PLAZA_Y


# ============================================================================
# GODOT-FRAME HELPERS + mesh helpers the castle module doesn't have
# ============================================================================
def G(x, y, z):
    return Vector((x, -z, y))


def gbox(x0, x1, y0, y1, z0, z1, mat):
    C.box_b(x0, x1, -z1, -z0, y0, y1, mat)


def gext(x0, x1, zy, mat):
    """Polygon given in the Godot (z, y) plane, extruded from x0 to x1."""
    solid([(x0, -z, y) for z, y in zy], [(x1, -z, y) for z, y in zy], mat)


def gframe(x, y, z, yaw=0.0, tilt=0.0):
    """Frame at a Godot point: local +Z (Blender) = up, tilted by `tilt` toward
    the Godot direction `yaw` (0 = +X, pi/2 = +Z)."""
    return Matrix.Translation(G(x, y, z)) @ Matrix.Rotation(-yaw, 4, "Z") @ Matrix.Rotation(tilt, 4, "Y")


def battered(x0, x1, z0, z1, y0, y1, inset, mat):
    """Egyptian battered block (pylon tower, obelisk shaft): top inset on all sides."""
    lo = [(x0, -z0, y0), (x1, -z0, y0), (x1, -z1, y0), (x0, -z1, y0)]
    hi = [(x0 + inset, -z0 - inset, y1), (x1 - inset, -z0 - inset, y1),
          (x1 - inset, -z1 + inset, y1), (x0 + inset, -z1 + inset, y1)]
    solid(lo, hi, mat)


def pyramid(cx, cz, y0, y1, h, mat):
    bm = C.cur.bm
    base = [bm.verts.new(G(cx + dx * h, y0, cz + dz * h)) for dx, dz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    apex = bm.verts.new(G(cx, y1, cz))
    C._faces([bm.faces.new(base[::-1])] + [bm.faces.new((base[i], base[(i + 1) % 4], apex)) for i in range(4)],
             mat)


def prism(M, r, z0, z1, n=8, mat=None):
    """n-gon prism along local Z of frame M (collision for round things)."""
    ring = [(r * math.cos(2 * math.pi * k / n), r * math.sin(2 * math.pi * k / n)) for k in range(n)]
    solid([M @ Vector((x, y, z0)) for x, y in ring], [M @ Vector((x, y, z1)) for x, y in ring], mat)


def face_toward(verts, d, mat, smooth=False):
    """New face whose normal points along d (open surfaces: cave, sand),
    for objects built with build_raw (no normal recalculation)."""
    f = C.cur.bm.faces.new(verts)
    f.normal_update()
    if f.normal.dot(d) < 0:
        f.normal_flip()
    C._faces([f], mat, smooth)
    return f


def build_raw(obj_name, fn):
    """Like C.build but keeps the winding as authored: one-sided surfaces
    (cave seen from inside, sand / its trimesh collision facing up)."""
    C.begin()
    fn()
    bm = C.cur.bm
    mesh = bpy.data.meshes.new(obj_name + "_mesh")
    bm.to_mesh(mesh)
    bm.free()
    for s in C.cur.slots:
        mesh.materials.append(C.MATS[s])
    obj = bpy.data.objects.new(obj_name, mesh)
    bpy.context.collection.objects.link(obj)
    print(f"  {obj_name}: {len(mesh.vertices)} verts, {len(mesh.polygons)} polys, {len(C.cur.slots)} materials")
    return obj


def uv_layers():
    uv = C.cur.bm.loops.layers.uv
    return (uv.get("UVMap") or uv.new("UVMap"), uv.get("UV2") or uv.new("UV2"))


def rev(M, prof, segs, mat, ucells, vfun, uv2x=0.0, ribs=0, rib_amp=0.0, jag=None, cap_top=True, cap_bot=True):
    """Surface of revolution (radius, z) around local Z of frame M, WITH UVs:
    UV.x = k / segs * ucells (integer -> glyph cells tile across the seam),
    UV.y = vfun(z), UV2 = (uv2x, 0). `ribs`: scalloped radius (papyrus ribs);
    `jag(theta)`: offsets the LAST ring's height (snapped column top)."""
    bm = C.cur.bm
    l1, l2 = uv_layers()
    mi = C.cur.slot(mat)
    rings = []
    for idx, (r, z) in enumerate(prof):
        ring = []
        for k in range(segs):
            th = 2 * math.pi * k / segs
            rr = r * (1.0 + rib_amp * (abs(math.sin(ribs * th / 2)) - 0.64)) if ribs else r
            zz = z + (jag(th) if jag and idx == len(prof) - 1 else 0.0)
            ring.append(bm.verts.new(M @ Vector((rr * math.cos(th), rr * math.sin(th), zz))))
        rings.append((ring, z))
    for (a, za), (b, zb) in zip(rings, rings[1:]):
        for k in range(segs):
            k1 = (k + 1) % segs
            f = bm.faces.new((a[k], a[k1], b[k1], b[k]))
            f.material_index = mi
            f.smooth = True
            u0, u1 = k / segs * ucells, (k + 1) / segs * ucells
            for loop, u, v in zip(f.loops, (u0, u1, u1, u0), (vfun(za), vfun(za), vfun(zb), vfun(zb))):
                loop[l1].uv = (u, v)
                loop[l2].uv = (uv2x, 0.0)
    caps = []
    if cap_bot:
        caps.append(bm.faces.new(rings[0][0][::-1]))
    if cap_top:
        caps.append(bm.faces.new(rings[-1][0]))
    for f in caps:
        f.material_index = mi
        for loop in f.loops:
            loop[l1].uv = (0.0, vfun(prof[-1][1]))
            loop[l2].uv = (uv2x, 0.0)


def smoothstep(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


# ============================================================================
# COLUMNS (papyrus columns: foot bulb, gentle taper, open or bud capital)
# ============================================================================
def column(M, r, shaft_h, kind, broken=None, rng=None):
    """Painted papyrus column in frame M (origin = base centre on the buried
    floor, local +Z = axis). Returns the height of its top (abacus top)."""
    cells = max(8, round(2 * math.pi * r / CELL))
    segs = 40 if r > 2.4 else 32
    rev(M, [(r * 1.16, 0.0), (r * 1.2, 0.35), (r * 1.14, 0.7)], segs, "DuneStone", cells, lambda z: z,
        cap_top=False)
    top = shaft_h if broken is None else broken
    zs = [0.7, 1.3, 2.2]
    z = 3.0
    while z < top - 0.5:
        zs.append(z)
        z += 3.0
    zs.append(top)

    def rad(z):
        return r * (0.84 + 0.16 * smoothstep(0.7, 2.4, z)) * (1.0 - 0.08 * z / shaft_h)

    jag = None
    if broken is not None:
        ph = rng.uniform(0, 6.28)
        jag = lambda th: 0.35 * math.sin(3 * th + ph) + 0.15 * math.sin(7 * th + 2 * ph)  # noqa: E731
    rev(M, [(rad(z), z) for z in zs], segs, "GlyphColumn", cells, lambda z: z, uv2x=shaft_h, jag=jag,
        cap_bot=False)
    if broken is not None:
        return top
    return capital(M, rad(shaft_h), shaft_h, kind)


def capital(M, rt, zt, kind):
    if kind == "open":
        # open papyrus umbel: flares to ~1.9x the shaft (the blue-ribbed capital of the reference)
        h = CAP_OPEN_H
        prof = [(rt, zt), (rt * 1.05, zt + 0.5), (rt * 1.22, zt + 1.4), (rt * 1.5, zt + 2.4),
                (rt * 1.78, zt + 3.3), (rt * 1.9, zt + 3.9), (rt * 1.86, zt + h)]
        rev(M, prof, 48, "LotusCapital", 20, lambda z: (z - zt) / h, ribs=20, rib_amp=0.05, cap_bot=False)
        a = rt * 0.9
        tbox(M, -a, a, -a, a, zt + h - 0.15, zt + h + 0.85, "DuneStone")
        return zt + h + 0.85
    # closed bud: swells then closes
    h = CAP_BUD_H
    prof = [(rt, zt), (rt * 1.12, zt + 0.6), (rt * 1.2, zt + 1.4), (rt * 1.1, zt + 2.1),
            (rt * 0.85, zt + 2.6), (rt * 0.75, zt + h)]
    rev(M, prof, 40, "LotusCapital", 14, lambda z: (z - zt) / h, ribs=14, rib_amp=0.07, cap_bot=False)
    a = rt * 0.85
    tbox(M, -a, a, -a, a, zt + h - 0.1, zt + h + 0.7, "DuneStone")
    return zt + h + 0.7


# ============================================================================
# SAND HEIGHT (shared by the dune mesh, its collision and prop placement)
# ============================================================================
MOUNDS = []   # (x, z, height, sigma): sand drifted against columns, filled by temple_layout()


def sand_h(x, z):
    n1 = noise.noise(Vector((x / 55.0, z / 55.0, 0.37)))
    n2 = noise.noise(Vector((x / 21.0, z / 21.0, 4.1)))
    u = x * 0.78 + z * 0.62                                      # dune crests run diagonally
    h = 2.6 + 1.7 * math.sin(u / 15.0 + 2.2 * n1) + 1.1 * n2 + 0.9 * n1
    for mx, mz, mh, ms in MOUNDS:
        d2 = (x - mx) ** 2 + (z - mz) ** 2
        if d2 < 9.0 * ms * ms:
            h += mh * math.exp(-d2 / (2.0 * ms * ms))
    # drifts against the cave walls: a long rise, then too steep to climb
    edge = min(CX - abs(x), z - CZ0, CZ1 - z)
    h += 7.0 * (1.0 - smoothstep(0.0, 14.0, edge)) + 6.0 * (1.0 - smoothstep(0.0, 5.0, edge))
    # stair-foot plaza: sand just under its paving
    d = math.hypot(max(abs(x) - 11.0, 0.0), max(abs(z - (PLAZA_Z + 4.0)) - 4.5, 0.0))
    if z < PLAZA_Z + 8.5 and abs(x) < 11.0:
        d = 0.0
    w = smoothstep(0.0, 10.0, d)
    h = (PLAZA_Y - 0.15) * (1.0 - w) + h * w
    return max(h, -0.6)


# ============================================================================
# 1. ENTRANCE: platform in the sea, pylon gate, well, shaft, staircase
# ============================================================================
def flight_solid(zt, yt, n):
    pts = [(zt, yt)]
    for i in range(n):
        zi = zt + i * TREAD
        if i > 0:
            pts.append((zi, yt - i * RISE))
        pts.append((zi, yt - (i + 1) * RISE))
    zl = zt + (n - 1) * TREAD
    pts += [(zl, STAIR_BASE), (zt, STAIR_BASE)]
    gext(-SW, SW, pts, "DuneStone")


def nosing_zs(z0, z1):
    """Break points of the nosing line between z0 and z1 (flight ends, landings)."""
    zs = {z0, z1} | {p for zt, yt, n in FLIGHTS for p in (zt, zt + n * TREAD)} | \
         {p for a, b, y in LANDINGS for p in (a, b)}
    return sorted(z for z in zs if z0 <= z <= z1)


def nosing_poly(z0, z1, off_top, off_bot):
    """(z, y) band following the stair's nosing line from z0 to z1 (parapets)."""
    zs = nosing_zs(z0, z1)
    return [(z, stair_y(z) + off_top) for z in zs] + [(z, stair_y(z) + off_bot) for z in reversed(zs)]


def shaft_wall_poly():
    """Shaft side wall: from under the stairs up to the gate slab (z 186..214;
    over the roof it stays under the water, so it never shows)."""
    zs = nosing_zs(STAIR_Z0, SHAFT_Z1)
    return [(STAIR_Z0, GATE_Y0), (SHAFT_Z1, GATE_Y0)] + [(z, stair_y(z) - 1.2) for z in reversed(zs)]


def cladding_poly():
    """Glyph cladding on the embankment's sides in the cave, down to its base."""
    zs = nosing_zs(SHAFT_Z1, PLAZA_Z)
    return [(z, stair_y(z) - 0.25) for z in zs] + [(PLAZA_Z, STAIR_BASE), (SHAFT_Z1, STAIR_BASE)]


def build_gate():
    """Above the water (reflected by the sea's mirror): platform slab, steps,
    parapets, pylon gate. Its slab starts just under the surface (GATE_Y0)."""
    gbox(-PX0, PX0, GATE_Y0, PT, PZ0, STAIR_Z0, "DuneStone")
    for s in (-1, 1):
        gbox(s * SW, s * PX0, GATE_Y0, PT, STAIR_Z0, PZ1, "DuneStone")
    # three low steps up out of the sea
    for z0, y in ((PZ0 - 2.4, WATER_BED + 0.15), (PZ0 - 1.6, WATER_BED + 0.30), (PZ0 - 0.8, PT - 0.001)):
        gbox(-8.0, 8.0, GATE_Y0, y, z0, PZ0, "DuneStone")
    # parapets round the well + its far end
    for s in (-1, 1):
        gbox(s * SW, s * (SW + PAR_T), PT, PT + 1.1, STAIR_Z0, PZ1, "DuneStone")
    gbox(-SW - PAR_T, SW + PAR_T, GATE_Y0, PT + 1.1, PZ1 - 0.4, PZ1, "DuneStone")
    # pylon gate (glyph walls, landmark seen from the sea)
    for s in (-1, 1):
        x0, x1 = sorted((s * 7.2, s * PX0))
        battered(x0, x1, PYL_Z0, PYL_Z1, PT, PT + 17.0, PYL_IN, "GlyphWallSea")
        xa, xb = sorted((s * 8.2, s * (PX0 - 1.0)))
        gbox(xa, xb, PT + 17.0, PT + 17.8, PYL_Z0 + 1.0, PYL_Z1 - 1.0, "DuneStone")   # cornice
    gbox(-8.8, 8.8, PT + 12.5, PT + 15.0, PYL_Z0 + 1.3, PYL_Z1 - 1.3, "GlyphWallSea")  # lintel
    gbox(-9.0, 9.0, PT + 15.0, PT + 15.7, PYL_Z0 + 1.0, PYL_Z1 - 1.0, "DuneStone")


def build_stairs():
    """Under the water (hidden from the sea's mirror): the staircase (solid
    to STAIR_BASE), landings, shaft walls + roof, the well's far wall, and
    in the cave the parapets + glyph cladding of the embankment."""
    for f in FLIGHTS:
        flight_solid(*f)
    for z0, z1, y in LANDINGS:
        gbox(-SW, SW, STAIR_BASE, y, z0, z1, "DuneStone")
    for s in (-1, 1):
        x0, x1 = sorted((s * SW, s * (SW + 1.0)))
        gext(x0, x1, shaft_wall_poly(), "GlyphWallText")
    gbox(-SW - 1.0, SW + 1.0, ROOF_Y0, ROOF_Y1, PZ1, SHAFT_Z1, "DuneStone")
    gbox(-SW - PAR_T, SW + PAR_T, ROOF_Y0, GATE_Y0, PZ1 - 0.4, PZ1, "DuneStone")   # well's far wall
    for s in (-1, 1):
        x0, x1 = sorted((s * (SW - PAR_T), s * SW))
        gext(x0, x1, nosing_poly(SHAFT_Z1, PLAZA_Z, PAR_H, -0.6), "DuneStone")
        x0, x1 = sorted((s * SW, s * (SW + 0.1)))
        gext(x0, x1, cladding_poly(), "GlyphWallText")


def build_gate_collision():
    gbox(-PX0, PX0, 31.0, PT, PZ0, STAIR_Z0, None)
    for s in (-1, 1):
        gbox(s * SW, s * PX0, 31.0, PT, STAIR_Z0, PZ1, None)
        gbox(s * SW, s * (SW + PAR_T), PT, PT + PAR_COL, STAIR_Z0, PZ1, None)
    gbox(-SW - PAR_T, SW + PAR_T, PT - 0.6, PT + PAR_COL, PZ1 - 0.4, PZ1, None)
    # entry ramp out of the water (flush with the bed and the platform)
    gext(-8.0, 8.0, [(PZ0 - 2.8, WATER_BED), (PZ0, PT), (PZ0, PT - 0.6), (PZ0 - 2.8, WATER_BED - 0.6)], None)
    for s in (-1, 1):
        x0, x1 = sorted((s * 7.2, s * PX0))
        battered(x0, x1, PYL_Z0, PYL_Z1, PT, PT + 17.0, PYL_IN, None)


def build_stairs_collision():
    # flights: ramps along the nosings, flush with the landings
    for zt, yt, n in FLIGHTS:
        a, b = zt, zt + n * TREAD
        gext(-SW, SW, [(a, yt), (b, yt - n * RISE), (b, yt - n * RISE - 0.6), (a, yt - 0.6)], None)
    for z0, z1, y in LANDINGS:
        gbox(-SW, SW, y - 0.6, y, z0, z1, None)
    for s in (-1, 1):
        x0, x1 = sorted((s * SW, s * (SW + 1.0)))
        gext(x0, x1, shaft_wall_poly(), None)
        x0, x1 = sorted((s * (SW - PAR_T), s * SW))
        gext(x0, x1, nosing_poly(SHAFT_Z1, PLAZA_Z, PAR_COL, -0.6), None)


# ============================================================================
# 2. CAVE: rock walls + ceiling (one-sided, seen from inside), sand dunes
# ============================================================================
CORNER_R = 30.0
WALL_ROWS = [-6.0, -2.0, 3.0, 8.0, 14.0, 20.0, 25.0, 29.0, 32.0]


def wall_path(step=4.0):
    """Rounded-rectangle wall line (Godot x, z) from the right of the shaft,
    round the far end, back to its left: [(p, inward normal)]."""
    R = CORNER_R
    pts = []

    def line(a, b):
        n = max(1, int(math.dist(a, b) / step))
        for i in range(n):
            t = i / n
            pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))

    def arc(c, a0, a1):
        n = max(2, int(abs(a1 - a0) * R / step))
        for i in range(n):
            a = a0 + (a1 - a0) * i / n
            pts.append((c[0] + R * math.cos(a), c[1] + R * math.sin(a)))

    line((SW + 1.0, CZ0), (CX - R, CZ0))
    arc((CX - R, CZ0 + R), -math.pi / 2, 0.0)
    line((CX, CZ0 + R), (CX, CZ1 - R))
    arc((CX - R, CZ1 - R), 0.0, math.pi / 2)
    line((CX - R, CZ1), (-CX + R, CZ1))
    arc((-CX + R, CZ1 - R), math.pi / 2, math.pi)
    line((-CX, CZ1 - R), (-CX, CZ0 + R))
    arc((-CX + R, CZ0 + R), math.pi, 1.5 * math.pi)
    line((-CX + R, CZ0), (-SW - 1.0, CZ0))
    pts.append((-SW - 1.0, CZ0))
    out = []
    for i, p in enumerate(pts):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, len(pts) - 1)]
        t = Vector((b[0] - a[0], b[1] - a[1])).normalized()
        out.append((p, (-t.y, t.x)))        # left of the walking direction = inside
    return out


def build_cave_walls():
    path = wall_path()
    bm = C.cur.bm
    grid = []
    L = len(path)
    for i, ((x, z), (nx, nz)) in enumerate(path):
        taper = smoothstep(0.0, 6.0, min(i, L - 1 - i))     # meet the shaft walls cleanly
        col = []
        for y in WALL_ROWS:
            n = noise.noise(Vector((x / 9.0, y / 7.0, z / 9.0)))
            bulge = 3.0 * math.sin(math.pi * (y + 6.0) / 38.0)
            d = taper * (1.5 + 2.0 * (n * 0.5 + 0.5) + bulge * (0.6 + 0.4 * n))
            col.append(bm.verts.new(G(x + nx * d, y, z + nz * d)))
        grid.append((col, (nx, nz)))
    for (a, n0), (b, _) in zip(grid, grid[1:]):
        inward = G(n0[0], 0.0, n0[1])
        for j in range(len(WALL_ROWS) - 1):
            face_toward((a[j], b[j], b[j + 1], a[j + 1]), inward, "CaveRock", smooth=True)


CEIL_STEP = 1.0


def in_temple(x, z):
    return abs(x) < WALL_X1 + 4.0 and PYLON_Z0 - 6.0 < z < BACK_Z1 + 12.0


def ceil_h(x, z):
    n = noise.noise(Vector((x / 25.0, z / 25.0, 7.7)))
    n2 = noise.noise(Vector((x / 9.0, z / 9.0, 2.2)))
    # Fractured beds follow a common strike. Keep clearance over the beams
    # and blend to deeper rock outside the nave instead of a vertical step.
    seam = noise.noise(Vector(((x + 0.32 * z) / 5.5, z / 14.0, 4.7)))
    bed = smoothstep(-0.15, 0.1, n2 + 0.28 * seam)
    outside = smoothstep(0.0, 13.0, max(abs(x) - WALL_X1 - 4.0,
                                      PYLON_Z0 - 6.0 - z, z - BACK_Z1 - 12.0))
    if z < PLAZA_Z + 10.0:
        outside *= smoothstep(14.0, 26.0, abs(x))
    dip = 1.05 + 0.72 * n + 0.76 * bed + 0.48 * seam + 0.32 * n2
    dip += outside * (1.7 + 1.25 * n + 1.9 * bed + 0.75 * seam)
    # Erosion undercuts successive beds along the same fault direction.
    # Keep the high nave clear and soften ledges under the emissive strips.
    fault = noise.noise(Vector(((x + z * 0.32) / 3.2, z / 8.0, 7.3)))
    ledge = smoothstep(-0.09, 0.08, fault + seam * 0.48)
    margin = smoothstep(13, 23, abs(x)) * smoothstep(230, 254, z)
    distance2 = min((x - a)**2 + (z - b)**2 for a, b in CRACKS)
    detail = smoothstep(4, 75, distance2)
    dip += detail * (0.42 + 1.85 * margin) * (ledge + 0.34 * fault)
    return CEIL - min(3.2 + 5.4 * margin, max(dip, 0.3))

def ceil_grid():
    xs = [-CX - 8.0 + CEIL_STEP * i for i in range(int((2 * CX + 16.0) / CEIL_STEP) + 1)]
    zs = [CZ0 - 2.0 + CEIL_STEP * j for j in range(int((CZ1 - CZ0 + 10.0) / CEIL_STEP) + 1)]
    return xs, zs


def build_cave_ceiling():
    rng = random.Random(21)
    bm = C.cur.bm
    xs, zs = ceil_grid()
    V = {}
    for i, x in enumerate(xs):
        for j, z in enumerate(zs):
            y = ceil_h(x, z)
            V[i, j] = bm.verts.new(G(x, y, z))
    down = Vector((0.0, 0.0, -1.0))
    for i in range(len(xs) - 1):
        for j in range(len(zs) - 1):
            face_toward((V[i, j], V[i + 1, j], V[i + 1, j + 1], V[i, j + 1]), down, "CaveRock", smooth=True)
    # glowing cracks where the light shafts come down (Godot puts the beams + spots there)
    for cx, cz in CRACKS:
        # Share both edges at each joint. Taper the ends into the rock and
        # run each fissure through its existing shaft centre.
        angle = rng.uniform(-0.8, 0.8)
        along = Vector((math.cos(angle), math.sin(angle)))
        across = Vector((-along.y, along.x))
        half = rng.randint(12, 21)
        last = None
        for k in range(-half, half + 1):
            t = k / half
            bend = 0.46 * math.sin(5 * t) + 0.18 * math.sin(13 * t)
            p = Vector((cx, cz)) + along * (k * 0.35) + across * (bend + rng.uniform(-0.09, 0.09))
            width = 0.008 + (1 - abs(t)) ** 0.65 * rng.uniform(0.045, 0.24)
            pair = [bm.verts.new(G(q.x, ceil_surface(q.x, q.y) - 0.14, q.y))
                    for q in (p + across * width, p - across * width)]
            if last:
                face_toward((last[0], pair[0], pair[1], last[1]), down, "CrackGlow")
            last = pair

def ceil_surface(x, z):
    """Bilinear height of the ceiling mesh (the cracks hang just under it)."""
    xs, zs = ceil_grid()
    i = min(max(int((x - xs[0]) / CEIL_STEP), 0), len(xs) - 2)
    j = min(max(int((z - zs[0]) / CEIL_STEP), 0), len(zs) - 2)
    fx, fz = (x - xs[i]) / CEIL_STEP, (z - zs[j]) / CEIL_STEP
    h00, h10 = ceil_h(xs[i], zs[j]), ceil_h(xs[i + 1], zs[j])
    h01, h11 = ceil_h(xs[i], zs[j + 1]), ceil_h(xs[i + 1], zs[j + 1])
    return (h00 * (1 - fx) + h10 * fx) * (1 - fz) + (h01 * (1 - fx) + h11 * fx) * fz


# crack / light-shaft positions (x, z): over aisles and the front dunes, not
# over columns; keep in sync with Discrete.tscn > Shafts
CRACKS = [(-30.0, 311.5), (16.0, 350.5), (44.0, 389.5), (-16.0, 415.5), (-50.0, 258.0)]


def sand_grid(step, collision):
    bm = C.cur.bm
    x0, x1 = -CX - 2.0, CX + 2.0
    z0, z1 = CZ0 - 2.0, CZ1 + 2.0
    nx, nz = int((x1 - x0) / step) + 1, int((z1 - z0) / step) + 1
    V = {}
    for i in range(nx):
        x = x0 + i * step
        for j in range(nz):
            z = z1 - j * step                     # Blender y = -z increasing with j
            V[i, j] = bm.verts.new(G(x, sand_h(x, z), z))
    up = Vector((0.0, 0.0, 1.0))
    for i in range(nx - 1):
        for j in range(nz - 1):
            face_toward((V[i, j], V[i + 1, j], V[i + 1, j + 1], V[i, j + 1]), up,
                        None if collision else "Sand", smooth=True)


def build_cave_wall_collision():
    inset, t = 7.0, 12.0
    gbox(CX - inset, CX - inset + t, -8.0, 40.0, CZ0, CZ1, None)
    gbox(-CX + inset - t, -CX + inset, -8.0, 40.0, CZ0, CZ1, None)
    gbox(-CX, CX, -8.0, 40.0, CZ1 - inset, CZ1 - inset + t, None)
    for s in (-1, 1):
        x0, x1 = sorted((s * SW, s * CX))
        gbox(x0, x1, -8.0, 40.0, CZ0 - t + inset, CZ0 + inset, None)
    # corners: chamfer boxes along the rounded rock
    for sx, sz, cz in ((1, 1, CZ0), (-1, 1, CZ0), (1, -1, CZ1), (-1, -1, CZ1)):
        c = Vector((sx * (CX - CORNER_R), cz + sz * CORNER_R))
        dirv = Vector((sx, -sz)).normalized()
        p = c + dirv * (CORNER_R - inset)
        yaw = math.atan2(dirv.y, dirv.x)
        M = Matrix.Translation(G(p.x, 0.0, p.y)) @ Matrix.Rotation(-yaw, 4, "Z")
        tbox(M, 0.0, t, -12.0, 12.0, -8.0, 40.0, None)


# ============================================================================
# 3. TEMPLE
# ============================================================================
def temple_layout():
    """Deterministic list of columns + the sand mounds they gather."""
    rng = random.Random(7)
    cols = []
    for k, z in enumerate(ROW_Z):
        for x in COL_X:
            nave = abs(x) < 10.0
            c = {"x": x, "z": z, "k": k, "r": R_NAVE if nave else R_SIDE, "h": H_NAVE if nave else H_SIDE,
                 "kind": "open" if nave else "bud", "broken": None, "fall": None}
            if (x, k) == BROKEN_NAVE:
                c["broken"] = 9.5
            elif not nave and rng.random() < 0.12:
                c["broken"] = rng.uniform(3.5, 11.0)
            if (x, k) == LEANING:
                # toward +x; snapped at 14 m so its broken top rests on the x = -9 nave column
                c["fall"] = (0.0, math.radians(50.0), TF)
                c["broken"] = 14.0
            elif (x, k) == LYING:
                c["fall"] = (math.atan2(6.5, 14.0), math.radians(88.0), None)
            cols.append(c)
            if c["fall"] is None and rng.random() < 0.35:
                MOUNDS.append((x + rng.uniform(1.5, 3.0), z + rng.uniform(-2.0, 2.0),
                               rng.uniform(1.5, 3.2), rng.uniform(3.0, 5.0)))
    # mounds against the walls / pylon (drifted sand, uneven ground)
    for _ in range(14):
        s = rng.choice((-1, 1))
        MOUNDS.append((s * rng.uniform(56.0, 60.0), rng.uniform(290.0, 440.0), rng.uniform(2.0, 4.0),
                       rng.uniform(4.0, 7.0)))
    for x in (-30.0, -18.0, 22.0, 36.0):
        MOUNDS.append((x, PYLON_Z0 - 3.0, rng.uniform(2.5, 4.0), rng.uniform(4.0, 6.0)))
    for c in cols:
        if c["fall"] is not None and c["fall"][2] is None:
            # lying column: pivot just under the sand, so it rests half-buried
            c["fall"] = (c["fall"][0], c["fall"][1], sand_h(c["x"], c["z"]) - 1.3)
    return cols


COLS = temple_layout()
STANDING = {(c["x"], c["k"]): c for c in COLS if c["fall"] is None}


def top_of(c):
    if c["broken"] is not None:
        return None
    if c["kind"] == "open":
        return TF + c["h"] + CAP_OPEN_H + 0.85
    return TF + c["h"] + CAP_BUD_H + 0.7


def beams():
    """Architraves: (x0, x1, y0, y1, z0, z1) boxes, + the missing ones' midpoints."""
    rng = random.Random(9)
    out, missing = [], []
    for x in COL_X:
        seg = []
        for k in range(len(ROW_Z) - 1):
            a, b = STANDING.get((x, k)), STANDING.get((x, k + 1))
            ok = a is not None and b is not None and top_of(a) is not None and top_of(b) is not None
            present = ok and rng.random() > 0.2
            seg.append(present)
            if ok and not present:
                missing.append((x, (ROW_Z[k] + ROW_Z[k + 1]) / 2))
        for k, present in enumerate(seg):
            if not present:
                continue
            c = STANDING[(x, k)]
            h = c["r"] * 0.92 * (0.9 if c["kind"] == "open" else 0.85)
            y0 = top_of(c)
            hh = H_ARCH_NAVE if c["kind"] == "open" else H_ARCH_SIDE
            z0 = ROW_Z[k] - (h if k == 0 or not seg[k - 1] else 0.0)
            z1 = ROW_Z[k + 1] + (h if k + 1 >= len(seg) or not seg[k + 1] else 0.0)
            out.append((x - h, x + h, y0, y0 + hh, z0, z1))
    # cross beams: side aisles (lower level) and over the nave
    for k, z in enumerate(ROW_Z):
        for xa, xb in ((23.0, 37.0), (37.0, 51.0), (-37.0, -23.0), (-51.0, -37.0), (-9.0, 9.0)):
            a, b = STANDING.get((xa, k)), STANDING.get((xb, k))
            if a is None or b is None or top_of(a) is None or top_of(b) is None:
                continue
            if rng.random() < (0.4 if abs(xa) > 10 else 0.6):
                h = a["r"] * 0.8 * 0.85
                y0 = top_of(a)
                hh = H_ARCH_NAVE if a["kind"] == "open" else H_ARCH_SIDE
                out.append((xa, xb, y0 + 0.02, y0 + hh - 0.02, z - h, z + h))
    return out, missing


BEAMS, MISSING_BEAMS = beams()


def rubble():
    """Broken blocks half-sunk in the sand: (frame, sx, sy, sz, mat)."""
    rng = random.Random(11)
    out = []
    spots = [(x + rng.uniform(-3, 3), z + rng.uniform(-3, 3), True) for x, z in MISSING_BEAMS]
    while len(spots) < len(MISSING_BEAMS) + 34:
        if rng.random() < 0.75:
            spots.append((rng.uniform(-60.0, 60.0), rng.uniform(288.0, 442.0), False))
        else:   # out on the front dunes, between the plaza and the pylon
            spots.append((rng.uniform(-70.0, 70.0), rng.uniform(240.0, 274.0), False))
    for x, z, beam in spots:
        if abs(x) < 14.0 and z < PYLON_Z0:
            continue                                                  # keep the way in clear
        if any(math.hypot(x - c["x"], z - c["z"]) < c["r"] + 1.6 for c in COLS):
            continue
        if beam:
            sx, sy, sz = rng.uniform(7.0, 11.0), 2.0, 2.2
        else:
            sx, sy, sz = rng.uniform(1.0, 3.5), rng.uniform(0.6, 1.8), rng.uniform(0.8, 2.2)
        y = sand_h(x, z) - sy * 0.35
        M = (Matrix.Translation(G(x, y, z)) @ Matrix.Rotation(rng.uniform(0, math.pi), 4, "Z")
             @ Matrix.Rotation(rng.uniform(-0.2, 0.2), 4, "X"))
        out.append((M, sx, sy, sz, "GlyphWall" if beam or rng.random() < 0.3 else "DuneStone"))
    return out


RUBBLE = rubble()


def wall_segments():
    """Ruined side walls: (x0, x1, z0, z1, height) per side."""
    rng = random.Random(13)
    out = []
    for s in (-1, 1):
        z = PYLON_Z0 + 8.0
        while z < BACK_Z0:
            L = rng.uniform(9.0, 16.0)
            z1 = min(z + L, BACK_Z0)
            x0, x1 = sorted((s * WALL_X0, s * WALL_X1))
            out.append((x0, x1, z, z1, rng.uniform(6.0, 18.0)))
            z = z1 + (rng.uniform(3.0, 7.0) if rng.random() < 0.4 else 0.0)
    return out


WALLS = wall_segments()
OBELISK_X = 14.5
OBELISK_Z = PLAZA_Z + 4.0


def build_temple():
    rng = random.Random(17)
    # --- hypostyle columns
    for c in COLS:
        if c["fall"] is None:
            M = gframe(c["x"], TF, c["z"])
            column(M, c["r"], c["h"], c["kind"], c["broken"], rng)
        else:
            yaw, tilt, y0 = c["fall"]
            column(gframe(c["x"], y0, c["z"], yaw, tilt), c["r"], c["h"], c["kind"], c["broken"], rng)
    # the broken nave column's open capital, lying on its side in the sand
    bx, bk = BROKEN_NAVE
    cx, cz = bx + 6.5, ROW_Z[bk] + 5.0
    M = gframe(cx, sand_h(cx, cz) + 2.0, cz, math.radians(110.0), math.radians(78.0))
    capital(M @ Matrix.Translation((0.0, 0.0, -CAP_OPEN_H * 0.5)), R_NAVE * 0.92 * 0.99, 0.0, "open")
    # --- architraves
    for x0, x1, y0, y1, z0, z1 in BEAMS:
        gbox(x0, x1, y0, y1, z0, z1, "GlyphWall")
    # --- ruined front pylon (gate x +-11): battered towers, broken tops
    for s, h in ((-1, 15.0), (1, 11.0)):
        x0, x1 = sorted((s * 11.0, s * 46.0))
        battered(x0, x1, PYLON_Z0, PYLON_Z1, TF, TF + h, 1.0, "GlyphWall")
        for _ in range(4):
            bx0 = rng.uniform(min(x0, x1) + 3.0, max(x0, x1) - 9.0)
            gbox(bx0, bx0 + rng.uniform(3.0, 8.0), TF + h, TF + h + rng.uniform(0.8, 2.6),
                 PYLON_Z0 + 1.2, PYLON_Z1 - 1.2, "GlyphWall")
    # --- side walls, back wall + sanctum door
    for x0, x1, z0, z1, h in WALLS:
        gbox(x0, x1, TF, TF + h, z0, z1, "GlyphWall")
    for s in (-1, 1):
        x0, x1 = sorted((s * 5.0, s * WALL_X1))
        gbox(x0, x1, TF, 23.0, BACK_Z0, BACK_Z1, "GlyphWall")
        x0, x1 = sorted((s * 5.0, s * 6.5))
        gbox(x0, x1, TF, 12.0, BACK_Z1, 458.0, "GlyphWallText")           # sanctum corridor
    gbox(-5.0, 5.0, 12.0, 23.0, BACK_Z0, BACK_Z1, "GlyphWall")            # door lintel + wall
    gbox(-6.5, 6.5, 12.0, 13.2, BACK_Z1, 458.0, "DuneStone")              # corridor roof
    gbox(-6.5, 6.5, TF, 13.2, 458.0, 459.5, "DuneStone")                  # its end wall
    gbox(-4.5, 4.5, TF, 11.0, 457.75, 457.95, "SanctumGlow")              # the glowing far door
    # --- stair-foot plaza + obelisks
    gbox(-11.0, 11.0, 1.4, PLAZA_Y, PLAZA_Z, PLAZA_Z + 8.5, "DuneStone")
    for s in (-1, 1):
        x = s * OBELISK_X
        gbox(x - 1.9, x + 1.9, 0.8, 4.0, OBELISK_Z - 1.9, OBELISK_Z + 1.9, "DuneStone")
        battered(x - 1.1, x + 1.1, OBELISK_Z - 1.1, OBELISK_Z + 1.1, 4.0, 18.0, 0.4, "GlyphWallText")
        pyramid(x, OBELISK_Z, 18.0, 19.4, 0.7, "Gold")
    # --- rubble
    for M, sx, sy, sz, mat in RUBBLE:
        tbox(M, -sx / 2, sx / 2, -sz / 2, sz / 2, 0.0, sy, mat)


def build_temple_collision():
    for c in COLS:
        r = c["r"] * 0.95
        if c["fall"] is None:
            top = TF + min(c["broken"] or 10.0, 10.0)
            prism(gframe(c["x"], TF, c["z"]), r * 1.05, 0.0, top - TF, 8)
        else:
            yaw, tilt, y0 = c["fall"]
            prism(gframe(c["x"], y0, c["z"], yaw, tilt), r, 0.0, c["broken"] or c["h"] + CAP_BUD_H, 8)
    bx, bk = BROKEN_NAVE
    cx, cz = bx + 6.5, ROW_Z[bk] + 5.0
    M = gframe(cx, sand_h(cx, cz) + 2.0, cz, math.radians(110.0), math.radians(78.0))
    prism(M, R_NAVE * 1.5, -CAP_OPEN_H * 0.5, CAP_OPEN_H * 0.5, 8)
    for s, h in ((-1, 15.0), (1, 11.0)):
        x0, x1 = sorted((s * 11.0, s * 46.0))
        battered(x0, x1, PYLON_Z0, PYLON_Z1, TF, TF + h, 1.0, None)
    for x0, x1, z0, z1, h in WALLS:
        gbox(x0, x1, TF, TF + h, z0, z1, None)
    for s in (-1, 1):
        x0, x1 = sorted((s * 5.0, s * WALL_X1))
        gbox(x0, x1, TF, 23.0, BACK_Z0, BACK_Z1, None)
        x0, x1 = sorted((s * 5.0, s * 6.5))
        gbox(x0, x1, TF, 12.0, BACK_Z1, 458.0, None)
    gbox(-6.5, 6.5, TF, 13.2, 457.7, 459.5, None)
    gbox(-11.0, 11.0, 1.4, PLAZA_Y, PLAZA_Z, PLAZA_Z + 8.5, None)
    for s in (-1, 1):
        x = s * OBELISK_X
        gbox(x - 1.9, x + 1.9, 0.8, 12.0, OBELISK_Z - 1.9, OBELISK_Z + 1.9, None)
    for M, sx, sy, sz, mat in RUBBLE:
        tbox(M, -sx / 2, sx / 2, -sz / 2, sz / 2, 0.0, sy, None)


# ============================================================================
# 4. PROPS
# ============================================================================
def dune_torch():
    """Standing wooden torch with a bronze cup; origin at its foot (push it
    ~0.4 m into the sand in Godot). Fire = FireOrange.tscn at TORCH_FLAME_BASE."""
    lathe([(0.0, 0.0), (0.05, 0.02), (0.045, 1.2), (0.04, 2.1), (0.055, 2.15)], 10, "TorchWood")
    lathe([(0.06, 2.12), (0.07, 2.2), (0.11, 2.3), (0.2, 2.42), (0.26, 2.5), (0.24, 2.52), (0.0, 2.44)],
          16, "Bronze")
    lathe([(0.0, 2.47), (0.23, 2.49), (0.0, 2.5)], 16, "DuneEmbers")
    for k in range(3):   # rope bindings
        z = 1.75 + 0.12 * k
        lathe([(0.052, z), (0.058, z + 0.03), (0.052, z + 0.06)], 10, "Bronze")


def dune_brazier():
    """Bronze tripod fire bowl, origin on the ground; fire at BRAZIER_FLAME_BASE."""
    for k in range(3):
        a = 2 * math.pi * k / 3
        p0 = Vector((0.6 * math.cos(a), 0.6 * math.sin(a), 0.0))
        p1 = Vector((0.28 * math.cos(a), 0.28 * math.sin(a), 1.1))
        d = (p1 - p0).normalized()
        u = d.cross(Vector((0, 0, 1))).normalized() * 0.04
        v = d.cross(u).normalized() * 0.04
        C.tube([[p + u + v, p - u + v, p - u - v, p + u - v] for p in (p0, p1)], "Bronze")
    lathe([(0.0, 1.02), (0.32, 1.06), (0.6, 1.2), (0.72, 1.4), (0.66, 1.42), (0.5, 1.3), (0.0, 1.3)],
          20, "Bronze")
    lathe([(0.0, 1.28), (0.55, 1.33), (0.0, 1.36)], 20, "DuneEmbers")


# ============================================================================
# BUILD + (optional) PREVIEW + EXPORT
# ============================================================================
print("Building the Discrete region (buried temple)...")
gate = C.build("DiscreteGate", build_gate)
gate_col = C.build("DiscreteGateCollision-colonly", build_gate_collision)
stairs = C.build("DiscreteStairs", build_stairs)
stairs_col = C.build("DiscreteStairsCollision-colonly", build_stairs_collision)
walls = build_raw("CaveWalls", build_cave_walls)
ceiling = build_raw("CaveCeiling", build_cave_ceiling)
sand = build_raw("Sand", lambda: sand_grid(1.5, False))
sand_col = build_raw("SandCollision-colonly", lambda: sand_grid(3.0, True))
cave_col = C.build("CaveWallCollision-colonly", build_cave_wall_collision)
temple = C.build("BuriedTemple", build_temple)
temple_col = C.build("BuriedTempleCollision-colonly", build_temple_collision)
torch_obj = C.build("DuneTorch", dune_torch)
brazier_obj = C.build("DuneBrazier", dune_brazier)

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if "--preview" in argv:
    out = argv[argv.index("--preview") + 1]
    scene = bpy.context.scene
    for o in (gate_col, stairs_col, sand_col, cave_col, temple_col, ceiling, torch_obj, brazier_obj):
        o.hide_render = True
    sun = bpy.data.lights.new("PreviewSun", "SUN")
    sun.energy = 3.0
    sun.color = (1.0, 0.8, 0.6)
    sun_obj = bpy.data.objects.new("PreviewSun", sun)
    scene.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = (math.radians(50), 0.0, math.radians(150))
    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    try:
        bg = world.node_tree.nodes["Background"]
        bg.inputs["Color"].default_value = (0.25, 0.18, 0.12, 1.0)
        bg.inputs["Strength"].default_value = 0.7
    except (AttributeError, KeyError):
        world.color = (0.25, 0.18, 0.12)
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            pass
    scene.render.resolution_x, scene.render.resolution_y = 1280, 720
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 22
    cam_data.clip_end = 2000.0
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    base, ext = os.path.splitext(out)
    # a: from the staircase in the cave, over the temple; b: eye level in the
    # nave; c: from the sea at the well's pylon gate (Godot coords -> G())
    for tag, loc, target in (("a", G(0.0, 22.0, 218.0), G(0.0, 6.0, 330.0)),
                             ("b", G(-4.0, 6.5, 300.0), G(-20.0, 12.0, 340.0)),
                             ("c", G(18.0, 35.0, 150.0), G(0.0, 38.0, 185.0))):
        cam.location = loc
        cam.rotation_euler = (target - loc).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = f"{base}_{tag}{ext}"
        bpy.ops.render.render(write_still=True)
        print(f"Preview written to: {scene.render.filepath}")
    bpy.data.objects.remove(cam, do_unlink=True)
    bpy.data.objects.remove(sun_obj, do_unlink=True)

export([walls, ceiling, sand, sand_col, cave_col], "discrete_cave.glb")
if "--cave-only" not in argv:
    export([gate, gate_col], "discrete_gate.glb")
    export([stairs, stairs_col], "discrete_stairs.glb")
    export([temple, temple_col], "discrete_temple.glb")
    export([torch_obj], "dune_torch.glb")
    export([brazier_obj], "dune_brazier.glb")
print("Done.")
