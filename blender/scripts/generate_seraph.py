"""Blender 5.3 headless. Dimensions in metres, +Y toward the lift, Z up."""
import bpy
from math import sin, cos, pi, tau
from mathutils import Vector as V, Matrix
from mathutils.bvhtree import BVHTree
from pathlib import Path

bpy.ops.wm.read_factory_settings(use_empty=True)
vertices, faces, colors = [], [], []
ink, steel, pearl, grey, brass = (.018,.024,.048),(.12,.17,.25),(.86,.9,1),(.38,.47,.58),(.94,.38,.07)
cyan, pink, gold = (0,.8,1),(1,.015,.29),(1,.52,.025)
plasma=(.65,.08,.91)

def strip(rows, col, caps=False):
    base = len(vertices)
    n = len(rows[0])
    for row in rows:
        vertices.extend((x,-y,z) for x,y,z in row)
    start = len(faces)
    for k in range(len(rows)-1):
        for i in range(n):
            a,b = base+k*n+i,base+k*n+(i+1)%n
            faces.append((a,a+n,b+n,b))
    if caps:
        faces.extend([tuple(range(base,base+n)),tuple(reversed(range(len(vertices)-n,len(vertices))))])
    alpha = 0 if col in (cyan,pink,gold,ruby) else .25 if col==glass else .65 if col==plasma else 1
    colors.extend([(*col,alpha)]*(len(faces)-start))

def shell(col, levels, n=24):
    strip([[(x+w*cos(i*tau/n),y+d*sin(i*tau/n),z) for i in range(n)]
           for z,x,y,w,d in levels],col,True)

def tube(points,r,col,n=10):
    pts=list(map(V,points))
    rows=[]
    u=(pts[1]-pts[0]).orthogonal().normalized()
    for i,p in enumerate(pts):
        axis=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
        v=axis.cross(u).normalized()
        u=v.cross(axis)
        rows.append([p+r*(u*cos(j*tau/n)+v*sin(j*tau/n)) for j in range(n)])
    strip(rows,col,True)

def rod(a,b,r,c,n=12):
    tube([a,b],r,c,n)

def ball(p,r,c):
    x,y,z=p
    shell(c,[(z+r*sin(j*pi/10),x,y,r*cos(j*pi/10),r*cos(j*pi/10)) for j in range(-4,5)],16)

def box(p,size,c,a=0):
    m=Matrix.Rotation(a,3,'Z')
    strip([[V(p)+m@V((i*size[0]/2,j*size[1]/2,k*size[2]/2))
            for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]] for k in [-1,1]],c,True)

def polar(r,a,z):
    return V((r*cos(a),r*sin(a),z))

def arc(r,z,w,c,start=0,end=tau,n=96,tilt=0):
    tube([polar(r,a,z+tilt*cos(a)) for a in [start+(end-start)*i/n for i in range(n+1)]],w,c,8)

def cable(a,b,c,d,r,col):
    pts=[V(a)*(1-t)**3+V(b)*3*t*(1-t)**2+V(c)*3*t*t*(1-t)+V(d)*t**3 for t in (i/32 for i in range(33))]
    tube(pts,r,col)
    if r>.25:
        # Carry a local frame along the line so the wound shielding follows each bend.
        u=(pts[1]-pts[0]).orthogonal().normalized()
        strands=[[],[],[]]
        for i,p in enumerate(pts):
            axis=(pts[min(i+1,32)]-pts[max(i-1,0)]).normalized()
            v=axis.cross(u).normalized()
            u=v.cross(axis)
            for j,strand in enumerate(strands):
                angle=i*.46+j*tau/3
                strand.append(p+r*(u*cos(angle)+v*sin(angle)))
        for j,strand in enumerate(strands):
            tube(strand,r*.105 if j else r*.063,alloy if j else cyan,6)
        for i in (0,2,8,16,24,29,31):
            rod(pts[i],pts[i].lerp(pts[i+1],.55),r*1.22,steel)
            rod(pts[i],pts[i].lerp(pts[i+1],.12),r*1.24,cyan if i%2 else brass)

def finish(name):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(vertices,[],faces)
    # Bake short-range contact shadows once. Reserve alpha 0.81..1 for solid
    # finishes so darkening never changes the shader's metal/paint selection.
    tree=BVHTree.FromPolygons(vertices,faces)
    rays=[V((cos(i*2.4),sin(i*2.4),.24+i*.16)).normalized() for i in range(10)]
    reach=1.65 if name=="Chamber" else .62
    shade={}
    attr=mesh.color_attributes.new(name="Finish",type='FLOAT_COLOR',domain='CORNER')
    for poly,color in zip(mesh.polygons,colors):
        # Smooth curved housings while retaining the flat end faces of fittings.
        poly.use_smooth = name!="Chamber" and len(poly.vertices)==4
        for i in poly.loop_indices:
            idx=mesh.loops[i].vertex_index
            if color[3]!=1:
                attr.data[i].color=color
                continue
            if idx not in shade:
                normal=mesh.vertices[idx].normal
                origin=V(vertices[idx])+normal*.012
                rot=V((0,0,1)).rotation_difference(normal)
                occlusion=0
                for ray in rays:
                    distance=tree.ray_cast(origin,rot@ray,reach)[3]
                    if distance is not None:
                        occlusion+=1-distance/reach
                shade[idx]=1-.019*occlusion
            attr.data[i].color=(*color[:3],shade[idx])
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    vertices.clear()
    faces.clear()
    colors.clear()

