"""Blender 5.3 --background --python blender/scripts/generate_vale_marvels.py

One colossal sight per outer realm of Sunvale -> godot/assets/models/vale/marvels.glb
  Astrolabe            Saffron Expanse, half buried in the dunes
  Gate                 Cloudcrown, a ring over a frozen waterfall (road passes below)
  Skull Vertebra Wing  Emberfall, bones laid along the volcano by vale_marvels.gd
  Lotus Pad            Jade Delta, on the harbour lake
  Penrose              Prism Hollow, three interlocked crystal elbows
  Shroom Shroom2       Prism Hollow, luminous mushroom groves
Coordinates are Godot's (Y up, metres). Vertex alpha tags the finish in vale_marvel.gdshader:
1 stone/bone, .7 gold, .5 crystal or ice, .3 thin tissue, 0 light.
"""
import sys
from math import sin, cos, tau, pi, sqrt
from pathlib import Path
import bpy
from mathutils import Vector, noise
sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_vale_wonders import (V, F, C, U, rng, rgb, vert, loft, tube, lathe, save)

X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def lerp(a, b, t):
    return tuple(x+(y-x)*t for x, y in zip(a, b))


def hoop(c, radius, u, v, wide, deep, color, n=96, arc=(0, 1), relief=0.):
    """A ring of rectangular section with bevelled rims. wide = radial, deep = axial."""
    c, u, v = Vector(c), Vector(u).normalized(), Vector(v).normalized()
    axis = u.cross(v)
    rings = []
    full = arc == (0, 1)
    for i in range(n+1):
        a = tau*(arc[0]+(arc[1]-arc[0])*i/n)
        d = u*cos(a)+v*sin(a)
        w = wide*(1+relief*(i % 2))
        ring = [(-1, -.7), (-.8, -1), (.8, -1), (1, -.7), (1, .7), (.8, 1), (-.8, 1), (-1, .7)]
        rings.append([c+d*(radius+r*w)+axis*h*deep for r, h in ring])
    loft(rings, color, not full)


def spike(p, d, length, r, color, n=5, tip=.02, base=0.):
    """A cut crystal: short shoulder, long point."""
    p, d = Vector(p), Vector(d).normalized()
    u = d.orthogonal().normalized()
    v = d.cross(u)
    tw = rng.random()*tau
    rings = []
    for t, w in ((base, .72), (.18, 1.), (.74, .82), (1, tip)):
        rings.append([p+d*length*t+(u*cos(tau*i/n+tw)+v*sin(tau*i/n+tw))*r*w for i in range(n)])
    loft(rings, color)


