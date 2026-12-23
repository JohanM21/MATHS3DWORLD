"""Blender 5.3 --background --python blender/scripts/generate_vale_wonders.py

Sunvale's wonders -> godot/assets/models/vale/wonders.glb
  TreeWood / TreeLeaves  Aeterna, the world tree standing in the lake
  Whale                  sky leviathan with a garden on its back (head at -Z)
  Stag                   spirit guide (head at -Z, feet at y 0)
  Menhir / Altar         stones of the riddle circles
  Knight                 the piece missing from the castle's chess set
Coordinates below are Godot's (Y up). Vertex alpha tags finishes for the shaders.
"""
from math import sin, cos, tau, pi, sqrt
from pathlib import Path
from random import Random
import bpy
from mathutils import Vector, noise

bpy.ops.wm.read_factory_settings(use_empty=True)
rng = Random(77)
V, F, C, U = [], [], [], []   # vertices, faces, colour per vertex, uv per vertex


def rgb(h, a=1.):
    return tuple((v/255)**2.2 for v in bytes.fromhex(h))+(a,)


def vert(p, col, uv=(0., 0.)):
    V.append(Vector(p))
    C.append(col)
    U.append(uv)
    return len(V)-1


def loft(rings, colors, caps=True):
    """Rings of equal length; colors = one colour, or one per ring."""
    n = len(rings[0])
    if isinstance(colors, tuple):
        colors = [colors]*len(rings)
    start = len(V)
    for j, ring in enumerate(rings):
        for i, p in enumerate(ring):
            vert(p, colors[j], (i/n, j/(len(rings)-1)))
    for j in range(len(rings)-1):
        for i in range(n):
            a, b = start+j*n+i, start+j*n+(i+1) % n
            F.append((a, b, b+n, a+n))
    if caps:
        F.append(tuple(range(start+n-1, start-1, -1)))
        F.append(tuple(range(start+(len(rings)-1)*n, start+len(rings)*n)))


def spline(points, steps):
    """Catmull-Rom through (x,y,z,r) control points."""
    P = [Vector(p) for p in points]
    P = [2*P[0]-P[1]]+P+[2*P[-1]-P[-2]]
    out = []
    for i in range(1, len(P)-2):
        a, b, c, d = P[i-1:i+3]
        for k in range(steps):
            t = k/steps
            out.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return out+[P[-2]]


def tube(points, color, n=7, steps=5, rough=0., twist=0.):
    pts = spline(points, steps)
    u = None
    rings = []
    for i, q in enumerate(pts):
        c = q.xyz
        d = (pts[min(i+1, len(pts)-1)].xyz-pts[max(i-1, 0)].xyz).normalized()
        # Carry the frame along so the tube never twists by itself.
        u = (d.orthogonal() if u is None else u-d*u.dot(d)).normalized()
        v = d.cross(u)
        ring = []
        for k in range(n):
            a = tau*k/n+twist*i
            w = u*cos(a)+v*sin(a)
            r = max(.004, q.w)
            r *= 1+rough*noise.noise((c+w*r)*(.9/r if r > .5 else 1.))
            ring.append(c+w*r)
        rings.append(ring)
    loft(rings, color)
    return pts


def lathe(levels, color, n=16, at=(0, 0, 0)):
    loft([[Vector(at)+Vector((r*cos(tau*i/n), y, r*sin(tau*i/n))) for i in range(n)]
          for y, r in levels], color)


def save(name, smooth=False, normals=None):
    mesh = bpy.data.meshes.new(name)
    # Godot (x,y,z) -> Blender (x,-z,y)
    mesh.from_pydata([(p.x, -p.z, p.y) for p in V], [], F)
    paint = mesh.color_attributes.new(name='Paint', type='FLOAT_COLOR', domain='POINT')
    for i, c in enumerate(C):
        paint.data[i].color = c
    uv = mesh.uv_layers.new(name='UV')
    for loop in mesh.loops:
        a = U[loop.vertex_index]
        uv.data[loop.index].uv = (a[0], 1-a[1])
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True
    mesh.update()
    o = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(o)
    for store in (V, F, C, U):
        store.clear()
    return o


