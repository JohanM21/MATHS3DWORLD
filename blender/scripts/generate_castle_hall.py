"""
Headless Blender script: the surreal Gothic castle hall of the Algebra region,
plus its props. Inspired by a palace "Gothic hall" reference: rib-vaulted
nave, marble columns with gilded capitals, blue arcades, tall windows, wood
wainscoting, checkered floor + red carpet (the floor/carpet are a Godot
shader, not built here), chandeliers, tables with red velvet chairs.

Blender Z-up, real metres. The glTF exporter maps Blender +Y to Godot -Z, so
the far end (+Y here) with the giant open portal is "ahead" when the player
spawns at Godot z = +42 looking down -Z.

Layout (Godot coords; keep in sync with castle_floor.gdshader /
castle_moonlight.gd / stained_glass.gdshader defaults):
  hall inner faces  x = +-14, z = +-49     column axes x = +-10.5
  columns at z = -45 + 9k (k = 0..10)       vault springs at 12.6, apex ~30.8
  windows: centred in each bay (z = -40.5 + 9k), 3.4 wide, sill 3.6, apex 11.6
           +X wall = OPEN (stars, moonlight)   -X wall = stained glass
  far wall (-Z): open portal 7 x 15 m + rose (centre y 21.5)
  near wall (+Z): door + rose (centre y 20)

Materials are NAMED; Godot (scripts/region/material_swap.gd) replaces
"Vault", "Marble", "StainedGlass", "ChessWhite", "ChessBlack" with shaders.
Everything else ships as glTF PBR. Curved parts are smooth-shaded, caps flat.

Outputs (godot/assets/models/castle/):
  castle_hall.glb   architecture + aisle furniture (one mesh) + collision
                    ("HallCollision-colonly" -> Godot StaticBody3D)
  chandelier.glb / chandelier_hanging.glb (22 m chain), chair.glb, table.glb,
  book.glb, open_book.glb, chess_{pawn,rook,bishop,queen,king}_{white,black}.glb,
  spiral_stair.glb, stair_flight.glb, door.glb, clock.glb

Run with:
  blender --background --python blender/scripts/generate_castle_hall.py
"""
import bpy
import bmesh
import math
import os
import sys
from mathutils import Matrix, Vector

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

OUT_DIR = os.path.normpath(os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "..", "godot", "assets", "models", "castle"))
os.makedirs(OUT_DIR, exist_ok=True)


# ============================================================================
# MATERIALS (created once, assigned per object by name)
# ============================================================================
MAT_DEFS = {
    #  name           base colour                 rough metal  emission colour        strength
    "Plaster":      ((0.78, 0.74, 0.66, 1.0), 0.90, 0.0, None, 0.0),
    "Spandrel":     ((0.035, 0.06, 0.20, 1.0), 0.75, 0.0, None, 0.0),
    "Vault":        ((0.02, 0.03, 0.10, 1.0), 0.80, 0.0, None, 0.0),
    "Gold":         ((1.00, 0.72, 0.30, 1.0), 0.30, 0.9, None, 0.0),
    "Marble":       ((0.60, 0.56, 0.66, 1.0), 0.20, 0.0, None, 0.0),
    "Stone":        ((0.60, 0.58, 0.60, 1.0), 0.80, 0.0, None, 0.0),
    "Wood":         ((0.22, 0.11, 0.05, 1.0), 0.55, 0.0, None, 0.0),
    "Velvet":       ((0.50, 0.02, 0.12, 1.0), 0.90, 0.0, None, 0.0),
    "Aurum":        ((1.0, 0.53, 0.13, 1), 0.24, 0.68, (1, 0.42, 0.09, 1), 0.24),
    "Prism":        ((1, .87, .66, 1), .09, .44, (1, .72, .4, 1), .43),
    "Glint":        ((1, .94, .8, 1), .08, .3, (1, .79, .49, 1), 2.8),
    "StainedGlass": ((0.05, 0.08, 0.30, 1.0), 0.20, 0.0, (0.2, 0.35, 1.0, 1.0), 3.0),
    "Dark":         ((0.02, 0.015, 0.02, 1.0), 0.90, 0.0, None, 0.0),
    "CandleWax":    ((0.90, 0.86, 0.78, 1.0), 0.60, 0.0, None, 0.0),
    "Flame":        ((1.00, 0.85, 0.60, 1.0), 0.50, 0.0, (1.0, 0.70, 0.35, 1.0), 8.0),
    "ChessWhite":   ((0.90, 0.88, 0.84, 1.0), 0.20, 0.0, None, 0.0),
    "ChessBlack":   ((0.04, 0.035, 0.05, 1.0), 0.20, 0.0, None, 0.0),
    "Paper":        ((0.86, 0.80, 0.64, 1.0), 0.90, 0.0, None, 0.0),
    "BookCover":    ((0.32, 0.04, 0.10, 1.0), 0.60, 0.0, None, 0.0),
    "ClockFace":    ((0.86, 0.82, 0.72, 1.0), 0.50, 0.0, None, 0.0),
    "DoorLight":    ((1.00, 1.00, 1.00, 1.0), 0.50, 0.0, (0.80, 0.65, 1.0, 1.0), 10.0),
}
MATS = {}
for name, (col, rough, metal, emit, strength) in MAT_DEFS.items():
    m = bpy.data.materials.new(name)
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = col
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if emit is not None:
        p.inputs["Emission Color"].default_value = emit
        p.inputs["Emission Strength"].default_value = strength
    MATS[name] = m


# ============================================================================
# MESH BUILDER: one bmesh per exported object; helpers write into `cur`.
# Material slots are added on first use, so each object only carries the
# materials it really uses (= one draw call per material in Godot).
# ============================================================================
class Builder:
    def __init__(self):
        self.bm = bmesh.new()
        self.slots = []

    def slot(self, name):
        if name not in self.slots:
            self.slots.append(name)
        return self.slots.index(name)


cur = None


def begin():
    global cur
    cur = Builder()


def finish(obj_name):
    bm = cur.bm
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(obj_name + "_mesh")
    bm.to_mesh(mesh)
    bm.free()
    for s in cur.slots:
        mesh.materials.append(MATS[s])
    obj = bpy.data.objects.new(obj_name, mesh)
    bpy.context.collection.objects.link(obj)
    print(f"  {obj_name}: {len(mesh.vertices)} verts, {len(mesh.polygons)} polys, {len(cur.slots)} materials")
    return obj