# ------------------------------------------------------------------- astrolabe
def astrolabe():
    gold, dark, light = rgb('e3a548', .7), rgb('8a5530', .7), rgb('9ff4ff', 0.)
    stone = rgb('c79a6b')
    c = Vector((0, 46, 0))
    # Outer meridian, standing. A bite of it has fallen into the sand.
    m = Vector((.94, 0, .34))
    hoop(c, 150, m, Y, 6, 4.6, gold, 120, (.17, 1.09), .0)
    hoop(c, 143, m, Y, 1.3, 6.4, dark, 120, (.18, 1.08))
    hoop(c, 157.5, m, Y, 1., 5.6, dark, 120, (.18, 1.08))
    axis = m.cross(Y).normalized()
    for i in range(72):                    # graduations, long at every sixth
        a = tau*i/72
        if .1 < i/72 < .165:
            continue
        d = m*cos(a)+Y*sin(a)
        long = 9 if i % 6 == 0 else 4.5
        for s in (-1, 1):
            q = c+d*150+axis*s*4.8
            loft([[q-d*long*.5+axis*s*k+w for w in (d.cross(axis)*.7, -d.cross(axis)*.7)]
                  + [q+d*long*.5+axis*s*k+w for w in (-d.cross(axis)*.7, d.cross(axis)*.7)]
                  for k in (-.3, .8)], light if i % 6 == 0 else dark)
    # The fallen arc.
    hoop((150, -132, 96), 150, Vector((.3, .1, .95)), Vector((.12, .97, -.1)), 6, 4.6, gold, 14, (.2, .28))
    # Tilted inner circles: equator, ecliptic, colure.
    for r, u, v, w, t, col in [
            (128, (1, .30, .1), (-.05, .32, 1), 4.2, 3.2, gold), (112, (.8, -.45, .5), (-.5, .1, .85), 3.4, 2.6, dark),
            (97, (.3, .9, .3), (.9, -.2, -.4), 3., 2.4, gold), (97, (.3, .9, .3), (.2, -.35, .95), 3., 2.4, gold)]:
        u = Vector(u).normalized()
        v = Vector(v)
        v = (v-u*v.dot(u)).normalized()
        hoop(c, r, u, v, w, t, col, 96)
        if r == 128:                       # twelve houses on the ecliptic
            for i in range(12):
                a = tau*i/12
                d = u*cos(a)+v*sin(a)
                spike(c+d*(r-11), d, 22, 3.2, light if i % 3 == 0 else gold, 4)
    # Alidade: a needle through the heart, tipped with a star.
    d = Vector((.42, .86, -.28)).normalized()
    tube([(*(c-d*118), .8), (*(c-d*40), 2.4), (*(c+d*40), 2.4), (*(c+d*150), .9)], gold, 6, 3)
    for k in range(4):
        q = d.orthogonal().normalized()
        q = q*cos(k*pi/4)+d.cross(q)*sin(k*pi/4)
        tip = c+d*158
        for s in (-1, 1):
            spike(tip, q*s, 17 if k % 2 else 26, 2.6, light, 4)
    spike(c+d*158, d, 34, 3.4, light, 4)
    lathe([(24*cos(pi*i/12)*-1, 24*sin(pi*i/12)+.05) for i in range(13)], light, 24, c)
    for i in range(3):                     # cage round the captive sun
        a = i*pi/3
        hoop(c, 31, (cos(a), 0, sin(a)), Y, 1.1, 1.5, gold, 48)
    # Drowned plinth and broken blocks.
    lathe([(-60, 96), (-9, 92), (-5, 88), (-5, 74), (3, 72), (6, 68), (6, 0)], stone, 40)
    for i in range(20):
        a, r = i*2.4, rng.uniform(98, 175)
        s = rng.uniform(4, 13)
        lathe([(-s, s*1.1), (s*rng.uniform(.3, .9), s*rng.uniform(.8, 1.05)), (s, 0)], stone, 4,
              (r*cos(a), 0, r*sin(a)))
    save('Astrolabe')


# ------------------------------------------------------------ gate of Cloudcrown
def gate():
    pale, gold, light = rgb('dfe6f5'), rgb('eec27a', .7), rgb('a8f0ff', 0.)
    ice = [rgb('8fd6f5', .5), rgb('c9f1ff', .5), rgb('5fb2e8', .5)]
    c, R = Vector((0, 208, 0)), 122
    hoop(c, R, X, Y, 11, 9, pale, 120)
    hoop(c, R-12.5, X, Y, 1.6, 10.4, gold, 120)
    hoop(c, R+12.5, X, Y, 1.6, 10.4, gold, 120)
    for s in (-1, 1):
        hoop(c+Z*s*9, R, X, Y, 5.2, .8, light, 120)
    for i in range(24):                    # carved voussoirs, a horn on every third
        a = tau*i/24
        d = X*cos(a)+Y*sin(a)
        t = X*-sin(a)+Y*cos(a)
        loft([[c+d*(R+r)+t*w*k+Z*z for r, w in ((-15, 2.4), (15, 3.2))
               for z in ((-11.5, 11.5) if r < 0 else (11.5, -11.5))] for k in (-1, 1)], pale)
        if i % 3 == 0 and d.y > -.5:
            h = 58 if i == 6 else 30
            spike(c+d*(R+13), d, h, 6 if i == 6 else 4.4, light if i == 6 else gold, 6)
            for s in (-1, 1):
                spike(c+d*(R+12)+t*s*7, d+t*s*.35, h*.5, 2.6, pale, 5)
    # The waterfall froze as it left the ring. A tall gap spares the road.
    for layer in range(3):
        for i in range(46):
            x = -112+224*(i+rng.random())/46
            z = (layer-1)*8+rng.uniform(-3, 3)
            top = 208-sqrt(max(0, R*R-x*x))+rng.uniform(-6, 5)
            open_h = 62*sqrt(max(0, 1-(x/27)**2)) if abs(x) < 27 else -30
            if layer != 1 and rng.random() < .25:
                open_h = max(open_h, rng.uniform(5, top-15))
            if top-open_h < 6:
                continue
            r = rng.uniform(2.4, 5.6)
            col = rng.choice(ice)
            pts = []
            for k in range(7):
                t = k/6
                y = top+(open_h-top)*t
                bulge = 1+.35*sin(k*2.1+i)
                last = .06 if open_h > -25 else 1.5
                pts.append((x+sin(k*1.3+i)*1.2, y, z+cos(k*1.7+i)*1.4, r*bulge*(1-t)+r*last*t))
            tube(pts, col, 6, 2, .25)
    for i in range(60):                    # splash of ice at the foot, icicles above
        s = 1 if i % 2 else -1
        x = s*rng.uniform(34, 128)
        z = rng.uniform(-26, 26)
        spike((x, -8, z), (x*.006+rng.uniform(-.3, .3), 1, z*.02), rng.uniform(14, 52)*(1-abs(z)/45), rng.uniform(3, 7), rng.choice(ice), 6)
    for i in range(64):
        a = pi*(i+rng.random())/64
        p = c+Vector((cos(a), sin(a), 0))*(R-13)
        spike(p+Z*rng.uniform(-7, 7), -Y, rng.uniform(5, 26)*(.4+.6*sin(a)), rng.uniform(.9, 2.), rng.choice(ice), 5)
    save('Gate')


