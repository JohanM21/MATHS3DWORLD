"""Blender 5.3 --background --python generate_vale_models.py. Dimensions in Godot metres."""
from pathlib import Path
from math import sin, cos, pi, tau, sqrt
from mathutils import Vector
import bpy, random, sys
from mathutils.bvhtree import BVHTree
sys.path.insert(0,str(Path(__file__).parent))
from generate_vale import png
from generate_vale_surfaces import branch_atlas, stroke
import numpy as np

out=Path(__file__).resolve().parents[2]/'godot/assets/models/vale'
out.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
random.seed(113)
V=[]; F=[]; C=[]; K=[]
wall='c8b99f'; stone='948e84'; ivory='dfd2b5'; shadow='57544c'; trim='b9ad98'
gold='c09553'; brass='926635'; tile='385067'; blue='526475'; navy='293038'
oak='4d3427'; wood='8b5a3c'; glass='24333b'; light='93adad'; red='973830'

def face(f,col,kind=0):
    if kind==0:
        if col in (oak,wood): kind=9
        elif col in (gold,brass): kind=10
        elif col in (glass,light): kind=11
        elif col==wall: kind=2
    F.append(f); C.append(col); K.append(kind)

def bands(rings,col,kind=0,caps=True):
    n=len(rings[0]); a=len(V)
    for r in rings:
        V.extend((x,-z,y) for x,y,z in r)
    if caps: face(tuple(range(a+n-1,a-1,-1)),col,kind)
    for j in range(len(rings)-1):
        for i in range(n):
            b=a+(i+1)%n
            face((a+i,b,b+n,a+n+i),col,kind)
        a+=n
    if caps: face(tuple(range(a,a+n)),col,kind)

def prism(coords,z,d,col,kind=0):
    bands([[(x,y,t) for x,y in coords] for t in (z-d/2,z+d/2)],col,kind)

def box(x,y,z,w,h,d,col,kind=0):
    u,v=w*.5,h*.5
    prism([(x-u,y-v),(x+u,y-v),(x+u,y+v),(x-u,y+v)],z,d,col,kind)

def beam(a,b,r,col,n=6,r2=None,kind=0):
    a,b=Vector(a),Vector(b)
    t=(b-a).normalized(); u=t.orthogonal().normalized(); v=t.cross(u)
    bands([[p+rad*(cos(tau*i/n)*u+sin(tau*i/n)*v) for i in range(n)]
           for p,rad in [(a,r),(b,r if r2 is None else r2)]],col,kind)

def lathe(x,z,levels,col,n=12,kind=0):
    bands([[(x+r*sin(tau*(i+.5)/n),h,z+r*cos(tau*(i+.5)/n)) for i in range(n)]
           for h,r in levels],col,kind)

def rotate(start,a,x=0,z=0):
    for i in range(start,len(V)):
        u,v,w=V[i]
        V[i]=(u*cos(a)-v*sin(a)+x,u*sin(a)+v*cos(a)-z,w)

def save(name):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(V,[],F)
    # Short contact rays darken recesses, eaves, masonry joints and timber trim.
    mesh.update()
    tree=None if name.startswith(('Pine','Bloom','Elm','Amber','Thicket')) else BVHTree.FromPolygons(V,F)
    rays=[Vector((cos(i*2.4),sin(i*2.4),.15+i*.142)).normalized() for i in range(9)]
    up=Vector((0,0,1))
    attr=mesh.color_attributes.new(name='Paint',type='BYTE_COLOR',domain='CORNER')
    uv=mesh.uv_layers.new(name='Surface')
    for poly,col,k in zip(mesh.polygons,C,K):
        if not tree and k==9:
            poly.use_smooth=True
        rgb=[v/255 for v in bytes.fromhex(col)]
        n=poly.normal
        if tree and n.length: rays_n=[up.rotation_difference(n)@r for r in rays]
        for i,idx in enumerate(poly.loop_indices):
            ao=1.
            if tree and n.length:
                p=mesh.vertices[mesh.loops[idx].vertex_index].co.lerp(poly.center,.055)+n*.023
                for direction in rays_n:
                    dist=tree.ray_cast(p,direction,2.1)[3]
                    if dist is not None: ao-=.082*(1-dist/2.1)
            attr.data[idx].color_srgb=(*rgb,ao)
            if k in (7,8,12,13,14,15) or (k==6 and name=='Bloom'):
                u,v=[(0,0),(1,0),(1,1),(0,1)][i]
                uv.data[idx].uv=(k+.99*u,1-v)
            else:
                uv.data[idx].uv=(k,0)
    mesh.update()
    ob=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(ob)
    V.clear(); F.clear(); C.clear(); K.clear()