glass=(.006,.012,.021)
ruby=(1,.025,.008)
alloy=(.27,.31,.36)
carbon=(.045,.052,.065)

def fitting(p,d,r,detail=True):
    # Recessed bearing with concentric retaining rings and a hex drive.
    p,d=V(p),V(d).normalized()*r
    for radius,h,c in [(1,.21,ink),(.86,.27,grey),(.73,.32,carbon),(.55,.36,alloy),(.36,.39,ink)]:
        rod(p,p+d*h,r*radius,c,24 if detail else 8)
    if detail:
        rod(p,p+d*.41,r*.24,ruby,16)
        u=d.orthogonal().normalized()*r
        v=d.normalized().cross(u)
        for i in range(8):
            q=p+.79*(u*cos(i*pi/4)+v*sin(i*pi/4))
            rod(q+d*.24,q+d*.3,r*.059,ink,6)

def ram(a,b,r):
    a,b=V(a),V(b)
    rod(a,b,r*.63,grey)
    rod(a,a.lerp(b,.59),r,carbon)
    for t,col in [(.05,alloy),(.12,ink),(.47,steel),(.53,brass),(.57,alloy)]:
        rod(a.lerp(b,t),a.lerp(b,t+.035),r*1.1,col)

# Interlocking spinal discs continue from sacrum to skull.
rod((0,-.78,-6),(0,-.78,10),.54,ink)
for j in range(27):
    z=-5+j*.54
    y=-1.24-.48*sin(z*.43)
    shell(carbon,[(z,0,y,.49,.42),(z+.16,0,y,.79,.63),(z+.41,0,y,.64,.5)],12)
    rod((0,y,z+.13),(0,y,z+.21),.72,alloy,12)
    for s in (-1,1):
        p=(s*.51,y-.5,z+.28)
        rod((0,-.8,z),p,.17,grey,8)
        rod(p,(s*.51,y-.68,z+.28),.105,ink,8)
        if j%3==0:
            rod((s*.19,y-.6,z+.21),(s*.19,y-.67,z+.21),.055,cyan,8)
shell(ink,[(2,0,.4,1.35,1),(4.5,0,.3,3.35,1.53),(6.1,0,.2,4.53,1.66),(6.8,0,0,3.5,1.35),(7.2,0,0,1.35,1)])
shell(ink,[(-6.3,0,0,1,1),(-5,0,0,3.55,1.7),(-3.4,0,0,2.5,1.4)])
fitting((0,1.83,5.64),(0,1,0),.81)
for i in range(7):
    z=4.8-i*.33
    box((0,1.88-i*.062,z),(.92-i*.048,.21,.23),carbon)
    box((0,2-i*.062,z),(.62-i*.043,.033,.052),alloy)
    if i%2==0:
        box((0,2.025-i*.062,z),(.11,.025,.052),ruby)