# ------------------------------------------------------------ dragon of Emberfall
def fuse(name, voxel, ratio, color):
    """Melt the pieces built so far into one sculpted skin, then leave it in V/F."""
    o = save(name, True)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    o.data.remesh_voxel_size = voxel
    bpy.ops.object.voxel_remesh()
    m = o.modifiers.new('Soft', 'SMOOTH')
    m.factor, m.iterations = .5, 4
    m = o.modifiers.new('Few', 'DECIMATE')
    m.ratio = ratio
    skin = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    for p in skin.vertices:
        vert((p.co.x, p.co.z, -p.co.y), color)
    F.extend(tuple(p.vertices) for p in skin.polygons)
    bpy.data.objects.remove(o)


def skull():
    """Snout toward -Z, about 64 m long, chin at y 0. Jaws open."""
    bone, horn, ember = rgb('d9c6a8'), rgb('4a3a3c'), rgb('ff6a1c', 0.)
    limb = lambda p, n=12: tube(p, bone, n, 4)
    limb([(0, 27, 22, 6), (0, 29, 12, 12), (0, 29, 0, 12.5), (0, 26, -14, 8.5), (0, 23, -30, 6.8), (0, 21, -42, 5.2), (0, 20.5, -46, 1.5)], 16)
    for s in (-1, 1):
        limb([(s*5, 33, -14, 3.), (s*10, 36, -5, 3.8), (s*13, 35, 6, 3.6), (s*12, 30, 17, 2.5)])      # brow
        limb([(s*12, 28, 16, 3.4), (s*15, 22, 6, 3.6), (s*12, 20, -9, 3.), (s*6, 20, -24, 2.6)])       # cheek
        limb([(s*2.6, 27, -22, 1.8), (s*3.2, 26.4, -36, 2.2), (s*2.8, 24.5, -44, 1.4)])                # nasal ridge
        limb([(s*13.5, 24, 15, 3.6), (s*13, 11, 14, 3.8), (s*11, 5.5, 3, 3.), (s*7.5, 3.6, -16, 2.6), (s*3, 3.6, -36, 2.6), (0, 4.6, -41, 2.2)])
    fuse('Head', .85, .42, bone)
    for s in (-1, 1):
        # Empty sockets, each with one coal still burning.
        lathe([(-3.2, .1), (-2.2, 3.), (0, 4.2), (2.2, 3.), (3.2, .1)], rgb('120808'), 12, (s*10.4, 30, -5))
        lathe([(-1.5, .05), (0, 1.8), (1.5, .05)], ember, 8, (s*13.6, 30.4, -5.6))
        lathe([(-1, .05), (0, 1.2), (1, .05)], rgb('120808'), 8, (s*3.4, 24.5, -44))
        # Two pairs of swept horns, jaw spines and a crest.
        tube([(s*9, 38, 10, 4.2), (s*16, 46, 24, 3.6), (s*22, 47, 42, 2.7), (s*21, 56, 58, 1.6), (s*16, 68, 66, .2)], horn, 9, 6, .12)
        tube([(s*13, 32, 14, 3.), (s*24, 33, 24, 2.4), (s*32, 29, 38, 1.5), (s*33, 34, 50, .15)], horn, 8, 5, .12)
        tube([(s*13.5, 14, 14, 2.4), (s*20, 9, 22, 1.5), (s*24, 10, 32, .15)], horn, 7, 4)
        for i in range(9):
            t = i/8
            z = -7-34*t
            x = (12-9.2*t)*s
            big = 6.6 if i in (6, 7) else 3.6+1.2*sin(i*2.1)
            spike((x, 19.4-.0*t, z), (s*.12, -1, -.06), big, 1.25, bone, 6)
            spike((x*.88, 5.8, z+1.7), (s*.06, 1, -.05), big*.78, 1.05, bone, 6)
    for i in range(5):
        spike((0, 39-i*.4, 2+i*5), (0, 1, .75), 9-i, 1.7, horn, 5)
    save('Skull', True)


