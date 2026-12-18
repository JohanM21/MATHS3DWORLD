"""Astra terminal. Coordinates are in Godot metres, Y up. Batch by finish."""
import bpy, math, random
from math import sin,cos,pi,tau
from mathutils import Vector
from pathlib import Path
random.seed(32)
out=Path(__file__).resolve().parents[2]/'godot/assets/models/astra'
out.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
M={}
finishes=dict(black='0b1019',steel='363d49',silver='aeb7bd',ceramic='ced6db',bronze='be733d',
              seat='251a27',glass='102738',jade='135147',wine='662542',leaf='209653',fern='77bc37')
lights=dict(blue='42ccff',white='ffdfba',amber='ff8815',red='ff2041',violet='9b50ff',
            mint='0aff87',lime='aff51a',rose='ff106b')
def wing(x):
    return 'mint' if x<0 else 'rose'
def enamel(x):
    return 'jade' if x<0 else 'wine'
for k,h in (finishes|lights).items():
    m=M[k]=bpy.data.materials.new(k)
    m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    c=[(v/255)**2.2 for v in bytes.fromhex(h)]+[1]
    p.inputs['Base Color'].default_value=c
    p.inputs['Metallic'].default_value=.55 if k in ('steel','silver','bronze') else .14
    p.inputs['Roughness'].default_value=.18 if k=='glass' else .36
    if k in lights:
        p.inputs['Emission Color'].default_value=c
        p.inputs['Emission Strength'].default_value=4.5 if k in ('mint','rose','lime') else 2.7
    elif k in ('leaf','fern'):
        p.inputs['Emission Color'].default_value=c
        p.inputs['Emission Strength'].default_value=.31
# Distinct surface IDs keep building lights off bridges, roofs and gantries.
for name in ('curtain','cab','cladding'):
    M[name]=M['glass'].copy()
    M[name].name=name
V=[]; F=[]; I=[]
leaf_uv={}
def bands(rings,k):
    n=len(rings[0]); a=len(V)
    for r in rings:
        V.extend((x,-z,y) for x,y,z in r)
    F.append(tuple(range(a+n-1,a-1,-1))); I.append(k)
    for j in range(len(rings)-1):
        for i in range(n):
            b=a+(i+1)%n
            F.append((a+i,b,b+n,a+i+n)); I.append(k if type(k)==str else k[j])
        a+=n
    F.append(tuple(range(a,a+n))); I.append(k)
def box(x,y,z,w,h,d,k,rx=0,rz=0,b=0):
    # Chamfer cross section for cabinetry, upholstered seats and structural shells.
    u=w/2; v=h/2
    pts=[(-u,-v),(u,-v),(u,v),(-u,v)] if not b else [(-u+b,-v),(u-b,-v),(u,-v+b),(u,v-b),(u-b,v),(-u+b,v),(-u,v-b),(-u,-v+b)]
    def rot(a,q,t):
        l=q*cos(rx)-t*sin(rx)
        return x+a*cos(rz)-l*sin(rz),y+a*sin(rz)+l*cos(rz),z+q*sin(rx)+t*cos(rx)
    bands([[rot(a,q,t) for a,q in pts] for t in [-d/2,d/2]],k)
def tube(a,b,r,k,n=10,r2=None):
    a,b=Vector(a),Vector(b)
    t=(b-a).normalized(); u=t.orthogonal().normalized(); v=t.cross(u)
    bands([[p+rad*(cos(tau*i/n)*u+sin(tau*i/n)*v) for i in range(n)] for p,rad in [(a,r),(b,r if r2 is None else r2)]],k)
def export(name):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(V,[],F)
    if name=='concourse':
        # Normalized rib and tip coordinates survive the different leaf bends.
        layer=mesh.uv_layers.new(name='Blade')
        for loop in mesh.loops:
            if loop.vertex_index in leaf_uv:
                layer.data[loop.index].uv=leaf_uv[loop.vertex_index]
        leaf_uv.clear()
    if name=='aerodrome':
        # Map each sloping cab pane from sill to ceiling, regardless of scale.
        uv=mesh.uv_layers.new(name='CabHeight')
        for face,k in zip(mesh.polygons,I):
            if k!='cab' or len(face.vertices)!=4: continue
            for idx,coord in zip(face.loop_indices,[(0,0),(1,0),(1,1),(0,1)]):
                uv.data[idx].uv=coord
    for mat in M.values(): mesh.materials.append(mat)
    mesh.polygons.foreach_set('material_index',[list(M).index(k) for k in I])
    mesh.update()
    ob=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(ob)
    bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_yup=True,export_materials='EXPORT')
    bpy.data.objects.remove(ob,do_unlink=True)
    V.clear(); F.clear(); I.clear()
# Curtain wall, branching buttresses, suspended acoustic baffles and service ducts.
box(0,14.7,0,65,.4,33,'black')
box(0,.35,-16,64,.7,.5,'steel')
box(0,.71,-15.8,64,.034,.05,'blue')
for x in range(-32,33,8):
    box(x,7,-16,.18,14,.32,'silver')
    for s in [-1,1]:
        pts=[(x,.1,-15.6),(x,6,-15.6),(x+s*1.35,10,-14),(x+s*2,12.5,-10),(x+s*2,13,7),(x+s*.5,10,14),(x,5,15)]
        for a,b in zip(pts,pts[1:]):
            tube(a,b,.31,'steel',8)
            tube((a[0],a[1]-.23,a[2]+.18),(b[0],b[1]-.23,b[2]+.18),.082,'silver')
            tube(a,(a[0],a[1]+.28,a[2]),.4,'bronze')
        for q in range(3):
            tube((x+s*(.34+q*.31),13,-15),(x+s*(.34+q*.31),13,15),.14,'steel' if q else 'bronze')
    if x==32: break
    for j in range(16):
        box(x+.25+j*.5,13.8,0,.14,.95,30,'steel')
    for z in range(-10,12,4):
        box(x+4,12.9,z,3.8,.4,3.85,'steel',b=.13)
        box(x+4,12.67,z,3.55,.09,3.6,'black')
        for s in [-1,1]: box(x+4+s*1.53,12.6,z,.11,.08,3.42,wing(x+4) if abs(x+4)>5 else 'white')
    for y in (4.8,9.6):
        box(x+4,y,-16,8,.065,.09,'steel')
        for s in (-1,1): tube((x+4+s*3.97,y,-15.8),(x+4+s*3.46,y+.42,-16),.045,'silver')
for x in range(-32,33,2):
    tube((x,0,-15),(x,1.04,-15),.043,'silver')
tube((-32,1.04,-15),(32,1.04,-15),.048,'silver')
# Curtain-wall pressure clamps, backlit sill grilles and a low safety frit.
for x in range(-32,33,8):
    box(x,.85,-15.58,.87,1.7,.78,'black',b=.13)
    for y in (.22,1.43,4.78,5.02):
        box(x,y,-15.53,.91,.154,.83,'silver',b=.05)
    for s in (-1,1):
        tube((x+s*.31,1.52,-15.22),(x+s*.31,4.77,-15.22),.056,'bronze')
        box(x+s*.18,2.95,-15.21,.028,2.61,.045,wing(x) if x else 'amber')
    if x<32:
        for j in range(4):
            X=x+1+2*j
            box(X,.42,-15.69,1.88,.43,.13,'black',b=.075)
            for q in range(4):
                box(X,.28+.081*q,-15.6,1.7,.036,.088,'steel',rx=-.3)
            box(X,1.04,-15,.31,.112,.14,'steel',b=.04)
            for q in range(8):
                box(X-.87+q*.25,1.24,-15.95,.11,.024,.022,'silver')