def export(objs, filename):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_apply=True)
    print(f"Exported {path}")
    for o in objs:
        bpy.data.objects.remove(o, do_unlink=True)


def build(obj_name, fn, *args):
    """begin() + fn(*args) + finish(): one object from one builder function."""
    begin()
    fn(*args)
    return finish(obj_name)


# ============================================================================
# PRIMITIVES
# ============================================================================
def _faces(faces, mat, smooth=False):
    mi = cur.slot(mat) if mat is not None else 0
    for f in faces:
        f.material_index = mi
        f.smooth = smooth


def solid(loop_a, loop_b, mat, smooth=False):
    """Closed solid between two matching loops (caps flat, sides optionally smooth).
    Caps may be concave (Blender triangulates ngons correctly on export)."""
    bm = cur.bm
    A = [bm.verts.new(p) for p in loop_a]
    B = [bm.verts.new(p) for p in loop_b]
    n = len(A)
    _faces([bm.faces.new(A), bm.faces.new(B[::-1])], mat)
    _faces([bm.faces.new((A[i], A[(i + 1) % n], B[(i + 1) % n], B[i])) for i in range(n)], mat, smooth)


def box_b(x0, x1, y0, y1, z0, z1, mat):
    x0, x1 = sorted((x0, x1))
    y0, y1 = sorted((y0, y1))
    lo = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)]
    solid(lo, [(x, y, z1) for x, y, _ in lo], mat)


def tbox(M, x0, x1, y0, y1, z0, z1, mat):
    """Box given in a local frame M (Matrix), e.g. a rotated chair part."""
    lo = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)]
    solid([M @ Vector(p) for p in lo], [M @ Vector((x, y, z1)) for x, y, _ in lo], mat)


def obox(cx, cy, z0, z1, along, across, ang, mat):
    """Box turned by `ang` (rad) around Z; `along` is measured on that direction."""
    ca, sa = math.cos(ang), math.sin(ang)
    pts = []
    for du, dv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        u, v = du * along / 2.0, dv * across / 2.0
        pts.append((cx + u * ca - v * sa, cy + u * sa + v * ca))
    solid([(x, y, z0) for x, y in pts], [(x, y, z1) for x, y in pts], mat)


def ring_xy(cx, cy, z, r, segs, rot=0.0):
    return [(cx + r * math.cos(rot + 2 * math.pi * k / segs),
             cy + r * math.sin(rot + 2 * math.pi * k / segs), z) for k in range(segs)]


def drum(cx, cy, z0, z1, r, segs=12, rot=0.0, mat="Stone", smooth=True):
    solid(ring_xy(cx, cy, z0, r, segs, rot), ring_xy(cx, cy, z1, r, segs, rot), mat, smooth)


def spire(cx, cy, z0, z1, r, segs=8, mat="Gold"):
    bm = cur.bm
    base = [bm.verts.new(p) for p in ring_xy(cx, cy, z0, r, segs)]
    apex = bm.verts.new((cx, cy, z1))
    _faces([bm.faces.new(base[::-1])], mat)
    _faces([bm.faces.new((base[i], base[(i + 1) % segs], apex)) for i in range(segs)], mat, True)


def lathe(profile, segs, mat, M=Matrix.Identity(4), smooth=True):
    """Surface of revolution of a (radius, z) profile around local Z, in frame M.
    r = 0 points become poles; first/last rings with r > 0 are capped flat."""
    bm = cur.bm
    rings = []
    for r, z in profile:
        if r < 1e-5:
            rings.append([bm.verts.new(M @ Vector((0.0, 0.0, z)))])
        else:
            rings.append([bm.verts.new(M @ Vector((r * math.cos(2 * math.pi * k / segs),
                                                    r * math.sin(2 * math.pi * k / segs), z)))
                          for k in range(segs)])
    side = []
    for a, b in zip(rings, rings[1:]):
        if len(a) > 1 and len(b) > 1:
            side += [bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k])) for k in range(segs)]
        elif len(a) == 1 and len(b) > 1:
            side += [bm.faces.new((a[0], b[(k + 1) % segs], b[k])) for k in range(segs)]
        elif len(a) > 1 and len(b) == 1:
            side += [bm.faces.new((a[k], a[(k + 1) % segs], b[0])) for k in range(segs)]
    _faces(side, mat, smooth)
    caps = []
    if len(rings[0]) > 1:
        caps.append(bm.faces.new(rings[0][::-1]))
    if len(rings[-1]) > 1:
        caps.append(bm.faces.new(rings[-1]))
    _faces(caps, mat)


def torus(M, R, r, segs, sides, mat):
    """Ring of tube radius r around local Z at radius R, in frame M."""
    bm = cur.bm
    grid = []
    for i in range(segs):
        a = 2 * math.pi * i / segs
        c, s = math.cos(a), math.sin(a)
        grid.append([bm.verts.new(M @ Vector(((R + r * math.cos(2 * math.pi * j / sides)) * c,
                                              (R + r * math.cos(2 * math.pi * j / sides)) * s,
                                              r * math.sin(2 * math.pi * j / sides))))
                     for j in range(sides)])
    fs = []
    for i in range(segs):
        a, b = grid[i], grid[(i + 1) % segs]
        fs += [bm.faces.new((a[j], b[j], b[(j + 1) % sides], a[(j + 1) % sides])) for j in range(sides)]
    _faces(fs, mat, True)


def tube(rings, mat, smooth=False):
    """Swept solid through a list of matching 3-D loops (ribs, rails), capped."""
    bm = cur.bm
    V = [[bm.verts.new(p) for p in ring] for ring in rings]
    n = len(V[0])
    fs = []
    for a, b in zip(V, V[1:]):
        fs += [bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])) for k in range(n)]
    _faces(fs, mat, smooth)
    _faces([bm.faces.new(V[0][::-1]), bm.faces.new(V[-1])], mat)


# --- Wall-local frames: origin on the wall surface at floor level, local X =
# "u" along the wall, local Z = height, local +Y = the face's normal (here:
# pointing INTO the hall, so ornaments with off >= 0 stand proud of the wall).
def wall_M(x, y, normal_deg):
    return Matrix.Translation((x, y, 0.0)) @ Matrix.Rotation(math.radians(normal_deg) - math.pi / 2, 4, "Z")


