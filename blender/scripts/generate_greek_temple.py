"""
Headless Blender script: the Algebra region's UPPER FLOOR. A grand floating
staircase leaves the castle hall through its far portal, climbs into the
starry void, turns, and comes back onto a stone floor laid over the hall's
vault, where an open Greek temple stands under the stars.

Reuses generate_castle_hall.py as a module (materials, primitives, hall
dimensions), so the stairs line up with the portal and the floor clears the
vault by construction. Same frame: Blender Z-up, real metres; the glTF
exporter maps Blender (x, y, z) -> Godot (x, z, -y).

Layout (Godot coords):
  upper floor  top y = 33 (vault outer apex ~31.3), x = +-24, z = -50 .. +54
  staircase    rise 0.2 / tread 0.4 (~27 deg), 6 m wide, parapets both sides
               threshold z = -49.2 .. -52 (y 0) -> A1, A2 straight out (x -3..3)
               -> turning landing y 16 (z -87.2 .. -93.2, x -3..13)
               -> B1, B2 back (x 7..13) onto the floor's edge (z = -50, y 33)
  temple       8 x 15 caryatids (26 m, 5.2 m spacing) on a 3-step
               crepis, stylobate top y = 34.35, centred z = +6; walkable steps
               at both ends (front faces the staircase arrival, -Z); pediments,
               fractured coffered ceiling, ruined inner colonnade,
               centre pedestal for Lady Justice.

Collision (simple solids, "-colonly" -> Godot StaticBody3D trimesh): every
flight is a smooth RAMP under the steps (no step jitter for the capsule;
player.gd plays the stair clips on it), landings/floor are boxes, parapets
are 1.7 m walls (higher than a jump), columns/blocks are boxes.

Outputs (godot/assets/models/castle/):
  upper_floor.glb   floor slab + staircase + parapets + hanging rocks
                    + "UpperFloorCollision-colonly"
  greek_temple.glb  temple + scattered blocks + "TempleCollision-colonly"
  icosahedron.glb   floating Platonic solid (crystal faces, gold edges)
  brazier.glb       gold tripod fire bowl (Godot adds the OmniLight)
  torch.glb         floating Olympic-style torch of the staircase: fluted gold
                    handle + flared bowl; the fire itself is Godot's reusable
                    scenes/fx/Fire.tscn (noise shader + embers + light), placed
                    at TORCH_FLAME_BASE

Materials (Godot material_swap.gd): "TempleStone" -> temple_stone.gdshader,
"TempleMarble" -> castle_marble.gdshader (warm). Others ship as glTF PBR.

Run with:
  blender --background --python blender/scripts/generate_greek_temple.py
Optional check renders (two views, not exported):
  ... generate_greek_temple.py -- --preview C:/abs/path/preview.png
"""
import bpy
import math
import os
import random
import sys
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True   # importing the castle script must not leave a __pycache__ behind
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import runpy
import hashlib

# The rig resets Blender, so bake reusable poses before creating the architecture.
rig = os.path.join(sys.path[0], "generate_lady_justice.py")
with open(rig, "rb") as source:
    version = hashlib.sha256(source.read()).hexdigest()[:12]
poses = []
if "--stairs-only" not in sys.argv:
    for i in range(6):
        cache = os.path.abspath(os.path.join(os.path.dirname(rig), "../../godot/.godot", f"muse_{version}_{i}.blend"))
        os.makedirs(os.path.dirname(cache), exist_ok=True)
        if not os.path.exists(cache):
            runpy.run_path(rig, init_globals={"CARYATID": i, "CACHE": cache})
        poses.append(cache)
if "--poses-only" in sys.argv:
    sys.exit(0)
sys.path.insert(0, os.path.dirname(rig))
import generate_castle_hall as C  # noqa: E402  (only defines things: its builds are __main__-guarded)
from generate_castle_hall import box_b, tbox, solid, lathe, tube, build, export  # noqa: E402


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


add_mat("TempleStone", (0.78, 0.72, 0.63, 1.0), 0.85)
add_mat("TempleMarble", (0.88, 0.83, 0.76, 1.0), 0.45)
add_mat("TempleShadow", (0.40, 0.34, 0.33, 1.0), 0.90)
add_mat("Rock", (0.11, 0.09, 0.14, 1.0), 0.95)
add_mat("Crystal", (0.30, 0.18, 0.75, 1.0), 0.10, 0.0, (0.55, 0.35, 1.0, 1.0), 1.5)
# brazier fire: orange, softer than the castle candles' near-white "Flame"
# torch: polished gold that still reads as gold under its own purple light
# (less metallic + a faint warm self-glow)
add_mat("TorchGold", (1.0, 0.8, 0.45, 1.0), 0.25, 0.6, (1.0, 0.72, 0.3, 1.0), 0.35)
# glowing coal bed filling the torch bowl, under the fire (dark, faint violet glow;
# bare gold there was lit flat white by the fire's light)
add_mat("TorchEmbers", (0.06, 0.02, 0.1, 1.0), 0.9, 0.0, (0.5, 0.15, 0.9, 1.0), 0.6)
add_mat("BrazierFlame", (1.0, 0.5, 0.18, 1.0), 0.5, 0.0, (1.0, 0.42, 0.1, 1.0), 2.5)
add_mat("Carrara", (1, .9, .74, 1), .23)
add_mat("RoyalRunner", (0.52, 0.006, 0.028, 1), 0.95, emit=(0.17, 0.001, 0.006, 1), strength=0.45)
add_mat("Onyx", (0.027, 0.013, 0.044, 1), 0.28, 0.3)
add_mat("Filigree", (1, 0.55, 0.12, 1), 0.27, 0.55, (1, 0.45, 0.06, 1), 0.29)


# ============================================================================
# LAYOUT
# ============================================================================
RISE, TREAD = 0.2, 0.4
FLOOR2 = 33.0                 # top of the upper floor
SLAB_B = 31.5                 # its underside
assert C.APEX + C.SHELL_T < SLAB_B, "upper floor must clear the vault"
PX, PY0, PY1 = 24.0, -54.0, 50.0          # floor extent (x = +-PX, y = PY0..PY1)
WALL_OUT = C.END_Y + C.WALL_T             # outer face of the far wall (49.8)
DEPTH = 0.9                               # thickness of flights/landings
PAR_T, PAR_H, PAR_COL = 0.35, 1.0, 1.7    # parapet thickness, height, collision height
AX0, AX1 = -C.PORTAL_GAP / 2, C.PORTAL_GAP / 2   # run A (out into the void)
BX0, BX1 = 7.0, 13.0                              # run B (back to the floor)


def flight_end(ys, d, zs, n, r=RISE, t=TREAD):
    return ys + d * (n - 1) * t, zs + n * r


# flights: (x0, x1, y_start, direction along y, z_start, risers)
A1 = (AX0, AX1, 52.0, +1, 0.0, 40)
A2 = (AX0, AX1, flight_end(*A1[2:])[0] + 4.0, +1, 8.0, 40)
LT_Y0 = flight_end(*A2[2:])[0]                       # turning landing
B1 = (BX0, BX1, LT_Y0, -1, 16.0, 40)
B2 = (BX0, BX1, flight_end(*B1[2:])[0] - 4.0, -1, 24.0, 45)
FLIGHTS = [A1, A2, B1, B2]
assert abs(flight_end(*B2[2:])[0] - PY1) < 1e-6 and abs(flight_end(*B2[2:])[1] - FLOOR2) < 1e-6, \
    "last flight must arrive exactly on the upper floor's edge"

# landings: (x0, x1, y0, y1, z_top)
LANDINGS = [
    (-3.6, 3.6, 49.2, WALL_OUT, 0.0),                               # threshold in the portal
    (AX0, AX1, WALL_OUT, A1[2], 0.0),                                # bridge to the first step
    (AX0, AX1, flight_end(*A1[2:])[0], A2[2], 8.0),                  # LA1
    (AX0, BX1, LT_Y0, LT_Y0 + 6.0, 16.0),                            # turning landing
    (BX0, BX1, B2[2], flight_end(*B1[2:])[0], 24.0),                 # LB1
]
LA1, LT, LB1 = LANDINGS[2], LANDINGS[3], LANDINGS[4]

# flat parapets: (x0, x1, y0, y1, z_base)
PARAPETS = [
    (AX0, AX0 + PAR_T, WALL_OUT, A1[2], 0.0), (AX1 - PAR_T, AX1, WALL_OUT, A1[2], 0.0),
    (AX0, AX0 + PAR_T, LA1[2], LA1[3], 8.0), (AX1 - PAR_T, AX1, LA1[2], LA1[3], 8.0),
    (AX0, BX1, LT[3] - PAR_T, LT[3], 16.0),                          # far edge
    (AX0, AX0 + PAR_T, LT[2], LT[3], 16.0), (BX1 - PAR_T, BX1, LT[2], LT[3], 16.0),
    (AX1, BX0, LT[2], LT[2] + PAR_T, 16.0),                          # between the two runs
    (BX0, BX0 + PAR_T, LB1[2], LB1[3], 24.0), (BX1 - PAR_T, BX1, LB1[2], LB1[3], 24.0),
    # upper floor rim, open where B2 arrives
    (-PX, BX0, PY1 - PAR_T, PY1, FLOOR2), (BX1, PX, PY1 - PAR_T, PY1, FLOOR2),
    # back rim (y = PY0, Godot z = +54) left OPEN: the floor runs straight on
    # into the Analysis region's black sea (Algebra.tscn > Analysis/BlackWater)
    (-PX, -PX + PAR_T, PY0, PY1, FLOOR2),
    # Sigma tunnel entrance at Godot (24, 33, -40), shared by mesh and collision.
    (PX - PAR_T, PX, PY0, 35, FLOOR2), (PX - PAR_T, PX, 45, PY1, FLOOR2),
]