# Boarding portals, recessed sliding doors, paired passport readers.
box(0,7,16.3,64,15,.5,'black')
for x in range(-25,26,10):
    box(x,4,15.92,9.9,8,.45,'steel',b=.52)
    box(x,4,15.59,8.85,7.6,.32,'black',b=.63)
    # Project past the arch feet, keeping numbers visible from the cross aisle.
    box(x,5.24,13.32,8.86,1.26,.36,'glass',b=.16)
    box(x,5.91,13.32,8.41,.044,.31,wing(x))
    for dx in (-3.82,3.82):
        tube((x+dx,5.82,13.32),(x+dx,7.77,13.32),.072,'silver')
    for j in range(26):
        box(x-3.75+j*.3,6.69,15.31,.1,1.28,.25,'silver',rz=.24)
    for s in [-1,1]:
        box(x+s*.99,1.91,15.43,1.95,3.8,.21,'steel',b=.18)
        box(x+s*.97,2.1,15.27,1.7,2.83,.14,'glass',b=.17)
        box(x+s*.08,2,15.16,.038,3.48,.06,wing(x))
        for j in range(3):
            box(x+s*(2.25+j*.26),1.96,15.29,.21,4,.5,'silver' if j==0 else 'steel',b=.08)
        box(x+s*2.39,2,14.97,.057,3.27,.14,'amber')
        box(x+s*1.63,.57,13.35,.46,1.14,1.64,'steel',b=.12)
        box(x+s*1.63,1.11,13.35,.41,.062,1.44,wing(x))
        box(x+s*1.63,1.33,12.85,.37,.45,.11,'black',rx=-.34)
        box(x+s*1.63,1.33,12.79,.29,.32,.026,'glass',rx=-.34)
        for j in range(7):
            box(x+s*3.6,.45+j*.45,15.11,.58,.11,.08,'bronze',rz=s*.32)
# Modular lounge seating, luggage, staffed counters and wall panels.
for s in [-1,1]:
    box(s*32,7,0,.4,15,32,'black')
    for z in range(-15,16,2):
        box(s*31.7,5,z,.42,10,1.91,'steel',b=.19)
        box(s*31.44,5,z-.8,.07,8,.034,'violet')
    for y,r,h,k in [(.1,2.32,.2,'black'),(.22,2.18,.06,'blue'),(.6,2.14,.72,'steel'),(.95,2.22,.08,'bronze'),(1.05,2.29,.14,'ceramic'),(1.15,.85,.06,'blue'),(4.5,2.7,.09,'black'),(4.75,2.8,.42,'steel'),(5,2.5,.1,'bronze')]:
        tube((s*29,y-h/2,0),(s*29,y+h/2,0),r,k,48)
    for z in [-1.25,1.25]:
        tube((s*28,.9,z),(s*28,1.48,z),.055,'black')
        box(s*28,1.5,z,.1,.54,.87,'black')
        box(s*27.94,1.5,z,.014,.43,.72,'glass')
        for j in range(4): box(s*27.92,1.63-j*.07,z,.014,.015,.52-j*.055,'blue')
    for row in [9,16,23]:
        x=s*row
        box(x,.34,-8,5,.13,.23,'steel')
        for d in [-2,2]: box(x+d,.19,-8,.14,.38,.72,'silver',b=.04)
        for j in range(-2,3):
            for y,z,h,d,angle in [(.5,-8,.16,.78,.06),(.96,-7.59,.92,.16,.19),(1.36,-7.53,.28,.21,.19)]:
                box(x+j,y,z,.89,h,d,'seat',rx=angle,b=.07)
                box(x+j,y,z+.08,.93,h+.025,d*.45,'steel',rx=angle,b=.07)
            for a in [-.46,.46]:
                box(x+j+a,.67,-7.9,.05,.41,.07,'silver')
                box(x+j+a,.87,-8,.07,.07,.66,'bronze',b=.02)
        X=x+1.23
        box(X,.45,-12,.51,.73,.31,'bronze' if row==16 else 'steel',b=.065)
        for j in range(6): box(X-.19+.076*j,.45,-11.83,.03,.61,.05,'black')
        for a in [-1,1]:
            tube((X+a*.1,.78,-12),(X+a*.1,1.12,-12),.012,'silver')
            tube((X+a*.18,.08,-12.1),(X+a*.18,.08,-11.9),.075,'black')
        box(X,1.12,-12,.26,.04,.05,'black')
# Split-flap display housing offset to leave the central sightline clear.
display_start=len(V)
for x in [-19,-5]:
    for d in [-.19,.19]: tube((x+d,9,-5),(x+d,14,-5),.075,'silver')
    for j in range(5): box(x,9.4+j*.81,-5,.56,.14,.28,'steel')
box(-12,6.75,-5,16.65,6.55,.68,'steel',b=.32)
box(-12,6.75,-4.62,16.34,6.22,.14,'black',b=.22)
box(-12,9.69,-4.52,15.88,.048,.03,'amber')
for j in range(4): box(-12,8.13-j*1.12,-4.53,15.86,.55,.027,'glass')
display_end=len(V)
# Raised operations gallery, recessed glazing, service trusses and maintenance rail.
for y,z,h,d,k in [(8.1,14.4,.58,3.8,'steel'),(7.76,13,.16,1,'black'),
                  (8.18,12.41,.054,.12,'amber'),(10.2,15.2,3.8,.4,'glass'),
                  (12,14,.32,4,'silver'),(11.76,12.3,.07,.23,'white')]:
    box(0,y,z,64,h,d,k)
for x in range(-31,32,2):
    box(x,10.05,14.72,.14,3.75,.48,'steel',rz=.21)
    box(x,8.94,12.51,.055,1.15,.075,'silver')
    box(x,7.77,14.1,.19,.28,3.36,'silver')
    box(x,11.43,14.95,1.76,.036,.08,'blue' if x%6==1 else 'white')
    for j in range(3):
        box(x-.6+.57*j,9.17,14.89,.48,.32,.11,'black')
        box(x-.6+.57*j,9.18,14.8,.4,.055,.08,random.choice(['blue','glass','glass','amber']))
for y in [8.68,9.44]: tube((-32,y,12.53),(32,y,12.53),.04,'silver')
for x in range(-25,26,10):
    box(x,7.64,13.43,6,.06,.24,'white')
    for s in [-1,1]:
        # Ticket readers and articulated seals sunk into the gate jambs.
        X=x+s*3.94
        box(X,2.4,14.64,.98,4.8,1.14,enamel(x),b=.25)
        box(X,2.3,14,.78,3.6,.18,'black',b=.18)
        box(X,2.64,13.87,.56,2.2,.09,'glass')
        box(X,1.28,13.85,.56,.05,.12,'blue')
        for j in range(9):
            box(X,.49+j*.074,13.84,.5,.029,.14,'silver')
        for j in range(4):
            box(x+s*2.7,.65+j*.92,14.97,.69,.74,.34,'steel',b=.1)
            box(x+s*2.7,.65+j*.92,14.77,.5,.052,.09,'silver')
        for j in range(6):
            box(x+s*1.63,.37+j*.08,12.51,.32,.036,.09,'black')
        box(x+s*1.63,.94,12.5,.32,.033,.08,'blue')