def prism(M, pts, t, mat, off=0.0):
    """(u, v) outline (may be concave) extruded along the wall normal from off to off + t."""
    solid([M @ Vector((u, off, v)) for u, v in pts], [M @ Vector((u, off + t, v)) for u, v in pts], mat)


def rect(M, u0, u1, v0, v1, t, mat, off=0.0):
    prism(M, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], t, mat, off)


def strip(M, pairs, t, mat, off=0.0):
    """Band between two (u, v) polylines, extruded by t (arch rings, rose rings)."""
    bm = cur.bm
    F = [(bm.verts.new(M @ Vector((a[0], off, a[1]))), bm.verts.new(M @ Vector((b[0], off, b[1]))))
         for a, b in pairs]
    B = [(bm.verts.new(M @ Vector((a[0], off + t, a[1]))), bm.verts.new(M @ Vector((b[0], off + t, b[1]))))
         for a, b in pairs]
    fs = []
    for i in range(len(pairs) - 1):
        (fa, fb), (fa2, fb2) = F[i], F[i + 1]
        (ba, bb), (ba2, bb2) = B[i], B[i + 1]
        fs += [bm.faces.new((fa, fb, fb2, fa2)), bm.faces.new((ba, ba2, bb2, bb)),
               bm.faces.new((fa, fa2, ba2, ba)), bm.faces.new((fb, bb, bb2, fb2))]
    fs.append(bm.faces.new((F[0][0], B[0][0], B[0][1], F[0][1])))
    fs.append(bm.faces.new((F[-1][0], F[-1][1], B[-1][1], B[-1][0])))
    _faces(fs, mat)


def disc(M, u, cz, r, t, mat, n=24, off=0.0):
    prism(M, [(u + r * math.cos(2 * math.pi * k / n), cz + r * math.sin(2 * math.pi * k / n))
              for k in range(n)], t, mat, off)


def circle_ring(M, u, cz, r0, r1, t, mat, n=24, off=0.0):
    pairs = []
    for k in range(n + 1):
        a = 2 * math.pi * k / n
        pairs.append(((u + r0 * math.cos(a), cz + r0 * math.sin(a)),
                      (u + r1 * math.cos(a), cz + r1 * math.sin(a))))
    strip(M, pairs, t, mat, off)


# --- Pointed (two-centred, equilateral) arch geometry (as in generate_cathedral.py).
def _arch_geom(w, h):
    r = w
    c = r - w / 2.0
    rise = math.sqrt(r * r - c * c)
    return r, c, h - rise


def _head(u, zs, w, n=7):
    """Points of a pointed head, right spring -> apex -> left spring."""
    r, c, _ = _arch_geom(w, 1e9)
    phi = math.acos(c / r)
    pts = [(u - c + r * math.cos(phi * k / n), zs + r * math.sin(phi * k / n)) for k in range(n + 1)]
    pts += [(u + c + r * math.cos(math.pi - phi + phi * k / n),
             zs + r * math.sin(math.pi - phi + phi * k / n)) for k in range(1, n + 1)]
    return pts


def arch_pts(u, z0, w, h, n=7):
    _, _, s = _arch_geom(w, h)
    return [(u - w / 2, z0), (u + w / 2, z0)] + _head(u, z0 + s, w, n)


def arch_ring(M, u, z0, w, h, b0, b1, t, mat, n=7, off=0.0):
    """Moulded frame between offsets b0..b1 outside a pointed opening."""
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
    strip(M, left + right, t, mat, off)


def rose(M, u, cz, R, depth=0.5):
    """Rose window: glowing disc + stone/gold rings + radial tracery."""
    disc(M, u, cz, R, 0.1, "StainedGlass", n=40)
    circle_ring(M, u, cz, R, R + 0.7, depth, "Stone", n=40)
    circle_ring(M, u, cz, R + 0.7, R + 0.9, depth + 0.1, "Gold", n=40)
    circle_ring(M, u, cz, R * 0.62, R * 0.62 + 0.14, depth * 0.7, "Stone", n=32)
    circle_ring(M, u, cz, R * 0.28, R * 0.28 + 0.18, depth * 0.8, "Gold", n=20)
    hw = 0.07 + R * 0.006
    for count, r0 in ((12, R * 0.28), (24, R * 0.62)):
        for k in range(count):
            a = 2 * math.pi * (k + 0.5 * (r0 > R * 0.5)) / count
            ca, sa = math.cos(a), math.sin(a)
            pts = [(u + rr * ca - sd * hw * sa, cz + rr * sa + sd * hw * ca)
                   for rr, sd in ((r0, -1), (R, -1), (R, 1), (r0, 1))]
            prism(M, pts, depth * 0.6, "Stone")


# ============================================================================
# HALL DIMENSIONS
# ============================================================================
HW = 14.0          # inner face of the side walls (x = +-HW)
WALL_T = 0.8
COL_X = 10.5       # column axes
BAY = 9.0
NB = 10
Y_FIRST = -45.0    # first column (Blender y)
END_Y = 49.0       # inner face of the end walls
SPRING = 12.6      # vault springing line
SHELL_T = 0.5
TOPW = SPRING + 0.4
VW = 2 * COL_X     # vault span
VR, VC, _ = _arch_geom(VW, 1.0)
APEX = SPRING + math.sqrt(VR * VR - VC * VC)
WIN_W, WIN_SILL, WIN_APEX = 3.4, 3.6, 11.6
PORTAL_GAP = 6.0   # walkable width through the far portal (= grand staircase width)
COL_YS = [Y_FIRST + BAY * k for k in range(NB + 1)]
BAY_CENTRES = [Y_FIRST + BAY * (k + 0.5) for k in range(NB)]


def vault_profile(off, n=14):
    """(x, z) of the vault arc offset by `off` from the inner surface,
    right spring -> apex -> left spring (same two centres as the inner arc)."""
    R = VR + off
    phi = math.acos(VC / R)
    right = [(-VC + R * math.cos(phi * k / n), SPRING + R * math.sin(phi * k / n)) for k in range(n + 1)]
    left = [(-x, z) for x, z in reversed(right[:-1])]
    return right + left