# --- temple
TZ = FLOOR2
YC = -6.0                     # temple centre (Blender y)
NX, NY, SP = 8, 15, 5.2       # peristyle columns across / along, axis spacing
AX = SP * (NX - 1) / 2        # 18.2: column axes x = +-AX
AY = SP * (NY - 1) / 2        # 36.4: column axes y = YC +- AY
SX, SY = AX + 1.6, AY + 1.6   # stylobate half sizes
STEP_H, STEP_D = 0.45, 0.7    # crepis steps (too high to walk: use the stairs or jump)
ZS = TZ + 3 * STEP_H          # stylobate top (34.35)
COL_H, COL_R0, COL_R1 = 26.0, 1.32, 1.06
ZA0 = ZS + COL_H              # architrave bottom
ZA1 = ZA0 + 1.35              # frieze bottom
ZF1 = ZA1 + 1.35              # cornice bottom
ZC1 = ZF1 + 0.55              # cornice top
TANP = math.tan(math.radians(13.0))
HP = (AX + 1.6) * TANP        # pediment rise
IN_X, IN_N, IN_SP = 8.5, 9, 6.0         # ruined inner colonnade rows x = +-IN_X
TS_N = 7                                 # walkable temple steps (rise 1.35 / 7)
TS_R = 3 * STEP_H / TS_N
TS_W = 9.0                               # their half width
# (y_start, direction): front (+Y, towards the arrival), back. The last riser
# is on the stylobate edge; at that slope the ramp clears the lower crepis edges.
TEMPLE_STAIRS = [
    (YC + SY + (TS_N - 1) * TREAD, -1),
    (YC - SY - (TS_N - 1) * TREAD, +1),
]


# ============================================================================
# STAIR HELPERS (visual + matching collision from the same numbers)
# ============================================================================
def flight_profile(ys, d, zs, n, r, t, depth, top_ext=0.0):
    """(y, z) outline of a flight seen from the side: sawtooth top, sloped soffit."""
    pts = [(ys, zs)]
    for i in range(n - 1):
        z = zs + (i + 1) * r
        pts += [(ys + d * i * t, z), (ys + d * (i + 1) * t, z)]
    ye, ze = ys + d * (n - 1) * t, zs + n * r
    pts.append((ye, ze))
    if top_ext:
        pts += [(ye + d * top_ext, ze), (ye + d * top_ext, ze - depth)]
    else:
        pts.append((ye, ze - depth))
    pts.append((ys, zs - depth))
    return pts


def extrude_x(x0, x1, yz, mat):
    solid([(x0, y, z) for y, z in yz], [(x1, y, z) for y, z in yz], mat)


def runner(cx, a, b, z, rise=0):
    # Wrap the same double braid over both tread and riser.
    for offset, half, height, mat in [(0, 1.74, .023, "RoyalRunner"),
            (-1.59, .038, .027, "Filigree"), (1.59, .038, .027, "Filigree"),
            (-1.47, .013, .027, "Filigree"), (1.47, .013, .027, "Filigree")]:
        x = cx + offset
        box_b(x-half, x+half, a, b, z+.013, z+height, mat)
        if rise:
            d = 1 if b > a else -1
            box_b(x-half, x+half, a-d*height, a, z-rise, z+height, mat)


def carving(path, widths, sides=8, mat="Filigree"):
    # Transport the cross section around a scroll without twisting its flutes.
    rings = []
    axis = Vector((1, 0, 0))
    for i, point in enumerate(path):
        tangent = (path[min(i+1, len(path)-1)] - path[max(i-1, 0)]).normalized()
        if abs(axis.dot(tangent)) > .999:
            axis = tangent.orthogonal().normalized()
        axis = (axis - tangent*axis.dot(tangent)).normalized()
        normal = tangent.cross(axis)
        rings.append([point + widths[i]*(axis*math.cos(a)+normal*math.sin(a))
                      for a in (j*math.tau/sides for j in range(sides))])
    tube(rings, mat, smooth=True)


def gold_band(points, axis, width, depth=.014, closed=False):
    # Faceted ribbon with a raised centre ridge to catch a moving highlight.
    rings = []
    for i,p in enumerate(points):
        a = points[i-1] if i or closed else p
        b = points[(i+1)%len(points)] if closed or i+1<len(points) else p
        across = axis.cross(b-a).normalized()
        face = (b-a).cross(across).normalized()
        w = width(i/(len(points)-1)) if callable(width) else width
        rings.append([p+across*(u*w)+face*(v*depth) for u,v in
                      ((-1,-.5),(0,-1),(1,-.5),(1,.5),(0,1.35),(-1,.5))])
    tube(rings + rings[:1] if closed else rings,"Filigree",smooth=True)


def orbit(center, normal, radius, width, count=24):
    axis = normal.normalized()
    u = axis.orthogonal().normalized()
    v = axis.cross(u)
    gold_band([center+radius*(u*math.cos(a)+v*math.sin(a))
               for a in (math.tau*j/count for j in range(count))],axis,width,width*.62,True)


def armillary(center, side, scale):
    # Intersecting meridian, polar and ecliptic bands around an octahedral sun.
    for normal,r,w in [((0,1,0),.44,.034),((1,0,0),.41,.026),
                       ((side*.46,.23,1),.43,.032),((side*.8,1,-.55),.33,.019)]:
        orbit(center,Vector(normal),r*scale,w*scale,32)
    m = Matrix.Translation(center) @ Matrix.Scale(scale,4)
    lathe([(.026,-.49),(.026,.45),(.07,.5),(0,.64)],8,"Filigree",m,False)
    lathe([(0,-.17),(.17,0),(0,.17)],4,"Filigree",m,False)
    for j in range(12):
        a = math.tau*j/12
        ray = Vector((math.cos(a),0,math.sin(a)))*scale
        carving([center+ray*r for r in (.105,.17,.245 if j%2 else .32)],[.034,.022,.003],5)