# Check-in islands. Two-sided housings with thermal vents, card slots and a
# separate emitter over the scan bed. All fittings share the terminal mesh.
for s in [-1,1]:
    x=5.45*s
    kiosk_start=len(V)
    for y,w,h,d,k in [(.09,2.26,.18,1.48,'black'),(.19,2.05,.05,1.31,'blue'),
                       (1.73,1.92,3.04,1.08,'steel'),(3.21,2.03,.22,1.23,'silver'),
                       (3.37,1.92,.1,1.1,'black')]:
        box(x,y,3,w,h,d,k,b=min(.16,h*.35))
    for face in [-1,1]:
        z=3+.56*face
        box(x,2.18,z,1.74,1.91,.16,'black',b=.12)
        box(x,2.23,z+.09*face,1.53,1.58,.08,'glass')
        box(x,1.13,z+.09*face,1.72,.22,.52,'steel',b=.055)
        box(x,1.25,z+.22*face,.67,.02,.22,'blue')
        box(x+.49,1.13,z+.36*face,.44,.05,.024,'amber')
        box(x,.66,z,1.56,.63,.1,'black',b=.06)
        for j in range(11):
            box(x-.64+.13*j,.63,z+.07*face,.065,.37,.09,'steel',rz=-.2)
        for a in [-1,1]:
            box(x+a*.89,2.1,z+.03*face,.03,1.57,.14,wing(x))
            for j in range(5):
                box(x+a*.77,.42+j*.12,z+.08*face,.058,.035,.06,'silver')
    for i in [-1,1]:
        tube((x+i*.81,3.4,3),(x+i*.81,12.98,3),.074,'steel')
        tube((x+i*.81,3.44,3),(x+i*.81,4.11,3),.081,'blue')
    box(x,4.86,3,2.12,1.14,.36,'black',b=.13)
    box(x,5.43,3,1.84,.058,.39,wing(x))
    # Blender +Y faces the curtain wall. The kiosk centres sit at Godot z=0.
    V[kiosk_start:]=[(a,b+3,c) for a,b,c in V[kiosk_start:]]
    # Ribbed light coves along each service desk and a segmented projector.
    for j in range(32):
        a=tau*j/32
        X=s*29+2.18*cos(a); Z=2.18*sin(a)
        tube((X,.32,Z),(X,.88,Z),.048,'silver')
        tube((X,4.38,Z),(X,4.49,Z),.074,wing(s) if j%4 else 'white')
    for r,y,k in [(1.48,4.44,'blue'),(1.11,4.41,'steel'),(.8,4.4,'white')]:
        for j in range(48):
            a=tau*j/48; b=a+.122
            tube((29*s+r*cos(a),y,r*sin(a)),(29*s+r*cos(b),y,r*sin(b)),.024,k,6)
    for z in [-9,9]:
        for j in range(13):
            box(s*31.08,1.03,z-4.25+j*.71,.72,1.94,.61,'steel',b=.1)
        for y in [2.05,7.35]:
            box(s*31.25,y,z,.48,.23,9.54,'black')
            box(s*30.99,y,z,.06,.042,9.24,wing(s))
        for d in [-4.7,4.7]:
            box(s*31.2,4.7,z+d,.56,5.77,.27,'silver')
    # Perforated intake cores and bundled conduits on the ceiling spine.
    for j in range(5):
        X=s*(2.15+j*.18)
        tube((X,12.54,-14),(X,12.54,14),.078,'bronze' if j==2 else 'silver')
    for j in range(-12,13,2):
        box(s*2.54,12.52,j,1,.28,.14,'black')
        box(s*3.37,12.48,j,.39,.2,1.72,'white')
        tube((s*3.3,12.64,j),(s*5.9,11.51,j),.066,'silver')
        tube((s*5.9,11.51,j),(s*7.7,12.93,j),.082,'steel')
    tube((s*5.9,11.51,-14),(s*5.9,11.51,14),.16,'steel')
    tube((s*5.9,11.33,-14),(s*5.9,11.33,14),.046,wing(s))
# Display backplate, grille, cabling and terminal identifier.
display_back=len(V)
for x in [-19.94,-4.06]:
    for j in range(22):
        box(x,3.99+j*.254,-4.44,.084,.144,.13,'silver' if j%4 else 'blue')
for x in range(-19,-4):
    box(x,6.65,-5.41,.89,5.86,.22,'black',b=.13)
    for j in range(6): box(x,5.56+j*.33,-5.55,.65,.07,.13,'steel')
for start,end in [(display_start,display_end),(display_back,len(V))]:
    V[start:end]=[(a-8,b+3.5,c) for a,b,c in V[start:end]]
box(12,10.45,-14.72,12,1.35,.27,'black',b=.17)
box(12,9.76,-14.72,11.78,.045,.27,'blue')
# Pressure locks: sliding armour, inspection windows, warning chevrons and lintels.
for x in range(-25,26,10):
    box(x,3.62,14.95,4.35,.49,.32,'black',b=.12)
    for s in (-1,1):
        X=x+s*.99
        for y,h in [(.65,1.22),(2.99,.64)]:
            box(X,y,15.14,1.73,h,.14,'steel',b=.19)
            box(X,y,15.05,1.46,h*.76,.06,'black',b=.12)
            box(X,y,15,1.39,h*.69,.06,'steel',b=.1)
        for y in (1.32,2.64):
            box(X,y,15.1,1.69,.048,.12,'silver')
        for j in range(7):
            box(X-.54+j*.18,.36,14.95,.094,.15,.03,'bronze',rz=-.45)
        for j in range(5):
            box(x+s*1.79,1.55+j*.2,15.11,.07,.094,.09,'blue')
        box(x+s*1.63,1.35,12.76,.21,.023,.04,'blue',rx=-.34)
        for j in range(3):
            box(x+s*(2.25+.28*j),3.88,14.44,.14,.12,.87,'amber')
        for j in range(4):
            tube((x+s*(3.25+j*.16),5.87,14.39),(x+s*(3.25+j*.16),7.66,14.39),.057,'bronze' if j==1 else 'steel')
        box(x+s*3.49,5.83,14.39,.8,.15,.35,'steel')
        for j in range(13):
            w=.14+.25*(.5+.5*cos(j*2.7))
            box(x+s*3.94-.2+w/2,1.87+j*.106,13.8,w,.032,.03,'blue' if j%5==0 else 'steel')
            box(x+s*3.94+.21,1.87+j*.106,13.8,.039,.037,.03,'amber' if j%3==0 else 'silver')
        box(x+s*3.94,3.92,13.85,.54,.064,.08,'red')
# Suspended power distribution along the aisle, with alternating light wells.
for s in (-1,1):
    for x in (8,16,24):
        for z in (-5,1,7):
            if s<0 and z==-5: continue  # clearance for departures board
            first=len(V)
            X=x*s
            for dx in (-.58,.58):
                tube((X+dx,8.9,z),(X+dx,13.8,z),.043,'silver')
                tube((X+dx,8.9,z),(X+dx,8.9,z-5.8),.07,'bronze')
            box(X,8.85,z-2.9,1.13,.37,5.75,'black',b=.14)
            box(X,8.64,z-2.9,.77,.07,5.42,wing(s) if x!=24 else ('lime' if s<0 else 'violet'))
            for j in range(7):
                box(X,8.63,z-.49-j*.8,1.19,.18,.11,'steel')
            V[first:]=[(a,b,c+2.32 if c<12 else c) for a,b,c in V[first:]]
    # Projector canopy, suspension and access plates.
    for j in range(16):
        a=tau*j/16
        X=s*29+2.55*cos(a); Z=2.55*sin(a)
        tube((X,5,Z),(s*29+1.6*cos(a),6.4,1.6*sin(a)),.11,'silver')
        if j%4==0: tube((X,5,Z),(X,13,Z),.12,'steel')
    for y,r,h,k in [(5.4,2.13,.69,'black'),(5.8,2.18,.08,'violet'),(6.1,1.83,.56,'steel'),(6.44,1.77,.08,'blue')]:
        tube((29*s,y-h/2,0),(29*s,y+h/2,0),r,k,48)
    for x in (9,16,23):
        for j in range(-2,3):
            X=s*x+j
            box(X,1.02,-7.39,.69,.52,.06,'black',rx=.19,b=.06)
            box(X,1.04,-7.35,.58,.35,.04,'glass',rx=.19)
            for q in range(3):
                box(X-.09+q*.09,1.14,-7.3,.24-q*.08,.017,.03,'blue' if q==0 else 'silver')
            box(X,.49,-7.57,.82,.036,.03,wing(s))