# ------------------------------------------------------------------ world tree
def world_tree():
    bark = rgb('c9bfd8')
    pads = []                      # leaf clouds: (centre, radius)
    strands = 9
    lathe([(-12, 13), (10, 9), (50, 7), (96, 6), (112, 2)], bark, 10)
    for i in range(strands):
        a = tau*i/strands+rng.uniform(-.12, .12)

        def at(turn, radius, y, r):
            return (radius*cos(a+turn), y, radius*sin(a+turn), r)
        reach = rng.uniform(56, 82)
        crown = rng.uniform(150, 176) if i % 3 else rng.uniform(184, 204)
        if not i % 3:
            reach *= .55
        # One strand is a root, a rib of the trunk and a bough in one sweep.
        path = [at(-.5, reach*.98, -13, 1.2), at(-.36, 46, -5, 2.6), at(-.2, 27, 3, 4.6),
                at(0, 14, 19, 6.), at(.55, 9.5, 52, 5.6), at(1.15, 9, 88, 5.2),
                at(1.5, 17, 116, 4.6), at(1.68, reach*.58, crown-21, 3.5),
                at(1.77, reach, crown, 1.7)]
        tube(path, bark, 9, 6, .34, .05)
        # A side root arches out of the water.
        side = rng.choice([-1, 1])*.38
        tube([at(-.2, 25, 4, 3.3), at(-.2+side, 41, 5.5, 2.4), at(-.2+side*1.5, 60, -7, 1.1)],
             bark, 7, 5, .3)
        tip = Vector(path[-1][:3])
        pads.append((tip+Vector((0, 7, 0)), rng.uniform(26, 32)))
        for k in range(4):
            t = [.0, .33, .66, 1.][k]
            start = Vector(path[-3][:3]).lerp(Vector(path[-2][:3]), t)
            turn = a+1.68+(-1 if k % 2 else 1)*rng.uniform(.5, 1.05)
            out = rng.uniform(25, 43)
            end = start+Vector((cos(turn)*out, rng.uniform(13, 31), sin(turn)*out))
            mid = start.lerp(end, .52)+Vector((0, 6, 0))
            tube([(*start, 2.3), (*mid, 1.5), (*end, .6)], bark, 6, 4, .2)
            pads.append((end+Vector((0, 4, 0)), rng.uniform(17, 26)))
    for i in range(11):            # crown tiers close the dome
        a, r = i*2.4, 13*sqrt(i)
        pads.append((Vector((r*cos(a), 226-r*.62, r*sin(a))), rng.uniform(19, 28)))
    wood = save('TreeWood', True)

    # Hanging sprays wrapped round flattened clouds. Colour stores the cloud's
    # own normal, so both sides of a spray share soft, rounded light.
    for c, radius in pads:
        # A dark, opaque heart (UV.x 4) keeps the sky from showing through.
        core = len(V)
        for j in range(6):
            t = pi*(j+.5)/6
            for i in range(9):
                n = Vector((sin(t)*cos(tau*i/9), cos(t), sin(t)*sin(tau*i/9)))
                k = radius*rng.uniform(.5, .62)
                vert(c+Vector((n.x*k, n.y*k*.56, n.z*k)), (n.x*.5+.5, n.y*.5+.5, n.z*.5+.5, .2), (4.5, .5))
        for j in range(5):
            for i in range(9):
                a, b = core+j*9+i, core+j*9+(i+1) % 9
                F.append((a, b, b+9, a+9))
        F.append(tuple(range(core, core+9)))
        F.append(tuple(range(core+45, core+54)))
        count = int(150*(radius/24)**2)
        for i in range(count):
            y = 1-1.97*(i+.5)/count
            s = sqrt(max(0, 1-y*y))
            b = i*2.39996+rng.random()*.4
            n = Vector((s*cos(b), y, s*sin(b)))
            p = c+Vector((n.x*radius, n.y*radius*.56, n.z*radius))*rng.uniform(.76, 1.08)
            size = rng.uniform(.25, .38)*radius
            out = Vector((n.x, 0, n.z))
            out = out.normalized() if out.length > .1 else Vector((cos(b), 0, sin(b)))
            down = (out*(.42+.7*max(0, y))+Vector((0, -.86+.5*max(0, y), 0))).normalized()
            right = down.cross(n+Vector((.01, .02, 0))).normalized()
            right = (right+n*rng.uniform(-.7, .7)).normalized()
            kind = rng.choice([0, 0, 0, 1, 2])
            code = (n.x*.5+.5, n.y*.5+.5, n.z*.5+.5, rng.random())
            ids = [vert(p+right*(u-.5)*size*1.35+down*v*size-down*size*.25, code,
                        ((kind+u)/3, v)) for u, v in ((0, 0), (1, 0), (1, 1), (0, 1))]
            F.append(tuple(ids))
        # Strings of light under the outer clouds (UV.x >= 2 marks them).
        for i in range(5):
            b = rng.random()*tau
            t = rng.uniform(.3, .86)*radius
            top = c+Vector((cos(b)*t, -radius*.3, sin(b)*t))
            fall = rng.uniform(18, 52)
            right = Vector((cos(b*3), 0, sin(b*3)))*.95
            code = (.5, .5, .5, rng.random())
            ids = [vert(top+right*(u-.5)*2-Vector((0, v*fall, 0)), code, (2+u, v))
                   for u, v in ((0, 0), (1, 0), (1, 1), (0, 1))]
            F.append(tuple(ids))
    save('TreeLeaves')


