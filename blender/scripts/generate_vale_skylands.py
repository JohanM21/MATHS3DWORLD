"""Blender 5.3 --background --python blender/scripts/generate_vale_skylands.py"""
from math import sin, cos, tau, pi
from pathlib import Path
from random import Random
import bpy
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree

bpy.ops.wm.read_factory_settings(use_empty=True)
rng = Random(880)
V, F, paint = [], [], []
smooth = set()                 # faces with rounded shading
stone, ivory, gold, roof, dark = 'b7a5bc', 'fff1cd', 'ed9329', '243477', '261c49'
light, aqua, grass = '81ffff', '20aec4', '78bc62'


def face(indices, color):
    F.append(indices)
    paint.append(color)


def shell(rings, color, caps=True):
    n = len(rings[0])
    a = len(V)
    for ring in rings:
        V.extend((x, -z, y) for x, y, z in ring)
    if caps:
        face(tuple(range(a+n-1, a-1, -1)), color)
    for j in range(len(rings)-1):
        for i in range(n):
            b = a+(i+1) % n
            face((a+i, b, b+n, a+i+n), color)
        a += n
    if caps:
        face(tuple(range(a, a+n)), color)


def lathe(x, z, levels, color, n=10):
    shell([[(x+r*sin(tau*(i+.5)/n), y, z+r*cos(tau*(i+.5)/n))
            for i in range(n)] for y, r in levels], color)


def beam(p, q, r, color, end=None, n=5):
    p, q = Vector(p), Vector(q)
    d = (q-p).normalized()
    u = d.orthogonal().normalized()
    v = d.cross(u)
    shell([[c+w*(u*cos(tau*i/n)+v*sin(tau*i/n)) for i in range(n)]
           for c, w in [(p,r), (q,r if end is None else end)]], color)


def halo(y, radius, tilt, roll, width, color):
    # A continuous tilted astrolabe with four diamond settings.
    u = Vector((cos(roll), sin(roll), 0))
    v = Vector((-sin(roll)*sin(tilt), cos(roll)*sin(tilt), cos(tilt)))
    axis = u.cross(v)
    rings = []
    for i in range(81):
        radial = u*cos(tau*i/80)+v*sin(tau*i/80)
        c = Vector((0,y,0))+radius*radial
        rings.append([c+width*d for d in (radial, axis, -radial, -axis)])
        if i % 20 == 0 and i < 80:
            for side in (-1,1):
                beam(c, c+radial*side*width*6, width*2.7, light, .1)
    shell(rings, color, False)


def tower(x, z, base, h, r, pinnacle=False):
    y = base+h
    n = 12 if pinnacle else 8
    def profile(levels, color):
        lathe(x,z,[(y+a*r,b*r) for a,b in levels],color,n)
    lathe(x,z,[(base,1.14*r),(base+h*.25,r),(y,r)],ivory,n)
    profile([(-1.85,1.03),(-1.66,1.12),(-1.57,1.12)],gold)
    profile([(-1.57,1.04),(-.28,1.04)],dark)
    for i in range(n):
        a = tau*i/n
        u, v = x+r*sin(a), z+r*cos(a)
        lathe(u,v,[(y-1.48*r,.135*r),(y-.68*r,.135*r),(y-.4*r,.01*r)],light,5)
        a += pi/n
        u, v = x+r*sin(a), z+r*cos(a)
        lathe(u,v,[(base,.135*r),(y-.25*r,.125*r)],stone,5)
    profile([(-.35,1.07),(-.1,1.31),(0,1.31)],ivory)
    profile([(0,1.4),(.14,1.4)],gold)
    profile([(.14,1.4),(.52,1.04),(1.6,.56),(3.25,.04)],roof)
    profile([(1.25,.76),(1.39,.72)],aqua)
    profile([(2.63,.28),(2.8,.31),(3.14,.11),(3.92,.025)],gold)
    if pinnacle:
        for i in range(n):
            a = tau*(i+.5)/n
            beam((x+r*1.41*sin(a),y+.12*r,z+r*1.41*cos(a)),
                 (x+r*.08*sin(a),y+3.19*r,z+r*.08*cos(a)),.63,gold,.17)
        tip = y+3.86*r
        lathe(x,z,[(tip,.05),(tip+6,3),(tip+14,.05)],light,6)
    else:
        tip = y+3.73*r
        shell([[(x,tip,z),(x,tip-5,z),(x,tip-3,z+.4)],
               [(x+12,tip-2,z+2),(x+12,tip-2.4,z+2),(x+12,tip-2.2,z+2.2)]],'df3267')


