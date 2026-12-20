"""Blender 5.3, metres. The entrance faces Godot +Z."""
from math import sin, cos, tau, pi
from pathlib import Path
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
verts, faces, colors = [], [], []
marble, trim, shade, recess, brass = 'f7e6dc','fff9e6','897399','251943','c57a29'
opal = '77eeff'


def band(rings, color):
    start = len(verts)
    n = len(rings[0])
    for ring in rings:
        verts.extend((x,-z,y) for x,y,z in ring)
    faces.append(tuple(range(start+n-1,start-1,-1)))
    for j in range(len(rings)-1):
        for i in range(n):
            a,b = start+i,start+(i+1)%n
            faces.append((a,b,b+n,a+n))
        start += n
    faces.append(tuple(range(start,start+n)))
    colors.extend([color]*(2+n*(len(rings)-1)))


def roundel(levels, color=marble, x=0, z=0, n=96):
    band([[(x+r*sin(tau*i/n),y,z+r*cos(tau*i/n)) for i in range(n)]
          for y,r in levels],color)


def block(y,h,w,d,r,angle,color):
    band([[(u*cos(angle)+(r+v)*sin(angle),level,(r+v)*cos(angle)-u*sin(angle))
           for u,v in [(-w,d),(w,d),(w,-d),(-w,-d)]] for level in (y,y+h)],color)


# Recessed gallery, moulded footing and a tapered ivory shaft.
roundel([(-95,116),(0,116),(6,108),(10,108)],shade)
roundel([(7,111),(11,111),(14,103),(42,103)],recess)
for i in range(72):
    block(10,33,2.4,3,104,tau*i/72,marble)
roundel([(40,106),(44,112),(48,112),(52,104),(80,99),(480,48),(531,45)])
for y,r in [(8,113),(44,113),(56,106),(68,104),(82,102),(503,49),(525,50)]:
    roundel([(y-3,r-4),(y,r),(y+4,r)],trim)
    roundel([(y-1,r+.1),(y+1,r+.1)],brass)
for y,r in [(232,80),(388,60)]:
    for i in range(6):
        for j in (-1,0,1):
            block(y,11,1.1,1.4,r-1,tau*i/6+j*.059,recess)
for i in range(48):
    block(507,15,1.4,1.6,45.8,tau*i/48,shade)

# Tapered ribs and recessed lancets follow the changing radius of the shaft.
def panel(a, levels, color):
    band([[(u*cos(a)+(r+v)*sin(a),y,(r+v)*cos(a)-u*sin(a))
           for u,v in [(-w,1),(w,1),(w,-1),(-w,-1)]] for y,r,w in levels],color)

for i in range(16):
    a = tau*(i+.5)/16
    panel(a,[(81,100,6),(137,92,3),(442,53,1.4),(479,48,.2)],trim)
    panel(a,[(88,100,2),(140,92,1),(371,62,.15)],brass)
    panel(a,[(97,101,.15),(124,97,3),(159,93,.15)],recess)
    panel(a,[(108,101,.1),(124,99,1.6),(145,96,.1)],opal)
    for y,r in [(173,87),(315,69),(450,52)]:
        panel(a,[(y,r,1.5),(y+12,r-1.5,1.5),(y+18,r-2.2,.1)],recess)
for y,r in [(166,89),(310,71),(445,54),(492,49)]:
    roundel([(y-3,r-2),(y,r+1),(y+3,r)],brass)
    roundel([(y+3,r),(y+6,r)],shade)

# Pedimented bronze portal.
block(-3,44,20,6,109,0,trim)
block(-2,39,13,1,115,0,recess)
for s in (-1,1):
    block(0,34,5.6,1,116,s*.051,brass)
    block(0,42,2,2,116,s*.143,marble)
for w,y,z,c in [(24,40,118,trim),(18,42,119,shade)]:
    band([[(-w,y,t),(w,y,t),(0,y+w*.65,t)] for t in (108,z)],c)
for y in (4,31):
    block(y,1,12,1,118,0,recess)
panel(0,[(6,119,.1),(19,119,6),(30,119,.1)],recess)
panel(0,[(10,120,.1),(19,120,3),(26,120,.1)],opal)