# ------------------------------------------------------------------- leviathan
def whale():
    # z, half width, top, bottom, centre height
    form = [(-72, 2.5, 1.5, 2, -1), (-69, 7, 4, 5, -1), (-60, 12, 7.5, 8.5, -.6), (-46, 15.5, 10, 11.5, 0),
            (-28, 17.5, 12, 13, 0), (-8, 17.5, 12.5, 12.5, 0), (12, 15.5, 11.5, 10.5, .5),
            (31, 11.5, 9, 7.6, 1.4), (49, 7, 6, 4.9, 2.6), (64, 3.7, 3.7, 3, 3.6), (76, 2.2, 1.7, 1.4, 4.2)]
    pts = []
    for i in range(len(form)-1):
        for k in range(3):
            t = k/3
            t = t*t*(3-2*t)*.35+t*.65
            pts.append([a+(b-a)*t for a, b in zip(form[i], form[i+1])])
    pts.append(form[-1])
    n = 28
    start = len(V)
    back, flank, belly = rgb('2b2a63', .5), rgb('4a55a6', .5), rgb('cfd4f2', .5)
    for z, w, up, low, cy in pts:
        for i in range(n):
            a = tau*i/n
            x, y = cos(a), sin(a)
            x = abs(x)**.86*(1 if x > 0 else -1)
            # Throat grooves run along the pale belly.
            groove = .965 if y < -.35 and i % 2 and z < 12 else 1.
            t = max(0, min(1, (y+.62)/.5))
            c = [b+(f-b)*t for b, f in zip(belly, flank)]
            t = max(0, min(1, (y+.05)/.6))
            c = tuple(b+(f-b)*t for b, f in zip(c, back))
            vert((x*w*groove, cy+y*(up if y > 0 else low)*groove, z), c)
    for j in range(len(pts)-1):
        for i in range(n):
            a, b = start+j*n+i, start+j*n+(i+1) % n
            F.append((a, b, b+n, a+n))
    F.append(tuple(range(start+n-1, start-1, -1)))
    F.append(tuple(range(start+(len(pts)-1)*n, start+len(pts)*n)))

    def blade(line, tint):
        # line: (centre, chord direction, chord, thickness)
        rings = []
        for c, d, chord, thick in line:
            c, d = Vector(c), Vector(d).normalized()
            rings.append([c+d*chord*u+Vector((0, thick*h, 0))
                          for u, h in ((-.5, 0), (-.2, 1), (.25, .7), (.5, 0), (.25, -.7), (-.2, -1))])
        loft(rings, tint)
    for s in (-1, 1):
        blade([((s*12, -6, -36), (0, 0, 1), 17, 2.4), ((s*24, -10, -31), (s*.1, 0, 1), 16, 1.7),
               ((s*38, -13, -21), (s*.35, 0, 1), 12, 1.1), ((s*50, -13, -7), (s*.6, 0, 1), 7, .6),
               ((s*56, -11, 3), (s*.7, 0, 1), 1.4, .15)], [flank, flank, flank, belly, belly])
        blade([((0, 4.2, 74), (0, 0, 1), 9, 1.4), ((s*11, 4.9, 80), (s*.35, 0, 1), 11, 1.),
               ((s*23, 6.4, 88), (s*.6, 0, 1), 8, .6), ((s*32, 8.4, 97), (s*.7, 0, 1), 1.2, .1)],
              [back, flank, flank, belly])
        lathe([(-1.1, .05), (-.75, .8), (0, 1.15), (.75, .8), (1.1, .05)], rgb('ffe7a8', 0.), 9, (s*13.7, -2.6, -53))
    # The garden: a mound of turf, blossoms, a ruined shrine and crystals.
    turf, moss = rgb('6fae5c'), rgb('4b7f55')
    def ground(x, z):
        return 11.4+1.9*max(0., 1-(x/11)**2-((z+10)/33)**2)
    rows = 9
    base = len(V)
    vert((0, ground(0, -10)+.5, -10), turf)
    for r in range(1, rows):
        t = r/(rows-1)
        for i in range(24):
            a = tau*i/24
            w = 1+.13*sin(3*a+1)+.08*sin(7*a)
            x, z = 11.5*t*w*cos(a), -10+33*t*w*sin(a)
            y = ground(x, z)+.5-(4.6*t**4)
            vert((x, y, z), turf if (i+r) % 3 else moss)
    for i in range(24):
        F.append((base, base+1+(i+1) % 24, base+1+i))
        for r in range(rows-2):
            a, b = base+1+r*24+i, base+1+r*24+(i+1) % 24
            F.append((a, b, b+24, a+24))
    for i in range(13):
        a = i*2.4
        x, z = 7.6*sqrt(i/13)*cos(a), -10+27*sqrt((i+.5)/13)*sin(a)
        y, h = ground(x, z), rng.uniform(5, 10)
        tube([(x, y-1, z, .45), (x+.5, y+h*.6, z, .3)], rgb('5b4566'), 5, 2)
        for k in range(3):
            q = Vector((x+.24*h*cos(a+2.1*k), y+h*(.62+.13*k), z+.24*h*sin(a+2.1*k)))
            tint = rgb(['e85a94', 'ff9dbb', 'ffd9d2'][k])
            lathe([(-.17*h, .1*h), (-.02*h, .28*h), (.14*h, .22*h), (.21*h, .04*h)], tint, 7, q)
    stone = rgb('efe3cf')
    for i in range(7):
        a = tau*i/7
        x, z = 4.3*cos(a), -14+4.3*sin(a)
        h = [9, 9, 6, 9, 3.4, 9, 7][i]
        lathe([(-1, .75), (.4, .75), (.5, .5), (h, .46), (h+.1, .8), (h+.6, .8)], stone, 7,
              (x, ground(x, z), z))
    lathe([(0, .05), (2.6, 1.3), (6.4, .05)], rgb('8dfff2', 0.), 6, (0, ground(0, -14)+3, -14))
    for i in range(9):             # crystal spine toward the tail
        z = 19+i*5.6
        y = 11.8-(z-12)*.135
        h = 4.6-i*.38
        lathe([(-1.5, .7), (h*.7, .85-.05*i), (h, .02)], rgb('7fe9ff', 0.), 5, (0, y, z))
    save('Whale', True)