def mix(a, b, t):
    """Blend two hex colours."""
    t = max(0, min(1, t))
    return ''.join('%02x' % round(p+(q-p)*t) for p, q in zip(bytes.fromhex(a), bytes.fromhex(b)))


def blob(c, r, flat, dark_leaf, light_leaf, n=11, rows=7):
    """A lumpy, smooth leaf cloud: shaded below, sunlit above (colour per corner)."""
    base = len(V)
    c = Vector(c)
    tint = []
    for j in range(rows+1):
        t = pi*j/rows
        for i in range(n):
            a = tau*(i+.5*(j % 2))/n
            d = Vector((sin(t)*cos(a), cos(t), sin(t)*sin(a)))
            k = r*(1+.42*noise.noise(d*1.9+c*.37)+.20*noise.noise(d*4.3+c))
            q = c+Vector((d.x*k, d.y*k*flat, d.z*k))
            V.append((q.x, -q.z, q.y))
            tint.append(mix(dark_leaf, light_leaf, .46+.50*d.y+.30*noise.noise(d*5+c)))
    for j in range(rows):
        for i in range(n):
            a, b = j*n+i, j*n+(i+1) % n
            smooth.add(len(F))
            face((base+a, base+a+n, base+b+n, base+b), [tint[a], tint[a+n], tint[b+n], tint[b]])


PETALS = [('8e2c74', 'ffc3d8'), ('a5406f', 'ffd9d0'), ('6a3f9c', 'd9b8ff'), ('1f6f6a', '9fe3b0')]
def tree(x, z, h, y=0):
    lean = Vector((rng.uniform(-.09, .09)*h, 0, rng.uniform(-.09, .09)*h))
    foot, fork = Vector((x, y-2, z)), Vector((x, y+h*.42, z))+lean
    beam(foot, fork, h*.062, '5b4059', h*.04, 6)
    tones = PETALS[rng.choice([0, 0, 1, 1, 2, 3])]
    for i in range(5):
        a = i*2.4+x
        q = fork+Vector((h*.25*sin(a), h*(.12+.07*i), h*.25*cos(a)))
        if i == 4:
            q = fork+Vector((0, h*.44, 0))
        beam(fork, q, h*.03, '5b4059', h*.015)
        blob(q+Vector((0, h*.05, 0)), h*rng.uniform(.19, .25), .68, *tones)