def vault_normal(x, z):
    """Unit inward normal (x, z) of the vault at a surface point."""
    if abs(x) < 1e-4:
        return (0.0, -1.0)
    cx = -VC if x > 0 else VC
    dx, dz = cx - x, SPRING - z
    L = math.hypot(dx, dz)
    return (dx / L, dz / L)


# ============================================================================
# FURNITURE (shared by the hall's aisles and the floating props)
# ============================================================================
def chair(M):
    """Gothic chair, local origin at floor centre, sitter faces local -Y."""
    for sx in (-1, 1):
        for sy in (-1, 1):
            tbox(M, sx * 0.23 - 0.025, sx * 0.23 + 0.025, sy * 0.21 - 0.025, sy * 0.21 + 0.025, 0.0, 0.44, "Gold")
    tbox(M, -0.27, 0.27, -0.25, 0.25, 0.42, 0.50, "Wood")
    tbox(M, -0.24, 0.24, -0.23, 0.22, 0.50, 0.58, "Velvet")
    for sx in (-1, 1):
        tbox(M, sx * 0.23 - 0.03, sx * 0.23 + 0.03, 0.19, 0.25, 0.50, 1.28, "Wood")
    tbox(M, -0.20, 0.20, 0.20, 0.24, 0.64, 1.18, "Velvet")
    tbox(M, -0.28, 0.28, 0.18, 0.26, 1.24, 1.32, "Gold")
    lathe([(0.05, 1.32), (0.07, 1.38), (0.0, 1.46)], 8, "Gold", M)


def table(M):
    """Long table, 1.1 x 2.4 m top, local origin at floor centre, long side on Y."""
    tbox(M, -0.55, 0.55, -1.2, 1.2, 0.74, 0.80, "Wood")
    tbox(M, -0.45, 0.45, -1.05, 1.05, 0.62, 0.74, "Wood")
    for sx in (-1, 1):
        for sy in (-1, 1):
            lathe([(0.07, 0.0), (0.09, 0.08), (0.05, 0.25), (0.08, 0.40), (0.05, 0.55), (0.07, 0.62)],
                  8, "Wood", M @ Matrix.Translation((sx * 0.42, sy * 1.0, 0.0)))
    tbox(M, -0.03, 0.03, -1.0, 1.0, 0.14, 0.20, "Wood")
    tbox(M, -0.56, 0.56, -1.21, 1.21, 0.80, 0.81, "Gold")