# ------------------------------------------------------------------ spirit stag
def stag():
    pale = (1., 1., 1., 1.)
    def limb(p, n=10):
        tube(p, pale, n, 4)
    limb([(0, 1.62, -.78, .13), (0, 1.62, -.58, .33), (0, 1.62, -.1, .345), (0, 1.68, .4, .33),
          (0, 1.7, .76, .25), (0, 1.66, .92, .08)], 14)
    limb([(0, 1.62, -.56, .27), (0, 1.98, -.78, .2), (0, 2.34, -.92, .145), (.03, 2.58, -1.0, .13)], 12)
    # The head looks back over the shoulder at whoever is following.
    limb([(-.02, 2.6, -.94, .11), (.05, 2.62, -1.07, .15), (.17, 2.54, -1.24, .1),
          (.28, 2.45, -1.39, .07), (.33, 2.42, -1.45, .045)])
    for s in (-1, 1):
        d = Vector((.8*s, 0, .58*s)) if s > 0 else Vector((-.8, 0, -.58))
        b = Vector((.02, 2.69, -1.0))+d*.1
        e = b+d*.3+Vector((0, .1, .07))
        limb([(*b, .045), (*b.lerp(e, .5), .062), (*e, .008)], 8)
        limb([(s*.15, 1.5, -.52, .17), (s*.18, 1.12, -.58, .1), (s*.18, .84, -.6, .066),
              (s*.18, .8, -.6, .068), (s*.18, .42, -.55, .043), (s*.18, .12, -.58, .046), (s*.18, 0, -.62, .062)])
        limb([(s*.14, 1.58, .55, .25), (s*.2, 1.24, .58, .17), (s*.2, .95, .74, .083),
              (s*.2, .82, .84, .066), (s*.2, .44, .78, .045), (s*.2, .12, .76, .047), (s*.2, 0, .71, .062)])
    limb([(0, 1.78, .86, .07), (0, 1.72, 1.02, .08), (0, 1.52, 1.08, .02)], 8)
    o = save('Body', True)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    # Fuse the limbs into one skin, so the ghost shader shows no inner walls.
    o.data.remesh_voxel_size = .026
    bpy.ops.object.voxel_remesh()
    m = o.modifiers.new('Soft', 'SMOOTH')
    m.factor, m.iterations = .5, 5
    m = o.modifiers.new('Few', 'DECIMATE')
    m.ratio = .22
    skin = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    for p in skin.vertices:
        vert((p.co.x, p.co.z, -p.co.y), pale)
    F.extend(tuple(p.vertices) for p in skin.polygons)
    bpy.data.objects.remove(o)
    glow = (1., 1., 1., 0.)
    head = Vector((.02, 2.72, -1.0))
    for s in (-1, 1):
        d = Vector((.8*s, 0, .58*s))
        def q(o, y, z):
            p = head+d*o+Vector((0, y, z))
            return p
        beam = [(q(.05, 0, 0), .038), (q(.28, .2, .2), .036), (q(.56, .52, .26), .031),
                (q(.66, .92, .12), .025), (q(.56, 1.3, -.08), .009)]
        tube([(*p, r) for p, r in beam], glow, 6, 4)
        for k, (o1, y1, z1) in enumerate([(.2, .36, -.34), (.5, .62, -.22), (.94, .88, .3),
                                          (.98, 1.24, .0), (.3, 1.24, .22), (.74, .4, .5)]):
            a = beam[[0, 1, 2, 3, 3, 1][k]][0]
            e = q(o1, y1, z1)
            m = a.lerp(e, .5)-Vector((0, .07, 0))
            tube([(*a, .026), (*m, .021), (*e, .005)], glow, 5, 3)
    save('Stag', True)