def island(r, depth, count):
    n = 44
    rim = [1+.17*noise.noise(Vector((cos(tau*i/n)*1.7+r, sin(tau*i/n)*1.7, depth)))
           + .09*noise.noise(Vector((cos(tau*i/n)*5+r, sin(tau*i/n)*5, 3))) for i in range(n)]
    def layer(y, scale, rough):
        out = []
        for i, w in enumerate(rim):
            a = tau*i/n
            k = 1+rough*noise.noise(Vector((cos(a)*4.2, y*5+r, sin(a)*4.2)))
            out.append((r*w*scale*k*sin(a), depth*(y+.10*rough*noise.noise(Vector((a*3, y*9, r)))), r*w*scale*k*cos(a)))
        return out
    # Bedded rock: hard, light ledges stand out from soft, dark seams.
    lips = [(-1.02, .03), (-.90, .13), (-.76, .27), (-.72, .24), (-.58, .44), (-.54, .40),
            (-.42, .61), (-.38, .56), (-.27, .78), (-.23, .73), (-.14, .95), (-.10, .92), (-.05, 1.)]
    rings = [layer(y, k, .55 if y < -.12 else .12) for y, k in lips]
    for j in range(len(rings)-1):
        shell([rings[j], rings[j+1]], mix('3a2d62', 'a48fb4', j/len(lips)) if j % 2 else mix('2c2450', '6f5c8c', j/len(lips)), False)
    # Turf: a rolled lip hanging over the edge, then soft mounds to the middle.
    def turf(k, y):
        out = []
        for i, w in enumerate(rim):
            a = tau*i/n
            q = Vector((r*w*k*sin(a), 0, r*w*k*cos(a)))
            swell = .030*r*(1+noise.noise(q*(5./r)))*(1-k)*2.2
            out.append((q.x, y+swell, q.z))
        return out
    droop = [(q[0]*1.035, -depth*.05-r*rng.uniform(.012, .075), q[2]*1.035) for q in rings[-1]]
    shell([droop, turf(1.045, -.6)], '3f8a4a', False)
    greens = ['5fae4e', '7cc257', '8fcf62', '7cc257', '9ad46a']
    ks = [1.045, .99, .84, .64, .40, .02]
    for j in range(5):
        shell([turf(ks[j], -.6 if j == 0 else 0), turf(ks[j+1], 0)], greens[j], False)
    for i in range(n):                     # hanging roots and pointed keels
        if i % 2:
            continue
        x, _, z = rings[-1][i]
        t = rng.uniform(.35, .9)
        w, d = rng.uniform(.05, .12)*r, depth*rng.uniform(.5, .95)*(1.45-t)
        lathe(x*t, z*t, [(-d, .02*w), (-d*.62, w*.55), (-d*.45, w), (-depth*.12, w*.8)],
              rng.choice(['4a3a6c', '5c4b80', '7a668f']), 6)
    for i in range(int(n*.8)):             # vines with leaves, some of them in flower
        a = tau*(i+rng.random())/(n*.8)
        k = rim[int(a/tau*n) % n]*r*rng.uniform(1.0, 1.04)
        drop = r*rng.uniform(.12, .46)
        top = Vector((k*sin(a), -1, k*cos(a)))
        tip = top+Vector((-.05*k*sin(a), -drop, -.05*k*cos(a)))
        beam(top, tip, r*.006, '3f7d49', r*.002, 3)
        for q in range(4):
            c = top.lerp(tip, (q+.6)/4.3)
            s = r*rng.uniform(.013, .026)*(1.3-q*.2)
            lathe(c.x, c.z, [(c.y-s*1.4, .05*s), (c.y, s), (c.y+s, .1*s)],
                  rng.choice(['4f9c55', '6cb85c', '6cb85c', 'e987b4']), 5)
    for i in range(count):
        a = tau*(i+rng.random())/count
        t = rng.uniform(.62, .84)*r
        tree(t*sin(a), t*cos(a), rng.uniform(.17, .32)*r)
    for i in range(count*3):               # shrubs and wildflowers
        a, t = rng.random()*tau, rng.uniform(.55, .95)*r
        s = r*rng.uniform(.012, .034)
        blob((t*sin(a), s*.5, t*cos(a)), s, .8, *rng.choice([('2f6b3c', '9ad46a'), ('2f6b3c', 'bfe07a'), ('b0508a', 'ffd0e2'), ('6f58c0', 'cfc0ff')]), 6, 4)
    for i in range(11):                    # drifting shards
        a = rng.random()*tau
        t = rng.uniform(.74, 1.45)*r
        y = -rng.uniform(.3, 1.09)*depth
        w = rng.uniform(.025, .077)*r
        lathe(t*sin(a),t*cos(a),[(y-w*2,.05),(y,w),(y+w*.7,w*.6)],'6f5c8c' if i%3 else aqua,5)
        if i % 3:
            lathe(t*sin(a),t*cos(a),[(y+w*.66,w*.66),(y+w*.8,w*.62),(y+w*.95,.05)],grass,5)


def falls(x, z, h, w):
    """Sheets of water that roll over the lip, spread and fray (animated in the shader)."""
    for i in range(4):
        u, half = x+w*(i-1.5)*.62, w*rng.uniform(.34, .52)
        d = h*rng.uniform(.74, 1.12)
        rows = []
        out = Vector((x, 0, z)).normalized()
        side = Vector((out.z, 0, -out.x))
        root = Vector((x, 0, z))+side*(u-x)
        for k in range(12):
            t = k/11
            push = -w*.9+w*1.5*min(1, t*5)+w*.25*sin(k+i)*t
            y = 1.6-d*max(0, t-.06)**1.12-(.0 if t > .06 else 0)
            wide = half*(1+.55*t)*(1 if k < 11 else .2)
            c = root+out*push+Vector((0, y, 0))
            rows.append([c-side*wide, c+out*wide*.35, c+side*wide, c-out*wide*.12])
        shell(rows, [aqua, '72dfef', 'b8f4ff', '4fc8de'][i], False)