# ============================================================================
# 1. THE HALL
# ============================================================================
def build_hall():
    # --- columns: stone plinth + base, marble shaft, gilded capital + abacus
    for side in (-1, 1):
        for y in COL_YS:
            x = side * COL_X
            drum(x, y, 0.0, 0.55, 1.25, 8, math.pi / 8, "Stone", smooth=False)
            lathe([(1.02, 0.55), (1.06, 0.66), (0.94, 0.80), (0.84, 0.92), (0.80, 0.95)], 20, "Stone",
                  Matrix.Translation((x, y, 0.0)))
            drum(x, y, 0.95, 10.8, 0.78, 20, 0.0, "Marble")
            drum(x, y, 10.8, 11.0, 0.86, 20, 0.0, "Gold")
            lathe([(0.80, 11.0), (0.85, 11.3), (1.05, 11.7), (1.35, 12.1), (1.38, 12.25)], 16, "Gold",
                  Matrix.Translation((x, y, 0.0)))
            drum(x, y, 12.25, 12.6, 1.55, 8, math.pi / 8, "Gold", smooth=False)

    # --- vault shell (pointed barrel), between the end walls
    inner = vault_profile(0.0, 16)
    outer = vault_profile(SHELL_T, 16)
    loop = inner + outer[::-1]
    # runs 0.4 m into the end walls so no seam shows where they meet
    solid([(x, -END_Y - 0.4, z) for x, z in loop], [(x, END_Y + 0.4, z) for x, z in loop], "Vault")
    # aisle ceilings (flat, same painted-stars material)
    for side in (-1, 1):
        box_b(side * COL_X, side * (HW + WALL_T), -END_Y, END_Y, SPRING, TOPW, "Vault")

    # --- gilded transverse ribs over every column pair
    rib_in, rib_out = vault_profile(-0.55, 16), vault_profile(0.02, 16)
    rib_loop = rib_in + rib_out[::-1]
    for y in COL_YS:
        solid([(x, y - 0.3, z) for x, z in rib_loop], [(x, y + 0.3, z) for x, z in rib_loop], "Gold")
    # ridge rib
    box_b(-0.25, 0.25, -END_Y, END_Y, APEX - 0.45, APEX + 0.05, "Gold")

    # --- diagonal ribs + bosses in every bay
    surf = vault_profile(0.0, 18)
    for k in range(NB):
        ya, yb = COL_YS[k], COL_YS[k + 1]
        for flip in (False, True):
            pts = []
            for x, z in surf:
                f = (VW / 2 - x) / VW
                y = yb - (yb - ya) * f if flip else ya + (yb - ya) * f
                pts.append(Vector((x, y, z)))
            rings = []
            for i, p in enumerate(pts):
                t = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
                nx, nz = vault_normal(p.x, p.z)
                nrm = Vector((nx, 0.0, nz))
                sd = t.cross(nrm).normalized()
                hw, d = 0.2, 0.38
                rings.append([p + sd * hw, p - sd * hw, p - sd * hw + nrm * d, p + sd * hw + nrm * d])
            tube(rings, "Gold")
        yc = (ya + yb) / 2
        lathe([(0.0, APEX - 1.3), (0.18, APEX - 1.15), (0.32, APEX - 0.9), (0.75, APEX - 0.62),
               (0.8, APEX - 0.4), (0.6, APEX)], 12, "Gold", Matrix.Translation((0.0, yc, 0.0)))

    # --- arcades on the column lines: blue spandrels pierced by pointed arches
    ar_w = BAY - 1.7
    ar_spring = 5.6
    ar_rise = ar_w * math.sqrt(3) / 2
    for side in (-1, 1):
        M = wall_M(side * COL_X, 0.0, 180 if side > 0 else 0)
        sgn = 1 if side > 0 else -1       # u = sgn * y
        for k in range(NB):
            u0, u1 = sorted((sgn * COL_YS[k], sgn * COL_YS[k + 1]))
            uc = (u0 + u1) / 2
            head = _head(uc, ar_spring, ar_w, 10)
            poly = [(u0, SPRING), (u0, ar_spring)] + head[::-1] + [(u1, ar_spring), (u1, SPRING)]
            prism(M, poly, 0.7, "Spandrel", off=-0.35)
            arch_ring(M, uc, ar_spring - 0.6, ar_w, ar_rise + 0.6, 0.0, 0.3, 0.12, "Gold", n=10, off=0.35)
            # gold quatrefoil medallion in the spandrel above the arch's haunch
            for du in (-1, 1):
                circle_ring(M, uc + du * (ar_w / 2 - 0.2), SPRING - 1.25, 0.42, 0.55, 0.1, "Gold", n=16, off=0.35)
        # flat lintels between the end columns and the end walls
        for ye, yc in ((-END_Y, COL_YS[0]), (END_Y, COL_YS[-1])):
            u0, u1 = sorted((sgn * ye, sgn * yc))
            rect(M, u0, u1, ar_spring + 2.0, SPRING, 0.7, "Spandrel", off=-0.35)

    # --- side walls: windows in every bay (+X open to the stars, -X stained glass)
    ws = WIN_APEX - WIN_W * math.sqrt(3) / 2
    for side in (-1, 1):
        M = wall_M(side * HW, 0.0, 180 if side > 0 else 0)
        sgn = 1 if side > 0 else -1
        for k in range(NB):
            u0, u1 = sorted((sgn * COL_YS[k], sgn * COL_YS[k + 1]))
            uc = (u0 + u1) / 2
            L, R = uc - WIN_W / 2, uc + WIN_W / 2
            rect(M, u0, u1, 0.0, WIN_SILL, WALL_T, "Plaster", off=-WALL_T)
            rect(M, u0, L, WIN_SILL, TOPW, WALL_T, "Plaster", off=-WALL_T)
            rect(M, R, u1, WIN_SILL, TOPW, WALL_T, "Plaster", off=-WALL_T)
            prism(M, [(L, TOPW), (R, TOPW)] + _head(uc, ws, WIN_W, 8), WALL_T, "Plaster", off=-WALL_T)
            arch_ring(M, uc, WIN_SILL, WIN_W, WIN_APEX - WIN_SILL, 0.0, 0.28, 0.16, "Gold", n=8)
            rect(M, L - 0.25, R + 0.25, WIN_SILL - 0.22, WIN_SILL, 0.32, "Stone")
            # Layered archivolts frame both walls. Keep the central icon unobstructed.
            arch_ring(M, uc, WIN_SILL, WIN_W, 8, .075, .23, .25, "Stone", n=12)
            arch_ring(M, uc, WIN_SILL, WIN_W, 8, .23, .27, .29, "Aurum", n=12)
            eye = ws + 1.15
            circle_ring(M, uc, eye, .57, .67, .22, "Aurum", n=32, off=-.26)
            for j in range(8):
                a = math.tau*j/8
                circle_ring(M, uc+.418*math.cos(a), eye+.418*math.sin(a),
                            .135, .166, .1, "Aurum", n=12, off=-.2)
            for sign in (-1, 1):
                arch_ring(M, uc+sign*.82, 7.8, 1.55, 1.37, 0, .076, .17,
                          "Aurum", n=10, off=-.27)
                for h in (3.68, 4.0, 8.44, 8.57):
                    x = uc+sign*1.72
                    rect(M, x-.17, x+.17, h, h+.085, .34, "Aurum")
            # Leave the lower mullion only on the open side.
            if side > 0:
                rect(M, uc-.065, uc+.065, WIN_SILL, ws, .18, "Stone", off=-.32)
            if side < 0:
                prism(M, arch_pts(uc, WIN_SILL, WIN_W, WIN_APEX - WIN_SILL, 8), 0.08, "StainedGlass", off=-0.46)
        for ye, yc in ((-END_Y - WALL_T, COL_YS[0]), (END_Y + WALL_T, COL_YS[-1])):
            u0, u1 = sorted((sgn * ye, sgn * yc))
            rect(M, u0, u1, 0.0, TOPW, WALL_T, "Plaster", off=-WALL_T)
        # wood wainscoting with stiles + rail, below the window sills
        u0, u1 = -END_Y, END_Y
        rect(M, u0, u1, 0.0, 3.0, 0.12, "Wood")
        rect(M, u0, u1, 3.0, 3.14, 0.2, "Wood")
        rect(M, u0, u1, 1.45, 1.55, 0.16, "Wood")
        u = u0 + 0.75
        while u < u1:
            rect(M, u - 0.06, u + 0.06, 0.0, 3.0, 0.17, "Wood")
            u += 1.5
        rect(M, u0, u1, 3.14, 3.18, 0.21, "Gold")

    # --- end walls
    vprof = vault_profile(SHELL_T, 16)
    ext = HW + WALL_T
    # far wall (+Y): giant open portal onto the starry void + rose
    pw, ph = 7.0, 15.0
    ps = ph - pw * math.sqrt(3) / 2
    head = _head(0.0, ps, pw, 12)
    far = [(-ext, 0.0), (-pw / 2, 0.0)] + head[::-1] + [(pw / 2, 0.0), (ext, 0.0), (ext, TOPW)] + vprof + [(-ext, TOPW)]
    solid([(x, END_Y, z) for x, z in far], [(x, END_Y + WALL_T, z) for x, z in far], "Plaster")
    MF = wall_M(0.0, END_Y, -90)
    arch_ring(MF, 0.0, 0.0, pw, ph, 0.0, 0.45, 0.25, "Gold", n=12)
    arch_ring(MF, 0.0, 0.0, pw, ph, 0.45, 1.3, 0.55, "Stone", n=12)
    arch_ring(MF, 0.0, 0.0, pw, ph, 1.3, 1.6, 0.4, "Gold", n=12)
    rose(MF, 0.0, 21.5, 4.0)
    # near wall (-Y): closed double door + rose
    near = [(-ext, 0.0), (ext, 0.0), (ext, TOPW)] + vprof + [(-ext, TOPW)]
    solid([(x, -END_Y - WALL_T, z) for x, z in near], [(x, -END_Y, z) for x, z in near], "Plaster")
    MN = wall_M(0.0, -END_Y, 90)
    prism(MN, arch_pts(0.0, 0.0, 4.0, 7.5), 0.15, "Wood")
    rect(MN, -0.05, 0.05, 0.0, 5.3, 0.22, "Gold")
    arch_ring(MN, 0.0, 0.0, 4.0, 7.5, 0.0, 0.4, 0.3, "Gold")
    arch_ring(MN, 0.0, 0.0, 4.0, 7.5, 0.4, 1.1, 0.5, "Stone")
    rose(MN, 0.0, 20.0, 4.0)
    # wainscot on the end walls too
    for Mw in (MF, MN):
        for a, b in ((-HW, -pw / 2 - 1.7), (pw / 2 + 1.7, HW)) if Mw is MF else ((-HW, -3.3), (3.3, HW)):
            rect(Mw, a, b, 0.0, 3.0, 0.12, "Wood")
            rect(Mw, a, b, 3.0, 3.14, 0.2, "Wood")

    # --- aisle furniture: a table with three velvet chairs in alternate bays
    for side in (-1, 1):
        for k in range(NB):
            if (k + (side > 0)) % 2:
                continue
            cx, cy = side * 12.55, BAY_CENTRES[k]
            table(Matrix.Translation((cx, cy, 0.0)))
            # sitter faces local -Y: rotate so each chair faces the table
            chair(Matrix.Translation((cx, cy - 1.55, 0.0)) @ Matrix.Rotation(math.pi, 4, "Z"))
            chair(Matrix.Translation((cx, cy + 1.55, 0.0)))
            chair(Matrix.Translation((cx - side * 0.95, cy, 0.0)) @ Matrix.Rotation(-side * math.pi / 2, 4, "Z"))