def lancet(x,y,z,w,h,frame=True):
    def arch(width,height,depth,col):
        a,b=width/2,height*.78
        prism([(x-a,y),(x+a,y),(x+a,y+b),(x+.68*a,y+.91*height),(x,y+height),
               (x-.68*a,y+.91*height),(x-a,y+b)],z+depth,.09,col)
    if frame:
        arch(w*1.44,h*1.12,.025,stone)
        arch(w*1.28,h*1.08,.053,ivory)
    arch(w,h,.10,glass)
    if frame:
        box(x,y+h*.38,z+.166,w*.08,h*.77,.04,gold)
        box(x,y+h*.63,z+.168,w,.085,.043,gold)
        box(x,y,z+.12,w*1.52,.19,.4,trim)
        for side in (-1,1):
            box(x+w*.478*side,y+h*.38,z+.156,w*.068,h*.79,.09,shadow)
            box(x+w*.218*side,y+h*.39,z+.154,w*.025,h*.82,.03,brass)
        for t in [.19,.4,.79]:
            box(x,y+h*t,z+.16,w*(.85 if t>.7 else 1),.04,.04,brass)
        box(x,y-.14,z+.08,w*1.24,.12,.34,stone)

def flag(x,y,z,size):
    beam((x,y-.45,z),(x,y+size*1.3,z),size*.034,brass)
    lathe(x,z,[(y+1.26*size,.1*size),(y+1.6*size,.01)],gold,6)
    for j in range(12):
        start=len(V)
        for i,k in [(j,0),(j+1,0),(j+1,1),(j,1)]:
            t=i/12
            u=t*(1.67 if k else 1.94)
            h=.42+.32*t+.76*k*(1-.59*t)-.19*sin(t*pi)
            V.append((x+size*u,-z-size*.14*sin(t*tau),y+size*h))
        face((start,start+1,start+2,start+3),red,3)
        V.extend(V[start:start+4])
        face((start+7,start+6,start+5,start+4),red,3)

def tower(name,r,h,n,roof):
    lathe(0,0,[(-1,r*1.19),(1,r*1.19),(2.3,r),(h-1,r),(h+1,r*1.16)],wall,n,2)
    for y in [2.4,h*.58,h-1.6,h+.95]:
        lathe(0,0,[(y-.3,r*1.01),(y,r*1.09),(y+.38,r*1.09)],stone if y<3 else ivory,n)
    for i in range(n):
        a=tau*i/n
        start=len(V)
        d=r*cos(pi/n)
        lancet(0,h*.66,d,r*.256,h*.215,r>3.5)
        if r>3.5:
            lancet(0,h*.28,d,r*.21,h*.18,False)
            box(r*sin(pi/n),h*.49,d,r*.128,h*.93,r*.126,ivory)
            for y in [h-.57,h*.55,2.1]:
                box(r*sin(pi/n),y,d*1.044,r*.19,.39,r*.23,trim)
            # Alternating projecting corbels carry the upper gallery.
            box(0,h-.19,d*1.062,r*.23,1.48,r*.23,stone)
            box(0,h+.47,d*1.114,r*.35,.43,r*.31,ivory)
        else:
            lancet(0,h*.36,d,r*.17,h*.17,False)
            box(r*sin(pi/n),h*.51,d,.23,h*.93,.24,trim)
        rotate(start,a)
    if not roof:
        lathe(0,0,[(h+.65,r*1.18),(h+1.46,r*1.18)],trim,n)
        for i in range(n):
            start=len(V)
            box(0,h+2,r*1.03,r*.33,1.33,r*.26,wall)
            rotate(start,i*tau/n)
        flag(0,h+2,0,2.4)
    else:
        t=h+1.16
        lathe(0,0,[(t-.32,r*1.21),(t,r*1.35),(t+.25,r*1.34)],navy,n)
        if roof=='dome':
            levels=[(t+r*1.59*sin(i*pi/20),r*1.26*cos(i*pi/20)+.011) for i in range(11)]
        else:
            levels=[(t,r*1.34),(t+r*.19,r*1.16),(t+r*.79,r*.88),(t+r*2.2,r*.46),
                    (t+r*2.41,r*.34),(t+r*3.71,r*.145),(t+r*4.57,.06)]
        lathe(0,0,levels,tile,n,1)
        for i in range(0,n,2):
            a=tau*(i+.5)/n
            prev=None
            for y,rad in levels:
                p=(rad*sin(a),y,rad*cos(a))
                if prev: beam(prev,p,r*.019,gold if roof=='dome' or r>4 else blue,4)
                prev=p
        for y,rad in levels[:-1:3]:
            lathe(0,0,[(y,rad+.063),(y+.12,rad+.06)],gold if r>4 else blue,n)
        if roof!='dome':
            for i in range(0,n,2):
                start=len(V)
                rad=r*1.01
                box(0,t+r*.59,rad,r*.33,r*.75,r*.46,trim)
                lancet(0,t+r*.31,rad+r*.23,r*.17,r*.42,False)
                lathe(0,rad,[(t+r*.94,.34*r),(t+r*1.82,.015)],tile,8,1)
                beam((0,t+r*1.71,rad),(0,t+r*1.98,rad),.067,gold)
                rotate(start,i*tau/n)
        t=levels[-1][0]
        lathe(0,0,[(t-1.7,.37),(t-.65,.4),(t,.74),(t+.82,.31)],gold,8)
        flag(0,t+.65,0,r*.46)
    save(name)

