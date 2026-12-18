"""
Headless Blender script: LADY JUSTICE, the gilded bronze statue standing on
the centre pedestal of the Algebra region's Greek temple (replaces the
floating icosahedron). Reference: the classic blindfolded Justitia, scales
raised in her right hand, sword lowered in her left, flowing chiton, plinth.

How it is made:
  1. FIGURE   realistic female base mesh (Blender Studio "Human Base Meshes"
              bundle v1.4.1, CC0 public domain, saved as
              blender/assets/body_female_realistic.blend with its multires
              sculpt). No rig ships with it, so this script finds the joints
              (limb centrelines, fingers split by connected components),
              builds a skeleton, auto-weights it, poses it (contrapposto,
              raised right arm, fists) and applies the pose.
  2. DRAPERY  chiton built from ring lofts ray-cast around the posed body
              (fabric clings to the bent knee, bridges between the legs,
              hangs from the bust), fluted folds, wind on the hem, blousing
              over a knotted girdle, shoulder straps, a mantle falling from
              the right shoulder behind her to the left side.
  3. HAIR     sculpted: grooved wavy cap swept back into a coiled chignon,
              ringlets falling on the shoulders.
  4. ATTRIBUTES blindfold (knotted, tails), balance scales (column through
              the right fist, beam, chains of links, pans), sword through the
              left fist (fullered blade, guard, grip, pommel), rocky ground
              and a moulded square plinth.
  5. PATINA   everything joined into one mesh; ambient occlusion baked into
              vertex colour (Cycles) for statue_gold.gdshader (Godot) to
              darken crevices like real polished bronze.

Frame: Blender Z-up, real metres, statue scaled by SCALE; origin = bottom
centre of the plinth; she faces -Y (= Godot +Z).

Output: godot/assets/models/castle/lady_justice.glb: mesh "LadyJustice"
(materials "StatueGold" + "StatueBase", vertex colour = baked AO) and
"LadyJusticeCollision-colonly" (2 boxes).

Run with:
  blender --background --python blender/scripts/generate_lady_justice.py
Optional check renders (not exported, skips the slow AO bake unless --bake):
  ... generate_lady_justice.py -- --preview C:/abs/path/preview.png [--bake]
"""
import bpy
import bmesh
import math
import os
import random
import sys
from mathutils import Matrix, Quaternion, Vector, noise
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
BODY_BLEND = os.path.join(ROOT, "blender", "assets", "body_female_realistic.blend")
OUT = os.path.join(ROOT, "godot", "assets", "models", "castle", "lady_justice.glb")
ARGV = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
BEARER = "--firebearer" in ARGV
if BEARER:
    sys.path.insert(0, HERE)
    import firebearer
    BODY_BLEND = os.path.join(ROOT, "blender", "assets", "body_male_realistic.blend")

SCALE = 5.2          # 1.64 m base body -> an imposing ~8.5 m figure (temple columns 12 m;
                     # the scales stay ~1 m under the roof tie beam above the pedestal)
PEDESTAL_HALF = 1.85 # temple centre pedestal top half-size (m, generate_greek_temple.py):
                     # the plinth is fitted to it so it never overhangs
SUBDIV = 2           # multires level baked into the figure (2 keeps the face sculpt)

# character frame (the base mesh faces -Y, her right hand side is -X)
F = Vector((0.0, -1.0, 0.0))   # forward
R = Vector((-1.0, 0.0, 0.0))   # her right
L = -R                         # her left
U = Vector((0.0, 0.0, 1.0))    # up


def V(*parts):
    """Normalized weighted sum of axes: V((0.5, R), (0.8, U))."""
    v = Vector()
    for w, a in parts:
        v += w * a
    return v.normalized()


def upd():
    bpy.context.view_layer.update()


def activate(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


# ============================================================================
# 1a. FIGURE: load the base mesh
# ============================================================================
bpy.ops.wm.read_factory_settings(use_empty=True)
with bpy.data.libraries.load(BODY_BLEND) as (src, dst):
    dst.objects = list(src.objects)
for o in dst.objects:
    bpy.context.scene.collection.objects.link(o)
BODY = bpy.data.objects["GEO-body_male_realistic" if BEARER else "GEO-body_female_realistic"]
EYES = [o for o in dst.objects if o is not BODY]
upd()
BASE = [v.co.copy() for v in BODY.data.vertices]       # A-pose cage (multires level 0)
ADJ = [[] for _ in BASE]
for e in BODY.data.edges:
    a, b = e.vertices
    ADJ[a].append(b)
    ADJ[b].append(a)


def slab(g, axis, hw, rad, idx=None):
    """Centroid of the cage verts in a thin slab across `axis` at g (limb centreline)."""
    acc, n = Vector(), 0
    for i in (idx if idx is not None else range(len(BASE))):
        d = BASE[i] - g
        t = d.dot(axis)
        if abs(t) < hw and (d - t * axis).length < rad:
            acc += BASE[i]
            n += 1
    return acc / n if n else g


def components(ids):
    ids, seen, out = set(ids), set(), []
    for i in ids:
        if i in seen:
            continue
        stack, comp = [i], []
        seen.add(i)
        while stack:
            v = stack.pop()
            comp.append(v)
            for w in ADJ[v]:
                if w in ids and w not in seen:
                    seen.add(w)
                    stack.append(w)
        out.append(comp)
    return [c for c in out if len(c) > 8]


# ============================================================================
# 1b. FIGURE: joints (right side measured, left side mirrored)
# ============================================================================
def mirror(p):
    return Vector((-p.x, p.y, p.z))


def find_joints():
    J = {}
    # trunk (spine sits behind the slab centroid)
    for name, z in (("hips", 0.93), ("spine", 1.04), ("chest", 1.20), ("neck", 1.40), ("head", 1.50)):
        c = slab(Vector((0, 0, z)), U, 0.01, 0.2)
        J[name] = Vector((0.0, c.y + 0.02, z))
    J["head_top"] = Vector((0.0, J["head"].y - 0.01, 1.64))
    # arm (A-pose guesses from the silhouette, refined to the centreline)
    J["clav"] = Vector((-0.025, 0.01, 1.39))
    J["shoulder"] = Vector((-0.165, 0.01, 1.335))
    e0, w0 = Vector((-0.245, 0.02, 1.06)), Vector((-0.335, 0.0, 0.855))
    if BEARER:
        J["shoulder"] = Vector((-.185,0,1.355))
        J["neck"].z, J["head"].z, J["head_top"].z = 1.43,1.54,1.69
        e0,w0 = Vector((-.274,.004,1.113)),Vector((-.363,-.055,.9))
    J["elbow"] = slab(e0, (e0 - J["shoulder"]).normalized(), 0.008, 0.06)
    J["wrist"] = slab(w0, (w0 - J["elbow"]).normalized(), 0.006, 0.045)
    # leg
    J["hip"] = Vector((-0.09, 0.0, 0.86))
    J["knee"] = slab(Vector((-0.11, 0.015, 0.47)), U, 0.008, 0.08)
    J["ankle"] = slab(Vector((-0.11, 0.035, 0.09)), U, 0.006, 0.05)
    J["ankle"].y -= 0.005
    J["ball"] = Vector((J["ankle"].x - 0.005, -0.085, 0.025))
    J["toe"] = Vector((J["ankle"].x - 0.01, -0.165, 0.02))
    find_fingers(J)
    for k in list(J):
        if k not in ("hips", "spine", "chest", "neck", "head", "head_top"):
            J[k + ".R"] = J[k]
            J[k + ".L"] = mirror(J.pop(k))
    return J


FINGERS = ("index", "middle", "ring", "little")


def find_fingers(J):
    W = J["wrist"]
    hand = [i for i, p in enumerate(BASE) if p.x < -0.25 and p.z < W.z + 0.02 and (p - W).length < 0.24]
    tip = max(hand, key=lambda i: (BASE[i] - W).length)
    a = (BASE[tip] - W).normalized()
    hand = [i for i in hand if (BASE[i] - W).dot(a) > -0.01]
    s = {i: (BASE[i] - W).dot(a) for i in hand}
    thumb, fingers = None, None
    t = 0.02
    while t < (0.18 if BEARER else 0.14) and fingers is None:
        comps = components([i for i in hand if s[i] > t])
        if thumb is None and len(comps) >= 2:
            thumb = min(comps, key=len)
        if thumb is not None:
            th = set(thumb)
            rest = [c for c in comps if not (set(c) & th) and len(c) > 15]
            if len(rest) == 4:
                fingers = rest
        t += 0.004
    assert thumb and fingers, "finger detection failed"
    print(f"[rig] fingers split at s={t:.3f}, sizes {[len(c) for c in fingers]}, thumb {len(thumb)}")

    # The splayed fingers only separate near their ends, so each component is
    # used for its TIP and DIRECTION only; the knuckle (MCP, inside the palm)
    # is placed an anatomical length back from the tip (female hand, 1.64 m).
    def tip_dir(comp):
        c = sum((BASE[i] for i in comp), Vector()) / len(comp)
        tp = BASE[max(comp, key=lambda i: (BASE[i] - W).length)]
        return tp, (tp - c).normalized(), c

    tt, td, tc = tip_dir(thumb)
    found = sorted((tip_dir(c) for c in fingers), key=lambda f: (f[2] - tc).length)  # index nearest the thumb
    for name, (tp, d, _c), length in zip(FINGERS, found, (0.088, 0.096, 0.091, 0.074)):
        mcp = tp - d * length
        J[name + "1"] = mcp
        J[name + "2"] = slab(mcp + d * 0.48 * length, d, 0.004, 0.011)   # phalanges ~ 1 : 0.62 : 0.45
        J[name + "3"] = slab(mcp + d * 0.78 * length, d, 0.004, 0.010)
        J[name + "_tip"] = tp - d * 0.004
    cmc = tt - td * 0.10                                   # metacarpal 45 %, proximal 31 %, distal 24 %
    J["thumb1"] = cmc
    J["thumb2"] = slab(cmc + td * 0.045, td, 0.004, 0.013)
    J["thumb3"] = slab(cmc + td * 0.076, td, 0.004, 0.011)
    J["thumb_tip"] = tt - td * 0.004


J = find_joints()


# ============================================================================
# 1c. FIGURE: skeleton + automatic weights
# ============================================================================
def build_rig():
    ad = bpy.data.armatures.new("Rig")
    arm = bpy.data.objects.new("Rig", ad)
    bpy.context.scene.collection.objects.link(arm)
    activate(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = ad.edit_bones

    def bone(name, h, t, parent=None):
        b = eb.new(name)
        b.head, b.tail = J[h], J[t]
        if parent:
            b.parent = eb[parent]
        return b

    bone("hips", "hips", "spine")
    bone("spine", "spine", "chest", "hips")
    bone("chest", "chest", "neck", "spine")
    bone("neck", "neck", "head", "chest")
    bone("head", "head", "head_top", "neck")
    for s in ("R", "L"):
        bone(f"clav.{s}", f"clav.{s}", f"shoulder.{s}", "chest")
        bone(f"uparm.{s}", f"shoulder.{s}", f"elbow.{s}", f"clav.{s}")
        bone(f"farm.{s}", f"elbow.{s}", f"wrist.{s}", f"uparm.{s}")
        bone(f"hand.{s}", f"wrist.{s}", f"middle1.{s}", f"farm.{s}")
        for f in ("thumb",) + FINGERS:
            bone(f"{f}1.{s}", f"{f}1.{s}", f"{f}2.{s}", f"hand.{s}")
            bone(f"{f}2.{s}", f"{f}2.{s}", f"{f}3.{s}", f"{f}1.{s}")
            bone(f"{f}3.{s}", f"{f}3.{s}", f"{f}_tip.{s}", f"{f}2.{s}")
        bone(f"thigh.{s}", f"hip.{s}", f"knee.{s}", "hips")
        bone(f"shin.{s}", f"knee.{s}", f"ankle.{s}", f"thigh.{s}")
        bone(f"foot.{s}", f"ankle.{s}", f"ball.{s}", f"shin.{s}")
        bone(f"toe.{s}", f"ball.{s}", f"toe.{s}", f"foot.{s}")
    bpy.ops.object.mode_set(mode="OBJECT")
    # heat weights on the cage; multires stays first in the stack, the armature
    # modifier is appended after it (so the sculpt is deformed, not lost)
    bpy.ops.object.select_all(action="DESELECT")
    BODY.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    if BEARER:
        BODY.modifiers[-1].use_deform_preserve_volume = True
    for s in ("R", "L"):
        hand_weights(s)
    print(f"[rig] weighted {len(BODY.vertex_groups)} groups")
    for e in EYES:                                    # eyeballs ride on the head bone
        mw = e.matrix_world.copy()
        e.parent, e.parent_type, e.parent_bone = arm, "BONE", "head"
        e.matrix_world = mw
    return arm


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * t)).length