# --------------------------------------------------------------- riddle circles
def menhir():
    n = 8
    r = [rng.uniform(.84, 1.12) for _ in range(n)]
    grey, gold = rgb('a39c94'), rgb('f0b85a', .3)
    rings, levels = [], [(-1.2, .82, 0), (.0, .8, 0), (.35, .73, .01), (1.3, .7, .02), (2.3, .62, .05), (3., .5, .1), (3.35, .24, .16)]
    for y, w, lean in levels:
        rings.append([(w*r[i]*cos(tau*i/n)+lean, y+(.13*sin(i*2.2) if y > .3 else 0), w*.62*r[i]*sin(tau*i/n))
                      for i in range(n)])
    loft(rings, grey)
    for y, w in ((.52, .755), (2.52, .62)):
        loft([[(w*k*r[i]*cos(tau*i/n)+.02+y*.013, y+h+.13*sin(i*2.2), w*k*.64*r[i]*sin(tau*i/n)) for i in range(n)]
              for h, k in ((0, 1), (.02, 1.07), (.12, 1.07), (.14, 1))], gold, False)
    save('Menhir')


def altar():
    stone, gold, light = rgb('a39bbd'), rgb('f0b85a', .3), rgb('ffffff', 0.)
    lathe([(-1.6, 2.7), (.1, 2.7), (.16, 2.6), (.16, 2.1), (.36, 2.1), (.42, 2.02), (.42, 0)], stone, 14)
    lathe([(.42, .62), (.5, .62), (.62, .34), (1.02, .27), (1.2, .44), (1.36, .72), (1.44, .72), (1.36, .5), (1.28, .1)], stone, 10)
    lathe([(.43, 1.86), (.47, 1.86), (.47, 1.7), (.43, 1.7)], gold, 14)
    lathe([(1.15, .45), (1.2, .5), (1.25, .5), (1.3, .6)], gold, 10)
    lathe([(1.75, .02), (2.2, .24), (2.85, .02)], light, 6)
    save('Altar')