for s in (-1,1):
    # Paired swept ceramic shells leave the sternum and shoulder blades open.
    shell(pearl,[(1.45,s*1.34,.88,.13,.19),(2.3,s*1.74,1,.61,.55),
        (3.85,s*2.15,1.24,1.44,.89),(5.1,s*2.38,1.19,1.97,1.12),
        (5.55,s*2.58,1.05,1.87,1.12),(6.23,s*2.96,.79,1.57,.96),
        (6.51,s*3.47,.5,1.06,.65)],32)
    shell(pearl,[(1.1,s*1.53,-.72,.09,.16),(3.8,s*2.61,-1.05,.73,.47),
        (5.5,s*3.14,-1.05,1.32,.81),(6.3,s*3.53,-.85,.89,.54)])
    ram((s*.64,-1.9,5.1),(s*5,-1.18,6.65),.23)
    ram((s*1,-.85,7.8),(s*4.85,-.44,6.15),.19)
    ram((s*.84,.84,7.65),(s*4.73,1.16,6.61),.18)
    ram((s*.55,1.49,2.27),(s*1.96,1.57,-4.88),.29)
    fitting((s*1.85,1.45,-4.85),(0,1,0),.77)
    for x,y,z in [(1.64,2.19,4.87),(3.43,2.03,5.09),(2.12,2.1,3.83),(5.4,1.56,6.42)]:
        fitting((s*x,y,z),(0,1,0),.128,False)
    for j in range(7):
        x=1.95+j*.16
        box((s*x,2.21-.026*j,4.42+j*.02),(.089,.12,.17),carbon)
    # Braided service lines between the cervical couplers and the lumbar bus.
    for j in range(3):
        pts=[]
        for i in range(49):
            z=-3+i*.23
            a=z*.93+j*.49
            pts.append((s*(.87+.61*sin(a)),-2.33-.28*cos(a),z))
        tube(pts,.027 if j==1 else .043,cyan if j==1 else carbon,6)
    for j in range(5):
        x=s*(.25+j*.28)
        cable((x,1.15,-4.5),(x*.4,2,-2),(x*1.7,1.56,1),(x,1.25,3),.115,alloy if j%2 else ink)
        cable((x,-1.6,7.4),(x*2,-3.9,3+j),(-x,-2.62,-1),(x,-1.6,-5),.033 if j%2 else .057,cyan if j%2 else ink)
        cable((s*.65,-1.65,8.7),(s*(2+j),-3.1,8.4),(s*4,-2,5),(s*1,-2.1,3-j),.036,cyan if j==2 else steel)
        box((s*(2.25+j*.21),2.29-j*.016,5.1+j*.035),(.105,.095,.34),carbon)
    for j in range(5):
        z=3.45-j*.72
        tube([(s*.8,-1.3,z+1),(s*2.37,-1,z+.8),(s*2.48,.6,z),(s*1.48,1.5,z-.5)],.18,alloy)
        fitting((s*1.48,1.5,z-.5),(0,1,0),.19,False)
    ram((s*2,0,-4),(s*3.4,0,4),.32)
    for x,y,z,r in [(5.1,0,6,1.51),(6.9,.45,-.5,.92),(8,1,-6,.62),(2.47,0,-5,1.32),(2.85,.65,-13,1.06)]:
        ball((s*x,y,z),r,ink)
        fitting((s*(x+.78*r),y,z),(s,0,0),r*.81)
        fitting((s*x,y+.89*r,z),(0,1,0),r*.53)
    shell(pearl,[(4.56,s*6.54,0,.16,.51),(5.74,s*6.12,0,.88,1.32),
        (6.81,s*5.58,0,1.45,1.68),(7.38,s*5.44,0,1.33,1.53),
        (7.7,s*5.26,0,.99,1.04),(7.79,s*5.08,0,.55,.78)],28)
    for j in range(4):
        box((s*(5.2+j*.24),1.66-.045*j,6.92),(.12,.12,.43),ink)
    for y in [-.48,.5]:
        ram((s*5.55,y,5.9),(s*6.9,y+.45,-.5),.43)
        cable((s*5.5,y,6),(s*7,y*3,5),(s*5.5,y*3,2),(s*7,y,-1),.072,carbon)
    shell(pearl,[(.45,s*7.26,.44,.17,.31),(3.8,s*6.58,.2,.77,1.11),(5.1,s*6.31,0,.64,.92)])
    ram((s*6.9,.45,-.5),(s*8,1,-6),.61)
    shell(pearl,[(-5.8,s*8,1,.57,.67),(-3,s*7.85,.8,1.03,1.17),(-1,s*7.55,.5,1.07,1.24),(-.38,s*7.84,.5,.5,.8)],24)
    for z,x,y in [(-1.6,7.74,1.84),(-3,7.85,1.97),(-5,8,1.78),(3.77,6.58,1.32)]:
        fitting((s*x,y,z),(0,1,0),.14,False)
    tube([(s*7.45,1.7,-1),(s*7.58,1.98,-3),(s*7.85,1.81,-5.5)],.041,ruby)
    shell(grey,[(-7.65,s*8,1.2,.92,.4),(-6.6,s*8,1,.8,.55),(-6.3,s*8,1,.55,.44)],10)
    for j in range(5):
        x=s*(7.3+j*.37)
        p=V((x,1.22,-7.16 if j==0 else -7.58))
        for k in range(3):
            q=p+V((s*(j-2)*.11,.22*k+.36*(j==0),-.68+.09*abs(j-2)))
            ball(p,.19,ink)
            rod(p.lerp(q,.2),q,.15,pearl if k!=1 else steel,8)
            p=q
    # Long split thigh shields and pointed, hanging feet.
    rod((s*2.47,0,-5),(s*2.85,.65,-13),.94,steel)
    shell(pearl,[(-12.9,s*3.56,.65,.44,.63),(-9,s*2.98,.4,1.61,1.75),(-6,s*2.98,0,1.58,1.6),(-3.34,s*3.76,0,.45,.72)],16)
    shell(ink,[(-12.1,s*3.12,1,.47,.53),(-9,s*2.98,1.62,1,.63),(-7,s*3,1.38,.86,.54)],12)
    for j in range(3):
        box((s*3,2.25,-8.8-j*.32),(1.05-j*.15,.1,.12),gold)
    rod((s*2.85,.65,-13),(s*2,-1,-21),.64,steel)
    shell(pearl,[(-21,s*2,-1,.49,.59),(-16,s*2.57,-.56,1.05,1.32),(-13.6,s*2.86,.8,1.07,1),(-12.5,s*2.83,1.5,.52,.55)])
    shell(ink,[(-23.6,s*2,.4,.36,.46),(-22,s*2,-.55,.82,1.29),(-20.9,s*2,-1,.66,.82)])
    for j in range(3):
        cable((s*4,-1,6),(s*(8+j),-6,2),(s*7,-5,-9),(s*3,-1,-7+j),.11,cyan if j==0 else ink)

    # Separate load-bearing lines and drooping service umbilicals.
    for j in range(3):
        y=(j-1)*11
        cable((s*5,y*.09,7),(s*10,y*.55,9),(s*14,y,22),(s*19,y,30),.42 if j==1 else .32,ink)
        rod((s*19,y,26),(s*19,y,30),1.2,steel)
        rod((s*19,y,26),(s*19,y,26.35),1.26,pink)
    cable((s*2,-1,-4),(s*10,-6,-18),(s*8,-8,17),(s*11,-11,29),.51,ink)
    cable((s*1,-1,9),(s*4,-12,4),(s*5,-18,9),(s*6,-24,29),.39,steel)
    cable((s*1,-1,9),(s*4,-13,3),(s*5,-19,8),(s*6,-24,29),.12,cyan)

    # One independent feed from each shoulder quadrant to an inboard coil socket.
    for f in [-1,1]:
        p=V((s*5.22,f*1.35,6.42))
        end=V((s*8.74,f*8.74,10.8))
        cable(p,(s*6,f*5,4.55),(s*6.92,f*6.92,10.8),end,.39,carbon)
        cable(p,(s*5.5,f*6,4),(s*7,f*7,9.45),end,.123,steel)
        for point,axis in [(p,V((s*.25,f,-.36)).normalized()),(end,V((-s,-f,0)).normalized())]:
            for j,c in enumerate([alloy,ink,brass,carbon,cyan,steel]):
                rod(point+axis*(j*.12),point+axis*((j+1)*.12),.68-j*.034,c,20)
    # Stacked seals and vents at the clavicle and forearm service panels.
    for j in range(6):
        x=2.44+j*.214
        y=2.04-.059*j
        box((s*x,y,5.84),(.134,.17,.22),carbon)
        box((s*x,y+.1,5.84),(.044,.045,.15),ruby if j==0 else alloy)
    for j in range(3):
        cable((s*1.15,.85,7.17),(s*1.52,2.4,6.28+j*.15),
              (s*3.48,2.16,6.87+j*.12),(s*4.4,1.08,6.44),.063,alloy if j else carbon)
    for j in range(8):
        box((s*8.14,1.94,-2.16-j*.143),(.33,.085,.064),carbon)
    for j in range(3):
        ram((s*(.55+j*.32),1.52,-3.62),(s*(1.85+j*.3),1.7,-6.24),.135)