def gallery(x, ys, ye, zs, ze, n, side):
    d = 1 if ye > ys else -1
    span = abs(ye-ys)
    def pos(t, h, inset=0):
        return Vector((x-side*inset, ys+d*t, zs+h))

    # Composite marble curb, gilt string courses and a rounded handrail.
    for h, thickness, radius, mat in [(.29,.045,.20,"Filigree"), (.34,.05,.18,"Carrara"),
                                      (.39,.035,.19,"Filigree"), (-.22,.065,.19,"Filigree")]:
        extrude_x(x-radius, x+radius, [(ys,zs+h),(ye,ze+h),
                  (ye,ze+h+thickness),(ys,zs+h+thickness)], mat)
    def rail_bend(t):
        # Match the landing cap without compressing the last few balusters.
        return .55*math.exp(-t/1.1) - .16*math.exp((t-span)/.32)

    for h, inset, radius in [(1.26,0,.115),(1.15,.087,.039),(1.15,-.087,.039),
                              (1.3,.102,.018),(1.3,-.102,.018)]:
        path = []
        for i in range(41):
            f = i/40
            # Flatten both ends where the slope meets the landing.
            bend = rail_bend(f*span)
            path.append(pos(span*f, (ze-zs)*f+h+bend, inset))
        carving(path, [radius]*len(path), 12, "Carrara" if not inset else "Filigree")

    for i in range(n):
        f = i/(n-1)
        t = span*f
        extra = rail_bend(t)
        m = Matrix.Translation(pos(t, (ze-zs)*f))
        if i%10 == 0 or i == n-1:
            h = 1.26+extra
            lathe([(.20,.24),(.2,.52),(.14,.57),(.14,h-.15),(.22,h-.08),
                   (.22,h+.07),(.13,h+.13),(.09,h+.19)], 12, "Filigree", m)
            lathe([(.15,.58),(.17,.65),(.15,h-.16)], 12, "Carrara", m)
            lathe([(.08,h+.17),(.17,h+.30),(.135,h+.42),(0,h+.64)], 10, "Filigree", m)
            if i != n-1:
                scale = 1.12 if not i else .76
                armillary(pos(t,(ze-zs)*f+h+.46+.44*scale),side,scale)
            # A crown of curved petals around each spear finial.
            for k in range(8):
                a = k*math.pi/4
                carving([pos(t,(ze-zs)*f+h+v)+Vector((math.cos(a),math.sin(a),0))*r
                         for r,v in [(.09,.15),(.18,.24),(.2,.34),(.145,.43),(.105,.49)]],
                        [.02,.049,.043,.028,.004],6)
    # Two woven panels per four-metre bay, alternating the eye and the infinite knot.
    axis = Vector((-side,0,0))
    for i in range(0,n-1,5):
        half = min(5,n-1-i)*span/(2*(n-1))
        mid = i*span/(n-1)+half
        def motif(u,v,inset=0):
            t = mid+half*u
            return pos(t,(ze-zs)*t/span+.41+v*(.76+rail_bend(t)),inset)
        center = motif(0,.5)
        orbit(center,axis,.258,.026)
        orbit(center,axis,.205,.013,20)
        if i%10 == 0:
            orbit(center,axis,.079,.026,16)
            for s in (-1,1):
                gold_band([center+Vector((.012*side,.21*math.cos(a),s*.098*math.sin(a)))
                           for a in (j*math.pi/10 for j in range(11))],axis,.019)
        else:
            gold_band([center+Vector((.037*math.cos(a),.21*math.sin(a),.09*math.sin(2*a)))
                       for a in (j*math.tau/32 for j in range(32))],axis,.024,.016,True)
        for s in (-1,1):
            # Gilded scrolls contract by the golden ratio each quarter turn.
            path = [motif(s*u,v) for u,v in ((.2,.5),(.26,.35),(.32,.23),(.39,.14),(.47,.08),(.56,.055))]
            for j in range(34):
                a = j*math.pi/12
                r = 1.618034**(-2*a/math.pi)
                path.append(motif(s*(.64+.42*r*math.sin(a)),.54-.48*r*math.cos(a),.04*r))
            gold_band(path,axis,lambda f:.052-.039*f,.023)
            gold_band([motif(s*u,v,-.028) for u,v in
                       ((0,.84),(.15,.98),(.32,.94),(.53,.71),(.77,.37),(.91,.34),(1,.50))],
                      axis,.033,.021)
            # Paired laurel leaves on the arch, with a folded central vein.
            for k in range(4):
                u=.29+.122*k
                v=.96-.145*k
                for sign in (-1,1):
                    gold_band([motif(s*(u+.17*f),v-.19*f+sign*.205*f,-.028+.064*math.sin(math.pi*f))
                               for f in (0,.25,.5,.75,1)],axis,
                              lambda f:.004+.043*math.sin(math.pi*f),.021)
            carving([motif(s,v) for v in (0,.48,1)],[.056,.032,.056],6)
        # Fit the sockets to the actual curved handrail height at each medallion.
        for s in (-1,1):
            carving([motif(0,.5+s*.5),center+Vector((0,0,s*.305)),
                     center+Vector((0,0,s*.25))],[.068,.034,.054],8)
    # Large spiralling newel and smaller counter-scroll, mirrored on each side.
    for t, h, radius, sign in ((-.68,1.12,.69,1),(-.28,.62,.40,-1)):
        path, widths = [], []
        for j in range(51):
            f = j/50
            a = math.pi*.5 + sign*f*math.tau*1.38
            r = radius*(1-.89*f)
            path.append(pos(t+r*math.cos(a), h+r*math.sin(a), .09+.13*f))
            widths.append(radius*(.205-.14*f))
        carving(path,widths,12)
        for offset in (-.72,.72):
            carving([p+Vector((-side*w*.78,0,offset*w*.63)) for p,w in zip(path,widths)],
                    [w*.23 for w in widths])
    carving([pos(-.68,1.81,.09), pos(-.35,1.83,.04), pos(0,1.81)], [.14,.13,.115],12)
    # Fan of tapered leaves rising from the stepped base.
    foot = Matrix.Translation(pos(-.67,0,.1))
    lathe([(.40,0),(.40,.09),(.33,.15),(.35,.21),(.25,.33),(.16,.55)],16,"Filigree",foot)
    for i in range(-4,5):
        path, widths = [], []
        for j in range(13):
            f = j/12
            path.append(pos(-.67+.149*i*f, .2+(.93-.09*abs(i))*f,
                            .23+.19*math.sin(f*math.pi)+.12*f))
            widths.append(.014+.07*math.sin(math.pi*f)**.65)
        carving(path,widths)


def flight_visual(x0, x1, ys, d, zs, n, r=RISE, t=TREAD, depth=DEPTH, top_ext=0.0,
                  mat="TempleStone", parapets=True):
    ye, ze = ys + d * (n - 1) * t, zs + n * r
    extrude_x(x0, x1, flight_profile(ys, d, zs, n, r, t, depth, top_ext), "Carrara" if parapets else mat)
    # gold nosing on every step edge (also catches the eye in the dark)
    nx0, nx1 = (x0 + PAR_T, x1 - PAR_T) if parapets else (x0, x1)
    for i in range(n):
        y, z = ys + d * i * t, zs + (i + 1) * r
        if not parapets:
            box_b(nx0, nx1, y - d * 0.02, y + d * 0.05, z - 0.03, z + 0.012, "Gold")
            continue
        # Bow the exposed ends of the first treads while keeping the runner straight.
        for side in (-1,1):
            def edge(u,front,h):
                bow = .125*max(0,1-i/6)**2*u*u
                return ((x0+x1)/2+side*(1.74+u*((nx1-nx0)/2-1.74)),
                        y-d*(front+bow),z+h)
            samples = [j/8 for j in range(9)] if i<6 else [0,1]
            profile = [(-.16,-.002),(.016,.003),(.033,-.006),(.041,-.021),
                       (.034,-.037),(.009,-.05),(.009,-r),(-.16,-r)]
            tube([[edge(u,p,h) for p,h in profile] for u in samples],"Carrara")
            tube([[edge(u,.039+.009*math.cos(a),-.023+.009*math.sin(a))
                   for a in (k*math.pi/4 for k in range(8))] for u in samples],"Filigree",True)
    if parapets:
        for i in range(n):
            y = ys + d*i*t
            runner((x0+x1)/2, y, y+d*(t if i<n-1 else .005), zs+(i+1)*r, r)
        for px0, px1 in ((x0, x0 + PAR_T), (x1 - PAR_T, x1)):
            extrude_x(px0, px1, [(ys, zs - depth), (ye, ze - depth), (ye, ze + .33), (ys, zs + .33)],
                      "TempleMarble")
            gallery((px0+px1)/2, ys, ye, zs, ze, n, -1 if px0 == x0 else 1)


def flight_collision(x0, x1, ys, d, zs, n, r=RISE, t=TREAD, parapets=True):
    """Ramp along the step NOSINGS: from one tread before the first riser (at
    floor level) to the last riser (exactly where the landing starts, at its
    level), so it meets both floors flush: no lip for the capsule to catch on
    (feet ride 0..r above the treads, unnoticeable)."""
    ye, ze = ys + d * (n - 1) * t, zs + n * r
    a, b = ys - d * t, ye
    extrude_x(x0, x1, [(a, zs), (b, ze), (b, ze - 0.6), (a, zs - 0.6)], None)
    if parapets:
        for px0, px1 in ((x0, x0 + PAR_T), (x1 - PAR_T, x1)):
            extrude_x(px0, px1, [(ys, zs - 0.5), (ye, ze - 0.5), (ye, ze + PAR_COL), (ys, zs + PAR_COL)], None)


def parapet_visual(x0, x1, y0, y1, z):
    box_b(x0, x1, y0, y1, z, z + PAR_H, "TempleMarble")
    box_b(x0 - 0.05, x1 + 0.05, y0 - 0.05, y1 + 0.05, z + PAR_H, z + PAR_H + 0.07, "Gold")


def stalactite(rng, cx, cy, ztop, length, radius):
    """Jagged hanging rock under a floating slab (dreamcore floating-island feel)."""
    rings = []
    for k in range(6):
        f = k / 5.0
        rr = radius * (1.0 - f) ** 0.8 + 0.06
        z = ztop + 0.3 - length * f
        ring = []
        for j in range(7):
            a = 2 * math.pi * j / 7 + rng.uniform(-0.2, 0.2)
            q = rr * rng.uniform(0.75, 1.2)
            ring.append((cx + q * math.cos(a), cy + q * math.sin(a), z))
        rings.append(ring)
    tube(rings, "Rock")