def knight():
    ivory = rgb('eae0cf')
    lathe([(0, .62), (.12, .62), (.16, .56), (.26, .56), (.34, .46), (.44, .42), (.5, .46), (.58, .46), (.64, .38), (.66, 0)], ivory, 20)
    # Forward is -Z. Profile: crest, poll, brow, muzzle, chin, jaw, throat, chest.
    side = [(-.35, .6), (-.5, .9), (-.56, 1.25), (-.53, 1.6), (-.41, 1.92), (-.22, 2.14), (.0, 2.19),
            (.18, 2.07), (.4, 1.83), (.6, 1.6), (.69, 1.45), (.67, 1.31), (.55, 1.24), (.42, 1.27),
            (.27, 1.38), (.1, 1.33), (-.02, 1.19), (.02, 1.02), (.2, .84), (.34, .6)]
    def layer(x, k):
        ring = []
        for f, y in side:
            # Broad neck, full cheeks, narrow muzzle.
            w = 1.2-.42*max(0, (y-.6)/1.6)-.42*max(0, f-.12)
            ring.append((x*w, 1.45+(y-1.45)*k if y > .7 else y, -((f+.02)*k-.02)))
        return ring
    loft([layer(-.31, .74), layer(-.26, .89), layer(-.15, 1.), layer(.15, 1.), layer(.26, .89), layer(.31, .74)], ivory)
    crest = side[1:7]              # a braided mane standing along the neck
    tube([(0, y+.03, -(f-.03), .075) for f, y in crest], ivory, 7, 4)
    for i in range(11):
        t = i/10*4.999
        k = int(t)
        f = crest[k][0]+(crest[k+1][0]-crest[k][0])*(t-k)
        y = crest[k][1]+(crest[k+1][1]-crest[k][1])*(t-k)
        lathe([(-.1, .02), (-.05, .1), (.05, .1), (.1, .02)], ivory, 8, (0, y+.05, -(f-.06)))
    for s in (-1, 1):
        tube([(s*.1, 2.08, .08, .085), (s*.13, 2.28, .07, .075), (s*.12, 2.47, .0, .01)], ivory, 7, 3)
        lathe([(-.06, .01), (-.035, .055), (.035, .055), (.06, .01)], ivory, 8, (s*.205, 1.83, -.2))
        lathe([(-.03, .01), (0, .04), (.03, .01)], ivory, 7, (s*.125, 1.47, -.62))
        tube([(s*.2, 1.95, -.1, .03), (s*.225, 1.93, -.22, .04), (s*.18, 1.82, -.34, .02)], ivory, 6, 3)
        # Bridle: cheek strap and noseband.
        tube([(s*.19, 2.1, .03, .022), (s*.265, 1.75, -.06, .026), (s*.235, 1.52, -.3, .024), (s*.17, 1.36, -.46, .022)], ivory, 6, 4)
    save('Knight')


if __name__ == '__main__':      # imported by generate_vale_marvels.py for its helpers
    world_tree()
    whale()
    stag()
    menhir()
    altar()
    knight()
    for o in bpy.data.objects:
        print(o.name, len(o.data.polygons), [round(v, 1) for v in o.dimensions])
    # Point every closed shell outwards before the export.
    for o in bpy.data.objects:
        if o.name == 'TreeLeaves':
            continue
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode='OBJECT')
    out = Path(__file__).resolve().parents[2]/'godot/assets/models/vale/wonders.glb'
    bpy.ops.export_scene.gltf(filepath=str(out), export_vertex_color='ACTIVE', export_materials='NONE')