# Swept, forward-leaning smoked lens and a separate occipital carapace.
shell(carbon,[(8.46,0,1.31,.53,.73),(9.42,0,.7,1.18,1.26),(10.82,0,.13,1.84,1.83),
              (11.91,0,-.24,1.83,1.81),(12.51,0,-.38,1.21,1.41)],32)
shell(glass,[(8.59,0,1.91,.37,.45),(8.86,0,1.98,.83,.68),
    (9.67,0,1.94,1.41,1.21),(10.31,0,1.68,1.68,1.62),
    (10.91,0,1.35,1.77,1.83),(11.64,0,1.01,1.68,1.75),
    (12.2,0,.81,1.31,1.29),(12.53,0,.52,.7,.84)],48)
shell(pearl,[(10.86,0,-1.47,1.04,.83),(11.33,0,-.91,1.77,1.61),
    (11.97,0,-.46,1.98,2.1),(12.42,0,-.31,1.87,2.19),
    (12.85,0,-.32,1.41,1.78),(13.1,0,-.34,.73,1.07),(13.16,0,-.37,.31,.52)],40)
shell(alloy,[(8.25,0,1.62,.45,.56),(8.45,0,1.78,.74,.72),(8.73,0,1.64,.8,.82)])
for s in (-1,1):
    fitting((s*1.72,.13,10.99),(s,0,0),1.01)
    for i in range(24):
        a=i*tau/24
        p=V((s*2.091,.13+.463*cos(a),10.99+.463*sin(a)))
        rod(p,p+V((s*.03,0,0)),.037,ruby if i%6 else brass,6)
    shell(pearl,[(8.46,s*.62,1.75,.15,.38),(8.87,s*1.01,1.7,.28,.61),
        (9.6,s*1.41,1.17,.23,.49),(10.23,s*1.65,.84,.16,.29)],16)
    ram((s*1.76,-.28,10.57),(s*.93,1.42,8.48),.17)
    ram((s*1.52,-.72,10.47),(s*.99,.28,7.19),.25)
    for x,y,z in [(1.74,.84,10),(1.51,1.24,9.42),(1.22,1.78,8.9),(1.93,-.62,12.06),(1.72,.64,12.39)]:
        fitting((s*x,y,z),(s,0,0),.125,False)
    for j in range(4):
        cable((s*1.42,-.75-j*.22,11),(s*2,-2.62-j*.25,10),
              (s*.76,-2.05,8),(s*(1.34+j*.5),-1,6),.108 if j else .045,alloy if j%2 else ink)
        ram((s*(.47+j*.21),.15,9.8),(s*(.38+j*.32),.58,6.51),.174)
        box((s*1.83,-.25-j*.19,12.42-j*.035),(.1,.11,.32),carbon)
    cable((s*1.68,.54,10.2),(s*1.6,.36,9.37),(s*1.25,1.2,9.13),(s*1,1.44,8.56),.05,ruby)
    cable((s*1.35,-1.74,11),(s*4,-3.65,11),(s*2,-3.5,8),(s*3,-1.56,6),.042,cyan)
    tube([(s*.11,3.257,10.52),(s*.34,3.193,10.57),(s*.55,3.122,10.63)],.032,ruby)
    # Swept sensor vanes, jaw wiring and gasket tracing the visor edge.
    shell(steel,[(10.6,s*1.89,-.53,.14,.32),(11.3,s*2,-1,.29,.85),
                 (12.74,s*2.34,-2.14,.16,.46),(13.63,s*2.47,-2.9,.026,.067)],12)
    tube([(s*2.14,-.83,11.38),(s*2.44,-1.98,12.76),(s*2.47,-2.9,13.63)],.042,ruby)
    tube([(s*.5,2.51,8.85),(s*1.25,2.51,9.67),(s*1.62,2.12,10.31),
          (s*1.76,1.56,10.91),(s*1.68,1.01,11.64),(s*1.25,1.24,12.2)],.061,alloy)
    for k in range(3):
        cable((s*.44,2.18,8.38),(s*.9,2.5,8.17-k*.11),(s*1.53,.91,8.63),(s*1.59,.38,10),.063,carbon if k else brass)
    # Conformal chest inlays follow the changing depth of the ceramic.
    for t in (.33,1.04):
        path=[V((s*(x+w*cos(t)),y+d*sin(t),z)) for z,x,y,w,d in
              [(1.45,1.34,.88,.13,.19),(2.3,1.74,1,.61,.55),(3.85,2.15,1.24,1.44,.89),
               (5.1,2.38,1.19,1.97,1.12),(5.55,2.58,1.05,1.87,1.12),(6.23,2.96,.79,1.57,.96)]]
        tube(path,.055,carbon)
        rod(path[2],path[3],.069,brass if t<1 else steel)
    for j in range(8):
        z=2.16-j*.7
        w=.93+.24*cos(z*1.3)
        shell(steel,[(z-.58,0,1.61,w*.53,.22),(z-.18,0,1.58,w,.48),(z,0,1.57,w,.41)],16)
        rod((0,2.02,z-.19),(s*w*.61,1.98,z-.11),.045,ruby if j%3==0 else alloy,6)
        rod((s*.72,-1.7,z),(s*1.89,-1.34,z+.65),.115,grey,8)
    # Hydraulic return lines and outboard access plates along each limb.
    for x,y,z,X,Y,Z,w in [(6.59,.21,4.36,7.23,.42,.49,.79),(7.53,.5,-1,8,1,-5.62,1.04),
                           (3,0,-5.85,3.54,.65,-12.32,1.57),(2.85,.78,-13.68,2,-1,-20.97,1.06)]:
        mid=V((s*((x+X)*.5+w),.5*(y+Y),.5*(z+Z)))
        top=V((s*(x+w*.74),y,z))
        end=V((s*(X+w*.31),Y,Z))
        for f in (-1,1):
            off=V((0,f*w*.42,0))
            tube([top+off,mid+off,end+off],.109,carbon)
            tube([top+off,mid+off+V((s*.103,0,0)),end+off],.032,cyan if f<0 else brass,6)
        ram(top,mid,.21)
        ram(end,mid,.18)
        fitting(mid,(s,0,0),.44)
        ram((s*x,y-w,z),(s*X,Y-.66,Z),.24)
        for k in range(6):
            p=mid.lerp(end,.26+k*.104)
            rod(p,p+V((0,.39,-.16)),.063,steel,8)
    for j in range(4):
        x=s*(7.54+j*.32)
        ram((s*8,.58,-6.14),(x,.77,-7.56),.083)
        fitting((x,1.64,-7.37),(0,1,0),.139,False)
        ram((s*(2.44+j*.21),-.79,-12.74),(s*(1.63+j*.24),-1.6,-21.5),.123)
    fitting((s*2.85,1.77,-13.29),(0,1,0),.62)
    fitting((s*2.55,-1,-21),(s,0,0),.55)
    for j in range(5):
        z=-21.45-j*.41
        shell(alloy,[(z-.28,s*2,.24+j*.16,.59-j*.056,.28),(z,s*2,.07+j*.16,.68-j*.056,.36)],12)
    # Layered scapular heat exchangers and narrow armoured conduits.
    for j in range(7):
        x=3.12-.13*j
        z=5.56-.36*j
        y=-1.85+.049*j
        rod((s*(x-.61),y,z-.29),(s*(x+.59),y,z+.19),.124,carbon,8)
        rod((s*(x-.54),y-.098,z-.26),(s*(x+.5),y-.098,z+.15),.049,alloy,6)
    for j in range(3):
        x=s*(.87+.159*j)
        cable((x,-1.69,10.92),(x*1.92,-3.22,8.52),(x*.95,-2.62,6.42),
              (x*2.5,-1.66,5.61),.065,brass if j==1 else carbon)
    # Flush ceramic panel seams and retaining studs follow the actual shell sections.
    for x,y,z,w,d in [(2.38,1.19,5.1,1.97,1.12),(5.58,0,6.81,1.45,1.68),
                      (6.58,.2,3.8,.77,1.11),(7.85,.8,-3,1.03,1.17),
                      (2.98,.4,-9,1.61,1.75),(2.57,-.56,-16,1.05,1.32)]:
        def seam(t,h):
            return V((s*(x+w*cos(t)),y+d*sin(t),z+h))
        tube([seam(k*tau/32,0) for k in range(33)],.031,carbon,6)
        for k in range(8):
            t=k*pi/4
            direction=V((s*cos(t),sin(t),0))
            p=seam(t,.082)
            rod(p-direction*.12,p+direction*.021,.069,alloy,8)
            rod(p+direction*.02,p+direction*.033,.036,ink,6)
    # Optical array behind the chin, with a matching nape diagnostic port.
    for j in range(4):
        rod((s*.083,2.51-.049*j,8.66-.083*j),(s*.44,2.41-.05*j,8.69-.083*j),.035,carbon,6)