# ============================================================================
# 1. UPPER FLOOR + GRAND STAIRCASE
# ============================================================================
def build_upper_floor():
    # floor slab over the hall, gilded edge band
    box_b(-PX, PX, PY0, PY1, SLAB_B, FLOOR2, "TempleStone")
    box_b(-PX - 0.05, PX + 0.05, PY0 - 0.05, PY1 + 0.05, FLOOR2 - 0.32, FLOOR2 - 0.18, "Gold")
    for x0, x1, y0, y1, z in LANDINGS:
        box_b(x0, x1, y0, y1, z - DEPTH, z, "Carrara")
    for f in FLIGHTS:
        flight_visual(*f)
    runner(0, 49.2, A1[2], 0)
    runner(0, LA1[2]+.005, LA1[3], 8)
    runner(10, LB1[2], LB1[3]-.005, 24)
    runner(10, PY1-4, PY1-.005, FLOOR2)
    for x in (0, 10):
        runner(x, LT_Y0+.005 if x == 0 else LT_Y0, LT_Y0+1.26, 16)
    box_b(-1.74,11.74,LT_Y0+1.26,LT_Y0+4.74,16.013,16.023,"RoyalRunner")
    for edge in (1.59, 1.47):
        w = .038 if edge == 1.59 else .013
        for x in (-edge,10+edge):
            box_b(x-w,x+w,LT_Y0+1.26,LT_Y0+3+edge,16.023,16.027,"Filigree")
        for lo,hi,y in [(-edge,10+edge,3+edge),(edge,10-edge,3-edge)]:
            box_b(lo,hi,LT_Y0+y-w,LT_Y0+y+w,16.023,16.027,"Filigree")
        for x in (edge,10-edge):
            box_b(x-w,x+w,LT_Y0+1.26,LT_Y0+3-edge-w,16.023,16.027,"Filigree")
    for p in PARAPETS:
        parapet_visual(*p)

    rng = random.Random(5)
    # rocks hanging under the floor where it overhangs the hall (sides, back)
    for side in (-1, 1):
        for k in range(6):
            stalactite(rng, side * rng.uniform(16.5, 22.5), -46.0 + k * 17.0 + rng.uniform(-3, 3), SLAB_B,
                       rng.uniform(3.0, 9.0), rng.uniform(1.2, 2.4))
    for x in (-10.0, 0.0, 10.0):
        stalactite(rng, x + rng.uniform(-2, 2), -52.3, SLAB_B, rng.uniform(3.0, 7.0), 1.4)
    # ... and under the landings out in the void
    for x0, x1, y0, y1, z in (LA1, LT, LT, LT, LB1):
        stalactite(rng, rng.uniform(x0 + 1.5, x1 - 1.5), rng.uniform(y0 + 1.2, y1 - 1.2), z - DEPTH,
                   rng.uniform(2.0, 5.0), rng.uniform(0.8, 1.5))


def build_upper_floor_collision():
    box_b(-PX, PX, PY0, PY1, SLAB_B, FLOOR2, None)
    for x0, x1, y0, y1, z in LANDINGS:
        box_b(x0, x1, y0, y1, z - 0.6, z, None)
    for f in FLIGHTS:
        flight_collision(*f)
    for x0, x1, y0, y1, z in PARAPETS:
        box_b(x0, x1, y0, y1, z, z + PAR_COL, None)


# ============================================================================
# 2. GREEK TEMPLE
# ============================================================================
def fluted_ring(x, y, z, r, flutes=20, depth=0.045, jag=None):
    """Doric shaft section: shallow concave flutes meeting in sharp arrises."""
    m = flutes * 3
    pts = []
    for k in range(m):
        th = 2 * math.pi * k / m
        rr = r * (1.0 - depth * math.sin(math.pi * (k % 3) / 3.0))
        pts.append((x + rr * math.cos(th), y + rr * math.sin(th), z + (jag(th) if jag else 0.0)))
    return pts


def column(x, y, h, r0, r1, broken_at=None, rng=None):
    """Fluted shaft with a leaf crown on the outer order.
    broken_at: shaft snapped at that height with a jagged top, no capital."""
    s = r1 / 0.74
    ech, aba = 0.55 * s, 0.42 * s
    outer = r1 == COL_R1
    if outer:
        ech = 2.45
    hs = h - ech - aba
    top = hs if broken_at is None else min(broken_at, hs)
    rings = []
    for t in (0.0, 0.15, 0.35, 0.55, 0.75, 0.9, 1.0):
        z = t * hs
        if z > top:
            break
        rr = r0 + (r1 - r0) * t + 0.02 * r0 * math.sin(math.pi * t)   # entasis
        rings.append(fluted_ring(x, y, ZS + z, rr))
    if broken_at is not None:
        t = top / hs
        rr = r0 + (r1 - r0) * t
        ph = rng.uniform(0, 6.28)
        rings.append(fluted_ring(x, y, ZS + top, rr,
                                 jag=lambda th: 0.18 * math.sin(3 * th + ph) + 0.08 * math.sin(7 * th)))
        tube(rings, "TempleMarble", smooth=True)
        return
    tube(rings, "TempleMarble", smooth=True)
    zt = ZS + hs
    M = Matrix.Translation((x, y, 0.0))
    lathe([(r1 * 1.01, zt), (r1 * 1.01, zt + 0.08)], 24, "Gold", M)                       # necking ring
    lathe([(r1 * 0.98, zt + 0.08), (r1 * 1.15, zt + 0.08 + ech * 0.3), (r1 * 1.4, zt + 0.08 + ech * 0.7),
           (r1 * 1.55, zt + ech)], 24, "TempleMarble", M)                                 # echinus
    a = r1 * 1.62
    if outer:
        # Tiered foot and gilded fillets frame the long flutes.
        lathe([(1.58, ZS), (1.58, ZS+.24), (1.42, ZS+.34), (1.37, ZS+.68),
               (1.51, ZS+.8), (1.32, ZS+1)], 32, "TempleMarble", M)
        for level, radius in ((ZS+.36, 1.46), (ZS+.92, 1.43), (zt-.32, 1.12)):
            lathe([(radius, level), (radius, level+.09)], 32, "Gold", M)
        # Two staggered tiers of pointed leaves curl out from the bell.
        for tier in range(2):
            for i in range(12):
                angle = math.tau * (i + .5*tier) / 12
                leaf = M @ Matrix.Rotation(angle, 4, "Z")
                z = zt + .78*tier
                r = r1 + .26*tier
                rings = []
                for dz, dr, width in ((0,-.08,.12), (.55,.23,.32), (1.12,.42,.24),
                                      (1.34,.64,.12), (1.21,.76,.025)):
                    rings.append([leaf @ Vector((r+dr+u, v, z+dz)) for u,v in
                                  ((.13,0), (0,width), (-.1,0), (0,-width))])
                tube(rings, "TempleMarble" if tier else "Gold", smooth=True)
        box_b(x-a, x+a, y-a, y+a, zt+ech-.12, zt+ech, "Gold")
    box_b(x - a, x + a, y - a, y + a, zt + ech, zt + ech + aba, "TempleMarble")           # abacus


def ring_box(hx_o, hy_o, hx_i, hy_i, z0, z1, mat):
    """Rectangular frame around the temple centre (entablature courses)."""
    box_b(-hx_o, hx_o, YC + hy_i, YC + hy_o, z0, z1, mat)
    box_b(-hx_o, hx_o, YC - hy_o, YC - hy_i, z0, z1, mat)
    box_b(-hx_o, -hx_i, YC - hy_i, YC + hy_i, z0, z1, mat)
    box_b(hx_i, hx_o, YC - hy_i, YC + hy_i, z0, z1, mat)


def triglyph_positions(a, n):
    """Over every column axis and mid-span; the corner ones pushed to the corner."""
    ps = [-a + k * SP / 2 for k in range(2 * (n - 1) + 1)]
    ps[0], ps[-1] = -(a + 0.58), a + 0.58
    return ps


def sphere(cx, cy, cz, r, mat, segs=16):
    lathe([(r * math.sin(math.pi * k / 8), cz - r * math.cos(math.pi * k / 8)) for k in range(9)],
          segs, mat, Matrix.Translation((cx, cy, 0.0)))


def peristyle_axes():
    for i in range(NX):
        for j in range(NY):
            if i in (0, NX - 1) or j in (0, NY - 1):
                yield -AX + i * SP, YC - AY + j * SP


def inner_columns():
    """(x, y, broken height or None) of the ruined inner rows, deterministic."""
    rng = random.Random(3)
    out = []
    for side in (-1, 1):
        for k in range(IN_N):
            y = YC + (k - (IN_N - 1) / 2) * IN_SP
            out.append((side * IN_X, y, rng.uniform(1.2, 5.5) if rng.random() < 0.4 else None))
    return out


def fallen_drums():
    """Drums lying next to the broken inner columns: (matrix, radius, length)."""
    rng = random.Random(4)
    out = []
    for x, y, broken in inner_columns():
        if broken is None:
            continue
        for _ in range(rng.choice((1, 2))):
            a = rng.uniform(0, 2 * math.pi)
            px = x + math.cos(a) * rng.uniform(1.6, 3.0)
            px = math.copysign(min(max(abs(px), 2.8), AX - 1.6), px)
            py = y + math.sin(a) * rng.uniform(1.6, 3.0)
            r, L = 0.55, rng.uniform(1.0, 1.6)
            M = (Matrix.Translation((px, py, ZS + r)) @ Matrix.Rotation(rng.uniform(0, math.pi), 4, "Z")
                 @ Matrix.Rotation(math.pi / 2, 4, "X"))
            out.append((M, r, L))
    return out