def palace():
    island(114,83,23)
    falls(-76,72,124,9)
    falls(86,57,88,5)
    # Stacked circular galleries surround the high keep.
    for y,r in [(0,79),(19,55),(38,34)]:
        lathe(0,0,[(y,r),(y+17,r)],stone,32)
        lathe(0,0,[(y+5,r+1),(y+16,r+1)],dark,32)
        for i in range(32):
            a = tau*i/32
            lathe(r*sin(a),r*cos(a),[(y+3,2),(y+12,2),(y+16,4)],ivory,6)
        lathe(0,0,[(y+16,r+4),(y+19,r+4)],gold,32)
    tower(0,-6,53,66,15,True)
    for s in (-1,1):
        tower(s*31,-23,34,65,10)
        tower(s*50,11,17,51,10)
        tower(s*19,46,16,42,8)
        tower(s*80,-20,0,46,9)
        tower(s*46,64,0,28,7)
        tower(s*13,79,0,26,6)
        # Detached watchtowers and slender sky bridges.
        beam((s*76,21,-20),(s*148,21,-20),3,ivory)
        beam((s*76,24,-20),(s*148,24,-20),.85,gold)
        for i in range(10):
            x = s*(84+i*6)
            y = 16-21*((i-4.5)/4.5)**2
            beam((x,y,-20),(x,21,-20),.85,stone)
            beam((x,y,-20),(x+s*6,16-21*((i-3.5)/4.5)**2,-20),1.6,gold)
        lathe(s*148,-20,[(-26,.2),(9,17),(19,19)],dark,9)
        lathe(s*148,-20,[(17,20),(21,20)],grass,9)
        tower(s*148,-20,21,30 if s<0 else 41,8)
    halo(99,80,.72,.44,2.1,gold)
    halo(99,85,.72,.44,.54,light)
    halo(-51,83,.06,-.12,1.65,gold)
    lathe(0,0,[(-116,.1),(-86,12),(-57,.1)],light,6)


def save(name):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(V,[],F)
    mesh.update()
    attr = mesh.color_attributes.new(name='Paint',type='BYTE_COLOR',domain='CORNER')
    # Bake short-range ambient occlusion into the paint for shadow-free rendering.
    tree = BVHTree.FromPolygons(V,F)
    rays = [Vector((cos(i*2.4),sin(i*2.4),.25+i*.18)).normalized() for i in range(6)]
    water = (aqua, 'b8f4ff', '72dfef', '4fc8de')
    for poly,col in zip(mesh.polygons,paint):
        # Alpha tags for the Godot shader: .25 light, .55 water, .8 leaves, 1 the rest.
        corners = col if isinstance(col, list) else [col]*len(poly.loop_indices)
        tag = .8 if isinstance(col, list) else .25 if col==light else .55 if col in water else 1.
        poly.use_smooth = poly.index in smooth
        shade = 1.
        if tag > .6 and poly.normal.length:
            origin = poly.center + .09*poly.normal
            rot = Vector((0,0,1)).rotation_difference(poly.normal)
            shade -= .085*sum(tree.ray_cast(origin,rot@ray,12)[0] is not None for ray in rays)
        for i,c in zip(poly.loop_indices,corners):
            attr.data[i].color_srgb = [v/255*shade for v in bytes.fromhex(c)]+[tag]
    bpy.context.collection.objects.link(bpy.data.objects.new(name,mesh))
    V.clear()
    F.clear()
    paint.clear()
    smooth.clear()


palace()
save('Palace')
for i in range(3):
    island(50, [54,76,46][i], 9+i)
    if i != 1:
        falls(15,46,83,5)
    if i == 0:
        tower(0,0,0,27,7)
    elif i == 1:
        halo(24,22,1.48,0,2,gold)
        lathe(0,0,[(7,.1),(23,6),(40,.1)],light,6)
    else:
        tree(0,0,60)
    save('Isle'+str(i))
out = Path(__file__).resolve().parents[2]/'godot/assets/models/vale/skylands.glb'
bpy.ops.export_scene.gltf(filepath=str(out), export_vertex_color='ACTIVE', export_materials='NONE')