# Suspended navigation dome and two air handlers. Annular sections
# leave a clear aperture for the animated chart on the recessed underside.
def canopy(X,Z,y,r):
    def pt(a,d,h):
        return X+d*cos(a),y+h,Z+d*sin(a)
    for inner,outer,low,high,k in [
        (r-.08,r+.07,0,.81,'black'),(r+.07,r+.19,-.09,.84,'silver'),
        (r+.19,r+.24,-.05,.73,wing(X) if X else 'mint'),(r+.24,r+.85,.08,.75,'black'),
        (r+.85,r+.98,.06,.87,'steel'),(r+.98,r+1.02,.16,.68,'amber'),
        (r+1.02,r+1.13,.14,.76,'steel')]:
        rings=[]
        for j in range(65):
            a=tau*j/64
            rings.append([pt(a,d,h) for d,h in [(inner,low),(outer,low),(outer,high),(inner,high)]])
        bands(rings,k)
    for j in range(64):
        a=tau*j/64
        bands([[pt(a+t,d,h) for d,h in [(r+.26,-.04),(r+.83,.02),(r+.83,.62),(r+.26,.62)]] for t in (0,.071)],'steel')
        tube(pt(a+.035,r+.33,-.057),pt(a+.035,r+.76,-.015),.026,'white' if j%4==0 else 'bronze',6)
        if j%8==4:
            tube(pt(a,r+.88,.8),pt(a,r+1.53,13.43-y),.095,'silver')
            tube(pt(a,r+.88,.8),pt(a+.37,r+1.16,13.43-y),.058,'bronze')
            tube(pt(a,r+.88,.71),pt(a,r+.96,1.15),.17,'steel')
    tube((X,y+.22,Z),(X,y+.66,Z),r,'black',64)
canopy(0,-2.4,9.42,3.98)
for side in (-1,1):
    canopy(side*16,-1.2,9.92,2.63)
# Cross beams over the transfer lanes. Individual service bays reveal
# ductwork in the gaps between folded acoustic panels.
for z in (-11.6,6.6):
    for x in range(-28,29,8):
        for d in (-.58,.58):
            box(x,10.81,z+d,7.95,.28,.18,'steel',b=.105)
            box(x,10.65,z+d,7.47,.038,.12,'bronze')
            for j in range(4):
                X=x-3+j*2
                tube((X-1,10.92,z+d),(X,12.41,z+d),.061,'silver',6)
                tube((X,12.41,z+d),(X+1,10.92,z+d),.061,'silver',6)
        box(x,10.83,z,7.84,.37,.98,'black',b=.15)
        for j in range(4):
            X=x-3+j*2
            box(X,10.61,z,1.82,.11,.73,'steel',b=.05)
            box(X,10.54,z,1.52,.045,.36,'white' if j in (1,2) else 'glass')
            for d in (-.31,.31):
                box(X,10.54,z+d,1.62,.038,.042,wing(X))
for s in (-1,1):
    # Vertical wall bays. Service chases run up into the sloped cornice.
    for z in (-14.6,-3.56,3.56,14.6):
        X=s*30.95
        box(X,5.08,z,1.04,10.16,1.31,'black',b=.32)
        for d in (-.58,.58):
            box(X-s*.33,5.08,z+d,.85,10.16,.19,'steel',b=.26)
            box(X-s*.78,4.96,z+d,.042,8.91,.083,'silver')
            tube((X-s*.44,9.89,z+d),(s*27.42,12.37,z+d),.21,'steel',8)
            tube((X-s*.68,9.68,z+d),(s*27.42,12.06,z+d),.051,'bronze')
        for q in range(4):
            tube((X-s*.55,.36,z-.36+q*.24),(X-s*.55,9.67,z-.36+q*.24),.092,'bronze' if q==1 else 'steel',8)
        for j in range(6):
            Y=.82+j*1.63
            box(X-s*.58,Y,z,.51,.51,1.06,enamel(s),b=.1)
            box(X-s*.84,Y,z,.038,.23,.88,'black')
            box(X-s*.87,Y,z,.028,.046,.64,'amber' if j in (0,5) else wing(s))
    for z in (-9,0,9):
        w=9.76 if z else 5.84
        box(s*31.04,8.45,z,.97,1.91,w,'black',b=.23)
        for j in range(8):
            box(s*30.47,7.83+j*.16,z,.33,.06,w-.23,'steel',rz=s*.32)
        for j in (-1,0,1):
            box(s*30.31,8.42,z+j*w*.32,.23,1.92,.17,'silver',b=.07)
        box(s*30.34,9.58,z,.67,.23,w,'steel',b=.08)
        box(s*30.08,9.41,z,.13,.048,w-.17,'amber')
        for j in range(5):
            box(s*29.12,11.1,z+w*(j-2)/5,.32,4.16,w/5-.058,'steel',rz=s*.82,b=.11)
        box(s*29.06,10.79,z,.17,.46,w-.16,'black',rz=s*.82)
        box(s*28.97,10.68,z,.06,.16,w-.51,'white',rz=s*.82)
        if not z: continue
        box(s*30.12,9.04,z,.12,.52,5.03,'black',b=.05)
        # Illuminated skirting and replaceable vent cartridges under screens.
        box(s*30.62,.15,z,.55,.3,9.74,'black')
        box(s*30.32,.27,z,.078,.049,9.52,wing(s))
        for j in range(6):
            Z=z-3.98+j*1.59
            box(s*30.65,1.08,Z,.42,1.43,1.51,'steel',b=.126)
            box(s*30.42,1.04,Z,.09,.93,1.28,'black')
            for q in range(6):
                box(s*30.35,.72+.119*q,Z,.114,.046,1.08,'steel',rz=s*.32)
            box(s*30.38,1.64,Z+.41,.06,.042,.32,'amber' if j==0 else 'silver')
        box(s*30.72,1.91,z,.89,.16,9.67,'silver',b=.06)
    # Backlit niche and status racks framing the projection at the service desk.
    box(s*31.25,3.57,0,.44,6.73,5.77,'black')
    for j in range(-9,10):
        box(s*30.94,3.72,j*.265,.23,6.23,.138,'steel')
        if j%3==0: box(s*30.81,3.72,j*.265,.035,5.96,.038,wing(s))
    for d in (-1,1):
        box(s*30.63,2.51,d*2.19,.66,4.68,1.29,'steel',b=.26)
        box(s*30.26,2.58,d*2.19,.11,3.79,1.04,'black')
        for q in range(10):
            Y=1.05+q*.32
            box(s*30.17,Y,d*2.19,.136,.26,.93,'steel',b=.03)
            box(s*30.09,Y,d*2.19,.028,.14,.78,'glass')
            box(s*30.06,Y,d*2.19+.23,.02,.036,.16,'amber' if q%3 else 'blue')
# Recess the service trunks behind the camera's starting position.
for x in range(-20,21,10):
    box(x,2.41,15.14,.94,4.82,.67,'black',b=.2)
    for i in range(4):
        tube((x-.3+i*.2,.2,14.74),(x-.3+i*.2,4.65,14.74),.074,'bronze' if i==1 else 'steel',6)
    for j in range(5):
        box(x,.34+j*.99,14.69,.92,.19,.28,'steel',b=.054)
        box(x,.34+j*.99,14.53,.43,.037,.036,'amber')
# Overhead control gallery: perimeter light trough and staggered consoles.
for x in range(-30,31,4):
    box(x,10.2,14.86,3.83,1.52,.12,'steel',b=.12)
    box(x,10.2,14.74,3.66,1.36,.16,'black',b=.07)
    for j in range(5):
        X=x-1.42+j*.706
        box(X,10.33,14.61,.62,.78,.07,'glass')
        for i in range(3):
            w=.46-.09*((j*3+i+x)%4)
            box(X-.23+w*.5,10.52-i*.16,14.56,w,.049,.036,'blue' if i==0 else 'silver')
    box(x,9.56,14.47,3.85,.13,.83,'steel',b=.05)
    box(x,9.46,14.16,3.48,.036,.13,'amber')
    for j in range(6):
        box(x-1.64+j*.65,7.99,12.41,.56,.14,.12,'steel')
for x in range(-25,26,10):
    box(x,5.24,13.46,9.19,1.52,.37,'steel',b=.19)
    box(x,4.54,13.26,8.76,.039,.21,wing(x))
    box(x+2.18,5.24,13.123,.042,1.02,.023,'bronze')
    for d in (-1,1):
        for j in range(4):
            box(x+d*4.29,4.88+j*.23,13.12,.17,.065,.028,'silver')
        X=x+1.63*d
        box(X,.51,12.49,.38,.84,.081,'black',b=.08)
        for j in range(4):
            box(X,.36+j*.12,12.44,.22,.038,.022,'steel',rz=.22)
        box(X,.82,12.44,.24,.057,.032,wing(x))
        for i in range(3):
            box(X,.71,12.96+i*.38,.48,.29,.26,'black',b=.064)
            box(X,.71,12.96+i*.38,.49,.047,.18,'blue' if i==1 else 'silver')
