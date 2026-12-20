"""Blender 5.3 --background --python blender/scripts/generate_vale_skylands.py"""
from math import sin, cos, tau, pi
from pathlib import Path
from random import Random
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

bpy.ops.wm.read_factory_settings(use_empty=True)
rng = Random(880)
V, F, paint = [], [], []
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


def tree(x,z,h):
    beam((x,-2,z),(x,h*.72,z),h*.067,'634362',h*.035)
    for i in range(4):
        a = i*2.4
        u,v = x+h*.22*sin(a),z+h*.22*cos(a)
        y = h*(.52+i*.105)
        beam((x,h*.34,z),(u,y,v),h*.04,'634362')
        lathe(u,v,[(y-.12*h,.12*h),(y,.32*h),(y+.21*h,.23*h),(y+.28*h,.05*h)],
              ['b43f82','e95891','ff8da7','ffd4cc'][i],7)


def island(r, depth, count):
    n = 23
    rim = [rng.uniform(.83,1.09) for _ in range(n)]
    def layer(y, scale, noise):
        return [(r*w*scale*sin(tau*i/n),depth*(y+rng.uniform(-noise,noise)),
                 r*w*scale*cos(tau*i/n)) for i,w in enumerate(rim)]
    bottom = layer(-.94,.09,.04)
    mid = layer(-.51,.64,.14)
    lip = layer(-.12,1,.04)
    shell([bottom,mid],'403866')
    shell([mid,lip],'655680')
    shell([lip,layer(0,.98,0)],grass)
    for i in range(n):
        x,_,z = lip[i]
        t = rng.uniform(.78,.97) if i%3 else rng.uniform(.26,.53)
        w = rng.uniform(.09,.21)*r
        d = depth*rng.uniform(.52,1.04)*(1.59-t)
        lathe(x*t,z*t,[(-d,.02*w),(-d*.53,w),(-depth*.1,w*.86)],
              rng.choice(['45375d','50466e','756389','343255']),5)
    for i in range(count):
        a = tau*(i+rng.random())/count
        t = rng.uniform(.67,.84)*r
        tree(t*sin(a), t*cos(a), rng.uniform(.14,.29)*r)
    for i in range(7):
        a = rng.random()*tau
        t = rng.uniform(.74,1.35)*r
        y = -rng.uniform(.3,1.09)*depth
        w = rng.uniform(.025,.077)*r
        lathe(t*sin(a),t*cos(a),[(y-w*2,.05),(y,w),(y+w*.7,w*.6)],stone if i%3 else aqua,5)


def falls(x,z,h,w):
    for i in range(6):
        u = x+w*(i-2.5)*.37
        d = h*rng.uniform(.64,1.18)
        lathe(u,z+rng.uniform(-.13,.13)*w,[(-d,.05),(-d*.55,w*.14),(-3,w*.28),(1,w*.17)],
              [aqua,light,'72dfef'][i%3],5)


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
    for poly,col in zip(mesh.polygons,paint):
        # Alpha tags luminous surfaces for the shared Godot shader.
        rgba = [v/255 for v in bytes.fromhex(col)]+[.25 if col==light else .55 if col==aqua else 1.]
        shade = 1.
        if col not in (light,aqua) and poly.normal.length:
            origin = poly.center + .09*poly.normal
            rot = Vector((0,0,1)).rotation_difference(poly.normal)
            shade -= .085*sum(tree.ray_cast(origin,rot@ray,12)[0] is not None for ray in rays)
        for i in poly.loop_indices:
            attr.data[i].color_srgb = [c*shade for c in rgba[:3]]+[rgba[3]]
    bpy.context.collection.objects.link(bpy.data.objects.new(name,mesh))
    V.clear()
    F.clear()
    paint.clear()


palace()
save('Palace')
for i in range(3):
    island(50, [48,70,37][i], 8+i)
    if i != 1:
        falls(15,46,83,5)
    if i == 0:
        tower(0,0,0,27,7)
    elif i == 1:
        halo(24,22,1.48,0,2,gold)
        lathe(0,0,[(7,.1),(23,6),(40,.1)],light,6)
    else:
        tree(0,0,53)
    save('Isle'+str(i))
out = Path(__file__).resolve().parents[2]/'godot/assets/models/vale/skylands.glb'
bpy.ops.export_scene.gltf(filepath=str(out), export_vertex_color='ACTIVE', export_materials='NONE')