def vertebra():
    """Unit piece, 1 = neck radius. Ribs open downward along -Y; travels along -Z."""
    bone = rgb('d2bd9c')
    lathe_z = lambda pts, at: loft([[Vector((r*cos(tau*i/10), r*sin(tau*i/10), z))+Vector(at) for i in range(10)] for z, r in pts], bone)
    lathe_z([(-.8, .5), (-.72, .66), (-.3, .46), (.3, .46), (.72, .66), (.8, .5)], (0, 0, 0))
    tube([(0, .2, 0, .32), (0, 1.1, .15, .22), (0, 2., .55, .03)], bone, 6, 3)
    for s in (-1, 1):
        tube([(s*.2, .1, 0, .26), (s*.95, .35, .1, .16), (s*1.2, .3, .15, .04)], bone, 6, 3)
    save('Vertebra', True)
    for s in (-1, 1):
        tube([(s*.3, .1, 0, .24), (s*1.7, .55, .15, .25), (s*2.9, -.7, .3, .23), (s*2.9, -2.5, .35, .18), (s*1.7, -3.9, .2, .03)], bone, 7, 5, .1)
    save('Ribs', True)


def wing():
    """Right wing (+X), shoulder at the origin, about 230 m reach. Membrane hangs torn."""
    bone, skin = rgb('cbb592'), rgb('5e1f1c', .3)
    elbow, wrist = Vector((52, 46, 20)), Vector((104, 74, -14))
    tube([(0, 0, 0, 5.5), (26, 26, 12, 4.4), (*elbow, 4.8)], bone, 9, 5, .12)
    tube([(*elbow, 4.6), (80, 63, 2, 3.1), (*wrist, 3.9)], bone, 9, 5, .12)
    tube([(*wrist, 3.), (108, 90, -26, 1.8), (104, 99, -38, .1)], bone, 7, 4)
    tips = [Vector((226, 92, -20)), Vector((214, 44, 36)), Vector((172, 10, 82)), Vector((112, -8, 104)), Vector((40, -8, 78))]
    fingers = []
    for t in tips:
        a = wrist if t != tips[-1] else elbow
        mid = a.lerp(t, .5)+Vector((0, 15, 0))
        fingers.append([a, mid, t])
        tube([(*a, 2.6), (*mid, 1.7), (*t, .15)], bone, 7, 6, .08)
    bez = lambda f, t: f[0]*(1-t)**2+f[1]*2*t*(1-t)*1.+f[2]*t*t+f[1]*0
    for f, g in zip(fingers, fingers[1:]):
        rows, cols = 9, 8
        base = len(V)
        hole = [rng.random() for _ in range(rows*cols)]
        for i in range(rows+1):
            t = i/rows*.97
            for j in range(cols+1):
                k = j/cols
                p, q = bez(f, t), bez(g, t)
                sag = sin(pi*k)
                scoop = 1-.30*sag*t       # scalloped trailing edge
                r = (f[0].lerp(g[0], k)).lerp(p.lerp(q, k), scoop)-Vector((0, 7*sag*t, 0))
                vert(r, skin, (k, t))
        for i in range(rows):
            for j in range(cols):
                if hole[i*cols+j] < .05+.40*max(0, i/rows-.45):
                    continue
                a = base+i*(cols+1)+j
                F.append((a, a+1, a+cols+2, a+cols+1))
    save('Wing', True)