def rubble():
    """Broken blocks strewn over the floor around the temple: (matrix, sx, sy, sz)."""
    rng = random.Random(11)
    out = []
    while len(out) < 26:
        if rng.random() < 0.6:   # most of them close to the crepis, like a real ruin
            side = rng.choice(("x", "y"))
            if side == "x":
                x = math.copysign(SX + 1.4 + rng.uniform(0.6, 3.0), rng.uniform(-1, 1))
                y = YC + rng.uniform(-SY, SY)
            else:
                x = rng.uniform(-SX, SX)
                y = YC + math.copysign(SY + 1.4 + rng.uniform(0.6, 3.0), rng.uniform(-1, 1))
        else:
            x, y = rng.uniform(-PX + 1.5, PX - 1.5), rng.uniform(PY0 + 1.5, PY1 - 1.5)
        if abs(x) < SX + 2.0 and abs(y - YC) < SY + 2.0:
            continue                                    # on the crepis
        if 3.5 < x < 16.5 and y > 36.0:
            continue                                    # staircase arrival
        if abs(x) < TS_W + 2.0 and (YC + SY < y < YC + SY + 9.0 or YC - SY - 9.0 < y < YC - SY):
            continue                                    # temple steps
        if abs(x) > PX - 1.2 or y < PY0 + 1.2 or y > PY1 - 1.2:
            continue
        sx, sy, sz = rng.uniform(0.5, 1.6), rng.uniform(0.4, 1.0), rng.uniform(0.3, 0.9)
        M = Matrix.Translation((x, y, TZ)) @ Matrix.Rotation(rng.uniform(0, math.pi), 4, "Z")
        out.append((M, sx, sy, sz))
    return out


for name, color in (("Parian", (1.,.987,.955)),
                    ("Electrum", (.94,.54,.14)), ("Basalt", (.055,.055,.10))):
    add_mat(name, (*color, 1), .5)

muses, figures = [], []
for cache in poses:
    with bpy.data.libraries.load(cache) as (src, dst):
        dst.objects = src.objects
    muse = dst.objects[0]
    for slot in muse.material_slots:
        slot.material = C.MATS[slot.material.name.split(".")[0]]
    muses.append(muse)

# A freshly baked pose can leave duplicate material names in Blender.
# Godot matches the exported slot names exactly, including numeric suffixes.
for name in ("Parian", "Electrum"):
    C.MATS[name].rename(name, mode='ALWAYS')


def instrument(center, frame, index, size):
    # Six variations of each discipline. Curves are solid gold wire in local space.
    kind, n = index % 9, 2 + index // 9
    def point(x, y, z):
        return center + frame @ Vector((x,y,z))*size

    def line(points, radius=.025, mat="Electrum"):
        carving(points, [radius*size]*len(points), 5, mat)

    def curve(fn, steps=48, **kw):
        line([point(*fn(math.tau*k/steps)) for k in range(steps+1)], **kw)

    def gem(p, r=.09, mat="Glint"):
        sphere(*p, r*size, mat, 10)

    c, s = math.cos, math.sin
    if kind == 0:  # Orrery, with an inclined ecliptic
        gem(center,.22)
        for k in range(8):
            r = .34 + .094*k
            def orbit(t):
                return (r*c(t), r*s(t)*.67, r*s(t)*.74 + .04*c(t+n)*k)
            curve(orbit, 32, radius=.014)
            gem(point(*orbit(k*2.4+n)), .05+.042*(k in (4,5)), "Prism" if k%2 else "Crystal")
    elif kind == 1:  # Double helix
        def strand(t, a):
            return (.42*c(t*n+a), .42*s(t*n+a), t/math.pi-1)
        for a in (0, math.pi):
            curve(lambda t: strand(t,a), 80, radius=.05)
        for k in range(17):
            line([point(*strand(math.tau*k/16,a)) for a in (0,math.pi)], mat="Prism")
    elif kind == 2:  # Kepler's nested solids
        for j in range(2):
            pts = [point(.64*c(t), .64*s(t), z) for z in (-.68,.68)
                   for t in (math.tau*k/(n+1)+j*.55 for k in range(n+1))]
            for k,p in enumerate(pts):
                line([p,pts[k-n-1],pts[(k+1)%len(pts)]])
                gem(p,.06)
    elif kind == 3:  # Torus knots
        curve(lambda t: ((.68+.29*c((n+1)*t))*c(n*t), .36*s((n+1)*t),
                         (.68+.29*c((n+1)*t))*s(n*t)), 160, radius=.061)
    elif kind == 4:  # The hourglass
        for sign in (-1,1):
            curve(lambda t: (.57*c(t),.57*s(t),sign*.85), radius=.055)
            gem(point(0,0,.49*sign),.25,"Prism")
        for k in range(n+4):
            a = math.tau*k/(n+4)
            line([point(.57*c(a)*i,.57*s(a)*i,.85*i) for i in (-1,1)])
    elif kind == 5:  # Rose curves
        curve(lambda t: (c(t)*s(n*t),.17*c(n*t),s(t)*s(n*t)), 144, radius=.044)
        gem(center,.16)
    elif kind == 6:  # Armillary sphere
        for k in range(n):
            a = math.pi*k/n
            curve(lambda t: (c(a)*c(t),s(a)*c(t),s(t)))
        gem(center,.44,"Crystal")
    elif kind == 7:  # Harmonic motion
        curve(lambda t: (.83*c(n*t),.3*s(t),.85*s((n+1)*t+.4)), 160, radius=.043)
    else:  # Phyllotaxis
        for k in range(n+2):
            curve(lambda t: (.15*t*c(t+math.tau*k/(n+2)),.04*t,.15*t*s(t+math.tau*k/(n+2))))
        gem(center,.15)


def pedestal(mood, tones):
    from math import sin, cos, tau
    stone = "BearerStone"
    lathe([(1.89,0),(1.89,.18),(1.81,.25),(1.7,.26),(1.79,.35),
           (1.79,.42),(1.69,.5),(1.53,.54),(1.46,.68),(1.55,.72),
           (1.55,.79),(1.42,.84)],48,stone)
    lathe([(1.39,3.64),(1.43,3.7),(1.43,3.78),(1.29,3.83),
           (1.4,4.27),(1.69,4.68),(1.86,4.74),(1.86,4.8),
           (1.78,4.83),(1.93,4.89),(1.93,4.96)],48,stone)

    def radial(a,r,z):
        return Vector((r*sin(a),-r*cos(a),z))

    # Folded, scalloped leaves in staggered whorls, curling back at the tips.
    for z,r,h,n,offset in ((.79,1.42,.92,16,0),(3.78,1.3,.73,12,.5),
                           (3.92,1.31,.8,12,0)):
        for i in range(n):
            rings=[]
            height=h*.58 if z<1 and i in (0,1,n-1) else h
            for t,w,d in ((0,.45,-.08),(.24,.91,.08),(.39,.65,.13),
                          (.52,1,.19),(.64,.62,.22),(.76,.79,.27),
                          (.95,.4,.39),(.98,.24,.49),(.94,.035,.57)):
                rings.append([radial(tau*(i+offset+u*w*.54)/n,r+d+v,z+t*height)
                              for u,v in ((-1,-.08),(-.45,0),(0,-.045),(.45,0),
                                          (1,-.08),(0,-.18))])
            tube(rings,stone,True)
            angle=tau*(i+offset)/n
            carving([radial(angle,r+d,z+t*height) for t,d in
                     ((0,-.04),(.24,.08),(.52,.19),(.76,.27),(.95,.39),(.98,.5))],
                    [.035,.043,.045,.04,.027,.008],6,stone)
    for i in range(8):
        a = tau*(i+.5)/8
        for side in (-1,1):
            path=[radial(a-side*.12,1.38,4.02)]
            for j in range(18):
                t=j/17
                b=-2.6+t*7.9
                radius=.33-.29*t
                path.append(radial(a+side*(.14+radius*cos(b)/1.8),
                                   1.82+.08*t,4.47+radius*sin(b)))
            carving(path,[.07]+[.096-.06*j/17 for j in range(18)],6,stone)

    # Two shared arrangements. The outer heads lean away from the central cry.
    # Azimuth, height, size, roll, upward tilt and expression.
    blooms=(
        (-.32,1.72,.44,.34,.06,2),(.075,1.56,.43,-.15,-.06,0),(.42,1.84,.47,-.36,.11,3),
        (-.78,2.23,.42,-.59,.18,0),(-.43,2.39,.51,-.31,.1,1),
        (0,2.46,.63,-.14,.14,4),(.43,2.53,.48,.35,.06,2),(.78,2.32,.43,.58,.15,1),
        (-.45,3.12,.47,-.51,.21,4),(-.08,3.32,.44,-.19,.19,3),(.32,3.22,.49,.5,.23,0))
    # Sculpt one radial height field. Fine samples cover only the carved sector.
    import numpy as np
    a=np.r_[np.linspace(-1.22,1.22,245),np.linspace(1.22,tau-1.22,49)[1:-1]][None,:]
    h=np.linspace(.78,3.81,211)[:,None]
    radius=np.interp(h,[.78,1,3.68,3.81],[1.48,1.45,1.31,1.38])
    relief=np.zeros_like(h+a)
    shade=np.zeros_like(relief)
    for angle,z,size,roll,lift,expression in blooms:
        if mood:
            angle,roll=-angle,-roll
            expression=(2,3,1,0,4)[expression]
        dx=(a-angle)*1.44/size
        dz=(h-z)/size
        x=abs(dx*cos(roll)-dz*sin(roll))
        y=dx*sin(roll)+dz*cos(roll)-lift*.28
        def oval(cx,cy,w,t):
            return np.exp(-((x-cx)/w)**2-((y-cy)/t)**2)
        # Broad shoulders of stone taper into the flutes around each mask.
        jaw=np.clip(-y/.58,0,1)
        base=oval(0,0,.49-.095*jaw-.035*(size>.5),.78)
        face=.27*base+.068*oval(.285,-.055,.16,.165)+.09*oval(0,-.61,.245,.2)
        still=expression in (1,2)
        strain=0 if still else 1
        # A single blank almond of marble nested in a shallow socket.
        u=(x-.212)/.126
        v=(y-.14-.008*u)/.074
        distance=np.sqrt(u*u+v*v+.95*u*u*v*v)
        eye=np.maximum(0,1-distance**2)
        socket=oval(.212,.15,.17,.126)
        face+=.053*eye-.042*socket
        eye_shadow=.19*socket*(1-eye)+.21*np.exp(-((distance-1)/.32)**2)
        face+=.076*oval(0,.055,.094,.28)+.108*oval(0,-.095,.115,.103)
        face+=.058*oval(.105,-.12,.06,.052)-.05*oval(.077,-.145,.034,.024)
        # A continuous lip rim surrounds a bowl, or a quiet horizontal seam.
        w,t=((.15,.122),(.162,.016),(.148,.014),(.125,.151),(.17,.198))[expression]
        line=-.35-t*.44-(.012+.012*strain)*(x/w)**2
        d=np.sqrt((x/w)**2+((y-line)/t)**2)
        cavity=np.clip((1.08-d)*3,0,1)
        face+=.046*oval(0,line,.23,t+.07)
        if still:
            face-=.024*oval(0,line,.17,.025)
        else:
            face+=.026*np.exp(-((d-1.09)/.25)**2)-.14*cavity
        # Smooth maximum melts adjacent cheeks together without ridges.
        face*=size
        blend=np.minimum(.045,np.minimum(face,relief))
        weight=np.clip(.5+(face-relief)/(2*blend+1e-10),0,1)
        relief+=weight*(face-relief)+blend*weight*(1-weight)
        shade=np.maximum(shade,(.48 if still else .96)*cavity+eye_shadow)
    flutes=.065*abs(np.sin(12*a))*np.exp(-45*relief)
    r=radius*(1-flutes)+relief
    start=len(C.cur.bm.verts)
    tube(np.stack((r*np.sin(a),-r*np.cos(a),np.broadcast_to(h,r.shape)),axis=-1).tolist(),stone,True)
    for i,value in enumerate(shade.flat):
        if value>.01:
            tones[start+i]=1-float(value)