# Hydroponic beds behind the seats. Each leaf has a curved spine and two
# folded faces, with its own arch and tip droop. Keep the apron seed stable.
garden=random.Random(67)
def frond(x,y,z,a,length,reach,width,fall,k):
    rings=[]
    for j in range(7):
        t=j/6
        h=y+length*t-fall*t*t
        w=width*(.024+sin(pi*t)**.72)
        d=reach*t**1.32
        X=x+cos(a)*d; Z=z+sin(a)*d
        for i,u in enumerate((0,.5,1,.5)):
            leaf_uv[len(V)+4*j+i]=(u,1-t)
        rings.append([(X-sin(a)*q*w,h+v*w,Z+cos(a)*q*w)
                      for q,v in [(-1,0),(0,.39),(1,0),(0,.27)]])
    bands(rings,k)
for s in (-1,1):
    for row in (9,23):
        x=row*s
        for y,w,h,d,k in [(.14,4.52,.27,.68,'black'),(.29,4.56,.04,.69,wing(s)),
                          (.52,4.76,.41,.81,enamel(s)),(.76,4.82,.08,.84,'bronze'),
                          (.81,4.68,.04,.72,'black')]:
            box(x,y,-7,w,h,d,k,b=min(h*.36,.11))
        for j in range(12):
            X=x-2.09+j*.38
            box(X,.54,-6.58,.33,.23,.05,'black',b=.06)
            box(X,.55,-6.54,.24,.029,.03,'lime' if j%3==0 else 'bronze')
            for i in range(8):
                length=garden.uniform(.38,1.15)
                frond(X,.8,-7,2.4*i,length,garden.uniform(.19,.46),.065,length*.58,garden.choice(['fern','leaf','leaf']))
        for offset in (-1.71,1.71):
            for j in range(24):
                h=garden.uniform(1.7,3.8)
                frond(x+offset,.79,-7,j*2.4,h,garden.uniform(.4,.99),garden.uniform(.065,.15),
                      h*garden.uniform(.36,.79),'fern' if j%5==1 else 'leaf')
    # Canted transmission loops frame each directory globe.
    for loop in (-1,1):
        def orbit(a):
            return s*5.45+1.57*cos(a),7.1+1.09*sin(a),loop*1.14*sin(a)
        for j in range(48):
            a=tau*j/48
            tube(orbit(a),orbit(a+tau/48),.035,'bronze',6)
            if j%8<5: tube(orbit(a),orbit(a+.118),.044,wing(s),6)
    # Curved light fins run around the two desk canopies.
    for j in range(24):
        a=tau*j/24
        def rim(r,y): return s*29+r*cos(a),y,r*sin(a)
        tube(rim(2.76,4.62),rim(2.47,5.47),.076,'bronze',6)
        tube(rim(2.47,5.47),rim(1.93,6.31),.068,wing(s) if j%2 else 'silver',6)
    # Curving ribs and indirect light in the vault over each lounge.
    for j in range(17):
        x=s*(9.6+j*1.22)
        for z in (-10,7.9):
            for q in range(5):
                def arch(t):
                    return x,10.96+1.73*sin(t*pi/10),z+2.32*(1-cos(t*pi/10))*(1 if z<0 else -1)
                tube(arch(q),arch(q+1),.115,'bronze' if j%4 else wing(s),6)
for x in range(-25,26,10):
    box(x+3.16,5.24,13.114,1.81,1.12,.025,enamel(x),b=.12)
    for d in (-1,1):
        X=x+d*3.94
        box(X+d*.39,2.45,13.84,.045,3.42,.09,wing(x))
        for y in (1.63,3.29):
            box(X,y,13.76,.49,.032,.06,wing(x))
        # Cantilevered scanner shrouds sit above head height.
        tube((x+d*2.7,3.89,14.58),(x+d*2.31,4.67,13.41),.13,'bronze')
        tube((x+d*2.38,3.91,14.58),(x+d*2.03,4.48,13.44),.059,wing(x))
export('concourse')
# A staggered urban basin. Reserve the close approaches for flight operations.
box(0,-5,-100,520,1,170,'steel')
def mast(x,y,z,h):
    tube((x,y,z),(x,y+h,z),.16,'silver',6,.052)
    box(x,y+h,z,.23,.38,.23,'red')

def slab(x,z,base,height,w,d,k,cut=.15,lean=0,scale=1,yaw=0):
    # Loft in plan so vertical chamfers catch a different part of the sky.
    rings=[]
    for t in (0,1):
        u=w*.5*(scale if t else 1); v=d*.5*(scale if t else 1)
        c=min(u,v)*cut
        edge=[(-u+c,v),(u-c,v),(u,v-c),(u,-v+c),(u-c,-v),(-u+c,-v),(-u,-v+c),(-u,v-c)]
        rings.append([(x+a*cos(yaw)-b*sin(yaw)+lean*t,base+height*t,z+b*cos(yaw)+a*sin(yaw)) for a,b in edge])
    bands(rings,k)

for row in range(3):
    for i in range(-14,15):
        x=i*20+random.uniform(-6,6)+row*4; z=-205-row*49+random.uniform(-9,9)
        h=random.uniform(24,92)*(1+.31*row)
        w=random.uniform(10,22)
        yaw=random.uniform(-.55,.55)
        slab(x,z,-7,h,w,17,'curtain',random.uniform(.08,.76),scale=random.uniform(.63,1),yaw=yaw)
        slab(x,z,h-7,random.uniform(2,7),w*.52,9,'cladding',yaw=yaw)
        if i%3: mast(x-1,h-5,z,random.uniform(6,16))
        if i%4==0: slab(x,z,h*.64-7,2,w*1.04,18,'cladding',yaw=yaw)

# Service gantries sit between pads and the ATC complex.
for i in range(-70,71):
    for z in [-24,-31,-80]:
        box(i*2,-4.43,z,.64,.12,.17,'amber' if z==-24 else 'blue')
for i in range(4):
    x=-54+36*i; z=-39-12*(i%2)
    for y,r,k in [(-4.46,16,'black'),(-4.31,15.6,'silver'),(-4.23,15.1,'steel'),(-4.17,12,'amber'),(-4.11,11.8,'black'),(-4.05,10,'steel')]:
        tube((x,-4.5,z),(x,y,z),r,k,64)
    for j in range(64):
        a=tau*j/64
        box(x+14*cos(a),-4.19,z+14*sin(a),.32,.13,.32,'blue' if j%4 else 'white')
    X=x-14; Z=z-9
    # Counterweighted fuelling arms, enclosed lift shafts and grated landings.
    box(X-.53,7.6,Z,1.52,24,2.4,'cladding')
    for s in (-1,1):
        for d in (-1,1):
            box(X+s*1.41,7.6,Z+d*1.38,.22,24,.24,'steel')
        tube((X+s*.91,-4,Z+1.31),(X+s*.91,19.5,Z+1.31),.094,'bronze')
        for j in range(6):
            y=j*4-4
            tube((X+s*1.37,y,Z+1.36),(X-s*1.37,y+4,Z+1.36),.067,'silver',5)
            if s==1: continue
            box(X,y+3.86,Z,3.8,.29,3.7,'cladding')
            for q in range(4): box(X-1.8+1.2*q,y+4.46,Z+1.81,.048,.96,.048,'silver')
            for h in (.46,.91): box(X,y+4+h,Z+1.81,3.73,.043,.046,'bronze')
            box(X-1.18,y+3.69,Z+1.83,.73,.079,.084,'white')
    for j in range(4):
        tube((X-.62+j*.33,-4,Z+1.68),(X-.62+j*.33,19,Z+1.68),.113,'steel' if j%2 else 'bronze',6)
    box(X,20.43,Z,3.35,.86,3.19,'steel',b=.24)
    mast(X-.9,20.8,Z,3.4)
    for y in (15.8,17.24): box(X+2.7,y,Z,9.3,.19,1.86,'cladding')
    for j in range(10):
        box(X-1.42+j*.91,16.51,Z+.81,.124,1.69,.13,'silver',rz=.54*(-1)**j)
    for j in range(3):
        box(X+1+j*2.7,15.6,Z+.8,1.52,.092,.23,'white')
        tube((X-.48,20.8,Z+j*.32),(X+6.84,17.29,Z+j*.32),.044,'steel',6)
    box(X-1.76,16.51,Z,1.51,2.47,2.52,'cladding',b=.19)
    box(X+6.83,16.49,Z,.94,1.58,2.02,'steel')
    box(X+6.85,17.43,Z,.21,.23,.26,'red')