fitting((0,-2.51,11.67),(0,-1,0),.57)
finish("Seraph")
for i in range(12):
    a=i*tau/12
    arc(4.44,15,.28,steel,a,a+.48,12,.85)
    arc(4.17,15,.1,gold,a,a+.48,12,.85)
    arc(4.74,15,.055,cyan,a,a+.41,12,.85)
finish("Nimbus")

# One tokamak prototype. Local Z is the solenoid axis, with four ceiling ties.
rod((0,0,-4.55),(0,0,4.55),1.42,carbon,48)
for i in range(24):
    a=i*tau/24
    box(polar(1.48,a,0),(.21,.36,7.62),alloy if i%2 else steel,a)
    for z in [-3.88,3.88]:
        box(polar(1.6,a,z),(.23,.27,1.37),carbon,a)
        box(polar(1.74,a,z),(.055,.058,1.13),ruby,a)
for i in range(15):
    arc(1.61,(i-7)*.414,.039,ink,n=48)
for s in [-1,1]:
    for r,z,w,c in [(1.57,4.5,.19,alloy),(1.72,3.35,.1,cyan),(2.28,3.2,.27,carbon),
                    (3.53,3.14,.2,steel),(4.36,2.83,.12,brass),(5.21,2.1,.09,alloy)]:
        arc(r,s*z,w,c,n=64)
    rod((0,0,s*4.46),(0,0,s*4.59),1.22,steel,36)
    rod((0,0,s*4.6),(0,0,s*4.65),.74,cyan,36)
    arc(1.06,s*4.6,.062,pink,n=48)