def build_hall_collision():
    """Simple boxes only (walls, column bases, furniture groups): cheap trimesh."""
    mat = None
    for side in (-1, 1):
        box_b(side * (HW - 0.2), side * (HW + 1.2), -END_Y - 1, END_Y + 1, 0.0, 6.0, mat)
    # near wall: solid. Far wall: split, leaving a PORTAL_GAP-wide opening on
    # the axis so the player can walk out onto the grand staircase
    # (generate_greek_temple.py; its first flight is exactly this wide).
    box_b(-HW - 1, HW + 1, -END_Y - 1.2, -END_Y + 0.05, 0.0, 6.0, mat)
    for side in (-1, 1):
        box_b(side * PORTAL_GAP / 2, side * (HW + 1), END_Y - 0.05, END_Y + 1.2, 0.0, 6.0, mat)
    for side in (-1, 1):
        for y in COL_YS:
            box_b(side * COL_X - 1.25, side * COL_X + 1.25, y - 1.25, y + 1.25, 0.0, 6.0, mat)
        for k in range(NB):
            if (k + (side > 0)) % 2:
                continue
            cx, cy = side * 12.55, BAY_CENTRES[k]
            box_b(cx - side * 1.3, cx + side * 0.65, cy - 1.9, cy + 1.9, 0.0, 1.2, mat)


# Builds/exports only when run directly: generate_greek_temple.py imports this
# file as a module to reuse its materials, primitives and hall dimensions.
if __name__ == "__main__" and "--chandeliers-only" not in sys.argv:
    print("Building castle hall...")
    hall = build("CastleHall", build_hall)
    col = build("HallCollision-colonly", build_hall_collision)
    export([hall, col], "castle_hall.glb")


# ============================================================================
# 2. PROPS (each its own .glb, origin = natural pivot)
# ============================================================================
def gold_wire(points, radius):
    rings = []
    for i, p in enumerate(points):
        tangent = (points[min(i+1, len(points)-1)] - points[max(i-1, 0)]).normalized()
        axis = tangent.cross(Vector((0, 0, 1))).normalized()
        if not axis.length_squared:
            axis = rings[-1][0] - points[i-1] if rings else Vector((1,0,0))
            axis.normalize()
        up = tangent.cross(axis)
        rings.append([p + radius*(axis*math.cos(a) + up*math.sin(a))
                      for a in (math.tau*j/5 for j in range(5))])
    tube(rings, "Aurum", smooth=True)