# Three independent pylons flare into the sand, then curve in towards the crown.
for a in (-pi/2,pi/2,pi):
    def pier(y,r,w,d):
        return [(u*cos(a)+(r+v)*sin(a),y,(r+v)*cos(a)-u*sin(a))
                for u,v in [(-w,d),(w,d),(w,-d),(-w,-d)]]
    band([pier(*p) for p in [(-105,178,38,43),(0,178,38,43),(47,171,28,32),
          (130,167,20,20),(826,132,14,15),(900,128,14,16),(955,112,17,20)]],marble)
    for y,r,w in [(48,171,33),(123,167,23),(820,132,18),(875,130,18)]:
        band([pier(y-5,r,w-2,w),pier(y,r,w+2,w+2),pier(y+6,r,w+2,w+2)],brass)
        band([pier(y+6,r,w,w),pier(y+15,r,w,w)],recess)
    for side in (-1,1):
        def face_strip(levels,c):
            band([[(u*cos(a)+(r+v)*sin(a),y,(r+v)*cos(a)-u*sin(a))
                   for u,v in [(s-w,d),(s+w,d),(s+w,-d),(s-w,-d)]]
                  for y,r,t,w,d in levels for s in [side*t]],c)
        face_strip([(138,167,20,1,2),(228,162,20,1,14),(740,136,15,1,10),(815,133,14,1,1)],shade)
        face_strip([(165,165,21,1,.1),(236,162,21,1,6),(725,137,16,1,4),(798,133,15,1,.1)],brass)
        face_strip([(420,152,20,1,.1),(502,148,19,1,5),(583,144,18,1,.1)],opal)

# Hanging columns leave a narrow gap above the shaft.
for i in range(7):
    a = tau*i/7
    x,z = 53*sin(a),53*cos(a)
    roundel([(560+(i%3)*16,2),(750,11),(872,16),(933,18)],marble,x,z,32)
    roundel([(542+(i%3)*16,.1),(565+(i%3)*16,4),(578+(i%3)*16,2)],opal,x,z,8)
    for y,r in [(644,6),(752,12),(836,16)]:
        roundel([(y-3,r),(y,r+2),(y+5,r+2)],brass,x,z,16)
    for y,r in [(862,21),(880,23),(906,24),(925,28)]:
        roundel([(y-6,15),(y,r),(y+6,r),(y+9,17)],shade,x,z,32)
        roundel([(y,r+.5),(y+3,r+.5)],trim,x,z,32)
roundel([(531,15),(912,24)],shade)
roundel([(918,84),(935,114),(950,150),(971,168),(993,171)],marble)
for y,r in [(932,118),(952,159),(970,176),(988,181)]:
    roundel([(y-4,r-8),(y,r),(y+4,r)],trim)

# The seal floats in the open space between the three supports.
for y,r,w in [(535,95,2),(539,112,1),(548,115,1),(922,199,2),(928,208,1)]:
    for i in range(96):
        a = tau*i/96
        block(y,w,r*.033,1,r,a,brass if w==2 else opal)
        if r==112:
            block(y,7 if i%4==0 else 3,.9,1,r,a,brass)
        if r==199 and i%4==0:
            x,z = r*sin(a),r*cos(a)
            drop = 60 if i%12==0 else 27
            roundel([(y-drop,1),(y,1)],brass,x,z,5)
            roundel([(y-drop-22,.1),(y-drop,5),(y-drop+9,.1)],opal,x,z,5)
for i in range(12):
    a = tau*(i+.5)/12
    panel(a,[(506,105,.1),(541,105,7),(570,105,.1)],brass)
    panel(a,[(523,107,.1),(541,107,4),(559,107,.1)],opal)

mesh = bpy.data.meshes.new('Watchtower')
mesh.from_pydata(verts,[],faces)
mesh.update()
paint = mesh.color_attributes.new(name='Paint', type='BYTE_COLOR', domain='CORNER')
for poly,c in zip(mesh.polygons,colors):
    rgba = [v/255 for v in bytes.fromhex(c)]+[.2 if c==opal else 1.]
    for i in poly.loop_indices:
        paint.data[i].color_srgb = rgba
bpy.context.collection.objects.link(bpy.data.objects.new('Watchtower',mesh))
out = Path(__file__).resolve().parents[2]/'godot/assets/models/vale/watchtower.glb'
bpy.ops.export_scene.gltf(filepath=str(out), export_vertex_color='ACTIVE', export_materials='NONE')