for i in range(16):
    a=i*tau/16
    # D-shaped field coils leave sight lines to the confined plasma.
    profile=[(1.94,-2.57),(1.94,2.57),(2.29,3.31),(3.36,3.35),(4.43,2.95),
             (5.27,2.19),(5.77,1.13),(5.88,0),(5.77,-1.13),(5.27,-2.19),
             (4.43,-2.95),(3.36,-3.35),(2.29,-3.31),(1.94,-2.57)]
    tangent=polar(1,a+pi/2,0)
    path=[polar(r,a,z) for r,z in profile]
    tube(path,.268,carbon,8)
    for s in [-1,1]:
        tube([p+tangent*s*.234 for p in path],.072,grey,6)
    for j in range(2,12):
        p,q=path[j:j+2]
        rod(p.lerp(q,.12),p.lerp(q,.85),.291,steel if j%3 else carbon,8)
        # Modular heat shields follow the coil curve, leaving an equatorial window.
        if j in (3,4,5,8,9,10):
            for k in range(3):
                angle=a+(k+1)*pi/32
                rows=[]
                for t in (.035,.965):
                    radius,height=[u+(v-u)*t for u,v in zip(profile[j],profile[j+1])]
                    rows.append([polar(radius+dr,angle+da,height) for dr,da in
                                 [(-.09,-.045),(.09,-.045),(.09,.045),(-.09,.045)]])
                strip(rows,carbon if k==1 else steel,True)
            for side in (-1,1):
                off=tangent*side*.32
                rod(p+off,q+off,.044,brass if j%2 else grey,6)
    for z in (-.96,.96):
        rod(polar(5.83,a,z),polar(6.26,a,z),.22,alloy,12)
        rod(polar(6.26,a,z),polar(6.3,a,z),.15,carbon,8)
    for j in range(10):
        box(polar(6.23,a+.034,(j-4.5)*.136),(.08,.084,.056),grey,a)
    box(polar(5.96,a,0),(.32,.68,1.69),ink,a)
    box(polar(6.14,a,0),(.09,.45,1.46),steel,a)
    for z in [-.52,0,.52]:
        rod(polar(6.16,a,z),polar(6.26,a,z),.14,cyan if z==0 else carbon,10)
    if i%4==0:
        ram(polar(3.36,a,3.34),polar(3.36,a,18.2),.24)
        rod(polar(3.36,a,17.4),polar(3.36,a,18.2),.58,steel)
    # Paired cryogenic headers, flanged diagnostic windows and winding clamps.
    for s in (-1,1):
        for k in range(2):
            off=tangent*(.44+k*.21)
            tube([polar(r,a,s*z)+off for r,z in [(1.61,3.81),(2.4,3.79),
                  (3.53,3.69),(4.68,3.23),(5.51,2.45),(5.76,1.36)]],
                  .087,brass if k else alloy,8)
        fitting(polar(4.09,a+.19,s*3.07),polar(.51,a+.19,s),.36,False)
        for k in range(4):
            t=a+.067+k*.086
            rod(polar(5.34,t,s*1.37),polar(5.98,t,s*1.37),.104,grey,6)
    t=a+.196
    fitting(polar(5.31,t,0),polar(1,t,0),.51)
    rod(polar(5.3,t,-1.41),polar(5.3,t,1.41),.17,carbon,8)
for s in (-1,1):
    for r,z,w,c in [(5.34,1.36,.16,carbon),(5.28,1.16,.045,cyan),
                    (4.39,3.16,.083,grey),(3.38,3.62,.078,brass)]:
        arc(r,s*z,w,c)
arc(3.79,0,1.35,plasma,n=96)
finish("Tokamak")

# The lower cap doubles as the data room ceiling. Both lift openings use the same shader.
for r,z,c in [(44,-30,ink),(34,29,ink)]:
    rod((0,0,z-.2),(0,0,z),r,c,96)
for r,z,h,c in [(31,-29,58,ink),(14,-29,28,ink),(14,0,.92,steel),(30,0,1,steel)]:
    for j in range(96):
        a=(j+.5)*tau/96
        box(polar(r,a,z+h*.5),(.22,r*.066,h),c,a)