# Elevated express lines.
for z,y in [(-107,3),(-144,12)]:
    box(0,y,z,380,1.1,6,'steel')
    box(0,y+.61,z+3,380,.1,.24,'amber')
    for x in range(-180,181,12):
        box(x,y-11,z,1.7,22,3,'steel')
        for s in [-1,1]:
            tube((x,y-5,z+1),(x+s*5,y-.5,z+1),.42,'silver')
        box(x,y-.22,z+3.1,3,.12,.14,'blue')
for x in range(-128,129,16):
    h=random.uniform(3,14); z=-122
    box(x,h/2-4,z,15,h,13,'black')
    for j in range(5):
        box(x+j*2.8-5.6,h-5,z+6.6,2.54,.56,.16,'glass' if j%2 else 'white')
        tube((x+j*2.8-5.6,h-4,z),(x+j*2.8-5.6,h-2,z),1.08,'steel')
    tube((x,h-2,z),(x,h+7,z),.14,'silver')
    box(x,h+7,z,.29,.49,.28,'red')
for x in range(-76,77,4):
    for j in range(2):
        box(x,-4.46,-34-j*2,2.8,.06,.16,'silver')
    if x%16==0:
        for i in range(4):
            box(x+i*.55,-4.39,-26,.21,.08,2,'amber')
# Mid-distance landmarks. The occupied volumes share glazing, while mechanical
# floors, structural cores, louvers and roof equipment use opaque cladding.
for i in range(-8,9):
    x=24*i+random.uniform(-3,3); z=-161+random.uniform(-5,5)
    h=[53,79,44,61,107,38,53,28,40,112,31,76,56,108,44,68,46][i+8]
    kind=i%5
    hue=['lime','mint','rose','violet','amber'][kind]
    if kind==0:
        # Split towers connected by two occupied sky lobbies.
        for s in (-1,1):
            X=x+6*s; H=h+6*s
            slab(X,z,-5,H+5,8,17,'curtain',.38,lean=s*1.1)
            slab(X+s,z,H,2,8.2,17.2,'cladding',.38)
            box(X-2*s,H*.5,z+8.54,.42,H,1.1,'steel',rz=-s*.016)
            box(X-2*s,H*.56,z+9.13,.14,H*.73,.13,hue,rz=-s*.016)
        for t in (.42,.81):
            slab(x,z,h*t,4,22,12,'curtain')
            slab(x,z,h*t-.7,.7,22,12.4,'cladding')
    elif kind==1:
        # Recessed floor bands divide a tapering, elliptical glass shaft.
        for q in range(5):
            r=10-q*.83; y=q*h/5
            tube((x,y-4,z),(x,y+h/5-4,z),r,'curtain',24,r-.83)
            tube((x,y+h/5-4,z),(x,y+h/5-3,z),r-.58,'cladding',24)
        tube((x,h-4,z),(x,h,z),5,'cladding',24,4)
        for j in range(9):
            a=pi*(.1+.1*j)
            tube((x+10*cos(a),-4,z+10*sin(a)),(x+6*cos(a),h-4,z+6*sin(a)),.154,'steel',6)
    elif kind==2:
        # Exterior diagrid transfers loads around the double-height atria.
        slab(x,z,-5,h+5,18,16,'curtain',.27)
        for j in range(4):
            y=j*h/4
            box(x,y,z+8.2,16,.91,.74,'cladding')
            for s in (-1,1):
                tube((x+s*7.9,y,z+8.5),(x-s*7.9,y+h/4,z+8.5),.31,'steel',6)
                box(x+s*7.9,y,z+8.54,1.2,1.9,.8,'cladding',b=.25)
        box(x,h,z+8.24,15,.22,.38,hue)
    elif kind==3:
        for j in range(4):
            X=x+(-1)**j*1.6; y=j*h*.25
            slab(X,z,y-3,h*.25,17,17,'curtain',.42)
            slab(X,z,y-3,.93,17.6,17.6,'cladding',.42)
            for q in range(3): box(X-5+q*.7,y+h*.125-3,z+8.59,.23,h*.25,.45,'steel')
            box(X+3,y-2.14,z+8.83,6,.12,.17,hue)
    else:
        slab(x,z,-6,h+6,21,19,'curtain',.51,lean=3,scale=.48)
        for s in (-1,1):
            tube((x+s*5,-3,z+9.7),(x+3+s*2.4,h,z+4.7),.32,'silver',8)
        slab(x+3,z,h,7,9,8,'cladding',.51,scale=.38)
    # Offset service core, cooling plant, rooftop lightning arrestors.
    X=x-5 if kind!=4 else x+3
    slab(X,z-3,-6,h+8,5.6,9,'cladding')
    for j in range(4):
        box(X-2+j*1.29,h+2.6,z-3,.99,1.31,5.7,'steel')
    mast(X,h+3,z-3,random.uniform(4,14))
    # Aircraft warning strips trace the exposed service fins.
    if kind in (0,2,3):
        x1=x+(9 if kind!=0 else -9)
        box(x1,h*.49,z+9.36,1.42,h*.98,2.4,'cladding')
        for q in range(3):
            box(x1-.46+q*.46,h*.61,z+10.62,.14,h*(.71-q*.09),.12,hue)
        for y in range(5,h-3,8):
            box(x1,y,z+10.63,1.61,.62,.46,'steel')
    if kind==1:
        # Louvered crown, offset aerial bank and recessed perimeter lighting.
        for j in range(4):
            tube((x,h-3+j*.67,z),(x,h-2.78+j*.67,z),5.41,'steel',24)
        tube((x,h-.12,z),(x,h+.07,z),4.56,'amber',24)
        for j in range(7):
            a=tau*j/7
            mast(x+3.75*cos(a),h,z+3.75*sin(a),3+j*.88)
    if i%2:
        slab(x+11,z+1,19,3.8,27,6,'curtain')
        box(x+11,18.75,z+1,27,.56,6.6,'cladding')
        for q in range(9): box(x+q*3,20.7,z+4.2,.19,4.7,.28,'steel',rz=.53*(-1)**q)