tower('Spear',3.3,25,10,True)
tower('Crown',5.8,31,12,True)
tower('Luna',5.6,22,12,'dome')
tower('Guard',4,12,12,False)

# Pitched gables with projecting eaves and raised timber frames.
def house(name,w,h,d,pitch,palace=False):
    a=w/2; b=d/2
    box(0,h*.5-.4,0,w,h+.8,d,wall,2 if palace else 17)
    prism([(-a,h),(a,h),(0,h+pitch)],0,d,wall)
    for i in [-1,1]:
        outline=[(0,h+pitch-.26),(i*(a+.58),h-.71),(i*(a+.58),h-.29),(0,h+pitch+.19)]
        prism(outline[::i],0,d+1.42,tile,1)
    beam((0,h+pitch+.13,-b-.8),(0,h+pitch+.13,b+.8),.16,gold if palace else navy)
    timber=stone if palace else oak
    for floor in range(0,h,4):
        box(0,floor+.22,0,w+.3,.42,d+.3,timber)
    for i in range(4):
        start=len(V)
        u,v=(a,b) if i%2==0 else (b,a)
        for x in [-u+.1,0,u-.1]:
            box(x,h*.5,v,.27,h,.33,timber)
        if i%2==0:
            for s in [-1,1]:
                beam((s*a,h,v+.24),(0,h+pitch,v+.24),.21,timber,4)
                beam((s*a*.46,h,v+.22),(s*a*.46,h+pitch*.51,v+.22),.15,timber,4)
            lancet(0,h+.5,v,.9,pitch*.54,False)
        for x in [-u*.55,u*.55]:
            for y in range(1,h,4):
                lancet(x,y,v,1.28,2.22,palace or i!=2)
                if not palace and i==0:
                    for side in (-1,1):
                        box(x+side*1.13,y+.89,v+.12,.49,1.9,.13,wood)
                        for height in [.22,1.53]:
                            box(x+side*1.13,y+height,v+.21,.53,.094,.069,oak)
                    if y>1:
                        box(x,y-.34,v+.24,2.31,.45,.65,wood)
                        box(x,y-.1,v+.24,2.43,.1,.76,oak)
                        for k in range(11):
                            beam((x-1+k*.2,y-.13,v+.42),(x-1+k*.2,y+.12+.11*sin(k*5),v+.67),.133,'54623a',5,.062)
            if not palace:
                beam((x*.3,h-3.78,v+.04),(x*1.65,h-.24,v+.04),.115,wood,4)
        box(0,h-.23,v,u*2+.48,.35,.42,trim if palace else wood)
        if not palace:
            box(0,.29,v,u*2+.24,.77,.44,stone,2)
            box(0,.71,v,u*2+.37,.12,.52,trim)
            for side in (-1,1):
                box(side*(u-.48),h*.5,v,.14,h,.21,wood)
                for floor in range(4,h,4):
                    box(side*u*.47,floor-.34,v,u*.98,.12,.42,oak)
                    beam((side*u*.15,floor+.26,v+.11),(side*u*.42,floor+1.97,v+.11),.116,oak,4)
        if i%2:
            # Paired attic dormers and open rafter ends under the eaves.
            for j in range(-int(u),int(u)+1):
                box(j,h-.45,v+.35,.17,.22,.93,timber)
            for side in (-1,1):
                x=u*side*.48; Y=h+pitch*.45; z=v*.66
                box(x,Y-.54,z,1.76,1.84,2.72,stone if palace else wall)
                prism([(x-.88,Y+.37),(x+.88,Y+.37),(x,Y+1.56)],z,2.72,trim)
                lancet(x,Y-.96,z+1.36,.74,1.31,False)
                for s in (-1,1):
                    prism([(x,Y+1.41),(x+s*1.12,Y+.16),(x+s*1.12,Y+.38),(x,Y+1.71)][::s],z,3.16,tile,1)
        rotate(start,i*pi/2)
    box(0,1.58,b+.24,1.88,3.16,.22,oak)
    box(0,1.51,b+.38,1.58,2.98,.12,wood)
    for u in [-.56,-.28,0,.28,.56]:
        box(u,1.49,b+.441,.022,2.91,.013,oak)
    for y in [.34,2.29]:
        box(-.23,y,b+.47,1.2,.085,.062,navy)
    for j in range(3):
        box(0,.05-j*.041,b+.58+j*.24,2.59+j*.16,.18,.43,stone,2)
    box(.5,1.4,b+.46,.17,.22,.07,gold)
    for x in [-1.12,1.12]: box(x,1.75,b+.45,.2,3.5,.4,timber)
    box(0,3.42,b+.63,2.91,.27,1.63,navy)
    for sign in (-1,1):
        beam((sign*1.08,2.55,b+.37),(sign*1.08,3.36,b+1.32),.095,wood,5)
        box(sign*1.09,3.21,b+.69,.19,.16,1.5,oak)
    # Iron ring knocker with plate, strap hinges and square studs.
    for angle in range(12):
        a=angle*tau/12
        b2=a+tau/12
        beam((.09*sin(a),1.69+.09*cos(a),b+.52),(.09*sin(b2),1.69+.09*cos(b2),b+.52),.019,brass,5)
    for h0 in [.35,2.29]:
        for u in [-.67,-.39,-.11,.22]:
            beam((u,h0,b+.48),(u,h0,b+.54),.034,brass,6)
    box(a*.54,h+pitch*.68,-b*.48,1.15,pitch*.8,1.27,stone,2)
    box(a*.54,h+pitch*1.06,-b*.48,1.48,.29,1.55,ivory)
    for j in [-1,1]:
        lathe(a*.54+j*.32,-b*.48,[(h+pitch*1.06,.22),(h+pitch*1.06+.9,.19),(h+pitch*1.06+1.04,.28)],wood,8)
    save(name)