# ---------------------------------------------------------------- lotus of the Delta
def petal(at, yaw, length, wide, lift, curl, low, high, rows=7, cols=5):
    base = len(V)
    d = Vector((cos(yaw), 0, sin(yaw)))
    side = Vector((-sin(yaw), 0, cos(yaw)))
    p, a = Vector(at), lift
    for i in range(rows+1):
        t = i/rows
        w = wide*(sin(pi*min(1, t*.86+.12))**.75)*(1 if t < 1 else .05)
        n = d*-sin(a)+Y*cos(a)
        for j in range(cols+1):
            k = j/cols*2-1
            cup = n*(k*k*w*.42)
            tint = lerp(low, high, min(1, t*1.15*(1-.18*abs(k))))
            vert(p+side*k*w+cup, tint, (j/cols, t))
        p = p+(d*cos(a)+Y*sin(a))*(length/rows)
        a += curl/rows
    for i in range(rows):
        for j in range(cols):
            q = base+i*(cols+1)+j
            F.append((q, q+1, q+cols+2, q+cols+1))


def lotus():
    """Unit flower: radius about 1, water at y 0."""
    white, rose, deep = rgb('fff1ea', .3), rgb('ff7fa8', .3), rgb('e23f86', .3)
    for ring, (n, l, w, lift, curl) in enumerate([(11, 1.02, .27, .10, .55), (10, .92, .25, .52, .55), (8, .78, .22, .95, .5), (6, .58, .17, 1.22, .42)]):
        for i in range(n):
            petal((.16*cos(tau*(i+ring*.5)/n), .05+ring*.025, .16*sin(tau*(i+ring*.5)/n)), tau*(i+ring*.5)/n,
                  l*rng.uniform(.95, 1.05), w, lift, curl, lerp(white, rgb('ffd98a', .3), .5), deep if ring == 0 else lerp(rose, deep, .3) if ring == 1 else rose)
    gold, light = rgb('ffc24a', .7), rgb('ffe39a', 0.)
    lathe([(.02, .10), (.24, .17), (.27, .16), (.27, 0)], gold, 14)
    for i in range(12):
        r = .035+.1*(i % 3)/2
        lathe([(0, .02), (.02, .02), (.03, .001)], light, 6, (r*cos(i*2.4), .27, r*sin(i*2.4)))
    for i in range(30):
        a = tau*i/30
        tube([(.17*cos(a), .1, .17*sin(a), .006), (.24*cos(a), .26, .24*sin(a), .006), (.23*cos(a), .33, .23*sin(a), .016)], light if i % 2 else gold, 4, 2)
    save('Lotus', True)
    leaf, rim = rgb('2f8a57'), rgb('a4d65e')
    base = len(V)
    vert((0, -.03, 0), rgb('bfe07a'))
    n, rows = 40, 5
    for r in range(1, rows+1):
        t = r/rows
        for i in range(n):
            a = .10+(tau-.20)*i/(n-1)
            y = .012*sin(a*9)*t+(.085*max(0, t-.82)/.18)
            vert((t*cos(a), y, t*sin(a)), lerp(leaf, rim, t**6 if i % 4 else .35+.5*t), (t, i/n))
    for i in range(n-1):
        F.append((base, base+2+i, base+1+i))
        for r in range(rows-1):
            a = base+1+r*n+i
            F.append((a, a+1, a+n+1, a+n))
    save('Pad', True)


