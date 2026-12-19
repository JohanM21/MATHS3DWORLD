"""Sigma interceptor, metres, +Y forward. One vertex-painted mesh per patrol."""
from math import sin, cos, tau
from pathlib import Path
import bpy
from mathutils import Vector as V

bpy.ops.wm.read_factory_settings(use_empty=True)
black = (.024,.03,.041)
rubber = (.005,.007,.011)
gun = (.073,.092,.115)
metal = (.21,.25,.29)
glass = (.004,.054,.093)
ion = (.015,.82,.97)
verts, faces, colors = [], [], []
rounded = []

def loft(rows, color, caps=True):
    base = len(verts)
    n = len(rows[0])
    for row in rows:
        verts.extend(row)
        colors.extend([(*color,1)]*n)
    if caps:
        faces.append(tuple(reversed(range(base,base+n))))
    for j in range(len(rows)-1):
        a = base+j*n
        for i in range(n):
            b,c = a+i,a+(i+1)%n
            faces.append((b,c,c+n,b+n))
    a = len(verts)-n
    if caps:
        faces.append(tuple(range(a,a+n)))

def shaft(a,b,r,col,n=10,end=None):
    a,b = V(a),V(b)
    axis = (b-a).normalized()
    u = axis.orthogonal().normalized()
    v = axis.cross(u)
    ring = [u*cos(i*tau/n)+v*sin(i*tau/n) for i in range(n)]
    if n >= 10:
        rounded.extend(range(len(faces)+1,len(faces)+1+n))
    loft([[p+d*w for d in ring] for p,w in [(a,r),(b,end or r)]],col)

def panel(col,*sections):
    # Chamfered cross sections along the spine, with independent sweep and taper.
    outline = [(-.68,1),(.68,1),(1,.49),(1,-.56),(.7,-1),(-.7,-1),(-1,-.56),(-1,.49)]
    loft([[(x+w*i,y,z+h*j) for i,j in outline] for y,x,z,w,h in sections],col)

panel(rubber,(-.49,0,.03,.136,.10),(.19,0,0,.218,.14),(.41,0,-.045,.12,.08))
panel(black,(-.46,0,.092,.134,.063),(-.22,0,.09,.209,.118),
      (.17,0,.062,.222,.12),(.415,0,.01,.147,.079),(.437,0,.003,.126,.06))
panel(gun,(-.4,0,.15,.059,.022),(-.23,0,.204,.081,.017),(.24,0,.15,.046,.017))
panel(black,(-.39,0,-.078,.115,.045),(.04,0,-.107,.164,.066),(.21,0,-.12,.096,.033))
for i in range(7):
    y = -.32+i*.058
    z = .173-.106*y
    shaft((-.048,y,z),(.048,y,z),.009,rubber,6)

# Vented service hatch and paired coolant lines visible from the walkway.
panel(rubber,(-.29,0,-.139,.089,.009),(.026,0,-.175,.105,.009))
for i in range(9):
    y = -.258+i*.029
    z = -.186-.114*y
    shaft((-.064,y,z),(.064,y,z),.008,gun,6)
for s in (-1,1):
    for i in range(2):
        x = s*(.112+.024*i)
        path = [(x,-.32,-.098),(x,-.205,-.155),(x,.048,-.19),(x,.142,-.122)]
        for a,b in zip(path,path[1:]):
            shaft(a,b,.01,gun if i else rubber,8)
        for y in (-.18,-.045,.025):
            z = -.183-.138*y
            shaft((x,y,z),(x,y+.013,z-.002),.014,metal,8)

# Underslung gimbal, stepped lens barrel and recessed optical coating.
shaft((-.145,.296,-.106),(.145,.296,-.106),.083,gun,16)
for y,length,r,col in [(.272,.106,.112,black),(.378,.013,.104,metal),
                       (.391,.054,.096,rubber),(.445,.008,.088,gun),
                       (.453,.004,.073,glass),(.457,.003,.046,rubber),
                       (.46,.002,.025,glass),(.462,.002,.012,ion)]:
    shaft((0,y,-.106),(0,y+length,-.106),r,col,20)