# Approach control. A faceted cab, lower dispatch gallery, catwalks and
# angled struts surround a reinforced core containing a glazed lift shaft.
for X,Z,H,R in [(-10,-78,28,1.12),(39,-94,21,.77),(-64,-94,33,.81),(97,-123,25,.66)]:
    def at(a,r,y):
        return X+r*R*cos(a),H+y*R,Z+r*R*sin(a)
    def level(y,end,r,top,k):
        tube(at(0,0,y),at(0,0,end),r*R,k,32,top*R)
    def rail(y,r,steps=24):
        for j in range(steps):
            a=tau*j/steps; b=tau*(j+1)/steps
            tube(at(a,r,y),at(a,r,y+1),.049,'silver',5)
            for q in (.48,1): tube(at(a,r,y+q),at(b,r,y+q),.038,'silver',5)
    tube((X,-5,Z),at(0,0,-6),4.6*R,'cladding',16,3.4*R)
    for s in (-1,1):
        box(X+s*2.51*R,(H-10)/2,Z+2.79*R,.78*R,H,2.77*R,'steel')
        box(X+s*2.51*R,(H-10)/2,Z+4.21*R,.09,H,.12,'amber')
    box(X,(H-10)/2,Z+3.89*R,4.16*R,H,1.26*R,'curtain')
    for y,end,r,top,k in [
        (-10,-8.2,3.8,6.4,'cladding'),(-8.2,-7.8,6.4,6.4,'steel'),
        (-7.8,-6,5.7,5.7,'cab'),(-6,-5.7,6.6,6.6,'silver'),
        (-5.7,-3.3,4.7,8.7,'cladding'),(-3.3,-2.94,9.1,9.1,'steel'),
        (-2.94,-2.81,8.95,8.95,wing(X)),(-2.81,-2.25,8.2,8.2,'cladding'),
        (-2.25,1.34,7.89,9.42,'cab'),(1.34,1.51,9.63,9.63,wing(X)),
        (1.51,2,9.82,9.82,'cladding'),(2,2.67,9.82,8.12,'steel'),
        (2.67,3,7.76,7.76,'cladding'),(3,4.9,4.6,4.6,'cladding'),
        (4.9,5.12,4.76,4.76,'silver'),(5.12,6,3.4,3.4,'steel'),
        (6,8,1.12,1.12,'cladding')]:
        level(y,end,r,top,k)
    rail(-2.81,8.86)
    rail(3,7.57)
    # Underslung equipment bays, rib ends and work lights remain visible
    # from below the apron, even when the lower gallery is behind a liner.
    level(-4.68,-4.42,6.99,7.24,'steel')
    level(-5.41,-5.27,5.94,6.06,'amber')
    level(-5.87,-5.42,5.55,5.95,'cladding')
    for j in range(32):
        a=tau*j/32
        b=a+tau/32
        tube(at(a,5.45,-5.77),at(a,8.94,-3.39),.142,'silver',6)
        tube(at(a,8.94,-3.39),at(a,9.12,-2.97),.17,'steel',6)
        if j%2==0:
            tube(at(a,7.71,-4.16),at(b,7.71,-4.16),.32,'black',6)
            tube(at(a+.026,7.86,-4.43),at(b-.026,7.86,-4.43),.071,'white',6)
        else:
            for q in range(3):
                tube(at(a+.05+q*.044,6.03,-5.48),at(a+.05+q*.044,7.85,-3.95),.067,'bronze',5)
        if j%4==0:
            tube(at(a,9.47,1.34),at(a,9.84,2),.17,'steel',6)
            tube(at(a,7.87,-2.28),at(a,9.55,1.35),.19,'silver',6)
        tube(at(a,7.94,-2.25),at(a,9.47,1.39),.104,'steel',6)
        tube(at(a,4.76,-5.67),at(a,8.83,-3.28),.134,'steel',6)
        if j%2==0:
            tube(at(a,3.78,-10.51),at(a,6.4,-8.14),.16,'silver',6)
            tube(at(a,5.77,-7.8),at(a,5.77,-6),.105,'steel',6)
            tube(at(a,5.66,3),at(a,5.66,3.87),.52,'steel',8)
        if j%4==0:
            tube(at(a,9.57,2.09),at(a,9.57,2.48),.118,'red',6)
            mast(*at(a,6,3),R*(4+j%3))
    # Phased array and offset lattice communications mast.
    for j in range(3):
        a=tau*j/3
        tube(at(a,.87,5),at(a,.23,15),.085,'silver',6)
        for q in range(5):
            tube(at(a,.87-.128*q,5+2*q),at(a+tau/3,.74-.128*q,7+2*q),.049,'steel',5)
    mast(X,H+15*R,Z,4*R)
    # Scan platform and weather radome beside the rotating search aerial.
    level(7.84,8.16,2.25,2.25,'steel')
    a=.42
    for q in range(6):
        tube(at(a,5.62,3+q*.4),at(a,5.62,3.4+q*.4),1.22*cos(q*pi/12)*R,'silver',16,1.22*cos((q+1)*pi/12)*R)
    for q in range(4):
        a=tau*(q+.5)/4
        tube(at(a,3.83,-17),at(a,5.81,-8.22),.29,'silver',6)
        tube(at(a,4.14,-16),at(a,5.91,-8.22),.075,'red',6)
# Media district on the far side of the dispatch sheds. Place each display
# using a named anchor exported with the building, including its dimensions.
def anchor(name,x,y,z,w,h):
    ob=bpy.data.objects.new(name,None)
    bpy.context.collection.objects.link(ob)
    ob.location=(x,-z,y)
    ob.scale=(w,1,h)
    return ob
screens=[]
for i,(x,h,w) in enumerate([(-106,58,14),(-47,68,16),(7,48,13),(65,77,17),(114,55,14)]):
    z=-132
    hue=['violet','mint','rose','amber','lime'][i]
    slab(x,z,-5,h+5,w+3,12,'curtain',.24)
    for j in range(3):
        y=h+3*j
        slab(x,z,y,3,w+2-3*j,12-2*j,'cladding',.35)
        slab(x,z,y+.15,.23,w+2.32-3*j,12.25-2*j,hue,.35)
    for s in (-1,1):
        X=x+s*(w*.5+.7)
        box(X,h*.5,z+5.9,1.2,h,2,'steel')
        box(X,h*.56,z+6.97,.25,h*.88,.2,hue)
        mast(X,h,z,6+i)
        for j in range(6):
            box(X,17+j*5.7,z+7.13,1.36,.42,.49,'cladding')
    top=h-3
    height=w*1.95
    box(x,top-height*.5,z+6.38,w+.4,height+.63,.63,'black',b=.31)
    screens.append(anchor('Media'+str(i),x,top-height*.5,z+6.8,w,height))
    for j in range(3):
        box(x,top-height-.67-j*.49,z+6.6,w,.16,.41,hue if not j else 'silver')
    # Pools of warm light across the lower mechanical levels.
    for j in range(4):
        box(x,6+j*3,z+6.37,w,.78,.85,'cladding')
        for q in range(4): box(x+w*(q-1.5)*.24,6.43+j*3,z+6.82,w*.2,.12,.19,'amber')
export('aerodrome')
for screen in screens: bpy.data.objects.remove(screen,do_unlink=True)
# Compact air taxis are instanced along two approach corridors behind ATC.
for y,w,h,d,k in [(.0,5.3,.52,1.81,'steel'),(.34,4.52,.51,1.72,'glass'),(.67,3.54,.18,1.51,'silver')]:
    box(0,y,0,w,h,d,k,b=h*.43)
for s in (-1,1):
    box(-.18,.32,s*.89,3.4,.15,.06,'mint')
    box(-2.51,.03,s*.66,.32,.19,.52,'white')
    tube((1,-.17,s*.97),(2.71,-.17,s*.97),.33,'black',8)
    tube((2.72,-.17,s*.97),(3.48,-.17,s*.97),.24,'rose',8,.061)
export('taxi')
# Balanced radar array. Origin is the spindle centre over the maintenance deck.
for s in (-1,1):
    for j in range(6):
        x=(j-2.5)*1.22
        box(x,0,s*1.23,1.19,1.82,.33,'steel',rx=-s*.18,b=.08)
        for q in range(5):
            box(x,-.62+q*.31,s*(1.55-q*.056),1.14,.067,.095,'silver')
    box(3.64*s,.88,0,.15,.23,2.6,'red')
    box(3.5*s,0,0,.13,1.63,2.46,'black')
    tube((s*3.48,.74,1.13),(-s*3.48,-.74,1.13),.089,'bronze')
box(0,0,0,1.55,1.64,2.34,'black')
export('radar')
# Airport express. A continuous window belt ties the individual cars together.
for j in range(5):
    x=(j-2)*15
    box(x,2,0,14.7,3.38,3.25,'silver',b=.64)
    box(x,2.34,0,14.74,1.54,3.31,'black',b=.34)
    box(x,1.09,0,14.65,.12,3.32,'rose')
    box(x,.34,0,12,.64,2.78,'steel')
    box(x,3.77,0,9,.29,2.14,'steel',b=.11)
    for k in range(-5,6):
        box(x+k*1.21,2.4,1.67,1.04,.93,.1,'mint' if k%4 else 'glass',b=.1)
        if abs(k)==4:
            box(x+k*1.21,1.96,1.74,.07,2.88,.08,'steel')
    for side in [-1,1]:
        box(x+side*7.23,1.18,1.56,.12,.43,.22,'red')