ARM_BONES = {"farm", "hand"} | {f"{f}{k}" for f in ("thumb",) + FINGERS for k in (1, 2, 3)}


def hand_weights(s):
    """Heat weighting bleeds between the touching fingers, so hand verts get
    nearest-segment weights instead (each finger is its own tube; at a joint
    the two segments are equally near -> 50/50 blend = a smooth knuckle).
    Within 1.5 cm past the wrist the result fades into the heat weights."""
    W = J[f"wrist.{s}"]
    a = (J[f"middle1.{s}"] - W).normalized()
    segs = [(f"hand.{s}", W, J[f"{f}1.{s}"]) for f in FINGERS]
    for f in ("thumb",) + FINGERS:
        pts = [J[f"{f}1.{s}"], J[f"{f}2.{s}"], J[f"{f}3.{s}"], J[f"{f}_tip.{s}"]]
        segs += [(f"{f}{k + 1}.{s}", pts[k], pts[k + 1]) for k in range(3)]
    vgs = BODY.vertex_groups
    names = {g.index: g.name for g in vgs}
    for i, p in enumerate(BASE):
        sx = (p - W).dot(a)
        if sx < 0.0 or (p - W).length > 0.24 or (p.x < 0) != (s == "R"):
            continue
        old = {names[g.group]: g.weight for g in BODY.data.vertices[i].groups}
        if sum(w for n, w in old.items() if n.split(".")[0] in ARM_BONES) < 0.5:
            continue                                    # hip / thigh verts near the A-pose wrist
        acc = {}
        for name, s0, s1 in segs:
            w = 1.0 / (seg_dist(p, s0, s1) ** 4 + 1e-12)
            acc[name] = acc.get(name, 0.0) + w
        top = sorted(acc.items(), key=lambda kv: -kv[1])[:2]
        tot = sum(w for _, w in top)
        k = min(1.0, sx / 0.015)                        # fade in past the wrist
        new = {n: (1 - k) * old.get(n, 0.0) for n in old}
        for n, w in top:
            new[n] = new.get(n, 0.0) + k * w / tot
        for n in old:
            vgs[n].remove([i])
        for n, w in new.items():
            if w > 1e-4:
                (vgs.get(n) or vgs.new(name=n)).add([i], w, "REPLACE")


ARM = build_rig()
P = ARM.pose.bones


# ============================================================================
# 1d. FIGURE: pose (world-space rotations about each bone's head)
# ============================================================================
def rot(name, axis, deg):
    pb = P[name]
    h = pb.head.copy()
    Rm = Matrix.Rotation(math.radians(deg), 4, Vector(axis).normalized())
    pb.matrix = Matrix.Translation(h) @ Rm @ Matrix.Translation(-h) @ pb.matrix
    upd()


def rot_q(name, q):
    pb = P[name]
    h = pb.head.copy()
    pb.matrix = Matrix.Translation(h) @ q.to_matrix().to_4x4() @ Matrix.Translation(-h) @ pb.matrix
    upd()


def bdir(name):
    return (P[name].tail - P[name].head).normalized()


def aim(name, d):
    """Turn bone `name` (and its chain) so head -> tail points along d."""
    rot_q(name, bdir(name).rotation_difference(Vector(d).normalized()))


def frame(x, y):
    x = x.normalized()
    y = (y - y.dot(x) * x).normalized()
    return Matrix((x, y, x.cross(y))).transposed()


def knuckles(s):
    return P[f"little1.{s}"].head - P[f"index1.{s}"].head


def palm_normal(s):
    n = bdir(f"hand.{s}").cross(knuckles(s)).normalized()
    inward = -R if s == "R" else R               # A-pose palms face the thighs
    return n if n.dot(inward) > 0 else -n


def grip_axis(s):
    """Axis of a held rod in a power grip: oblique to the knuckle line, from
    the index knuckle toward the heel of the hand on the little-finger side."""
    return (knuckles(s).normalized() - 0.45 * bdir(f"hand.{s}")).normalized()


def orient_hand(s, point, grip):
    """Hand so its grip axis = grip (exactly) and wrist -> middle knuckle is
    as close as possible to point. The twist part
    about the forearm goes to the two forearm bones (pronation, no candy-
    wrapper wrist): the upper arm and forearm turn about their own axes
    (shoulder rotation + pronation), only the remaining bend is at the wrist."""
    def needed():
        return (frame(grip, point) @ frame(grip_axis(s), bdir(f"hand.{s}")).inverted()).to_quaternion()
    # all the twist goes to the forearm (pronation / supination): the upper
    # arm's roll is already set by the elbow crease (see arm()), so turning it
    # here would fold the elbow the wrong way
    for bone, share in ((f"farm.{s}", 1.0),):
        q = needed()
        t = bdir(f"farm.{s}")
        v = Vector((q.x, q.y, q.z))
        tw = Quaternion((q.w, *(v.dot(t) * t))).normalized()
        ang = tw.angle if Vector((tw.x, tw.y, tw.z)).dot(t) >= 0 else -tw.angle
        if ang > math.pi:
            ang -= 2 * math.pi
        rot(bone, bdir(bone), math.degrees(ang) * share)
        print(f"[arm.{s}] forearm twist {math.degrees(ang) * share:+.0f} deg")
    rot_q(f"hand.{s}", needed())


def crease(s):
    """Posed elbow-crease direction of the upper arm (perpendicular to it).
    In the A-pose rest the palms face the thighs: the crease faces forward."""
    b = ARM.data.bones[f"uparm.{s}"]
    c = (P[f"uparm.{s}"].matrix.to_3x3() @ b.matrix_local.to_3x3().inverted()) @ F
    a = bdir(f"uparm.{s}")
    return (c - c.dot(a) * a).normalized()


def perp(v, axis):
    return (v - v.dot(axis) * axis).normalized()


def signed_angle(u, v, axis):
    return math.degrees(math.atan2(u.cross(v).dot(axis), u.dot(v)))