def chandelier(chain_len):
    # Two Empire baskets hang from a turned central shaft and crystal lantern.
    lathe([(0,-2.36),(.15,-2.12),(.08,-1.96),(.28,-1.84),(.1,-1.5),
           (.16,-.6),(.27,-.32),(.11,.08),(.24,.38),(.1,.77),
           (.22,1.3),(.11,1.52),(.18,2.1),(0,2.42)], 20, "Aurum")

    def hoop(r, z, width):
        torus(Matrix.Translation((0,0,z)), r, width, 48, 6, "Aurum")

    def jewel(p, w, h, bright=False):
        lathe([(0,-h),(w,-.15*h),(.78*w,.45*h),(0,h)], 5,
              "Glint" if bright else "Prism", Matrix.Translation(p), False)

    # Cut each bead along the chord so there are no floating stones at the turn.
    def necklace(points, width):
        for j, (p, q) in enumerate(zip(points, points[1:])):
            d = q-p
            frame = Matrix.Translation((p+q)*.5) @ d.to_track_quat('Z','Y').to_matrix().to_4x4()
            h = d.length*.54
            w = width*(1 if j%2 else .81)
            lathe([(0,-h),(w,-.23*h),(w*.9,.38*h),(0,h)],5,"Prism",frame,False)

    for R, z, n, depth in ((1.92,-.52,16,1.32),(1.02,1.04,10,.83)):
        # Rolled rims, scalloped chains and convex strands converging at the boss.
        # Sweep around the circumference so the basket remains open underneath.
        tube([[Vector((r*math.cos(a),r*math.sin(a),z+h))
               for r,h in ((R-.06,-.08),(R-.06,.06),(R,.06),(R,-.08))]
              for a in (math.tau*j/64 for j in range(65))], "Aurum")
        for h in (-.08,.06):
            hoop(R,z+h,.028)
        hoop(.47*R,z-.94*depth,.038)
        hoop(.22*R,z-depth,.045)
        for i in range(n):
            a = math.tau*i/n
            def polar(r, h, angle=a):
                return Vector((r*math.cos(angle), r*math.sin(angle), h))

            for k in range(4):
                angle = a + k*math.tau/(4*n)
                count = 13 if n == 16 else 8
                necklace([polar(R*(.22+.78*math.cos(t)),z-.08-(depth-.08)*math.sin(t),angle)
                          for t in (math.pi*j/(2*count) for j in range(count+1))],.063 if n==16 else .05)
                jewel(polar(R+.015,z-.01,angle),.052,.075,k == 1)
            # A second, taller candle rises between each pair of outer cups.
            b = a+math.pi/n
            gold_wire([polar(R+x,z+y,b) for x,y in
                       ((-.06,0),(.07,.08),(.19,.12),(.28,.23),(.27,.36),(.19,.5),(.18,.62))],.026)
            cup = Matrix.Translation(polar(R+.18,z+.62,b))
            lathe([(0,-.08),(.065,-.04),(.045,0),(.115,.065),(.11,.09),(.045,.1)],10,"Aurum",cup)
            lathe([(.031,.1),(.029,.31),(0,.31)],7,"CandleWax",cup)
            lathe([(0,.31),(.034,.36),(0,.49)],6,"Flame",cup)
            jewel(polar(R+.19,z-.19,b),.054,.145)
            gold_wire([polar(R,z,b),polar(R+.19,z-.045,b)],.012)
            # Each candle sits on a rising S scroll with a second inward curl.
            s = 1 if n == 16 else .78
            def arm(x,y):
                return polar(R+s*x,z+s*y)
            gold_wire([arm(x,y) for x,y in ((-.08,0),(.03,.13),(.05,.29),
                       (.14,.37),(.25,.36),(.31,.28),(.37,.2),(.48,.18),
                       (.57,.22),(.61,.32),(.61,.43))],.036)
            gold_wire([arm(.21+(.22-.018*j)*math.cos(j*.55),
                           .16+(.19-.015*j)*math.sin(j*.55)) for j in range(10)],.022)
            m = Matrix.Translation(arm(.61,.42))
            lathe([(0,-.08),(.08,-.03),(.055,.02),(.14,.08),(.14,.11),
                   (.065,.12),(.07,.18),(0,.18)], 12,"Aurum",m)
            lathe([(.042,.18),(.042,.43),(0,.43)],8,"CandleWax",m)
            lathe([(0,.43),(.042,.49),(.024,.55),(0,.65)],7,"Flame",m)
            jewel(arm(.61,.08),.068,.17,True)
            swag = [polar(R+.45*s,z+s*(.18-.34*math.sin(math.pi*j/8)),
                          a+math.tau*j/(8*n)) for j in range(9)]
            gold_wire(swag,.012)
            for j in range(1,8):
                jewel(swag[j],.041,.12 if j==4 else .053)
            if i%2 == 0:
                necklace([polar(.16+(R-.16)*t,z+1.25*(1-t)**2)
                          for t in (j/14 for j in range(15))],.048)
    # Pierced coronet above the lantern and a graduated fringe below the bowl.
    for i in range(12):
        a = math.tau*i/12
        gold_wire([polar(.32+.36*math.sin(math.pi*t),2.29+.48*math.sin(math.pi*t),a+t*math.tau/12)
                   for t in (j/10 for j in range(11))],.018)
        jewel(polar(.68,2.61,a+math.pi/12),.04,.16)
    for h in (1.58,2.29):
        hoop(.32,h,.038)
    for i in range(18):
        a = math.tau*i/18
        for j in range(5):
            jewel(polar(.31,1.65+.14*j,a),.062,.085,j%2==0)
        necklace([polar(.42-.24*t,-1.84-.38*t,a) for t in (0,.33,.66,1)],.047)
        jewel(polar(.18,-2.36,a),.036,.15 if i%2 else .22)
    jewel(Vector((0,0,-2.32)),.11,.24,True)
    if chain_len:
        box_b(-.035,.035,-.035,.035,1.72,1.2+chain_len,"Aurum")
        for i in range(int(chain_len)):
            lathe([(0,1.8+i),(.1,2+i),(0,2.2+i)], 6, "Aurum")


def book(open_book):
    if not open_book:
        box_b(-0.25, 0.25, -0.17, 0.17, -0.04, 0.04, "BookCover")
        box_b(-0.235, 0.245, -0.16, 0.16, -0.032, 0.032, "Paper")
        box_b(-0.26, -0.235, -0.175, 0.175, -0.045, 0.045, "Gold")   # spine band
        return
    for s in (-1, 1):
        M = Matrix.Rotation(s * math.radians(12), 4, "Y")
        tbox(M, 0.0 if s > 0 else -0.5, 0.5 if s > 0 else 0.0, -0.17, 0.17, -0.012, 0.0, "BookCover")
        tbox(M, 0.01 if s > 0 else -0.48, 0.48 if s > 0 else -0.01, -0.16, 0.16, 0.0, 0.035, "Paper")


BASE = [(0.0, 0.0), (0.62, 0.0), (0.62, 0.12), (0.55, 0.18), (0.58, 0.26), (0.45, 0.32)]
CHESS = {
    "pawn": BASE + [(0.30, 0.45), (0.22, 0.9), (0.20, 1.05), (0.36, 1.12), (0.36, 1.18), (0.20, 1.24),
                    (0.30, 1.35), (0.33, 1.5), (0.28, 1.66), (0.15, 1.76), (0.0, 1.8)],
    "rook": BASE + [(0.42, 0.5), (0.36, 1.3), (0.50, 1.45), (0.50, 1.85), (0.0, 1.85)],
    "bishop": BASE + [(0.36, 0.5), (0.22, 1.2), (0.18, 1.45), (0.36, 1.52), (0.36, 1.58), (0.20, 1.64),
                      (0.30, 1.85), (0.32, 2.05), (0.25, 2.3), (0.12, 2.45), (0.06, 2.5), (0.09, 2.56),
                      (0.0, 2.62)],
    "queen": BASE + [(0.40, 0.5), (0.24, 1.5), (0.20, 1.8), (0.42, 1.88), (0.42, 1.94), (0.22, 2.0),
                     (0.30, 2.2), (0.46, 2.55), (0.40, 2.6), (0.20, 2.62), (0.14, 2.72), (0.10, 2.8),
                     (0.0, 2.85)],
    "king": BASE + [(0.42, 0.5), (0.26, 1.6), (0.22, 1.95), (0.44, 2.03), (0.44, 2.1), (0.24, 2.16),
                    (0.34, 2.4), (0.42, 2.7), (0.20, 2.78), (0.0, 2.8)],
}