for j in range(96):
    a=(j+.5)*tau/96
    strip([[polar(r,t,z) for r,t in [(14,a-pi/96),(30.9,a-pi/96),(30.9,a+pi/96),(14,a+pi/96)]] for z in [-1,0]],steel,True)
    if j%4==0:
        box(polar(14,a,.66),(.26,.26,1.32),steel,a)
        box(polar(14.15,a,.66),(.09,.11,.95),pink,a)
    for r in (15,28):
        box(polar(r,a,.013),(.63,.13,.025),brass,a+.46)
    if j%3: continue
    for z in (-22,-13,-4):
        r=13.6 if z<0 else 30
        box(polar(r,a,z),(1,2.3,8.8),steel,a)
        box(polar(r-.52,a,z),(.2,1.86,7.88),ink,a)
        box(polar(r-.66,a,z),(.14,.16,6.1),pink if j%2 else cyan,a)
        for k in range(7):
            box(polar(r-.68,a,z-3+k),(.18,1.53,.14),grey,a)
    box(polar(21,a,28),(20,1,1.55),steel,a)
    box(polar(21,a,27.18),(19,.25,.1),cyan,a)
for z in (-26,-18,-9,-2,24,28):
    r=12.8 if z<0 else 28.9
    arc(r,z,.34,steel)
    arc(r-.32,z,.085,pink if z<6 else cyan)
for r,z,w,c in [(14,.99,.11,cyan),(14,1.2,.09,steel),(15.6,.01,.045,pink),(29,.01,.07,cyan),(9,28,.32,pink),(6,28,.15,cyan)]:
    arc(r,z,w,c)