def arm(s, up_dir, fa_dir, little, dev):
    """Anatomical arm + power grip (replaces free hand targets, which gave
    sprained wrists and a reversed elbow):
    - the upper arm is rolled so the elbow crease faces the bend (or, for an
      almost straight arm, the thumb side = neutral forearm), then the elbow
      bends as a true hinge;
    - the held rod's axis is DERIVED from the forearm: in a fist it crosses
      the palm at a fixed angle to the hand, so the hand is only deviated by
      `dev` degrees in the palm plane (+ ulnar = toward the little finger,
      - radial), never bent past the wrist's natural range.
    little = rough direction of the little-finger side of the fist."""
    up = Vector(up_dir).normalized()
    fa = Vector(fa_dir).normalized()
    aim(f"uparm.{s}", up)
    a = bdir(f"uparm.{s}")
    bend = fa - fa.dot(a) * a
    thumb = -perp(Vector(little), fa)
    w = min(1.0, max(0.0, (bend.length - 0.09) / 0.26))   # ~5 deg .. ~20 deg of elbow flexion (smooth01 is defined later)
    tgt = perp(bend.normalized() * w + perp(thumb, a) * (1 - w) if bend.length > 1e-4 else thumb, a)
    roll = signed_angle(crease(s), tgt, a)
    rot(f"uparm.{s}", a, roll)
    aim(f"farm.{s}", fa)
    if BEARER and s == "R":
        # The open hand is oriented directly in pose(), without a fist twist.
        return
    # hand dir h = forearm deviated in the palm plane; rod axis g at the hand's
    # own (rest) angle A from h, on the little-finger side
    f = bdir(f"farm.{s}")
    p = perp(Vector(little), f)
    A = math.acos(max(-1, min(1, grip_axis(s).dot(bdir(f"hand.{s}")))))
    d = math.radians(dev)
    h = math.cos(d) * f + math.sin(d) * p
    ph = -math.sin(d) * f + math.cos(d) * p
    g = math.cos(A) * h + math.sin(A) * ph
    orient_hand(s, h, g)
    print(f"[arm.{s}] elbow flex {math.degrees(a.angle(f)):.0f} deg (crease.bend {crease(s).dot(f):+.2f}), "
          f"shoulder roll {roll:+.0f}, wrist bend {math.degrees(f.angle(bdir(f'hand.{s}'))):.0f}, "
          f"rod {tuple(round(c, 2) for c in grip_axis(s))}")


def fist(s):
    """Curl the fingers toward the palm, thumb wrapped over them."""
    n = palm_normal(s)
    for f, (a1, a2, a3) in zip(FINGERS, ((70, 88, 45), (76, 90, 45), (80, 88, 45), (84, 84, 42))):
        ax = bdir(f"{f}1.{s}").cross(n)
        for k, ang in ((1, a1), (2, a2), (3, a3)):
            rot(f"{f}{k}.{s}", ax, ang)
    # thumb: metacarpal swings in front of the index knuckle (opposition),
    # then the phalanges lie across the curled index / middle fingers
    tgt = (P[f"index2.{s}"].tail + P[f"middle2.{s}"].tail) / 2 - n * 0.012
    over = P[f"index1.{s}"].head + n * 0.03 - bdir(f"hand.{s}") * 0.01
    aim(f"thumb1.{s}", over - P[f"thumb1.{s}"].head)
    aim(f"thumb2.{s}", tgt - P[f"thumb2.{s}"].head)
    aim(f"thumb3.{s}", tgt + (tgt - P[f"thumb2.{s}"].head) * 0.6 - P[f"thumb3.{s}"].head)


def ground_free_foot(s, ground):
    """Pitch the free foot (about her right axis) until the toe touches ground."""
    best = None
    for k in range(0, 61):
        ang = -k * 0.75
        pb = P[f"foot.{s}"]
        saved = pb.matrix.copy()
        rot(f"foot.{s}", R, ang)
        z = P[f"toe.{s}"].tail.z - 0.012
        if best is None or abs(z - ground) < abs(best[1] - ground):
            best = (ang, z)
        pb.matrix = saved
        upd()
    rot(f"foot.{s}", R, best[0])


POT = globals().get("CARYATID")


def pose():
    if not BEARER:
        fist("R")
    fist("L")
    # contrapposto: weight on the left leg, pelvis drops on the free (right) side
    rot("hips", F, -3.0 if POT is None else (-3,-1,-5,-2,-4,-1)[POT])
    rot("hips", U, 4.0 if POT is None else (4,-9,10,-6,8,-4)[POT])
    rot("spine", F, 2.5)
    rot("chest", F, 2.5)
    aim("thigh.L", V((-0.99, U), (0.05, L), (0.02, F)))
    aim("shin.L", V((-0.995, U), (0.03, L)))
    aim("foot.L", V((0.93, F), (-0.30, U), (0.12, L)))
    stride = .28 if POT is None else (.28,.08,.19,.34,.12,.24)[POT]
    aim("thigh.R", V((-0.95, U), (stride, F), (0.04, R)))
    aim("shin.R", V((-0.97, U), (stride-.42, F), (0.06, R)))
    aim("foot.R", V((0.92, F), (-0.30, U), (0.22, R)))
    # head: tipped toward the scales, chin a little down
    rot("neck", F, -3.0)
    rot("head", F, -5.0 if POT is None else (-5,5,0,7,-4,3)[POT])
    rot("head", U, 10.0 if POT is None else (-22,24,12,-16,26,-25)[POT])
    rot("head", R, 6.0 if POT is None else (8,-8,16,-7,11,14)[POT])
    if BEARER:
        rot("head", U, -30)
        rot("head", R, -15)
        arm("L", .27*L-U, .28*F-U, -F, 0)
        arm("R", .50*R+.70*F-.76*U, .32*R+F+.65*U, R, 0)
        # Supinate the forearm, then cup the fingers toward the flame.
        direction = (F+.32*R+.17*U).normalized()
        across = direction.cross(U).normalized()
        orient_hand("R", direction, (-across-.45*direction).normalized())
        for finger in FINGERS:
            for k in (1,2,3):
                rot(f"{finger}{k}.R", across, 7)
        return
    if POT is not None:
        # Alternate the presenting hand. Reach forward to stay within the bay.
        poses = (
            ((.15*R-U+.32*F,F+.65*U+.4*L),(.18*L-U,.48*F-U)),
            ((.18*R-U,F+.85*L+.32*U),(.27*L+F+.15*U,.35*F+U)),
            ((.26*R+F-.5*U,F-.35*U+.32*L),(.24*L-U,F+.85*U+.6*R)),
            ((.23*R+F+.26*U,.6*F+U),(.22*L-U,F-.55*U)),
            ((.21*R-U,.36*F-U),(.17*L-U+.22*F,F+U+.22*R)),
            ((.19*R-U,F+.96*U+.25*L),(.3*L+F-.4*U,F-.32*U+.4*R)),
        )
        for side,(upper,fore) in zip("RL",poses[POT]):
            if upper.dot(U)>0:
                rot("clav."+side,F,-8 if side=="R" else 8)
            arm(side,upper,fore,-U,-12)
        return
    # RIGHT arm raised high with the balance
    rot("clav.R", F, -12.0)
    # almost straight, as in the reference; thumb up, slight ulnar deviation:
    # the column through the fist stands ~10 deg off vertical
    arm("R", V((0.60, R), (0.78, U), (0.15, F)), V((0.50, R), (0.82, U), (0.28, F)), -U, 20.0)
    # LEFT arm lowered beside the body, sword held a little forward
    rot("clav.L", F, 4.0)
    # elbow bent, forearm forward and a little up, thumb up + slight radial
    # deviation: the sword stands upright beside her, tip on the plinth
    arm("L", V((0.20, L), (-0.97, U), (0.10, F)), V((0.22, L), (0.24, U), (0.94, F)), -U, -22.0)


pose()


def bake_figure():
    """Pose + multires applied: returns one posed high-res mesh object
    (eyes joined), standing on z = 0, plus the posed joints dict."""
    BODY.modifiers[0].levels = SUBDIV
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(BODY.evaluated_get(dg))
    fig = bpy.data.objects.new("Figure", me)
    bpy.context.scene.collection.objects.link(fig)
    fig.matrix_world = BODY.matrix_world
    parts = [fig]
    eye_c = []
    for e in EYES:
        em = bpy.data.meshes.new_from_object(e.evaluated_get(dg))
        eye_c.append(e.matrix_world @ (sum((v.co for v in em.vertices), Vector()) / len(em.vertices)))
        eo = bpy.data.objects.new("Eye", em)
        bpy.context.scene.collection.objects.link(eo)
        eo.matrix_world = e.matrix_world
        parts.append(eo)
    # posed joint positions (for drapery, hair and attributes)
    PJ = {pb.name: (pb.head.copy(), pb.tail.copy()) for pb in P}
    PJ["_eyes"] = (eye_c[0] + eye_c[1]) / 2             # posed, before the ground shift
    PJ["_palm.R"] = palm_normal_posed("R")
    PJ["_palm.L"] = palm_normal_posed("L")
    # rigid head motion rest -> posed (hair / blindfold are built in rest space)
    PJ["_head_delta"] = P["head"].matrix @ ARM.data.bones["head"].matrix_local.inverted()
    # cage, posed, for ray casting the drapery (base level is enough)
    BODY.modifiers[0].levels = 0
    dg = bpy.context.evaluated_depsgraph_get()
    cage = BODY.evaluated_get(dg).to_mesh()
    cage_v = [v.co.copy() for v in cage.vertices]
    cage_f = [tuple(p.vertices) for p in cage.polygons]
    groups = {g.index: g.name for g in BODY.vertex_groups}
    dom = []
    for v in BODY.data.vertices:
        best = max(v.groups, key=lambda g: g.weight, default=None)
        dom.append(groups[best.group] if best else "")
    BODY.evaluated_get(dg).to_mesh_clear()
    bpy.data.objects.remove(BODY, do_unlink=True)
    for e in EYES:
        bpy.data.objects.remove(e, do_unlink=True)
    bpy.data.objects.remove(ARM, do_unlink=True)
    activate(fig)
    for o in parts:
        o.select_set(True)
    bpy.ops.object.join()
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    zmin = min(v.co.z for v in fig.data.vertices)
    fig.data.transform(Matrix.Translation((0, 0, -zmin)))
    for k in [k for k in PJ if not k.startswith("_")]:
        h, t = PJ[k]
        PJ[k] = (h - Vector((0, 0, zmin)), t - Vector((0, 0, zmin)))
    cage_v = [p - Vector((0, 0, zmin)) for p in cage_v]
    PJ["_head_delta"] = Matrix.Translation((0, 0, -zmin)) @ PJ["_head_delta"]
    PJ["_eyes"] = PJ["_eyes"] - Vector((0, 0, zmin))
    fig.data.shade_smooth()
    return fig, PJ, (cage_v, cage_f, dom)


def palm_normal_posed(s):
    n = bdir(f"hand.{s}").cross(knuckles(s)).normalized()
    # the fingers curl toward the palm: the middle tip lies on the palm side
    tipside = P[f"middle3.{s}"].tail - P[f"middle1.{s}"].head
    return n if n.dot(tipside) > 0 else -n