export('express')
# Loft the pressure hull, cockpit, wing roots, nacelles and vertical stabilisers.
for model in range(2):
    def hull(profiles,k):
        bands([[(x,y+h*cos(a),z+w*sin(a)) for a in [tau*i/16 for i in range(16)]] for x,y,z,h,w in profiles],k)
    paint='ceramic' if not model else 'steel'
    hull([(-14,3,0,.29,.7),(-11,3.3,0,1.1,2),(-6,3.5,0,2.1,3),(5,3.5,0,2.3,3.45),(10,3.6,0,1.65,2.6),(12,4,0,.9,1.8)],paint)

    for s in [-1,1]:
        for j in range(15):
            box(-5+j*.79,4.13,s*(3.02+j*.031),.5,.39,.2,'blue' if j%6 else 'black',b=.12)
        for j in range(4):
            box(-4+j*3,2.88,s*(3.02+j*.1),2.85,1.12,.36,'silver',b=.17)
        wing=10+model*3
        # Reverse the section order on the port wing to keep normals outward.
        sections=[(2,[(-7,3),(9,2.6),(8,4),(-4,4.6)]),(wing,[(6,2.9),(12,3),(12,3.38),(7,3.56)])]
        bands([[(x,y,s*z) for x,y in pts] for z,pts in sections[::s]],'steel')
        box(10,3.28,s*wing,3,.18,.22,'red' if s==1 else 'blue')
        for j in range(2):
            z=s*(4.8+3*j)
            x=3+j*3
            hull([(x-6,3,z,.9,.95),(x-4,3,z,1.5,1.52),(x+3,3,z,1.29,1.3),(x+5,3,z,.86,.92)],paint)
            for dx,r,k,length in [(-6,.96,'silver',.25),(-6.1,.82,'black',.1),(-6.18,.62,'blue',.08),(-6.22,.52,'black',.04),(4,1.19,'steel',2),(6,1.23,'blue',.28),(6.28,1.16,'black',.62),(6.91,.95,'blue',.04)]:
                tube((x+dx,3,z),(x+dx+length,3,z),r,k,24)
            for a in range(7): box(x-2.8+a*.69,4.34,z,.28,.26,1,'black')
            tube((x,1,z),(x,2.6,z),1.22,'black',24,.98)
            tube((x,.94,z),(x,1.09,z),1.14,'blue',24)
            tube((x-2,.2,z),(x-3,2,z),.16,'silver')
            box(x-2,.17,z,1.6,.34,.82,'black',b=.1)
        trim='rose' if model else 'mint'
        # Swept stabilisers, separate rudders and recessed navigation strips.
        for offset,k in [(0,paint),(2.4,'black')]:
            sections=[(3,[(5+offset,4),(8+offset,4),(13+offset,8+model*2),(11+offset,8+model*2)]),
                      (3.41,[(5+offset,4),(8+offset,4),(13+offset,8+model*2),(11+offset,8+model*2)])]
            bands([[(x,y,s*z) for x,y in pts] for z,pts in sections[::s]],k)
        tube((5.2,4.1,s*3.47),(11.1,8+model*2,s*3.47),.071,trim)
        for j in range(3):
            box(11+j*.48,7.24+model*1.86,s*3.44,.22,.85,.07,'black' if not model else 'ceramic',rz=-.81)
        # A long twin-boom courier and a short-bodied passenger shuttle.
        if model:
            z=s*5.2
            hull([(-17,2.94,z,.09,.18),(-12,3,z,.72,.92),(-5,3,z,1.08,1.1),(1,3,z,1.19,1.24)],'steel')
            tube((-16,3,s*5.46),(-4,3,s*6.37),.064,trim)
            tube((-12,3.72,z),(-4,4.12,z),.14,'silver')
            tube((-10,3,z),(-6,3,s*2),.48,'steel',8,1.02)
            for j in range(6):
                box(-10+j*.78,3.4,s*6.14,.36,.78,.28,'black',rz=-.43)
        else:
            hull([(-10,2.88,s*1.6,.24,.35),(-5,2.78,s*2.85,.61,.65),(5,2.92,s*3.1,.64,.78)],'bronze')
            tube((-10,2.92,s*1.94),(-5,2.89,s*3.51),.066,trim)
        # Stator vanes, heat shielding, coolant lines and stepped nozzle bells.
        for j in range(2):
            x=3+j*3; z=s*(4.8+3*j)
            for q in range(12):
                a=tau*q/12
                def radial(dx,r): return x+dx,3+r*cos(a),z+r*sin(a)
                tube(radial(-6.25,.12),radial(-6.24,.49),.046,'silver',5)
                tube(radial(3.2,1.34),radial(5.78,1.29),.123,'bronze' if q%3==0 else 'steel',6)
                tube(radial(6.42,1.18),radial(7.74,.94),.19,'steel',6)
            for dx,r,k in [(-4,1.54,'black'),(-3.7,1.55,trim),(-.8,1.46,'steel'),(2.4,1.38,'black'),(5.6,1.43,'silver'),(7.61,.99,'silver'),(7.76,.89,'black'),(7.91,.73,'blue'),(8.06,.57,'black'),(8.21,.36,'blue')]:
                tube((x+dx,3,z),(x+dx+.14,3,z),r,k,24)
            for q in range(5):
                box(x-2.85+q*1.03,3.04,z+s*(1.46-q*.021),.91,1.07,.17,paint,b=.16)
                box(x-2.85+q*1.03,3.21,z+s*(1.56-q*.021),.67,.091,.042,'black')
            tube((x-2,1.3,z),(x-1,.37,z),.108,'bronze')
            tube((x-1,.37,z),(x-2,.37,z),.11,'silver')
        for q in range(4):
            tube((-9+q*1.22,5.63+q*.14,s*.22),(-9+q*1.22,4.21+q*.19,s*(2.18+.1*q)),.074,'steel')
        # Segmented thermal protection and exposed conduits along the keel.
        for j in range(13):
            box(-6+j*1.17,1.45,s*.79,1.09,.42,1.42,'steel' if j%4 else 'black',b=.13)
        for j in range(3):
            tube((-6,1.78,s*(1.46+j*.15)),(8,1.78,s*(1.46+j*.15)),.07,'bronze' if j==1 else 'silver')
        tube((-10,4.28,s*1.73),(-4,4.51,s*2.83),.086,'black')
        tube((-9,4.38,s*1.91),(-5,4.52,s*2.68),.044,'blue')
        for j in range(5):
            box(-5+j*3,1.21,s*.96,.52,.06,.12,'white' if j!=4 else 'red')
        for j in range(9):
            box(-2+j*.64,2.8,s*6.28,.34,1.03,.22,'bronze' if j%3==0 else 'steel',rz=-.35)
        # Dark visor brow, dorsal telemetry fins and navigation beacons.
        tube((-11.4,4.2,s*1.29),(-7,5.25,s*2.08),.11,'black')
        tube((-11,4.1,s*1.44),(-6,4.66,s*2.62),.068,'blue')
        for j in range(3):
            box(2+j*1.3,5.76,s*.84,.93,.61,.09,'steel',rz=-.48,b=.12)
        for j in range(5):
            box(6+j*.68,2.95,s*(8.1+j*.31),.35,.17,.69,'bronze',rz=.06)
    hull([(-11,4.02,0,.26,1.58),(-8,4.66,0,1.11,2.32),(-5,5,0,1.1,2.48),(-3,5,0,.51,1.3)],'glass')
    tube((2,5.6,0),(2,6.48,0),.09,'silver')
    box(2,6.54,0,.22,.14,.22,'red')
    tube((-8,0,0),(-7,3,0),.17,'steel')
    box(-8,.15,0,1.4,.3,1,'black')
    export('orbiter'+str(model))