house('Gable',10,8,12,5)
house('Villa',12,12,13,6)
house('Hall',18,20,24,11,True)

# The royal facade combines a twelve-lobed rose with a ceremonial portal.
def medallion(x,y,z,r):
    def ring(a,b,depth,col):
        beam((x,y,z+a),(x,y,z+b),depth*r,col,32)
    ring(0,.27,1.08,ivory)
    ring(.27,.44,1.0,brass)
    ring(.44,.55,.951,navy)
    ring(.55,.66,.875,tile)
    for i in range(12):
        a=i*tau/12
        P=lambda t,b=0:(x+r*t*sin(a+b),y+r*t*cos(a+b),z+.68)
        beam(P(.14),P(.96),.022*r,gold,5)
        beam(P(.52),P(.80,pi/12),.026*r,gold,5)
        beam(P(.52,pi/6),P(.80,pi/12),.026*r,gold,5)
        beam(P(.85,pi/12),P(.86,pi/12),.081*r,light,8)
    ring(.68,.8,.345,gold)
    ring(.8,.86,.27,navy)
    ring(.86,.95,.18,light)
medallion(0,32,0,6.83)
for side in [-1,1]:
    for x in [9,15]:
        for y in [10,18,26,34]:
            lancet(side*x,y,0,2.52,5.66)
        box(side*(x+2.23),23,.22,.71,38,.78,ivory)
    x=side*12
    prism([(x-1.42,17),(x,15),(x+1.42,17),(x+1.42,39),(x-1.42,39)],.96,.14,blue,1)
    box(x,28,1.09,.17,21,.14,gold)
    for y in [19,26,33]:
        prism([(x-1,y),(x,y-1.7),(x+1,y),(x,y+1.7)],1.15,.12,gold)
    for x in [4.51,6.05]:
        lathe(x*side,1,[(0,1.08),(1.2,1.08),(1.7,.76),(8,.76),(9,1.13)],ivory)
        lathe(x*side,1,[(8.94,1.09),(9.42,.97),(13,.01)],gold)
    for y in [2,5.3]:
        box(side*1.77,y,.98,2.8,.26,.23,brass)
    box(side*.23,4.23,1,.26,7.99,.23,gold)
lancet(0,0,.24,7.8,12.4)
box(0,4,.79,7.05,8,.21,oak)
for s in [-1,1]:
    beam((s*7,9,1.05),(0,15,1.05),.59,ivory,6)
    beam((s*7,9.74,1.05),(0,15.77,1.05),.22,gold,6)
for x in range(-6,7,3):
    lancet(x,17,.14,1.83,6.6)
for y in [15.92,24.51,40.5]:
    box(0,y,.38,37.94,.37,1.38,ivory)
    box(0,y+.34,.53,37.94,.19,1.44,gold)
save('Rosette')
# Walls and voussoirs. Arch faces towards +Z, all walking surfaces at y=0.
box(0,3,0,8,9.3,3.15,stone,2)
for y in [1,6.6,7.44]:
    box(0,y,0,8,.35,3.65,ivory)
for x in [-3,-1,1,3]: box(x,8.03,0,1.15,1.15,3.21,wall,2)
box(-3.65,3.36,0,.7,7.7,4.2,trim)
box(-3.65,1.1,0,1.14,3.65,4.74,stone,2)
for x in [-3,-1,1,3]:
    box(x,8.64,0,1.26,.17,3.38,trim)
    box(x,6.12,0,.36,1.04,3.67,stone)
    box(x,5.63,0,.24,.31,3.47,shadow)
save('Wall')
prism([(-.84,3.35),(0,2.52),(.84,3.35),(.84,7.68),(-.84,7.68)],1.9,.13,tile,1)
prism([(-.52,5.63),(0,4.31),(.52,5.63),(0,6.94)],1.99,.076,gold)
box(0,7.67,1.96,2.23,.16,.18,brass)
save('Pennon')
def arch(radius,top,z,d,dy=0):
    for i in range(16):
        a,b=i*pi/16,(i+1)*pi/16
        x,y=radius*cos(a),dy+radius*sin(a)
        u,v=radius*cos(b),dy+radius*sin(b)
        prism([(x,y),(x,top),(u,top),(u,v)],z,d,stone,2)
        r=radius+.66
        prism([(x,y),(r*cos(a),dy+r*sin(a)),(r*cos(b),dy+r*sin(b)),(u,v)],z,d+.32,ivory if i%2 else wall)