FIG, PJ, CAGE = bake_figure()
print(f"[figure] {len(FIG.data.vertices)} verts, {len(FIG.data.polygons)} faces")




# ============================================================================
# 2. GEOMETRY HELPERS
# ============================================================================
MAT_GOLD, MAT_BASE = 0, 1
PARTS = []          # objects joined into the statue at the end
TAU = 2 * math.pi


def smooth01(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t


class Geo:
    """Vertex / face accumulator -> one mesh object (material index per face)."""

    def __init__(self, name):
        self.name, self.v, self.f, self.m, self.sm = name, [], [], [], []

    def face(self, idx, mat=MAT_GOLD, smooth=True):
        self.f.append(tuple(idx))
        self.m.append(mat)
        self.sm.append(smooth)

    def grid(self, rows, closed=True, wrap=False, mat=MAT_GOLD, smooth=True):
        """Quads between consecutive rows (equal-length point lists); closed =
        each row is a loop, wrap = the last row joins the first."""
        n, base = len(rows[0]), len(self.v)
        for r in rows:
            self.v.extend(Vector(p) for p in r)
        nr = len(rows)
        for j in range(nr if wrap else nr - 1):
            j2 = (j + 1) % nr
            for i in range(n if closed else n - 1):
                i2 = (i + 1) % n
                self.face((base + j * n + i, base + j * n + i2, base + j2 * n + i2, base + j2 * n + i), mat, smooth)
        return base

    def cap(self, start, n, mat=MAT_GOLD, reverse=False):
        idx = list(range(start, start + n))
        self.face(idx[::-1] if reverse else idx, mat, False)

    def build(self, recalc=True, flip=False):
        """recalc: closed parts get consistent outward normals; open surfaces
        keep their construction winding (flip reverses it)."""
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([tuple(v) for v in self.v], [], [f[::-1] for f in self.f] if flip else self.f)
        me.polygons.foreach_set("material_index", self.m)
        me.polygons.foreach_set("use_smooth", self.sm)
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
        if recalc:
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        PARTS.append(ob)
        return ob


def basis(axis, ref=None):
    axis = axis.normalized()
    e1 = ref if ref is not None else (F if abs(axis.dot(F)) < 0.9 else R)
    e1 = (e1 - e1.dot(axis) * axis).normalized()
    return axis, e1, axis.cross(e1)


def frames(path, closed=False, up=None):
    """Parallel-transport frames (T, N, B) along a polyline."""
    n = len(path)
    T = []
    for i in range(n):
        a = path[(i - 1) % n] if (closed or i > 0) else path[0]
        b = path[(i + 1) % n] if (closed or i < n - 1) else path[-1]
        T.append((b - a).normalized())
    n0 = up if up is not None else (U if abs(T[0].dot(U)) < 0.9 else F)
    N = [(n0 - n0.dot(T[0]) * T[0]).normalized()]
    for i in range(1, n):
        v = N[-1] - N[-1].dot(T[i]) * T[i]
        N.append(v.normalized() if v.length > 1e-9 else N[-1])
    return T, N, [t.cross(nn) for t, nn in zip(T, N)]


def sweep(geo, path, radius, sides=10, mat=MAT_GOLD, lobes=0, lobe_amp=0.0, twist=0.0,
          squash=1.0, caps=True, closed=False, up=None):
    """Tube along a path: radius(t) or float, optional rope lobes twisting
    along it (twist = turns over the length), squash flattens along N."""
    T, N, B = frames(path, closed, up)
    rows, n = [], len(path)
    for i, p in enumerate(path):
        t = i / (n - 1)
        r = radius(t) if callable(radius) else radius
        ring = []
        for k in range(sides):
            a = TAU * k / sides
            rr = r * (1 + lobe_amp * math.cos(lobes * a - TAU * twist * t)) if lobes else r
            ring.append(p + N[i] * (math.cos(a) * rr * squash) + B[i] * (math.sin(a) * rr))
        rows.append(ring)
    base = geo.grid(rows, True, closed, mat)
    if caps and not closed:
        geo.cap(base, sides, mat)
        geo.cap(base + (n - 1) * sides, sides, mat, True)


def lathe(geo, profile, origin, axis, segs=24, mat=MAT_GOLD, ref=None, smooth=True):
    """Surface of revolution; profile = [(radius, height along axis)]."""
    a, e1, e2 = basis(axis, ref)
    rows = [[origin + a * h + (e1 * math.cos(TAU * k / segs) + e2 * math.sin(TAU * k / segs)) * max(r, 1e-5)
             for k in range(segs)] for r, h in profile]
    geo.grid(rows, True, False, mat, smooth)


def sphere(geo, c, r, segs=12, mat=MAT_GOLD, squash=1.0, axis=U):
    prof = [(r * math.sin(math.pi * k / 8), -r * squash * math.cos(math.pi * k / 8)) for k in range(9)]
    lathe(geo, prof, c, axis, segs, mat)


def torus(geo, c, axis, ra, rb, wire, segs=10, sides=5, mat=MAT_GOLD, ref=None):
    """Torus / oval chain link: centre-line radii ra (along e1), rb (along e2)."""
    a, e1, e2 = basis(axis, ref)
    rows = []
    for i in range(segs):
        u = TAU * i / segs
        q = c + e1 * (ra * math.cos(u)) + e2 * (rb * math.sin(u))
        rad = (e1 * (rb * math.cos(u)) + e2 * (ra * math.sin(u))).normalized()
        rows.append([q + (rad * math.cos(TAU * k / sides) + a * math.sin(TAU * k / sides)) * wire
                     for k in range(sides)])
    geo.grid(rows, True, True, mat)


def rlathe(geo, profile, hx, hy, corner, mat, cseg=4, cap_top=False, cap_bottom=False):
    """Moulded block: profile = [(offset, z)] swept around a rounded rectangle."""
    def loop(d, z):
        pts = []
        for cx, cy, a0 in ((hx - corner, hy - corner, 0), (corner - hx, hy - corner, 90),
                           (corner - hx, corner - hy, 180), (hx - corner, corner - hy, 270)):
            for k in range(cseg + 1):
                a = math.radians(a0 + 90 * k / cseg)
                pts.append(Vector((cx + (corner + d) * math.cos(a), cy + (corner + d) * math.sin(a), z)))
        return pts
    rows = [loop(d, z) for d, z in profile]
    base = geo.grid(rows, True, False, mat, False)
    n = len(rows[0])
    if cap_top:
        geo.cap(base, n, mat)
    if cap_bottom:
        geo.cap(base + (len(rows) - 1) * n, n, mat, True)


def convex_hull(pts):
    pts = sorted(set(pts))
    if len(pts) < 3:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, hi = [], []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(hi) >= 2 and cross(hi[-2], hi[-1], p) <= 0:
            hi.pop()
        hi.append(p)
    return lo[:-1] + hi[:-1]


def hull_radii(radii, thetas):
    """Radii of the convex hull of polar samples (taut fabric bridging gaps)."""
    pts = [(r * math.cos(t), r * math.sin(t)) for r, t in zip(radii, thetas) if r > 0]
    H = convex_hull(pts)
    if len(H) < 3:
        return list(radii)
    out = []
    for t in thetas:
        dx, dy = math.cos(t), math.sin(t)
        best = 0.0
        for k in range(len(H)):
            (px, py), (qx, qy) = H[k], H[(k + 1) % len(H)]
            ex, ey = qx - px, qy - py
            den = dx * ey - dy * ex
            if abs(den) < 1e-12:
                continue
            s_ = (px * dy - py * dx) / den
            tt = (px * ey - py * ex) / den
            if -1e-6 <= s_ <= 1 + 1e-6 and tt > best:
                best = tt
        out.append(best)
    return out


def ridge(x, sharp=1.5):
    """Fold profile in [0, 1]: rounded ridges, narrower valleys."""
    return (0.5 + 0.5 * math.sin(x)) ** sharp


# ============================================================================
# 3. DRAPERY: chiton, girdle, straps, armband
# ============================================================================
cage_v, cage_f, dom = CAGE
ARMISH = {"uparm", "farm", "hand"} | {f"{f}{k}" for f in ("thumb",) + FINGERS for k in (1, 2, 3)}


def is_arm(name):
    return name.split(".")[0] in ARMISH


TRUNK = BVHTree.FromPolygons(cage_v, [f for f in cage_f if not any(is_arm(dom[i]) for i in f)])
FIGV = [v.co.copy() for v in FIG.data.vertices]
FIGBVH = BVHTree.FromPolygons(FIGV, [tuple(p.vertices) for p in FIG.data.polygons])
trunk_pts = [p for p, d in zip(cage_v, dom) if not is_arm(d)]

# trunk centre per height (slab centroids, smoothed): ring centre of the lofts
_ctab = []
for k in range(0, 141):
    z = 0.10 + k * 0.01
    sel = [p for p in trunk_pts if abs(p.z - z) < 0.02]
    _ctab.append(sum(sel, Vector()) / len(sel) if sel else Vector((0, 0, z)))
_ctab = [sum(_ctab[max(0, k - 4):k + 5], Vector()) / len(_ctab[max(0, k - 4):k + 5]) for k in range(len(_ctab))]


def centre(z):
    f = (max(0.10, min(1.50, z)) - 0.10) / 0.01
    k = min(int(f), len(_ctab) - 2)
    c = _ctab[k].lerp(_ctab[k + 1], f - k)
    return Vector((c.x, c.y, z))


def body_r(z, th):
    """Distance from the ring centre to the trunk surface (arms ignored)."""
    c = centre(z)
    d = Vector((math.cos(th), math.sin(th), 0))
    hit = TRUNK.ray_cast(c + d * 0.8, -d, 0.8)
    return 0.8 - hit[3] if hit[0] is not None else 0.0


N_AROUND = 128
THETAS = [TAU * i / N_AROUND for i in range(N_AROUND)]
TH_FRONT, TH_LEFT, TH_BACK = -math.pi / 2, 0.0, math.pi / 2
Z_BELT = PJ["spine"][0].z - 0.005
if POT is not None:
    Z_BELT += .055
if BEARER:
    Z_BELT -= .115
    firebearer.anatomy(FIG, PJ, centre)
    FIGV = [v.co.copy() for v in FIG.data.vertices]
    FIGBVH = BVHTree.FromPolygons(FIGV, [tuple(p.vertices) for p in FIG.data.polygons])
WIND = V((0.35, L), (-0.92, F), (0.10, U))          # breeze from the front-right
TH_WIND = math.atan2(WIND.y, WIND.x)
THICK = 0.0055                                      # fabric thickness


def adiff(a, b):
    return math.atan2(math.sin(a - b), math.cos(a - b))


def z_top(th):
    if BEARER:
        return Z_BELT+.067+.026*math.cos(th)
    """Chiton top edge: over the bust, dipping under the arms, small V in front."""
    return (1.285 - 0.15 * abs(math.cos(th)) ** 4
            - 0.03 * max(0.0, math.cos(adiff(th, TH_FRONT))) ** 8 + 0.004 * math.sin(3 * th))


def z_hem(th):
    if BEARER:
        return .19+.33*max(0,math.cos(th-TH_FRONT+.52))**3+.06*math.sin(th*2)
    """Hem height: on the rock behind, lifted in front so the toes show."""
    return (0.006 + 0.052 * max(0.0, math.cos(adiff(th, TH_FRONT))) ** 3
            + 0.010 * (0.5 + 0.5 * math.sin(5 * th + 1.3)) + 0.03 * max(0.0, math.cos(adiff(th, TH_WIND))) ** 2)


def tension(z):
    """1 = fabric spans straight across (hull), 0 = follows each leg."""
    return lerp(0.75, 1.0, smooth01(0.62, 0.80, z))


def build_chiton():
    nb, ns = 13, 54
    rows = []          # z per theta, top edge -> girdle -> hem
    for j in range(nb):
        v = j / nb
        rows.append([lerp(z_top(t), Z_BELT, v) for t in THETAS])
    for j in range(ns):
        v = j / (ns - 1)
        rows.append([lerp(Z_BELT, z_hem(t), v) for t in THETAS])
    nrow = len(rows)
    prev = None
    radii, bodyr = [], []
    for j, zs in enumerate(rows):
        rb = [body_r(z, t) if z > 0.11 else 0.0 for z, t in zip(zs, THETAS)]
        zmean = sum(zs) / len(zs)
        rh = hull_radii(rb, THETAS)
        ten = tension(zmean)
        shape = [lerp(b, h, ten) if b > 0 else h for b, h in zip(rb, rh)]
        r = []
        for i, (z, s_) in enumerate(zip(zs, shape)):
            want = s_ + 0.006 if s_ > 0 else 0.0
            if prev is not None:
                dz = rows[j - 1][i] - z
                want = max(want, prev[i] - (0.30 if z > Z_BELT else 0.10) * dz)   # hangs from bust / hips / knee
            # girdle pinch, blousing just above it (kolpos)
            pin = smooth01(Z_BELT + 0.055, Z_BELT, z) if z >= Z_BELT else smooth01(Z_BELT - 0.03, Z_BELT, z)
            want = lerp(want, s_ + 0.004, pin)
            if Z_BELT < z < Z_BELT + 0.06:
                want += 0.012 * math.sin(math.pi * (z - Z_BELT) / 0.06) ** 2
            r.append(want)
        # smooth around the ring (no ray noise)
        r = [(r[i - 1] + 2 * r[i] + r[(i + 1) % N_AROUND]) / 4 for i in range(N_AROUND)]
        prev = r
        radii.append(r)
        bodyr.append(rb)
    outer, inner = [], []
    for j, zs in enumerate(rows):
        skirt = j >= nb
        v = (j - nb) / (ns - 1) if skirt else 0.0
        ro, ri = [], []
        for i, (z, t) in enumerate(zip(zs, THETAS)):
            r = radii[j][i]
            gap = r - (bodyr[j][i] + 0.006) if bodyr[j][i] > 0 else 0.05
            free = max(0.3, min(1.0, gap / 0.03))
            # folds: gathered pleats at the girdle, long flutes in the skirt,
            # diagonal pulls on the bodice; outward only (never into the body)
            tw = t + (0.35 * math.sin(adiff(t, TH_FRONT)) * (z - Z_BELT) / 0.25 if not skirt else 0.0)
            ph1 = 1.6 * noise.noise(Vector((1.3, z * 2.2, 0.7)))
            ph2 = 2.2 * noise.noise(Vector((4.1, z * 3.1, 2.3)))
            pleat = smooth01(0.07, 0.0, abs(z - Z_BELT))
            if skirt:
                a_main = (0.004 + 0.032 * v ** 1.1) * free
                f = a_main * (0.75 * ridge(14 * tw + ph1) + 0.35 * ridge(27 * tw + ph2, 2.0))
            else:
                f = 0.0035 * free * ridge(13 * tw + ph1)
            f = lerp(f, 0.0032 * ridge(38 * t), pleat)
            ease = 0.085 * smooth01(0.1, 1.0, v) ** 1.6 if skirt else 0.0   # A-line flare to the hem
            rr = r + f + ease
            if POT is not None:
                # Marble chiton: long flutes soften over the advancing knee.
                a = adiff(t, TH_FRONT)
                if skirt:
                    flow = t + .055 * math.sin(5*t + 2*v) + .09*v*v
                    folds = ridge(17*flow) + .38*ridge(31*flow + .6)
                    rr = r + .024*v*v + (.012 + .016*v)*(.4 + .6*free)*folds
                else:
                    # Nested neckline folds sweep up to the shoulder gathers.
                    u = j / nb
                    arc = u + .46*(1-abs(math.cos(a))) + .09*math.sin(a)
                    drape = ridge(17*arc) + .4*ridge(29*arc + .5)
                    rr = r + .013*drape + .026*math.exp(-((u-.83)/.12)**2)
            d = Vector((math.cos(t), math.sin(t), 0))
            c = centre(max(z, 0.11))
            p = Vector((c.x, c.y, z)) + d * rr
            if skirt and POT is None:
                w = smooth01(0.5, 1.0, v) ** 2
                p += WIND * (0.12 * w * (0.3 + 0.7 * max(0.0, math.cos(adiff(t, TH_WIND)))))
                p.z += 0.012 * w * math.sin(4 * t + 0.6)
            ro.append(p)
            ri.append(p - d * THICK)
        outer.append(ro)
        inner.append(ri)
    # push the outer surface out of the real (high-res) body, inner follows
    for j in range(nrow):
        for i in range(N_AROUND):
            p = outer[j][i]
            loc, nrm, _idx, dist = FIGBVH.find_nearest(p, 0.05)
            if loc is not None:
                h = (p - loc).dot(nrm)
                if h < 0.004 + THICK:
                    push = nrm * (0.004 + THICK - h)
                    outer[j][i] = p + push
                    inner[j][i] = inner[j][i] + push
    g = Geo("Chiton")
    g.grid(outer + inner[::-1], True, False)
    g.grid([inner[0], outer[0]], True, False)          # top rim
    g.grid([outer[-1], inner[-1]], True, False)        # hem rim
    # rolled top edge
    edge = [p + (p - centre(p.z)).normalized() * 0.002 for p in outer[0]]
    sweep(g, edge, 0.0045, sides=8, closed=True, caps=False)
    g.build()
    return outer, nb


CHITON, NB = build_chiton()
print("[drapery] chiton built")


def build_girdle():
    g = Geo("Girdle")
    ring = CHITON[NB]
    c = centre(Z_BELT)
    path = [p + Vector((p.x - c.x, p.y - c.y, 0)).normalized() * 0.006 for p in ring]
    sweep(g, path, 0.016, sides=12, squash=0.32, closed=True, caps=False,
          up=Vector((path[0].x - c.x, path[0].y - c.y, 0)).normalized())
    for dz in (-0.017, 0.017):                       # twisted cords on both edges
        cord = [p + Vector((p.x - c.x, p.y - c.y, 0)).normalized() * 0.002 + U * dz for p in path]
        sweep(g, cord, 0.0042, sides=8, lobes=3, lobe_amp=0.25, twist=60, closed=True, caps=False)
    # knot on her left hip with two hanging tails (they lift in the breeze)
    i = min(range(N_AROUND), key=lambda k: abs(adiff(THETAS[k], TH_LEFT - 0.5)))
    kc = path[i] + Vector((path[i].x - c.x, path[i].y - c.y, 0)).normalized() * 0.012
    out = Vector((kc.x - c.x, kc.y - c.y, 0)).normalized()
    sphere(g, kc, 0.019, 12, squash=0.8, axis=out)
    for k, (length, side) in enumerate(((0.20, -1), (0.26, 1))):
        pts = []
        for s in range(24):
            t = s / 23
            p = kc + U * (-length * t) + out * (0.02 * t + 0.01 * math.sin(math.pi * t))
            p += (F.cross(U)) * (side * 0.018 * t) + WIND * (0.05 * t * t)
            pts.append(p)
        sweep(g, pts, lambda t: 0.013 * (1 - 0.25 * t), sides=10, squash=0.22, up=out)
    g.build()


build_girdle()


def surface_path(center, axis_a, axis_b, a0, a1, n, off, rmax=0.5):
    """Points on the figure along an arc in the plane (axis_a, axis_b) around
    center (ray cast inward), lifted by `off` along the surface normal."""
    pts = []
    for k in range(n):
        a = lerp(a0, a1, k / (n - 1))
        d = axis_a * math.cos(a) + axis_b * math.sin(a)
        hit = FIGBVH.ray_cast(center + d * rmax, -d, rmax)
        if hit[0] is not None:
            pts.append(hit[0] + hit[1] * off)
    return pts


def build_straps():
    """Shoulder straps (twisted fabric bands) + a round fibula on each."""
    g = Geo("Straps")
    for s, xs in (("R", -0.105), ("L", 0.105)):
        c = Vector((xs, PJ["chest"][0].y, 1.24))
        pts = surface_path(c, F, U, -0.25, math.pi + 0.25, 40, 0.004)
        if POT is not None:
            for offset in (-.016, .016):
                sweep(g, [p + R*offset for p in pts], .011, sides=8, squash=.55,
                      up=(pts[len(pts)//2] - c).normalized())
        sweep(g, pts, 0.016, sides=10, squash=0.3, lobes=3, lobe_amp=0.18, twist=3,
              up=(pts[len(pts) // 2] - c).normalized())
        top = pts[len(pts) // 2]
        nrm = (top - c).normalized()
        lathe(g, [(1e-4, 0.0), (0.016, 0.0), (0.018, 0.004), (0.012, 0.008), (0.006, 0.011), (1e-4, 0.012)],
              top, nrm, 16)
    g.build()


if not BEARER:
    build_straps()


def band(geo, bvh, center, axis, hw, n=64, out=0.003, bulge=0.0015, hull=False, ref=None, rmax=0.4):
    """Closed band (blindfold, armlet) hugging a surface around `axis`."""
    a, e1, e2 = basis(axis, ref)
    offs = [-hw, -hw / 2, 0.0, hw / 2, hw]
    ths = [TAU * i / n for i in range(n)]
    prof = []
    for o in offs:
        c = center + a * o
        rs = []
        for t in ths:
            d = e1 * math.cos(t) + e2 * math.sin(t)
            hit = bvh.ray_cast(c + d * rmax, -d, rmax)
            rs.append(rmax - hit[3] if hit[0] is not None else 0.0)
        prof.append(hull_radii(rs, ths) if hull else rs)
    loops = []
    for i, t in enumerate(ths):
        d = e1 * math.cos(t) + e2 * math.sin(t)
        outer = [center + a * o + d * (prof[k][i] + out + bulge * (1 - (o / hw) ** 2)) for k, o in enumerate(offs)]
        inner = [center + a * o + d * (prof[k][i] + 0.0006) for k, o in enumerate(offs)][::-1]
        loops.append(outer + inner)
    geo.grid(loops, True, True)
    return a, e1, e2, prof


def build_armlet():
    g = Geo("Armlet")
    h, t = PJ["uparm.L"]
    c = h.lerp(t, 0.42)
    band(g, FIGBVH, c, t - h, 0.010, 48, out=0.0022, bulge=0.0012, rmax=0.15)
    g.build()


build_armlet()


# ============================================================================
# 4. HAIR + BLINDFOLD (built in the head's rest space, then moved rigidly)
# ============================================================================
HD = PJ["_head_delta"]
HDI = HD.inverted()
HROT = HD.to_3x3()
_arm_segs = [PJ[n] for n in PJ if not n.startswith("_") and is_arm(n)]
REST = {}
for i, p in enumerate(FIGV):
    if (p - PJ["head"][0]).length < 0.26:
        q = HDI @ p
        if abs(q.x) < 0.12 and q.z > 1.42 and -0.19 < q.y < 0.14 and all(seg_dist(p, h, t) > 0.05 for h, t in _arm_segs):
            REST[i] = q
_top = [q for q in REST.values() if q.z > 1.50]
HC = Vector(((min(q.x for q in _top) + max(q.x for q in _top)) / 2,
             (min(q.y for q in _top) + max(q.y for q in _top)) / 2,
             max(q.z for q in _top) - 0.085))
EYE = HDI @ PJ["_eyes"]                              # eyeball centres, rest space
BUN_AXIS = Vector((0.0, 1.0, 0.30)).normalized()
print(f"[hair] head centre {HC}, eyes {EYE}")


def hairline(q):
    """Height of the hairline above which the scalp gets hair (rest space)."""
    a = abs(math.atan2(q.x - HC.x, -(q.y - HC.y)))       # 0 = forehead, pi = nape
    z = lerp(HC.z + 0.036, HC.z + 0.010, smooth01(0.35, 1.45, a))
    return lerp(z, HC.z - 0.088, smooth01(1.85, 2.85, a))


def is_ear(q):
    return abs(q.x - HC.x) > 0.060 and q.z < HC.z + 0.016 and abs(q.y - HC.y - 0.005) < 0.04


def hair_offset(q):
    """Hair thickness: volume + wavy grooves flowing back to the chignon."""
    up = q.z - hairline(q)
    taper = smooth01(0.0, 0.04, up)
    w = (q - HC).normalized()
    _b, e1, e2 = basis(BUN_AXIS, U)
    psi = math.acos(max(-1.0, min(1.0, w.dot(BUN_AXIS))))
    ang = math.atan2(w.dot(e2), w.dot(e1))
    side = abs(math.sin(math.atan2(q.x - HC.x, -(q.y - HC.y))))
    vol = 0.010 + 0.008 * side * smooth01(HC.z - 0.04, HC.z + 0.05, q.z) + 0.004 * smooth01(1.8, 0.6, psi)
    # combed-back locks: 9 broad waves, each split by finer strands
    wav = ang + 0.07 * math.sin(9 * psi)
    groove = 0.0042 * (1 - ridge(9 * wav + 0.7, 1.0)) + 0.0022 * (1 - ridge(18 * wav, 1.0)) ** 1.5
    return max(0.0012, taper * (vol - groove))


def build_hair():
    me = FIG.data
    me.calc_loop_triangles()
    scalp = []
    for poly in me.polygons:
        vs = poly.vertices
        if all(i in REST for i in vs):
            qs = [REST[i] for i in vs]
            if all((q - HC).length < 0.16 and q.z > hairline(q) - 0.004 and not is_ear(q) for q in qs):
                scalp.append(poly)
    used = sorted({i for poly in scalp for i in poly.vertices})
    remap = {i: k for k, i in enumerate(used)}
    rinv = HROT.inverted()
    g = Geo("HairCap")
    for i in used:
        q = REST[i]
        nr = (rinv @ me.vertices[i].normal).normalized()
        g.v.append(HD @ (q + nr * hair_offset(q)))
    for poly in scalp:
        g.face([remap[i] for i in poly.vertices])
    cap_v = list(g.v)
    cap = g.build(recalc=False)

    # rest-space head + cap BVH, for the chignon / blindfold placement
    rest_cap = [HDI @ v for v in cap_v]
    hv = list(REST.keys())
    hmap = {i: k for k, i in enumerate(hv)}
    allv = [REST[i] for i in hv] + rest_cap
    off = len(hv)
    allf = [tuple(hmap[i] for i in t.vertices) for t in me.loop_triangles if all(i in hmap for i in t.vertices)]
    allf += [tuple(off + remap[i] for i in t.vertices) for t in me.loop_triangles if all(i in remap for i in t.vertices)]
    hb = BVHTree.FromPolygons(allv, allf)

    # chignon: a coiled, twisted rope on the back of the head
    g2 = Geo("Chignon")
    hit = hb.ray_cast(HC + BUN_AXIS * 0.3, -BUN_AXIS, 0.3)
    bc = hit[0] - BUN_AXIS * 0.004
    _b, e1, e2 = basis(BUN_AXIS, U)
    pts = []
    turns = 2.3
    for k in range(150):
        t = k / 149
        a = TAU * turns * t
        rho = 0.042 * (1 - 0.78 * t)
        pts.append(bc + (e1 * math.cos(a) + e2 * math.sin(a)) * rho + BUN_AXIS * (0.004 + 0.024 * t))
    sweep(g2, pts, lambda t: 0.0135 * (1 - 0.35 * t), sides=12, lobes=3, lobe_amp=0.2, twist=14)
    for v in range(len(g2.v)):
        g2.v[v] = HD @ g2.v[v]
    g2.build()

    if POT is not None:
        return
    # blindfold over the eyes: taut across the nose bridge, over the hair behind
    g3 = Geo("Blindfold")
    tilt = Matrix.Rotation(math.radians(-16), 3, Vector((1, 0, 0)))
    ax = tilt @ Vector((0, 0, 1))
    c0 = EYE + Vector((0, 0.0, 0.004))
    c0 = c0 + ((HC - c0) - (HC - c0).dot(ax) * ax)           # centre of the head in the band plane
    a_, e1b, e2b, prof = band(g3, hb, c0, ax, 0.019, 96, out=0.0032, bulge=0.0016, hull=True,
                              ref=Vector((1, 0, 0)), rmax=0.3)
    # knot at the back + two tails falling over the hair
    back = Vector((0, 1, 0))
    tb = math.atan2(back.dot(e2b), back.dot(e1b)) % TAU
    db = e1b * math.cos(tb) + e2b * math.sin(tb)
    rk = prof[2][int(round(tb / TAU * 96)) % 96]
    kc = c0 + db * (rk + 0.012)
    sphere(g3, kc, 0.014, 10, squash=0.75, axis=db)
    for side, length in ((-1, 0.11), (1, 0.14)):
        tp = []
        for s in range(18):
            t = s / 17
            p = kc + Vector((0, 0, -length * t)) + db * (0.012 * math.sin(math.pi * t) + 0.01 * t)
            p += Vector((side * 0.02 * t, 0, 0))
            tp.append(p)
        for k, p in enumerate(tp):                    # keep tails off the hair
            loc, nrm, _i, dist = hb.find_nearest(p, 0.05)
            if loc is not None and (p - loc).dot(nrm) < 0.006:
                tp[k] = loc + nrm * 0.006
        sweep(g3, tp, lambda t: 0.012 * (1 - 0.2 * t), sides=10, squash=0.22, up=db)
    for v in range(len(g3.v)):
        g3.v[v] = HD @ g3.v[v]
    g3.build()
    print(f"[hair] cap {len(cap.data.polygons)} faces")   # not decimated: it would tear the hairline


if not BEARER:
    build_hair()


def build_ringlets():
    """Corkscrew locks falling from behind the ears onto the shoulders."""
    g = Geo("Ringlets")
    starts = [(-0.050, 0.030, -0.050, 1), (-0.035, 0.060, -0.065, -1),
              (0.050, 0.030, -0.050, 1), (0.035, 0.060, -0.065, -1)]
    for dx, dy, dz, front in starts:
        p = HD @ (HC + Vector((dx, dy, dz)))
        path = [p]
        for k in range(34):
            p = p + (-U * 0.0085) + F * (0.0016 * front) + Vector((math.copysign(0.0008, dx), 0, 0))
            loc, nrm, _i, dist = FIGBVH.find_nearest(p, 0.05)
            if loc is not None and (p - loc).dot(nrm) < 0.017:
                p = loc + nrm * 0.017
            path.append(p)
        T, N, B = frames(path)
        wavy = []
        for k, c in enumerate(path):
            t = k / (len(path) - 1)
            wavy.append(c + N[k] * (0.007 * math.sin(TAU * 2.2 * t)) + B[k] * (0.004 * math.cos(TAU * 2.2 * t)))
        sweep(g, wavy, lambda t: 0.0095 * (1 - 0.6 * t ** 1.5), sides=9, lobes=3, lobe_amp=0.32, twist=5)
    g.build()


if not BEARER:
    build_ringlets()
print("[hair] cap, chignon, blindfold, ringlets built")


# ============================================================================
# 5. ATTRIBUTES: balance (right fist), sword (left fist)
# ============================================================================
PL_TOP, PL_BOTTOM = -0.06, -0.22                     # plinth (z = 0: her soles)
PL_HX, PL_HY = 0.40, 0.36                            # widened in build_base to reach the sword tip


def grip(s):
    mc = sum((PJ[f"{f}1.{s}"][0] for f in FINGERS), Vector()) / 4
    h0, h1 = PJ[f"hand.{s}"]
    hdir = (h1 - h0).normalized()
    knk = (PJ[f"little1.{s}"][0] - PJ[f"index1.{s}"][0]).normalized()
    ax = (knk - 0.45 * hdir).normalized()                 # index side -> little side
    return mc + PJ[f"_palm.{s}"] * 0.021 - hdir * 0.012, ax


def build_scales():
    g = Geo("Scales")
    gc, gax = grip("R")
    up = -gax
    # column: knob below the fist, shaft through it, collars, capital, finial
    lathe(g, [(1e-4, -0.105), (0.010, -0.10), (0.016, -0.088), (0.013, -0.075), (0.009, -0.066),
              (0.0085, -0.05), (0.0085, 0.05), (0.0125, 0.058), (0.0125, 0.066), (0.0085, 0.072),
              (0.0078, 0.14), (0.011, 0.146), (0.0078, 0.152), (0.0074, 0.235), (0.012, 0.243),
              (0.016, 0.252), (0.013, 0.258), (0.008, 0.268), (0.010, 0.29), (0.012, 0.30),
              (0.008, 0.312), (0.0045, 0.33), (1e-4, 0.352)], gc, up, 16)
    bm = gc + up * 0.262
    bd = Vector((R.x, R.y, 0)).normalized()
    bd = (bd - F * 0.18).normalized()
    sphere(g, bm, 0.0145, 14)
    # beam: tapering, slightly arched, scroll curls at both ends
    for side in (-1, 1):
        pts = []
        for k in range(20):
            t = k / 19
            pts.append(bm + bd * (side * 0.155 * t) + U * (0.010 * math.sin(math.pi * 0.5 * (1 - t)) - 0.004 * t))
        end = pts[-1]
        for k in range(1, 14):
            a = math.pi * 1.25 * k / 13
            pts.append(end + bd * (side * 0.012 * math.sin(a)) + U * (-0.012 * (1 - math.cos(a))))
        sweep(g, pts, lambda t: 0.0068 * (1 - 0.45 * t), sides=10)
    # hooks, chains of links, pans
    for side in (-1, 1):
        hk = bm + bd * (side * 0.150) - U * 0.008
        torus(g, hk - U * 0.006, bd, 0.006, 0.006, 0.0016, 10, 5)
        pc = hk - U * 0.215
        for k in range(3):
            a = TAU * k / 3 + math.pi / 2
            rim = pc + (bd * math.cos(a) + bd.cross(U) * math.sin(a)) * 0.062 + U * 0.003
            top = hk - U * 0.012
            dl = rim - top
            n = int(dl.length / 0.0105)
            dn = dl.normalized()
            _a, e1, e2 = basis(dn, U)
            for li in range(n):
                cpos = top + dn * (0.0105 * (li + 0.5))
                torus(g, cpos, e1 if li % 2 else e2, 0.0066, 0.0040, 0.0014, 8, 4, ref=dn)
        lathe(g, [(1e-4, -0.024), (0.03, -0.021), (0.05, -0.013), (0.064, -0.001), (0.069, 0.004),
                  (0.066, 0.006), (0.060, 0.002), (0.046, -0.007), (0.024, -0.013), (1e-4, -0.015)], pc, U, 28)
    g.build()


def build_sword():
    g = Geo("Sword")
    gc, a = grip("L")
    w = a.cross(F)
    if w.length < 0.1:
        w = a.cross(R)
    w.normalize()
    nb = a.cross(w).normalized()
    guard = gc + a * 0.062
    pommel = gc - a * 0.066
    # blade down to the plinth top (z = -0.06, origin = soles)
    t_tip = (guard.z - (PL_TOP + 0.002)) / max(0.2, -a.z)
    L_b = t_tip - 0.012
    global SWORD_TIP
    SWORD_TIP = guard + a * t_tip
    sect = [(1, 0), (0.55, 0.75), (0.2, 0.9), (0, 0.5), (-0.2, 0.9), (-0.55, 0.75), (-1, 0),
            (-0.55, -0.75), (-0.2, -0.9), (0, -0.5), (0.2, -0.9), (0.55, -0.75)]
    rows = []
    for k in range(42):
        t = k / 41
        W = 0.022 * (1 - 0.3 * t ** 1.4) * min(1.0, (1 - t) / 0.13) ** 0.75
        T = 0.0058 * (1 - 0.4 * t)
        fuller = smooth01(0.8, 0.6, t)
        c = guard + a * (0.012 + L_b * t)
        rows.append([c + w * (sx * max(W, 1e-4)) + nb * (sy * T * (lerp(1.7, 1.0, fuller) if sx == 0 else 1.0))
                     for sx, sy in sect])
    base = g.grid(rows, True, False)
    g.cap(base, len(sect))
    # ricasso ring
    lathe(g, [(1e-4, 0.0), (0.012, 0.0), (0.012, 0.004), (1e-4, 0.004)], guard + a * 0.012, a, 12, ref=w)
    # cross-guard: quillons curving toward the blade, ball ends
    pts = []
    for k in range(25):
        s = lerp(-1, 1, k / 24)
        pts.append(guard + w * (0.088 * s) + a * (0.022 * s * s))
    sweep(g, pts, lambda t: 0.0062 + 0.0028 * math.cos(math.pi * (t - 0.5)) ** 2, sides=10)
    for s in (-1, 1):
        sphere(g, guard + w * (0.092 * s) + a * 0.025, 0.0095, 10, axis=a)
    sphere(g, guard, 0.015, 12, squash=0.6, axis=nb)
    # grip (wire-wrapped) and pommel
    gp = [guard.lerp(pommel, k / 15) for k in range(16)]
    sweep(g, gp, 0.0105, sides=12, lobes=6, lobe_amp=0.12, twist=8)
    lathe(g, [(1e-4, 0.0), (0.011, 0.001), (0.017, 0.010), (0.018, 0.019), (0.013, 0.028),
              (0.006, 0.034), (0.008, 0.039), (1e-4, 0.045)], pommel, -a, 16, ref=w)
    g.build()


if POT is None and not BEARER:
    build_scales()
    build_sword()
print("[attributes] scales + sword built")


# ============================================================================
# 6. BASE: rocky ground + moulded plinth
# ============================================================================


def build_base():
    """Rocky outcrop under her feet (fractal, faceted edge) on the plinth."""
    global PL_HX, PL_HY
    g = Geo("Rock")
    rows = []
    nr = 16
    for j in range(nr + 1):
        u = j / nr
        row = []
        for t in THETAS:
            d = Vector((math.cos(t), math.sin(t), 0))
            edge = 0.275 * (1 + 0.16 * noise.noise(Vector((math.cos(t) * 1.7, math.sin(t) * 1.7, 0.3)))
                           + 0.05 * noise.noise(Vector((math.cos(t) * 6, math.sin(t) * 6, 1.1))))
            rr = u * edge
            # flat where she stands, then breaking down in ledges to the plinth
            z = -0.004 - 0.060 * smooth01(0.55, 1.0, u) ** 0.8
            p = Vector((d.x * rr, d.y * rr * 0.92, z))
            k = smooth01(0.45, 0.85, u)
            p.z += k * (0.011 * noise.noise(p * 9.0) + 0.005 * noise.noise(p * 23.0) + 0.002 * noise.noise(p * 61.0))
            p += d * (k * 0.005 * noise.noise(p * 17.0 + Vector((5, 5, 5))))
            row.append(p)
        rows.append(row)
    rows.append([Vector((p.x, p.y, PL_TOP - 0.005)) for p in rows[-1]])
    g.grid(rows, True, False)
    g.build(recalc=False, flip=True)                  # open surface: ccw rings -> flip to face up
    # plinth = pedestal top minus the 0.024 moulding overhang (never overhangs it)
    PL_HX = PL_HY = PEDESTAL_HALF / SCALE - 0.026
    if max(abs(SWORD_TIP.x), abs(SWORD_TIP.y)) > PL_HX - 0.02:
        print(f"[base] WARNING sword tip {SWORD_TIP} near/outside the plinth ({PL_HX:.3f})")
    p = Geo("Plinth")
    rlathe(p, [(0.012, PL_TOP), (0.012, PL_TOP - 0.012), (0.006, PL_TOP - 0.016), (0.0, PL_TOP - 0.022),
               (-0.010, PL_TOP - 0.026)], PL_HX, PL_HY, 0.02, MAT_GOLD, cap_top=True)
    rlathe(p, [(-0.010, PL_TOP - 0.026), (-0.010, PL_BOTTOM + 0.055)], PL_HX, PL_HY, 0.02, MAT_BASE)
    rlathe(p, [(-0.010, PL_BOTTOM + 0.055), (0.0, PL_BOTTOM + 0.05), (0.010, PL_BOTTOM + 0.042),
               (0.012, PL_BOTTOM + 0.03), (0.024, PL_BOTTOM + 0.022), (0.024, PL_BOTTOM)],
           PL_HX, PL_HY, 0.02, MAT_GOLD, cap_bottom=True)
    p.build()


if POT is None and not BEARER:
    build_base()


# ============================================================================
# 7. FIGURE CLEAN-UP: drop body faces hidden under the chiton, decimate
# ============================================================================
def hide_covered():
    """Delete body faces fully inside the chiton (never seen, ~half the mesh)."""
    arm_segs = [PJ[n] for n in PJ if not n.startswith("_") and is_arm(n)]
    bm = bmesh.new()
    bm.from_mesh(FIG.data)
    hidden = set()
    rows = CHITON
    for v in bm.verts:
        p = v.co
        if BEARER and not (.56 < p.z < Z_BELT):
            continue
        if not (0.25 < p.z < 1.08):              # shins stay: seen from below through the lifted hem
            continue
        c = centre(p.z)
        rel = Vector((p.x - c.x, p.y - c.y, 0))
        t = math.atan2(rel.y, rel.x) % TAU
        i = int(round(t / TAU * N_AROUND)) % N_AROUND
        j = min(range(len(rows)), key=lambda k: abs(rows[k][i].z - p.z))
        q = rows[j][i]
        rq = Vector((q.x - c.x, q.y - c.y, 0)).length - THICK
        if rel.length < rq - 0.003 and all(seg_dist(p, h, tl) > 0.07 for h, tl in arm_segs):
            hidden.add(v)
    dead = [f for f in bm.faces if all(v in hidden for v in f.verts)]
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bm.to_mesh(FIG.data)
    bm.free()
    print(f"[figure] removed {len(dead)} hidden faces")


hide_covered()
activate(FIG)
dec = FIG.modifiers.new("Dec", "DECIMATE")
dec.ratio = 0.32
bpy.ops.object.modifier_apply(modifier=dec.name)
FIG.data.shade_smooth()
PARTS.append(FIG)
if BEARER:
    firebearer.export(sys.modules[__name__])
    sys.exit(0)


# ============================================================================
# 8. JOIN, SCALE, AO -> vertex colour, EXPORT
# ============================================================================
def finish():
    gold = bpy.data.materials.new("StatueGold")
    base = bpy.data.materials.new("StatueBase")
    for o in PARTS:
        o.data.materials.clear()
        o.data.materials.append(gold)
        o.data.materials.append(base)
    activate(PARTS[0])
    for o in PARTS:
        o.select_set(True)
    bpy.ops.object.join()
    st = bpy.context.view_layer.objects.active
    st.name = st.data.name = "LadyJustice"
    st.data.transform(Matrix.Scale(SCALE, 4) @ Matrix.Translation((0, 0, -PL_BOTTOM)))
    # collision: plinth block + one box round the figure
    col = Geo("LadyJusticeCollision-colonly")
    for (x0, x1, y0, y1, z0, z1) in ((-PL_HX - 0.024, PL_HX + 0.024, -PL_HY - 0.024, PL_HY + 0.024, PL_BOTTOM, PL_TOP + 0.01),
                                     (-0.30, 0.30, -0.28, 0.26, PL_TOP, 1.45)):
        rows = [[Vector((x0, y0, z)), Vector((x1, y0, z)), Vector((x1, y1, z)), Vector((x0, y1, z))] for z in (z0, z1)]
        b = col.grid(rows, True, False)
        col.cap(b, 4, reverse=True)
        col.cap(b + 4, 4)
    co = col.build()
    PARTS.remove(co)
    co.data.transform(Matrix.Scale(SCALE, 4) @ Matrix.Translation((0, 0, -PL_BOTTOM)))
    print(f"[statue] {len(st.data.vertices)} verts, {sum(len(p.vertices) - 2 for p in st.data.polygons)} tris")
    return st, co


if POT is None:
    STATUE, COLL = finish()


def bake_ao(obj):
    """Cycles AO -> vertex colour 'AO' (crevices of folds, hair, fingers)."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    if scene.world is None:
        scene.world = bpy.data.worlds.new("AOWorld")
    scene.world.light_settings.distance = 0.35 * SCALE
    attr = obj.data.color_attributes.new("AO", "BYTE_COLOR", "POINT")
    obj.data.color_attributes.active_color = attr
    for m in obj.data.materials:
        m.use_nodes = True
    activate(obj)
    COLL.hide_render = True
    bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
    print("[statue] AO baked")


def preview(out):
    scene = bpy.context.scene
    for m, col, rough in ((STATUE.data.materials[0], (0.92, 0.66, 0.30, 1), 0.3),
                          (STATUE.data.materials[1], (0.35, 0.22, 0.10, 1), 0.4)):
        m.use_nodes = True
        p = m.node_tree.nodes["Principled BSDF"]
        p.inputs["Base Color"].default_value = col
        p.inputs["Metallic"].default_value = 1.0
        p.inputs["Roughness"].default_value = rough
        if "--bake" in ARGV:
            vc = m.node_tree.nodes.new("ShaderNodeVertexColor")
            vc.layer_name = "AO"
            mix = m.node_tree.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs[0].default_value = 1.0
            mix.inputs[6].default_value = col
            m.node_tree.links.new(vc.outputs["Color"], mix.inputs[7])
            m.node_tree.links.new(mix.outputs[2], p.inputs["Base Color"])
    COLL.hide_render = True
    world = scene.world or bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.55, 0.5, 0.55, 1)
    bg.inputs["Strength"].default_value = 1.0
    for nm, rotd, e in (("K", (50, 0, -30), 4.0), ("Rim", (60, 0, 160), 3.0)):
        ld = bpy.data.lights.new(nm, "SUN")
        ld.energy = e
        lo = bpy.data.objects.new(nm, ld)
        scene.collection.objects.link(lo)
        lo.rotation_euler = tuple(math.radians(a) for a in rotd)
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 720, 1080
    cd = bpy.data.cameras.new("C")
    cam = bpy.data.objects.new("C", cd)
    scene.collection.objects.link(cam)
    scene.camera = cam
    base, ext = os.path.splitext(out)
    z0 = -PL_BOTTOM

    def W_(p):
        return (Vector(p) + Vector((0, 0, z0))) * SCALE
    only = ARGV[ARGV.index("--views") + 1].split(",") if "--views" in ARGV else None
    views = [("front", (0.0, -3.2, 1.1), (0.0, 0.0, 1.0), 40),
             ("q34", (-2.2, -2.5, 1.2), (0.0, 0.0, 1.0), 40),
             ("q34b", (2.4, -2.3, 1.0), (0.0, 0.0, 1.0), 40),
             ("side", (3.2, 0.2, 1.0), (0.0, 0.0, 1.0), 40),
             ("back", (0.3, 3.2, 1.1), (0.0, 0.0, 1.0), 40),
             ("face", (-0.25, -0.95, 1.6), (0.0, 0.0, 1.5), 70),
             ("face2", (0.0, -0.6, 1.53), (0.0, 0.0, 1.53), 90),
             ("scales", (-0.9, -1.4, 2.0), PJ["hand.R"][1] + Vector((0, 0, 0.15)), 60),
             ("sword", (0.9, -1.4, 0.7), PJ["hand.L"][1] + Vector((0, 0, -0.3)), 50)]
    for tag, loc, tgt, lens in views:
        if only and tag not in only:
            continue
        cd.lens = lens
        cam.location = W_(loc)
        cam.rotation_euler = (W_(tgt) - W_(loc)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = f"{base}_{tag}{ext}"
        bpy.ops.render.render(write_still=True)
        print("Preview", scene.render.filepath)


def export():
    activate(STATUE)
    COLL.select_set(True)
    kw = dict(filepath=OUT, use_selection=True, export_apply=True, export_yup=True)
    try:
        bpy.ops.export_scene.gltf(**kw, export_vertex_color="ACTIVE")
    except TypeError:
        bpy.ops.export_scene.gltf(**kw, export_colors=True)
    print(f"Exported {OUT}")


if POT is not None:
    # Carve the garment and its ties from the same stone as the figure.
    mats = [bpy.data.materials.new(n) for n in ("Parian", "Electrum")]
    for ob in PARTS:
        activate(ob)
        dec = ob.modifiers.new("Carving", "DECIMATE")
        dec.ratio = 0.24 if ob == FIG else (0.24 if ob.name == "Chiton" else 0.09)
        bpy.ops.object.modifier_apply(modifier=dec.name)
        ob.data.materials.clear()
        ob.data.materials.append(mats[1 if ob.name == "Armlet" else 0])
    activate(FIG)
    for ob in PARTS:
        ob.select_set(True)
    bpy.ops.object.join()
    FIG.name = "Muse%d" % POT
    for side in "RL":
        p, axis = grip(side)
        FIG[side] = list(p)
        FIG[side+"axis"] = list(axis)
    FIG["top"] = list(max((v.co.copy() for v in FIG.data.vertices), key=lambda v: v.z))
    print(FIG.name, FIG.dimensions[:], FIG["top"][:], FIG["R"][:], FIG["Raxis"][:])
    bpy.data.libraries.write(CACHE, {FIG})
elif "--preview" in ARGV:
    if "--bake" in ARGV:
        bake_ao(STATUE)
    preview(ARGV[ARGV.index("--preview") + 1])
else:
    bake_ao(STATUE)
    export()