for s in (-1,1):
    panel(black,(-.445,s*.155,.02,.036,.074),(-.19,s*.212,.014,.069,.118),
          (.132,s*.207,.015,.057,.105),(.362,s*.154,-.01,.026,.057))
    for j in range(5):
        y = .008+j*.044
        x = s*(.278-.12*y)
        shaft((x,y,-.03),(x-s*.007,y-.03,.061),.012,rubber,5)
    shaft((s*.128,.394,.021),(s*.175,.334,.048),.007,ion,6)
    # Twin rear turbine stacks and swept stabilisers.
    x = s*.116
    for y,r,t,col in [(-.31,.102,.107,gun),(-.43,.107,.095,black),
                      (-.51,.091,.088,metal),(-.525,.08,.08,rubber),
                      (-.531,.059,.059,glass),(-.535,.04,.04,ion)]:
        shaft((x,y,.015),(x,y+(.12 if y>-.5 else .082),.015),r,col,16,t)
    panel(black,(-.526,s*.208,.208,.009,.052),(-.427,s*.193,.166,.016,.102),
          (-.161,s*.153,.115,.018,.025))
    # Two spars carry a ducted lift fan. Hollow shroud leaves the blades visible.
    for y in (-.208,.073):
        shaft((s*.2,y,.02),(s*.425,y-.056,.067),.046,gun,8,.029)
        shaft((s*.27,y-.02,.029),(s*.299,y-.027,.039),.049,rubber,8)
    x,y = s*.512,-.124
    profile = [(.175,-.027),(.206,-.027),(.232,.02),(.232,.102),
               (.214,.133),(.181,.133),(.171,.119),(.171,.015),(.175,-.027)]
    for i in range(28):
        def section(a):
            return [(x+cos(a)*r,y+sin(a)*r,z) for r,z in profile[:-1]]
        loft([section(tau*(i+1)/28),section(tau*i/28)],gun if i%7==0 else black,False)
    shaft((x,y,-.04),(x,y,.123),.055,gun,16,.049)
    shaft((x,y,-.046),(x,y,-.04),.033,ion,12)
    shaft((x,y,.123),(x,y,.14),.036,black,12,.022)
    for j in range(12):
        a = j*tau/12
        def blade(r,k):
            return [(x+r*cos(a+k)-w*sin(a+k),y+r*sin(a+k)+w*cos(a+k),.056+h+w*.48)
                    for w,h in [(-.021,-.004),(.021,-.004),(.021,.004),(-.021,.004)]]
        loft([blade(.043,0),blade(.174,.29)],gun)
        if j%3==0:
            shaft((x,y,.1),(x+.18*cos(a),y+.18*sin(a),.106),.009,metal,6)
            shaft((x+.196*cos(a),y+.196*sin(a),.132),
                  (x+.196*cos(a),y+.196*sin(a),.136),.009,rubber,6)
    # Folding struts, hydraulic rams, external hoses and hooked grippers.
    for f in (-1,1):
        y = .205*f
        hip = V((s*.173,y,-.062))
        knee = V((s*.309,y-.065,-.194))
        toe = V((s*.303,y+.026,-.345))
        shaft(hip,knee,.057,black,8,.039)
        shaft(knee,toe,.026,gun,8,.017)
        for p in (hip,knee):
            shaft(p-V((s*.044,0,0)),p+V((s*.044,0,0)),.043,rubber,12)
            shaft(p+V((s*.044,0,0)),p+V((s*.05,0,0)),.027,metal,6)
        a,b = hip+V((0,.037,0)),toe+V((0,.013,.036))
        shaft(a,b,.011,metal,8)
        shaft(a,a.lerp(b,.55),.021,black,8)
        hose = [hip,knee+V((0,-.048,.052)),knee+V((0,-.054,-.02)),toe]
        for a,b in zip(hose,hose[1:]):
            shaft(a,b,.009,rubber,6)
        for d in (-1,1):
            tip = toe+V((s*.012,d*.043,-.043))
            shaft(toe,tip,.019,black,6,.014)
            shaft(tip,tip+V((0,-d*.022,-.033)),.014,gun,6,.003)

mesh = bpy.data.meshes.new("Scout")
mesh.from_pydata(verts,[],faces)
for i in rounded:
    mesh.polygons[i].use_smooth = True
attr = mesh.color_attributes.new(name="Finish",type='FLOAT_COLOR',domain='POINT')
for item,col in zip(attr.data,colors):
    item.color = col
obj = bpy.data.objects.new("Scout",mesh)
bpy.context.collection.objects.link(obj)
out = Path(__file__).resolve().parents[2]/"godot/assets/models/sigma_scout.glb"
bpy.ops.export_scene.gltf(filepath=str(out),export_vertex_color='ACTIVE',export_materials='NONE')