arch(5.5,12,0,4.3,4)
for s in [-1,1]:
    box(s*6.75,5.5,0,2.5,13,4.4,wall,2)
    box(s*6.82,3.95,0,2.9,.55,5,ivory)
    box(s*6.78,10.4,2.39,1.36,3.53,.1,blue,1)
    box(s*6.78,10.4,2.46,.17,3.55,.09,gold)
box(0,12.25,0,16.3,.55,5,ivory)
medallion(0,11.43,2.26,1.66)
for s in [-1,1]:
    for j in range(5):
        x=s*(2+j*1.06)
        lathe(x,2.25,[(12,.23),(13,.23),(14+j*.59,.01)],gold,6)
    for x in [5.51,7.78]:
        lathe(s*x,2.34,[(0,.48),(5,.33),(9,.33),(9.15,.62),(11,.01)],ivory,8)
        lathe(s*x,2.34,[(9,.61),(12,.01)],gold,6)
for i in range(9): box(i*1.85-7.4,13,0,1.13,1.33,4.32,wall)
save('Gate')

def lamp(x,y,z,s):
    s*=.83
    lathe(x,z,[(y,.53*s),(y+.34*s,.5*s),(y+.6*s,.26*s),(y+2.55*s,.12*s)],navy,8)
    for h in [.35,1.05,2.43,2.73,3.46]:
        radius=.25 if h<2.72 else .48
        lathe(x,z,[(y+h*s,radius*s),(y+(h+.072)*s,radius*s)],brass,8)
    lathe(x,z,[(y+2.55*s,.14*s),(y+2.83*s,.38*s),(y+3.46*s,.48*s)],'f4d7a2',6,5)
    lathe(x,z,[(y+3.44*s,.59*s),(y+3.81*s,.18*s),(y+4.17*s,.01)],brass,6)
    for i in range(6):
        a=(i+.5)*pi/3
        beam((x+.41*s*sin(a),y+2.8*s,z+.41*s*cos(a)),(x+.5*s*sin(a),y+3.46*s,z+.5*s*cos(a)),s*.036,navy,4)
lamp(0,0,0,1)
save('Lamp')

# Segmented stone tree wells with a soil bed and a lip of dressed limestone.
lathe(0,0,[(-.09,1.62),(.22,1.59)],stone,24,2)
lathe(0,0,[(.218,1.53),(.285,1.5)],'392b21',24)
for j in range(20):
    a,b=tau*j/20+.006,tau*(j+1)/20-.006
    bands([[(r*sin(t),y,r*cos(t)) for r,t in [(1.33,a),(R,a),(R,b),(1.33,b)]]
           for y,R in [(.05,1.61),(.28,1.62),(.33,1.68),(.42,1.68),(.46,1.62)]],trim if j%3 else stone)
save('Well')
for side in (-1,1):
    for z in [.26,-.26]:
        box(side*1.05,.26,z,.11,.52,.11,navy)
        box(side*1.05,.04,z,.2,.08,.23,brass)
    box(side*1.05,.43,0,.14,.12,.74,navy)
    beam((side*1.05,.4,-.23),(side*1.05,1.15,-.41),.064,navy,6)
    box(side*1.05,.64,.19,.08,.38,.08,navy)
    box(side*1.05,.81,0,.12,.071,.54,oak)
for j in range(4): box(0,.518,-.25+j*.164,2.68,.083,.15,wood)
for j in range(3): box(0,.734+j*.17,-.27-j*.045,2.68,.151,.078,wood)
save('Bench')
for s in (-1,1):
    box(2.94*s,1.46,0,.11,2.92,.11,oak)
    beam((2.94*s,1.97,.04),(2.94*s,3.42,-1.19),.084,wood)
    lathe(2.94*s,0,[(2.91,.14),(3.04,.13),(3.28,.02)],brass,6)
for i in range(17):
    x=(i-8)*.356
    color='b8ab8e' if i%2 else red
    # Fixed selvages over a shallow fabric curve.
    for j in range(5):
        def edge(t):
            return -2.04+2.28*t,3.86-1.04*t-.18*sin(pi*t)
        z,y=edge(j/5)
        z1,y1=edge((j+1)/5)
        bands([[(u,h-.046,w),(u+.358,h-.046,w),(u+.358,h,w),(u,h,w)]
               for h,w in ((y,z),(y1,z1)) for u in [x-.18]],color,18)
    prism([(x-.18,2.63),(x,2.49),(x+.18,2.63),(x+.18,2.86),(x-.18,2.86)],.24,.07,color,18)