def chess_piece(kind, mat):
    lathe(CHESS[kind], 24, mat)
    if kind == "rook":
        for i in range(6):
            a = 2 * math.pi * i / 6
            obox(0.4 * math.cos(a), 0.4 * math.sin(a), 1.85, 2.08, 0.2, 0.26, a + math.pi / 2, mat)
    elif kind == "queen":
        for i in range(9):
            a = 2 * math.pi * i / 9
            spire(0.43 * math.cos(a), 0.43 * math.sin(a), 2.55, 2.78, 0.06, 6, mat)
        lathe([(0.0, 2.82), (0.1, 2.9), (0.0, 3.0)], 10, mat)
    elif kind == "king":
        box_b(-0.06, 0.06, -0.06, 0.06, 2.78, 3.35, mat)
        box_b(-0.22, 0.22, -0.06, 0.06, 3.08, 3.2, mat)


def spiral_stair():
    drum(0.0, 0.0, -0.2, 13.2, 0.35, 12, 0.0, "Stone")
    steps, rise, turn = 40, 0.32, math.radians(18)
    rail = []
    for i in range(steps):
        a = i * turn
        z = i * rise
        obox(1.15 * math.cos(a), 1.15 * math.sin(a), z, z + 0.12, 1.7, 0.62, a, "Marble")
        drum(2.0 * math.cos(a), 2.0 * math.sin(a), z + 0.12, z + 0.95, 0.025, 6, 0.0, "Gold")
    for i in range(steps * 2):
        a = i * turn / 2
        z = i * rise / 2 + 0.95
        p = Vector((2.0 * math.cos(a), 2.0 * math.sin(a), z))
        t = Vector((-math.sin(a), math.cos(a), rise / (turn * 2.0))).normalized()
        sd = Vector((math.cos(a), math.sin(a), 0.0))
        up = t.cross(sd).normalized()
        rail.append([p + sd * 0.04 + up * 0.04, p - sd * 0.04 + up * 0.04, p - sd * 0.04 - up * 0.04,
                     p + sd * 0.04 - up * 0.04])
    tube(rail, "Gold")


def stair_flight():
    for i in range(12):
        box_b(-1.0, 1.0, i * 0.36, (i + 1) * 0.36, i * 0.28 - 0.35, (i + 1) * 0.28, "Stone")
        box_b(-1.02, 1.02, i * 0.36 - 0.02, i * 0.36 + 0.04, (i + 1) * 0.28 - 0.02, (i + 1) * 0.28 + 0.01, "Gold")


def door():
    """Free-standing Gothic door frame, door ajar, light pouring from nowhere.
    Faces Blender -Y (= Godot +Z, towards a player looking down -Z)."""
    w, h = 1.7, 3.4
    M = wall_M(0.0, 0.0, -90)
    arch_ring(M, 0.0, 0.0, w, h, 0.0, 0.28, 0.35, "Stone", off=-0.175)
    arch_ring(M, 0.0, 0.0, w, h, 0.28, 0.38, 0.4, "Gold", off=-0.2)
    prism(M, arch_pts(0.0, 0.0, w, h), 0.02, "DoorLight", off=-0.15)   # behind the leaf
    hinge = Vector((w / 2, 0.0, 0.0))   # u = -x in this frame: hinge on the +X side
    R = Matrix.Translation(hinge) @ Matrix.Rotation(math.radians(-35), 4, "Z") @ Matrix.Translation(-hinge)
    MR = R @ M
    prism(MR, arch_pts(0.0, 0.0, w - 0.04, h - 0.03), 0.07, "Wood", off=0.02)
    rect(MR, 0.45, 0.6, 1.0, 1.08, 0.04, "Gold", off=0.09)
    box_b(-1.2, 1.2, -0.5, 0.5, -0.12, 0.0, "Stone")   # threshold slab


def clock():
    """Clock face toward Blender -Y (Godot +Z), origin at its centre, radius 1."""
    M = wall_M(0.0, 0.0, -90)
    disc(M, 0.0, 0.0, 1.0, 0.1, "ClockFace", n=48)
    disc(M, 0.0, 0.0, 1.05, 0.08, "Gold", n=48, off=-0.08)
    circle_ring(M, 0.0, 0.0, 1.0, 1.16, 0.2, "Gold", n=48, off=-0.04)
    for k in range(12):
        a = 2 * math.pi * k / 12
        ca, sa = math.cos(a), math.sin(a)
        L = 0.16 if k % 3 == 0 else 0.09
        hw = 0.025 if k % 3 == 0 else 0.015
        pts = [(rr * ca - s * hw * sa, rr * sa + s * hw * ca) for rr, s in ((0.92 - L, -1), (0.92, -1), (0.92, 1), (0.92 - L, 1))]
        prism(M, pts, 0.02, "Dark", off=0.1)
    for ang, L, hw in ((math.radians(150), 0.5, 0.035), (math.radians(30), 0.8, 0.022)):
        ca, sa = math.cos(ang), math.sin(ang)
        pts = [(rr * ca - s * hw * sa, rr * sa + s * hw * ca) for rr, s in ((-0.1, -1), (L, -1), (L, 1), (-0.1, 1))]
        prism(M, pts, 0.02, "Dark", off=0.12)
    disc(M, 0.0, 0.0, 0.06, 0.04, "Gold", n=12, off=0.13)


if __name__ == "__main__":
    print("Building props...")
    export([build("Chandelier", chandelier, 0.0)], "chandelier.glb")
    export([build("ChandelierHanging", chandelier, 22.0)], "chandelier_hanging.glb")
    if "--celestial-only" in sys.argv or "--chandeliers-only" in sys.argv:
        sys.exit(0)
    export([build("Chair", chair, Matrix.Identity(4))], "chair.glb")
    export([build("Table", table, Matrix.Identity(4))], "table.glb")
    export([build("Book", book, False)], "book.glb")
    export([build("OpenBook", book, True)], "open_book.glb")
    for kind in CHESS:
        for colour, mat in (("white", "ChessWhite"), ("black", "ChessBlack")):
            export([build(f"Chess_{kind}_{colour}", chess_piece, kind, mat)], f"chess_{kind}_{colour}.glb")
    export([build("SpiralStair", spiral_stair)], "spiral_stair.glb")
    export([build("StairFlight", stair_flight)], "stair_flight.glb")
    export([build("Door", door)], "door.glb")
    export([build("Clock", clock)], "clock.glb")
    print("Done.")