# Curved containment ribs frame the service bays.
for i in range(16):
    a=pi/96+i*tau/16
    u,v=polar(1,a,0),polar(1,a+pi/2,0)
    def bay(r,x,z):
        return polar(r,a,z)+v*x
    def panel(r,x,z,w,h,c,d=.16):
        box(bay(r,x,z),(d,w,h),c,a)
    for s in (-1,1):
        rail=[bay(r,s*x,z) for r,x,z in [(29.9,4,0),(29.7,4.7,3),(28,4.85,10),
              (28,4.4,17),(26,3.8,22),(22,2.7,25),(13,1.3,27),(8,.7,28)]]
        for j,(p,q) in enumerate(zip(rail,rail[1:])):
            rod(p,q,.52,steel,8)
            rod(p-u*.39,q-u*.39,.25,carbon,8)
            rod(p-u*.63,q-u*.63,.052,alloy,6)
            for t in (.1,.86):
                rod(p.lerp(q,t),p.lerp(q,t+.044),.61,alloy,8)
        for k in range(3):
            x=s*(3.25+k*.37)
            tube([bay(30,x,1),bay(29,x,6),bay(29,x,16),bay(28,x*.65,20),bay(24,0,23)],.148,brass if k==1 else grey,8)
    # Recessed pressure bulkheads. Chamfer both the silhouette and the front lip.
    def hatch(r,x,z,w,h,col):
        rows=[]
        for depth,inset in [(.22,0),(.04,0),(0,.045)]:
            b,c=w*.5-inset,h*.5-inset
            e=min(.32,b*.38,c*.38)
            rows.append([bay(r+depth,x+dx,z+dz) for dx,dz in
                [(-b+e,-c),(-b,-c+e),(-b,c-e),(-b+e,c),(b-e,c),(b,c-e),(b,-c+e),(b-e,-c)]])
        strip(rows,col,True)
    panel(30.24,0,10.5,9.3,21,ink,.55)
    for k in range(5):
        x=(k-2)*1.8
        hatch(29.33,x,1.63,1.77,3.31,steel)
        hatch(29.23,x,1.94,1.58,2.24,alloy if k%3 else grey)
        panel(29.19,x,2.54,1.23,.14,carbon,.09)
        panel(29.13,x-.38,2.54,.31,.033,gold if k==1 else grey,.04)
        for j in range(6):
            panel(29.17,x,.22+j*.089,1.32,.047,ink,.09)
        for s in (-1,1):
            panel(29.14,x+s*.59,1.54,.075,.68,carbon,.08)
            for z in (1.06,2.81):
                rod(bay(29.24,x+s*.61,z),bay(29.16,x+s*.61,z),.052,carbon,6)
    # Three service configurations share a structural grid and a common coolant manifold.
    for s in (-1,1):
        for k in range(3):
            x=s*(2.84+.41*k)
            panel(29.65,x,10,.39,13,steel,.48)
            ram(bay(29,x,4),bay(29,x,16.9),.17)
        for z in (5,8.5,12,15.5):
            panel(28.83,s*3.23,z,1.45,.24,alloy,.29)
            panel(28.63,s*3.23,z,.78,.073,carbon)
        for k in range(4):
            x=s*(.38+k*.66)
            tube([bay(29.53,x,3.4),bay(29.53,x,13+k*.48),bay(29.53,x+s*.48,13.54+k*.48),
                  bay(29.53,s*4.38,13.54+k*.48)],.22,alloy if k%2 else steel,10)
        if i%4 in (0,3):
            # Paired insulated vessels with flanges, spine and narrow sight glass.
            x=s*1.29
            p=bay(29.05,x,0)
            shell(alloy,[(z,p.x,p.y,r,r) for z,r in [(4,.48),(4.34,.92),(4.67,1.06),
                    (11.93,1.06),(12.33,.91),(12.64,.52),(13.8,.37)]],24)
            for z in (4.72,6.1,10.88,11.86):
                rod(bay(29.05,x,z),bay(29.05,x,z+.21),1.114,carbon,24)
                rod(bay(29.05,x,z+.08),bay(29.05,x,z+.14),1.14,grey,24)
            panel(27.99,x,8.51,.49,4.34,carbon)
            panel(27.88,x,8.51,.082,3.73,cyan,.06)
            for j in range(12):
                panel(27.88,x+.14,6.82+j*.3,.13 if j%3 else .22,.033,grey,.045)
            fitting(bay(27.99,x,5.51),-u,.42)
        elif i%4==1:
            for j in range(3):
                z=5.56+j*3
                hatch(28.71,s*1.28,z,2.49,2.92,steel)
                hatch(28.58,s*1.28,z,2.28,2.72,alloy)
                panel(28.48,s*1.28,z,1.82,1.92,carbon)
                for k in range(10):
                    panel(28.35,s*1.28,z-.81+k*.18,1.74,.079,steel,.26)
        else:
            ram(bay(28.64,s*2.35,4),bay(28.64,s*.42,12.7),.35)
            for k in range(5):
                x=s*(.32+k*.29)
                cable(bay(29,x,12.9),bay(27,x,10),bay(28,s*3,7),bay(29,s*3.8,4),.088,carbon if k!=2 else brass)
        # Hanging service lights under the catwalks and framed upper cladding.
        for j in range(3):
            hatch(28.7,s*1.51,15.55+j*1.78,2.94,1.73,steel)
            panel(28.63,s*1.51,15.54+j*1.78,2.26,.082,carbon)
        ram(bay(28.6,s*3.28,14),bay(26.55,s*3.62,21.8),.32)
    for z,r in [(3.68,29.24),(14.16,28.52)]:
        panel(r,0,z,9.5,.44,steel,2.55)
        panel(r-1.28,0,z,9.38,.29,carbon)
        for s in (-1,1):
            panel(r-1.39,s*2.48,z,2.48,.076,cyan,.056)
            rod(bay(r-1.13,s*.08,z+1.32),bay(r-1.13,s*4.64,z+1.32),.041,grey,6)
            for j in range(4):
                x=s*(.15+j*1.46)
                rod(bay(r-1.13,x,z),bay(r-1.13,x,z+1.32),.046,alloy,6)
                ram(bay(29.79,x,z-1.06),bay(r-1.04,x,z-.23),.109)
    # Inspection ports in the inner guard and recessed winches below deck.
    for k in range(-2,3):
        t=a+k*.073
        box(polar(14.13,t,.46),(.12,.95,.62),carbon,t)
        box(polar(14.2,t,.46),(.05,.81,.42),steel,t)
        for j in (-1,0,1):
            box(polar(14.24,t,.46+j*.103),(.04,.62,.053),cyan if j==0 and k==0 else ink,t)
    for z in (-6,-15,-24):
        rod(bay(13.9,0,z),bay(12.74,0,z),1.46,carbon,16)
        fitting(bay(12.74,0,z),-u,1.23,False)
        for s in (-1,1):
            rod(bay(12.92,s*1.84,z-4.5),bay(12.92,s*1.84,z+4.5),.18,alloy,8)
    # Below deck, the shaft remains independent of the wall modules.
    # Stagger the maintenance arms down the shaft, leaving clearance for the hands.
    for j in range(3):
        z=-3.3-j*9
        panel(12.99,0,z,4.86,.47,steel,1.52)
        panel(12.19,0,z,4.49,.18,carbon)
        for s in (-1,1):
            panel(12.07,s*1.52,z,.96,.073,gold)
            ram(bay(13.45,s*1.59,z-2.51),bay(12.24,s*1.58,z-.17),.16)
        if (i+j)%2==0:
            ram(bay(13.4,0,z+.46),bay(10.73,0,z+.53),.36)
            fitting(bay(10.72,0,z+.53),-u,.54)
    # Replace the empty shaft bottom with a segmented magnetic capture cradle.
    rod(bay(13,0,-28.3),bay(3.21,0,-29),.43,steel,8)
    rod(bay(11,0,-27.9),bay(4.44,0,-28.39),.057,cyan,6)
    for s in (-1,1):
        tube([bay(13,s*.74,-26),bay(10,s*.74,-28),bay(5,s*.51,-28.4),
              bay(3,s*.43,-29.3)],.19,alloy,8)
for r in (1.7,3.2,5.1,8.5,11.8):
    arc(r,-28.55,.33,carbon)
    arc(r,-28.23,.077,cyan if r<6 else pink)
rod((0,0,-30),(0,0,-28.4),3.29,steel,48)
fitting((0,0,-28.39),(0,0,1),2.68)
for r,z in [(3,28),(5,27.7),(10,26.8),(16,26),(23,24)]:
    arc(r,z,.45,alloy)
    arc(r,z-.44,.055,cyan if r<10 else pink)
finish("Chamber")
out=Path(__file__).resolve().parents[2]/"godot/assets/models/seraph.glb"
bpy.ops.export_scene.gltf(filepath=str(out),export_vertex_color='ACTIVE',export_materials='NONE',export_yup=True)