box(0,.49,-.41,5.46,.98,1.05,oak)
for j in range(22): box((j-10.5)*.24,.54,.145,.22,.93,.062,wood)
box(0,1.03,-.39,5.6,.12,1.23,wood)
for j in range(5):
    x=(j-2)*1.01
    for side in (-1,1):
        box(x+side*.466,1.23,-.39,.06,.34,.82,oak)
        box(x,1.2,-.39+side*.42,1,.21,.062,wood)
    for k in range(12):
        u=x-.32+(k%4)*.21
        lathe(u,-.67+(k//4)*.26,[(1.2,.091),(1.31,.118),(1.4,.065)],['772d24','8f963e','ac6237','924332','bc9637'][j],5)
save('Market')

# Mooring piles, joists, cleats and slightly uneven pier planks.
for s in (-1,1):
    box(s*1.25,-.27,0,.28,.37,12.05,oak)
    for z in (-5.85,-2,2,5.85):
        x=s*1.66
        lathe(x,z,[(-10,.27),(.61,.2)],oak,9)
        for i in range(4): lathe(x,z,[(.22+i*.056,.221),(.26+i*.056,.223)],'98815c',9)
        lathe(x,z,[(.59,.23),(.68,.24)],navy,9)
for j in range(36):
    box(0,-.074,-5.833+j/3,3.56+.04*sin(8*j),.137,.32,wood if j%4 else '72503a')
save('Jetty')

arch(7.7,-.49,0,10.54,-8.7)
box(0,-.34,0,18,.68,11.38,trim,2)
for s in [-1,1]:
    box(0,.015,s*4.29,18,.046,.16,stone)
    box(0,.018,s*4.46,18,.046,.058,brass)
    for j in range(18):
        box(-8.5+j,.017,s*4.78,.975,.041,.44,trim,2)
    box(0,-.62,s*5.54,18,.37,.57,ivory)
    for i in range(18):
        x=i-8.5
        lathe(x,s*5.43,[(.12,.211),(.37,.21),(.49,.15),(.66,.091),(.94,.137),(1.05,.23)],trim,8)
        box(x,.12,s*5.43,.48,.21,.49,stone)
    box(0,.09,s*5.43,18,.18,.66,stone)
    box(0,.96,s*5.43,18,.08,.51,brass)
    box(0,1.13,s*5.43,18,.22,.53,ivory)
    box(-9,.7,s*5.43,1.47,1.4,1.48,wall)
    box(-9,1.45,s*5.43,1.65,.18,1.62,ivory)
    lamp(-9,1.53,s*5.43,.79)
    lathe(-9,s*5.18,[(-13,2.44),(-2.39,1.47),(-1.14,1.47),(-.78,1.8)],stone,8,2)
box(-9,-7,0,2.8,13,10.43,stone,2)
rotate(0,pi/2)
save('Span')

lathe(0,0,[(-2,4.22),(1,4.22),(12,2.72)],wall,12,2)
lathe(0,0,[(11.77,3.75),(16,.21)],tile,12,1)
for y in [1,6.7,11.67]: lathe(0,0,[(y-.4,4.53-y*.094),(y,4.53-y*.094)],wood,12)
for i in range(6):
    start=len(V); lancet(0,7.48,3.09,1,1.7,False); rotate(start,i*pi/3)
box(0,1.57,4.12,1.97,3.25,.25,oak)
save('Mill')
for i in range(4):
    start=len(V)
    box(0,4.56,0,.29,9.12,.36,wood)
    box(.96,5.62,0,1.68,6.77,.12,ivory)
    for j in range(9): box(.91,2.35+j*.81,0,1.83,.085,.21,wood)
    box(1.81,5.62,0,.1,6.85,.17,oak)
    for a in range(start,len(V)):
        x,z,y=V[a]; V[a]=(x*cos(i*pi/2)-y*sin(i*pi/2),z,y*cos(i*pi/2)+x*sin(i*pi/2))
beam((0,0,-1.7),(0,0,.52),.69,oak)
save('Sails')


# Coastal trading cutter with swept bow, raised sterncastle and curved cloth.
def hull_section(u,s):
    t=(u+1)*.5
    width=2.44*max(.025,(1-t**2.5)**.77)*(.67+.52*sin(pi*t))
    return width*s,7.8*u,1.42+.51*u*u+.48*t**8

def hull(levels,c):
    for side in (-1,1):
        for j in range(20):
            def section(u):
                row=[]
                for h,r in levels:
                    w,z,y=hull_section(u,r)
                    row.append((side*w,y+h,z))
                return row
            bands([section(j*.1-1),section(j*.1-.9)][::side],c)
hull([(-2.44,.27),(-1.6,.69),(-.54,.99),(0,1),(-.25,.78),(-2.4,.22)],oak)
for i in range(7):
    h=-.18*i
    r=1.018-max(0,-h-.39)*.24
    hull([(h-.173,r-.035),(h-.167,r),(h,r+.012),(h,r-.08)],['6a4830','866046','725039'][i%3])
hull([(-.12,1),(-.16,1.065),(.01,1.08),(.045,1)],brass)
for y in (.05,.69): hull([(y-.08,.98),(y-.08,1.03),(y,1.04),(y,.97)],wood)
for j in range(37):
    w,z,y=hull_section(j/18-1,1)
    box(0,y-.12,z,w*2,.18,.44,wood)
    if j%2==0:
        for s in (-1,1): box(w*s,y+.32,z,.096,.72,.084,oak)
box(0,1.05,-7.78,2.98,1.93,.12,oak)
box(0,2.13,-5.69,3.04,1.51,3.21,wood)
box(0,2.93,-5.69,3.33,.16,3.44,navy)
for s in (-1,1):
    for j in range(4): box(s*1.53,2.51,-6.8+j*.72,.12,.41,.53,glass)
beam((0,1.32,-.96),(0,16.5,-.96),.185,wood,10,.08)
beam((0,1.83,6.42),(0,3.21,10.36),.135,wood,8,.07)
for side in [-1,1]:
    for j in range(3): beam((0,14.4,-.96),(side*2.18,1.88,j-2),.024,oak,4)
for z in (-7.15,10.36): beam((0,15.46,-.96),(0,3.2,z),.034,oak,5)
# Double-sided sail panels, narrow seams and vertical reefing ropes.
for offset,width,foot,head,peak in [(-1.18,-5.72,3.64,13.71,.56),(-.65,8.52,3.52,14.53,.036)]:
    def sail(u,v):
        x=sin(u*pi)*1.57*(1-.82*v)+u*.54
        return (x,foot+(head-foot)*v+.68*u,offset+u*width*(1-v+peak*v))
    for j in range(9):
        for i in range(8):
            idx=len(V)
            for x,y,z in [sail(i/8,j/9),sail((i+1)/8,j/9),sail((i+1)/8,(j+1)/9),sail(i/8,(j+1)/9)]:
                V.append((x,-z,y))
            c='d8ccb2' if i%2 else 'cdc0a6'
            face((idx,idx+1,idx+2,idx+3),c,16)
            V.extend(V[idx:idx+4])
            face((idx+7,idx+6,idx+5,idx+4),c,16)
    for v in [0,1]: beam(sail(0,v),sail(1,v),.078,wood)
    for i in range(9): beam(sail(i/8,0),sail(i/8,1),.012,trim,4)
flag(0,15.1,-.96,1.21)
save('Boat')

# Fractured blocks. Cut several tilted planes through a rounded, layered surface.
def outcrop(x,y,z,rx,ry,rz):
    n=14
    planes=[(random.uniform(-.24,.24),random.uniform(-.18,.18),random.uniform(.57,1.)) for _ in range(3)]
    rings=[]
    for j in range(9):
        a=-1.52+j*.38
        row=[]
        for i in range(n):
            angle=tau*i/n
            r=cos(a)**.72*random.uniform(.94,1.07)
            u=r*sin(angle); v=r*cos(angle); h=sin(a)
            u=min(u,.77+.15*h+.31*v)
            v=max(v,-.72-.11*h+.22*u)
            height=min(h,*[c+b*u+d*v for b,d,c in planes])
            row.append((x+rx*(u+.19*h),y+ry*(height+.11*u+random.uniform(-.046,.046)),z+rz*v))
        rings.append(row)
    bands(rings,'827f75',6)
outcrop(0,.18,0,1.58,1.8,1.46)
outcrop(-.78,.13,.86,.96,.89,.82)
outcrop(1.09,-.15,-.15,.88,1.14,.91)
for i in range(4):
    a=2.39*i
    outcrop(1.59*sin(a),.04,1.61*cos(a),.37,.35,.42)
save('Boulder')

# Branches and their distant silhouettes share a projection and leaf masks.
sprays=branch_atlas()
random.seed(47)
atlas=[]
for species,(name,palette) in enumerate([
    ('Elm',['516733','63783c','708647','5a7439']),
    ('Amber',['997038','b0803c','bf9043','a67733']),
    ('Bloom',['d593a5','e5aabc','efbcc7','dda2b1']),
    ('Pine',['28493d','335644','416248','365543'])]):
    pine=name=='Pine'
    bloom=name=='Bloom'
    kind=8 if pine else (6 if bloom else 7)
    art=np.zeros((512,384,3),np.uint8)
    def proj(p): return (192+29*p.x,16+29*p.y)
    def limb(p,q,r,t):
        axis=(q-p).normalized()
        beam(p-axis*min(.05,r),q+axis*min(.064,t),r,oak,9 if r>.14 else 5,t)
        stroke(art,proj(p),proj(q),max(.86,r*24),52)
    def spray(p,axis,length,col,roll):
        # Give each twig an independent roll. The narrow end sits on its branch.
        axis=axis.normalized()
        side=axis.cross(Vector((0,1,.04))).normalized()
        right=(side*cos(roll)+axis.cross(side)*sin(roll))*length*(.38 if pine else .51)
        end=axis*length
        p=p-end*.065
        idx=len(V)
        for u,v in [(-1,0),(1,0),(1,1),(-1,1)]:
            x,y,z=p+u*right+end*v
            V.append((x,-z,y))
        face((idx,idx+1,idx+2,idx+3),col,kind)
        # Rasterise this exact twig into the distant cutout, including the
        # empty space separating tiers of branches. Skip edge-on surfaces.
        det=right.x*end.y-end.x*right.y
        if abs(det)<.045: return
        x,y=proj(p+end*.5)
        w=int(29*(abs(right.x)+.5*abs(end.x)))+1
        h=int(29*(abs(right.y)+.5*abs(end.y)))+1
        lo,hi=max(int(x)-w,0),min(int(x)+w+1,384)
        A,B=max(int(y)-h,0),min(int(y)+h+1,512)
        if hi<=lo or B<=A: return
        Y,X=np.mgrid[A:B,lo:hi]
        u=.5+((X-x)*end.y-(Y-y)*end.x)/(58*det)
        v=.5+((Y-y)*right.x-(X-x)*right.y)/(29*det)
        data=sprays[kind-6][np.clip(v*512,0,511).astype(int),np.clip(u*512,0,511).astype(int)]
        mask=(data[:,:,0]>128)&(u>=0)&(u<1)&(v>=0)&(v<1)
        shade=np.clip(data[:,:,1]*.43+56+min(57,p.y*5)-axis.x*22+axis.y*29,0,255)
        art[A:B,lo:hi][mask]=np.stack([np.full_like(shade,255),shade,np.maximum(32,data[:,:,2])],axis=2)[mask]
    H=14.75 if pine else (5.82 if bloom else 7.59)
    lean=.12 if pine else (.62 if bloom else .44)
    def stem(t):
        return Vector((lean*sin(t*5.7),t*H,lean*sin(t*4.2)))
    # Connected rings form ridges at the base, tapering to a slim leader.
    rings=[]
    for t,r in [(-.12,.61),(0,.57),(.09,.39),(.22,.34),(.38,.275),(.54,.214),(.72,.15),(.85,.093),(1,.028)]:
        centre=stem(max(0,t))
        rings.append([(centre.x+sin(i*tau/12)*r*(1+.14*(i%2)),t*H,
                       centre.z+cos(i*tau/12)*r*(1+.14*(i%2))) for i in range(12)])
    bands(rings,oak)
    for i in range(8):
        stroke(art,proj(stem(i/8)),proj(stem((i+1)/8)),max(1.,11-i*1.35),52)
    def direction(a,r,h):
        return Vector((sin(a)*r,h,cos(a)*r))
    if pine:
        for j in range(63):
            a=j*2.399
            h=.128+.861*j/62
            start=stem(h)
            width=3.63*(1-h)**.8*random.uniform(.75,1.14)
            end=start+direction(a,width,-width*.175)
            limb(start,end,.083,.012)
            for k in range(9):
                p=start.lerp(end,.13+.109*k)
                axis=direction(a+(-1)**k*random.uniform(.29,1.17),1.,random.uniform(-.45,.3)+h*.46)
                spray(p,axis,.61+width*random.uniform(.29,.5),random.choice(palette),random.uniform(-1.35,1.35))
    else:
        for j in range(12):
            h=.31+j*.061
            a=j*2.399
            start=stem(h)
            reach=random.uniform(1.48,2.1)*(1.36-h*.78)
            elbow=start+direction(a,.48*reach,random.uniform(.49,.93))
            joint=elbow+direction(a+random.uniform(-.4,.4),.52*reach,random.uniform(.15,1.04))
            limb(start,elbow,.218-h*.116,.134-h*.059)
            limb(elbow,joint,.134-h*.059,.073)
            for k in range(3):
                angle=a+(k-1)*.86+random.uniform(-.17,.17)
                base=elbow.lerp(joint,[.47,1.,.76][k])
                tip=base+direction(angle,random.uniform(.8,1.63),random.uniform(.34,1.42))
                limb(base,tip,.074,.026)
                for m in range(3):
                    t=angle+(m-1)*.93
                    fork=base.lerp(tip,.57+.21*m)
                    twig=fork+direction(t,random.uniform(.35,.91),random.uniform(.18,.75))
                    limb(fork,twig,.031,.009)
                    for l in range(4):
                        p=fork.lerp(twig,.27+.24*l)
                        d=direction(t+l*2.39,1.,random.uniform(-.63,1.38))
                        spray(p,d,random.uniform(1.02,1.76),random.choice(palette),random.uniform(-1.47,1.47))
    save(name)
    atlas.append(art)
    V.extend([(-6.62,0,-.55),(6.62,0,-.55),(6.62,0,17.1),(-6.62,0,17.1)])
    face((0,1,2,3),palette[1],12+species)
    save(name+'Far')
# Shaded low brush, placed in small groups along the water and rocky slopes.
for j in range(24):
    a=j*2.39
    axis=Vector((sin(a),random.uniform(.26,1.52),cos(a))).normalized()
    right=Vector((cos(a),0,-sin(a)))
    size=random.uniform(.8,1.44)
    i=len(V)
    for u,v in [(-1,0),(1,0),(1,1),(-1,1)]:
        x,y,z=axis*v*size+right*u*.68*size
        V.append((x,-z,y-.09))
    face((i,i+1,i+2,i+3),['465227','536432','657040','3f5127'][j%4],7)
save('Thicket')
png('woodland.png',np.hstack(atlas))
bpy.ops.export_scene.gltf(filepath=str(out/'sunvale.glb'),export_vertex_color='ACTIVE',export_materials='NONE',export_yup=True)