# ---------------------------------------------------------------------- Penrose
def penrose():
    """Three equal elbows, each resting on the next. S = side in strip widths."""
    S, w = 10, 15.
    e = [Vector((cos(pi/2+tau*k/3), sin(pi/2+tau*k/3), 0)) for k in range(3)]
    def at(bary, z):
        # Barycentric -> plane; the centre sits at S/3 each.
        q = Vector((0, 0, 0))
        for k in range(3):
            q += e[k]*bary[k]*w*2/3
        return q+Z*z
    elbow = [(0, S-1, 1), (0, 1, S-1), (S-3, 1, 2), (S-4, 2, 2), (1, 2, S-3), (1, S-1, 0)]
    tints = [rgb('48d8f0', .5), rgb('8b5cf6', .5), rgb('f08ac8', .5)]
    for k in range(3):
        pts = [tuple(p[(j-k) % 3] for j in range(3)) for p in elbow]
        mid = [sum(p[j] for p in pts)/6 for j in range(3)]
        slim = lambda p, f: tuple(a+(m-a)*f for a, m in zip(p, mid))
        rings = []
        for z, f in ((-8.5, .035), (-7, 0), (7, 0), (8.5, .035)):
            rings.append([at(slim(p, f), z) for p in pts])
        loft(rings, tints[k])
        light = rgb('ffffff', 0.)          # a bright wire along every edge
        for z in (-8.6, 8.6):
            for p, q in zip(pts, pts[1:]+pts[:1]):
                a, b = at(slim(p, .02), z), at(slim(q, .02), z)
                tube([(*a, .62), (*a.lerp(b, .5), .62), (*b, .62)], light, 4, 1)
    save('Penrose')


# --------------------------------------------------------------------- mushrooms
def shroom(name, stems):
    pale, light = rgb('cfd2f0'), rgb('8ff6ff', 0.)
    for x, z, h, r, hue in stems:
        lean = Vector((rng.uniform(-.1, .1)*h, 0, rng.uniform(-.1, .1)*h))
        top = Vector((x, h, z))+lean
        tube([(x, -1, z, .17*r), (x+lean.x*.3, h*.4, z+lean.z*.3, .10*r), (*top, .13*r)], pale, 9, 4, .12)
        deep, tip = rgb(hue[0]), rgb(hue[1])
        cap = [(.02, .10), (-.10, .55), (-.26, .92), (-.30, 1.), (-.24, 1.02), (.02, .90), (.24, .64), (.38, .32), (.42, .02)]
        n = 22
        rings, cols = [], []
        for j, (y, k) in enumerate(cap):
            rings.append([top+Vector((r*k*cos(tau*i/n), r*y*1.15+(.05*r*sin(tau*i/n*3+x) if 1 < j < 6 else 0), r*k*sin(tau*i/n))) for i in range(n)])
            cols.append((*lerp(rgb('f4c9ff')[:3], rgb(hue[1])[:3], k)[:3], .3) if j < 3 else lerp(deep, tip, max(0, 1-abs(j-4)/4)))
        loft(rings, cols)
        for i in range(24):                # gills shine under the hood
            a = tau*i/24
            d = Vector((cos(a), 0, sin(a)))
            loft([[top+d*r*k+Y*(r*1.15*y+g*r) for g in (0, -.05)]+[top+d*r*k+Y*(r*1.15*y+g*r)+d.cross(Y)*.012*r for g in (-.05, 0)]
                  for y, k in ((-.01, .16), (-.12, .55), (-.25, .9))], light)
        for i in range(13):                # freckles of light on the cap
            a, t = i*2.4, .25+.6*sqrt(i/13)
            y = .43-.45*t**2.2
            q = top+Vector((r*t*cos(a), r*y*1.15, r*t*sin(a)))
            s = r*rng.uniform(.035, .075)
            lathe([(-s*.5, s), (s*.3, s*.8), (s*.5, .01)], light, 7, q)
    save(name, True)


def mushrooms():
    violet, teal = ('3a1a78', 'b05cf0'), ('0d4f78', '35c8e0')
    shroom('Shroom', [(0, 0, 9.5, 5.2, violet), (4.6, 2.2, 5.6, 3., teal), (-3.4, 3.2, 3.9, 2.1, violet), (-2.6, -3.4, 2.4, 1.2, teal)])
    shroom('Shroom2', [(0, 0, 14.5, 3.9, teal), (-3.7, 1.4, 9.2, 2.6, violet), (2.6, -2.9, 4.2, 1.7, teal)])


if __name__ == '__main__':
    astrolabe()
    gate()
    skull()
    vertebra()
    wing()
    lotus()
    penrose()
    mushrooms()
    for o in bpy.data.objects:
        print(o.name, len(o.data.polygons), [round(v, 1) for v in o.dimensions])
        if o.name in ('Wing', 'Lotus', 'Pad'):
            continue                       # open sheets have no inside
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode='OBJECT')
    out = Path(__file__).resolve().parents[2]/'godot/assets/models/vale/marvels.glb'
    bpy.ops.export_scene.gltf(filepath=str(out), export_vertex_color='ACTIVE', export_materials='NONE')