plinths=[]
if muses:
    import firebearer
    from mathutils.bvhtree import BVHTree
    add_mat("BearerStone",(.94,.92,.86,1),.45)
    tree=C.MATS["BearerStone"].node_tree
    ao=tree.nodes.new("ShaderNodeVertexColor")
    ao.layer_name="AO"
    tree.links.new(ao.outputs["Color"],tree.nodes["Principled BSDF"].inputs["Base Color"])
    for mood in range(2):
        tones={}
        plinth=build("Relief",pedestal,mood,tones)
        firebearer.occlusion(plinth.data,sys.modules[__name__])
        # Deep recesses exceed the short ambient occlusion ray length.
        colors=plinth.data.color_attributes.active_color.data
        for i,factor in tones.items():
            value=colors[i].color[0]*factor
            colors[i].color=(value,value,value,1)
        # Collapse redundant samples on the plain back and between features.
        simplify=plinth.modifiers.new("Carved stone","DECIMATE")
        simplify.ratio=.32
        bpy.context.view_layer.objects.active=plinth
        bpy.ops.object.modifier_apply(modifier=simplify.name)
        plinths.append(plinth.data)
        bpy.data.objects.remove(plinth,do_unlink=True)


def caryatid(x,y,h,yaw,index):
    if not muses:
        return
    # The end rows are interleaved in peristyle_axes. Stagger both rows.
    pose=(round((x+AX)/SP)+(3 if y<YC else 0))%6 if abs(y-YC)>AY-.1 else (index+2)%6
    ob = muses[pose].copy()
    bpy.context.collection.objects.link(ob)
    figures.append(ob)
    scale = h/26
    # Exclude lifted hands from the bearing surface below the capital.
    crown=max(v.co.z for v in ob.data.vertices if abs(v.co.y)<.22 and abs(v.co.x)<.15)
    base = ZS + 5.2*scale
    # Turn alternate figures toward the centre of each pair.
    yaw += (-.16,.08,-.14,-.08,.16,.14)[pose]
    rot = Matrix.Rotation(yaw,3,'Z')
    ob.location = (x,y,base)
    ob.rotation_euler.z = yaw
    ob.scale = ((7.45+.12*(index%5))*scale,9*scale,17.9*scale/crown)
    frame = rot @ Matrix.Diagonal(ob.scale)
    # The forward foot projects beyond the drum. Fit the cap to the posed feet.
    feet = [frame @ v.co for v in ob.data.vertices if v.co.z < .06]
    dx = max(1.95*scale,max(abs(v.x) for v in feet)+.12*scale)
    dy = max(1.95*scale,max(abs(v.y) for v in feet)+.12*scale)
    box_b(x-dx,x+dx,y-dy,y+dy,base-.31*scale,base+.075*scale,"Parian")
    def world(v):
        return ob.location + frame @ Vector(v)

    def mould(profile,mat):
        lathe([(r*scale,z*scale) for r,z in profile],32,mat,Matrix.Translation((x,y,ZS)))

    relief=bpy.data.objects.new("Relief",plinths[(index//2+index)%len(plinths)])
    bpy.context.collection.objects.link(relief)
    relief.location=(x,y,ZS)
    # Face the approaches on the end rows and the central aisle on the sides.
    relief.rotation_euler.z=yaw if abs(y-YC)>AY-.1 else yaw+math.pi
    relief.scale=(scale,)*3
    figures.append(relief)
    mould([(1.02,22.94),(1.18,23.22),(1.13,23.6),(1.72,24.45),
           (1.8,24.83),(1.61,25.24)],"Parian")
    for z,r in ((23.25,1.22),(24.65,1.83),(25.12,1.72)):
        mould([(r,z),(r,z+.14)],"Electrum")
    w = 1.94*scale
    box_b(x-w,x+w,y-w,y+w,ZS+25.2*scale,ZS+h,"Basalt")
    teeth = 9+index%8
    for k in range(teeth):
        a = math.tau*k/teeth
        carving([Vector((x+r*scale*math.cos(a),y+r*scale*math.sin(a),ZS+z*scale))
                 for r,z in ((1.13,23.5),(1.56,24.18),(1.74,24.6))],
                [.04*scale,.16*scale,.025*scale],5,"Electrum")
    primary=("R","L","R","R","L","L")[pose]
    for side in "RL":
        hand = world(ob[side])
        axis = (frame @ Vector(ob[side+"axis"])).normalized()*scale
        if side==primary and pose in (1,2,3,5):
            # Mount the ornament on the outside of the lifted fist, clear of the cornice.
            axis=-axis
        reach=1.38 if pose in (0,4) else 1.84
        head = hand-axis*(reach if side==primary else .85)
        mount = Matrix.Translation(hand) @ (-axis).to_track_quat('Z','Y').to_matrix().to_4x4()
        if side==primary:
            lathe([(.13,-.81),(.17,-.72),(.09,-.61),(.09,.64),(.18,.72),
                   (.12,.89),(.07,reach)],12,"Electrum",mount)
            instrument(head,rot,index,(.88 if pose in (0,4) else 1.05)*scale)
        elif pose in (0,3):
            # A rolled manuscript, with gilded rollers beyond the grip.
            lathe([(.135,-1.02),(.135,1.02)],20,"Parian",mount)
            for sign in (-1,1):
                lathe([(.16,sign+.09*k) for k in (-1,1)],16,"Electrum",mount)
                sphere(*(hand+axis*sign*1.14),.12,"Electrum",12)
        elif pose in (1,5):
            # The chains hang vertically regardless of wrist orientation.
            head+=rot @ Vector((0,-.85,0))
            carving([head,hand-axis*.85,hand+axis*.62],[.07,.09,.09],10,"Electrum")
            drop=Vector((0,0,1))
            for j in range(3):
                a=math.tau*j/3
                rim=head+Vector((.47*math.cos(a),.47*math.sin(a),-1.39))
                carving([head,rim],[.026]*2,6,"Electrum")
            lathe([(.14,-1.68),(.42,-1.53),(.52,-1.39),(.49,-1.34)],24,
                  "Electrum",Matrix.Translation(head))
            sphere(*(head-drop*1.24),.32,"Crystal",16)
        else:
            # Sceptre with a faceted crystal and a counterweight.
            lathe([(.08,-1.4),(.13,-1.31),(.09,-1.19),(.09,.68),
                   (.26,.81),(.18,.92)],12,"Electrum",mount)
            lathe([(.13,.87),(.28,1.1),(.2,1.35),(0,1.75)],6,"Crystal",mount,False)


def broken_ceiling():
    # Square coffers with three stepped reveals and a carved eight-petal boss.
    stone = "TempleMarble"
    z = ZF1
    for i in range(-4, 4):
        for j in range(-7, 7):
            x, y = (i+.5)*SP, YC+(j+.5)*SP
            if max(abs(x), abs(y-YC)) < 2*SP:
                continue
            box_b(x-2.6,x+2.6,y-2.6,y+2.6,z,z+.54,stone)
            for r, depth, width in ((2.6,.68,.23),(2.37,.46,.13),(2.24,.27,.15),(2.09,.12,.08)):
                for sign in (-1,1):
                    a,b = sign*r,sign*(r-width)
                    box_b(x+a,x+b,y-r,y+r,z-depth,z,stone)
                    box_b(x-r+width,x+r-width,y+a,y+b,z-depth,z,stone)
            for k in range(8):
                a = math.pi*k/4
                petal = [(x+u*math.cos(a)-v*math.sin(a),y+u*math.sin(a)+v*math.cos(a))
                         for u,v in ((.1,0),(.68,.21),(1.24,0),(.68,-.21))]
                solid([(u,v,z-.03) for u,v in petal],
                      [(x+.94*(u-x),y+.94*(v-y),z-.16) for u,v in petal],stone)
            sphere(x,y,z,.27,stone,10)

    # Rasterize the very same broken slabs into a light cookie (Godot X,Z).
    import struct, zlib
    size = 512
    pixels = [bytearray([255])*size for _ in range(size)]
    extent = 2*SP
    def slab(poly, depth):
        solid([(x,YC-v,z-depth) for x,v in poly],[(x,YC-v,z+.54) for x,v in poly],stone)
        p = [((x/extent+1)*size/2,(v/extent+1)*size/2) for x,v in poly]
        for row in range(size):
            h = row+.5
            hits = sorted(round(x+(h-y)*(u-x)/(v-y)) for (x,y),(u,v) in zip(p,p[1:]+p[:1])
                          if min(y,v) <= h < max(y,v))
            for a,b in zip(hits[::2],hits[1::2]):
                pixels[row][a:b] = bytes(b-a)
    rng = random.Random(801)
    edges = []
    for k in range(96):
        t = -1+2*(k%24)/24
        x,v = ((1,t),(-t,1),(-1,-t),(t,-1))[k//24]
        r = (6.2+.65*math.sin(k*.39)+rng.uniform(-.72,.72))/math.hypot(x,v)
        edges.append([Vector((x,v))*s for s in (r,7.95,9.23,extent)])
        for m in (1,2):
            edges[-1][m] += Vector((rng.uniform(-.24,.24),rng.uniform(-.24,.24)))
    def lip(k,side):
        # Split selected seams into tapering fissures, ending at the intact beams.
        width = {3:.22,14:.13,28:.28,40:.15,54:.21,69:.12,78:.24,90:.15}.get(k%96,0)
        return [tuple(p+(q-p).normalized()*width*f) for p,q,f in
                zip(edges[k%96],edges[(k+side)%96],(1,.52,.73,0))]
    for k in range(96):
        slab(lip(k,1)+lip(k+1,-1)[::-1],rng.uniform(.12,.48))
    def chunk(tag,data):
        return struct.pack(">I",len(data))+tag+data+struct.pack(">I",zlib.crc32(tag+data))
    path = os.path.join(sys.path[0],"../../godot/shaders/temple_aperture.png")
    with open(path,"wb") as out:
        out.write(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",size,size,8,0,0,0,0))
                  +chunk(b"IDAT",zlib.compress(b"".join(b"\0"+row for row in pixels)))+chunk(b"IEND",b""))


def build_temple():
    # --- crepis (3 steps) + walkable steps at both ends
    for k in range(3):
        g = (2 - k) * STEP_D
        box_b(-SX - g, SX + g, YC - SY - g, YC + SY + g, TZ + k * STEP_H, TZ + (k + 1) * STEP_H, "TempleStone")
    for ys, d in TEMPLE_STAIRS:
        flight_visual(-TS_W, TS_W, ys, d, TZ, TS_N, r=TS_R, depth=1.3, top_ext=0.6, parapets=False)

    # --- peristyle + ruined inner rows
    for i,(x,y) in enumerate(peristyle_axes()):
        yaw = (math.pi if y>YC else 0) if abs(y-YC)>AY-.1 else math.copysign(math.pi/2,x)
        caryatid(x,y,COL_H,yaw,i)
    rng = random.Random(9)
    inner = inner_columns()
    for x, y, broken in inner:
        if broken:
            column(x, y, 14.0, 0.62, 0.5, broken, rng)
        else:
            caryatid(x,y,14.,-math.copysign(math.pi/2,x),len(figures))
    # architrave pieces still spanning between two standing inner columns
    zi = ZS + 14.0
    for side in (-1, 1):
        row = [c for c in inner if c[0] == side * IN_X]
        for a, b in zip(row, row[1:]):
            if a[2] is None and b[2] is None:
                box_b(side * IN_X - 0.8, side * IN_X + 0.8, a[1] - 0.8, b[1] + 0.8, zi, zi + 0.9, "TempleMarble")
                box_b(side * IN_X - 0.83, side * IN_X + 0.83, a[1] - 0.83, b[1] + 0.83, zi + 0.9, zi + 0.98, "Gold")
    for M, r, L in fallen_drums():
        lathe([(r, -L / 2), (r, L / 2)], 18, "TempleMarble", M)

    # --- entablature: architrave, taenia, frieze (triglyphs + metopes), cornice
    ring_box(AX + 1.1, AY + 1.1, AX - 1.1, AY - 1.1, ZA0, ZA1 - 0.14, "TempleMarble")
    ring_box(AX + 1.16, AY + 1.16, AX - 1.16, AY - 1.16, ZA1 - 0.14, ZA1, "TempleMarble")
    ring_box(AX + 0.98, AY + 0.98, AX - 0.98, AY - 0.98, ZA1, ZF1, "TempleShadow")
    f_o = 1.08                                    # triglyph face offset from the column axes
    for s in (-1, 1):
        for y in triglyph_positions(AY, NY):      # long sides
            x0, x1 = s * (AX + 0.9), s * (AX + f_o)
            box_b(x0, x1, YC + y - 0.4, YC + y + 0.4, ZA1, ZF1, "TempleMarble")
            for g in (-0.13, 0.13):
                box_b(x1, s * (AX + f_o + 0.01), YC + y + g - 0.04, YC + y + g + 0.04, ZA1 + 0.1, ZF1 - 0.15,
                      "TempleShadow")
        for x in triglyph_positions(AX, NX):      # short sides
            y0, y1 = YC + s * (AY + 0.9), YC + s * (AY + f_o)
            box_b(x - 0.4, x + 0.4, y0, y1, ZA1, ZF1, "TempleMarble")
            for g in (-0.13, 0.13):
                box_b(x + g - 0.04, x + g + 0.04, y1, YC + s * (AY + f_o + 0.01), ZA1 + 0.1, ZF1 - 0.15,
                      "TempleShadow")
    ring_box(AX + 1.6, AY + 1.6, AX - 1.0, AY - 1.0, ZF1, ZC1, "TempleMarble")
    ring_box(AX + 1.63, AY + 1.63, AX + 1.3, AY + 1.3, ZF1 + 0.06, ZF1 + 0.14, "Gold")

    # Recessed gold ribbon and projecting dentils under the cornice.
    ring_box(AX+1.19, AY+1.19, AX-1.19, AY-1.19, ZA1-.18, ZA1-.06, "Gold")
    for side in (-1, 1):
        for i in range(-35, 36):
            x = i * SP / 10
            y = YC + side * (AY + 1.22)
            box_b(x-.15, x+.15, y-.26, y+.26, ZF1-.28, ZF1, "TempleMarble")
        for i in range(-70, 71):
            x = side * (AX + 1.22)
            y = YC + i * SP / 10
            box_b(x-.26, x+.26, y-.15, y+.15, ZF1-.28, ZF1, "TempleMarble")

    # --- pediments (tympanum + raking cornices) and acroteria at both ends
    hw = AX + 1.3
    for s in (-1, 1):
        tri = [(-hw, ZC1), (hw, ZC1), (hw, ZC1 + 0.2), (0.0, ZC1 + 0.2 + hw * TANP), (-hw, ZC1 + 0.2)]
        y0, y1 = YC + s * (AY + 0.68), YC + s * (AY - 0.3)
        solid([(x, y0, z) for x, z in tri], [(x, y1, z) for x, z in tri], "TempleShadow")
        ya, yb = YC + s * (AY + 1.6), YC + s * (AY - 0.6)
        for half in (-1, 1):
            xo = half * (AX + 1.6)
            rk = [(xo, ZC1), (0.0, ZC1 + HP), (0.0, ZC1 + HP + 0.6), (xo, ZC1 + 0.6)]
            solid([(x, ya, z) for x, z in rk], [(x, yb, z) for x, z in rk], "TempleMarble")
            sphere(half * (AX + 1.2), YC + s * (AY + 1.1), ZC1 + 0.6 + 0.4, 0.4, "Gold")
        sphere(0.0, YC + s * (AY + 1.1), ZC1 + HP + 0.6 + 0.6, 0.6, "Gold")

    broken_ceiling()

    # --- centre pedestal for the double-scale statue
    box_b(-3.4, 3.4, YC - 3.4, YC + 3.4, ZS, ZS + 1.0, "TempleMarble")
    box_b(-3.44, 3.44, YC - 3.44, YC + 3.44, ZS + 0.82, ZS + 0.9, "Gold")
    box_b(-3.7, 3.7, YC - 3.7, YC + 3.7, ZS + 1.0, ZS + 1.25, "TempleMarble")

    # --- broken blocks on the floor around the temple
    for i, (M, sx, sy, sz) in enumerate(rubble()):
        tbox(M, -sx / 2, sx / 2, -sy / 2, sy / 2, 0.0, sz, "TempleMarble" if i % 3 == 0 else "TempleStone")


def build_temple_collision():
    for k in range(3):
        g = (2 - k) * STEP_D
        box_b(-SX - g, SX + g, YC - SY - g, YC + SY + g, TZ, TZ + (k + 1) * STEP_H, None)
    for ys, d in TEMPLE_STAIRS:
        flight_collision(-TS_W, TS_W, ys, d, TZ, TS_N, r=TS_R, parapets=False)
    for x, y in peristyle_axes():
        box_b(x - 1.61, x + 1.61, y - 1.61, y + 1.61, ZS, ZS + 5.2, None)
    for x, y, broken in inner_columns():
        r = .62 if broken else .89
        box_b(x-r, x+r, y-r, y+r, ZS, ZS + min(broken or 4.0, 4.0), None)
    for M, r, L in fallen_drums():
        tbox(M, -r, r, -r, r, -L / 2, L / 2, None)
    box_b(-3.7, 3.7, YC - 3.7, YC + 3.7, ZS, ZS + 1.25, None)
    for M, sx, sy, sz in rubble():
        tbox(M, -sx / 2, sx / 2, -sy / 2, sy / 2, 0.0, sz, None)


# ============================================================================
# 3. PROPS
# ============================================================================
def rod(p0, p1, w, mat):
    """Square-section bar between two points (tripod legs, polyhedron edges)."""
    p0, p1 = Vector(p0), Vector(p1)
    d = (p1 - p0).normalized()
    a = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized() * w
    b = d.cross(a).normalized() * w
    tube([[p + a + b, p - a + b, p - a - b, p + a - b] for p in (p0, p1)], mat)


def icosahedron(R=2.4):
    """Plato's 'water' solid, hovering over the temple's pedestal."""
    phi = (1 + 5 ** 0.5) / 2
    raw = [(-1, phi, 0), (1, phi, 0), (-1, -phi, 0), (1, -phi, 0), (0, -1, phi), (0, 1, phi),
           (0, -1, -phi), (0, 1, -phi), (phi, 0, -1), (phi, 0, 1), (-phi, 0, -1), (-phi, 0, 1)]
    P = [Vector(v).normalized() * R for v in raw]
    F = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2),
         (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5),
         (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    bm = C.cur.bm
    V = [bm.verts.new(p) for p in P]
    C._faces([bm.faces.new([V[i] for i in f]) for f in F], "Crystal")
    edges = {tuple(sorted((f[i], f[(i + 1) % 3]))) for f in F for i in range(3)}
    for i, j in edges:
        rod(P[i] * 1.01, P[j] * 1.01, 0.07, "Gold")
    for p in P:
        C.drum(p.x, p.y, p.z - 0.12, p.z + 0.12, 0.14, 8, 0.0, "Gold")


def brazier():
    """Gold tripod fire bowl, origin on the floor. Light comes from Godot."""
    for k in range(3):
        a = 2 * math.pi * k / 3
        rod((0.55 * math.cos(a), 0.55 * math.sin(a), 0.0), (0.26 * math.cos(a), 0.26 * math.sin(a), 1.25),
            0.035, "Gold")
    lathe([(0.0, 1.16), (0.3, 1.2), (0.55, 1.35), (0.66, 1.55), (0.6, 1.57), (0.5, 1.44), (0.0, 1.44)],
          20, "Gold")
    lathe([(0.0, 1.42), (0.38, 1.46), (0.42, 1.66), (0.3, 1.96), (0.12, 2.26), (0.0, 2.48)], 12, "BrazierFlame")


# Height (above the torch origin) where Fire.tscn sits: just under the bowl's
# rim, so the fire rises out of the bowl. Keep in sync with Algebra.tscn.
TORCH_FLAME_BASE = 1.5


def torch(royal=False):
    """Olympic-style torch (reference: the user's torch image), origin at the
    bottom of the handle; it floats in Godot (floater.gd), light added there."""
    # handle: fluted, tapering DOWN like a hand-held torch
    lathe([(0.0, 0.0), (0.05, 0.015), (0.075, 0.06)], 16, "TorchGold")
    rings = []
    for k in range(5):
        z = 0.06 + 1.14 * k / 4
        rings.append(fluted_ring(0.0, 0.0, z, 0.075 + 0.055 * k / 4, flutes=14, depth=0.1))
    tube(rings, "TorchGold", smooth=True)
    # collar rings + flared bowl
    lathe([(0.15, 1.2), (0.158, 1.24), (0.15, 1.28)], 24, "TorchGold")
    lathe([(0.135, 1.28), (0.135, 1.32)], 24, "TorchGold")
    lathe([(0.12, 1.32), (0.17, 1.40), (0.27, 1.49), (0.40, 1.57), (0.50, 1.63), (0.52, 1.66),
           (0.47, 1.67), (0.38, 1.60), (0.0, 1.52)], 28, "TorchGold")
    lathe([(0.0, 1.59), (0.46, 1.652), (0.0, 1.61)], 28, "BrazierFlame" if royal else "TorchEmbers")
    if royal:
        lathe([(.085,.18),(.105,.32),(.14,1.08),(.13,1.16)], 12, "Onyx")
        for h in (.28,.36,1.04,1.12):
            lathe([(.09,h-.035),(.154,h),(.09,h+.035)], 16, "Filigree")
        for i in range(12):
            a = math.tau*i/12
            m = Matrix.Translation((.47*math.cos(a), .47*math.sin(a), 1.62))
            lathe([(0,-.08),(.072,.04),(0,.31 if i%2 else .19)], 6, "Filigree", m, False)
    # (no fire geometry: real-looking fire is a shader in Godot, scenes/fx/Fire.tscn)


# ============================================================================
# BUILD + (optional) PREVIEW + EXPORT
# ============================================================================
print("Building upper floor + Greek temple...")
upper = build("UpperFloor", build_upper_floor)
upper_col = build("UpperFloorCollision-colonly", build_upper_floor_collision)
temple = build("GreekTemple", build_temple)
temple_col = build("TempleCollision-colonly", build_temple_collision)
ico = build("Icosahedron", icosahedron)
braz = build("Brazier", brazier)
torch_obj = build("Torch", torch)

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if "--preview" in argv:
    out = argv[argv.index("--preview") + 1]
    scene = bpy.context.scene
    for o in (upper_col, temple_col):
        o.hide_render = True
    ico.location = (0.0, YC, ZS + 6.5)
    braz.location = (11.0, YC + 18.0, ZS)
    sun = bpy.data.lights.new("PreviewSun", "SUN")
    sun.energy = 3.0
    sun.color = (1.0, 0.78, 0.6)
    sun_obj = bpy.data.objects.new("PreviewSun", sun)
    scene.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = (math.radians(55), 0.0, math.radians(140))
    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    try:
        bg = world.node_tree.nodes["Background"]
        bg.inputs["Color"].default_value = (0.12, 0.1, 0.25, 1.0)
        bg.inputs["Strength"].default_value = 0.8
    except (AttributeError, KeyError):
        world.color = (0.12, 0.1, 0.25)
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            pass
    scene.render.resolution_x, scene.render.resolution_y = 1280, 720
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 24
    cam_data.clip_end = 1000.0
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    base, ext = os.path.splitext(out)
    # a: from the void, looking back at the staircase and the temple
    # b: standing on the arrival plaza (eye height), looking at the facade
    for tag, loc, target in (("a", (55.0, 125.0, 34.0), (0.0, 35.0, 20.0)),
                             ("b", (9.0, 46.0, FLOOR2 + 1.7), (0.0, 20.0, ZS + 8.0)),
                             # c: close-up of a corner capital + entablature
                             ("c", (AX + 7.0, YC + AY + 6.0, ZS + 10.5), (AX, YC + AY, ZS + 11.8))):
        cam.location = loc
        cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = f"{base}_{tag}{ext}"
        bpy.ops.render.render(write_still=True)
        print(f"Preview written to: {scene.render.filepath}")
    bpy.data.objects.remove(cam, do_unlink=True)
    bpy.data.objects.remove(sun_obj, do_unlink=True)
    ico.location = braz.location = (0.0, 0.0, 0.0)

if "--temple-only" in argv:
    export([temple, temple_col, *figures], "greek_temple.glb")
    sys.exit(0)

export([upper, upper_col], "upper_floor.glb")
if "--floor-only" in argv:
    sys.exit(0)
export([build("RoyalTorch", lambda: torch(True))], "royal_torch.glb")
if "--stairs-only" in argv:
    sys.exit(0)
export([temple, temple_col, *figures], "greek_temple.glb")
export([ico], "icosahedron.glb")
export([braz], "brazier.glb")
export([torch_obj], "torch.glb")
print("Done.")
