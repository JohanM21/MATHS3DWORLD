"""Stair sculpture. Run generate_lady_justice.py -- --firebearer in Blender.

body_male_realistic.blend contains the recentered male body and two eyes from
Blender Studio and contributors, Human Base Meshes v1.4.1 (CC0).
https://download.blender.org/demo/asset-bundles/human-base-meshes/human-base-meshes-bundle-v1.4.1.zip
"""
from math import cos, sin, exp, pi, tau
import os
import bpy
from mathutils import Vector, Matrix


def anatomy(fig, joints, centre):
    # Work in the posed skeleton frame. Muscle bellies taper to the original
    # joint widths, preserving the male mesh's elbow, wrist and finger anatomy.
    def bell(x):
        return exp(-x*x)
    def fade(v):
        t=max(0,min(1,v))
        return t*t*(3-2*t)
    # Plant both feet on the flat plinth. Blend the correction out below the knee.
    for side in ("R","L"):
        ankle=joints["shin."+side][1]
        other=joints["shin."+("L" if side=="R" else "R")][1]
        foot=[v for v in fig.data.vertices if v.co.z<.36 and
              (v.co-ankle).length_squared<(v.co-other).length_squared]
        ahead=joints["toe."+side][1]-ankle
        ahead.z=0
        ahead.normalize()
        heel=min(v.co.z for v in foot if (v.co-ankle).dot(ahead)<.025)
        toe=min(v.co.z for v in foot if (v.co-ankle).dot(ahead)>.115)
        for v in foot:
            p=v.co
            shift=heel+(toe-heel)*fade((p-ankle).dot(ahead)/.145)
            p.z-=(shift+.002)*fade((.36-p.z)/.22)
    for v in fig.data.vertices:
        p=v.co
        if not .78<p.z<1.62:
            continue
        c=centre(p.z)
        a=abs(p.x-c.x)
        side="L" if p.x>c.x else "R"
        h,e=joints["uparm."+side]
        w=joints["farm."+side][1]
        shoulder=p-h
        if shoulder.length<.15:
            p+=shoulder*(.16*bell((shoulder.length-.066)/.055)*fade((a-.09)/.085)*fade((.15-shoulder.length)/.05))
        if a>.14:
            for start,end,upper in [(h,e,True),(e,w,False)]:
                bone=end-start
                t=(p-start).dot(bone)/bone.length_squared
                offset=p-(start+t*bone)
                if 0<t<1 and offset.length<.105:
                    # The elbow bend defines the biceps side even on the lifted arm.
                    axis=bone.normalized()
                    bend=(w-e if upper else h-e)
                    front=(bend-axis*bend.dot(axis)).normalized()
                    radial=offset.normalized()
                    f=radial.dot(front)
                    lateral=radial.dot(axis.cross(front))
                    # Signed outer side keeps the muscle paths mirrored across arms.
                    outer=lateral*(-1 if side=="L" else 1)
                    if upper:
                        # Deltoid narrows to a V over the lateral humerus.
                        cap=bell((t-.18)/.21)*max(0,outer+.25)
                        seam=bell((t-.37+.14*abs(f))/.052)*max(0,outer)
                        gain=.105*bell((t-.46)/.37)+.23*cap-.095*seam
                        # Biceps narrows into its tendon. Brachialis shows below it.
                        gain+=.34*bell((t-.56)/.24)*max(0,f)**3
                        gain+=.13*bell((t-.76)/.19)*max(0,outer)**4
                        gain-=.10*bell((t-.60)/.24)*bell((f-.44+.34*(t-.5))/.18)
                        # Offset triceps heads taper into the flat elbow tendon.
                        gain+=.20*bell((t-.45-.10*outer)/.29)*max(0,-f)
                        gain-=.075*bell((t-.66)/.20)*bell((f+.44)/.16)
                    else:
                        # Brachioradialis sweeps diagonally towards the thumb.
                        # Separate its edge from the extensors and flexor mass.
                        sweep=.64-1.08*t
                        gain=.105*bell((t-.28)/.32)+.03*bell((t-.66)/.24)
                        relief=.19*bell((t-.32)/.32)*bell((f-sweep)/.34)*max(0,outer)
                        relief-=.085*bell((t-.41)/.31)*bell((f-sweep+.39)/.17)*max(0,outer)
                        relief+=.12*bell((t-.30)/.26)*max(0,-outer)**3
                        relief+=.09*bell((t-.48)/.34)*bell((f+.69-.32*t)/.21)
                        relief-=.06*bell((t-.57)/.31)*bell((f+.36-.32*t)/.14)
                        gain+=relief
                    if not upper and side=="R":
                        # Supination flattens the flexors in profile. Restore the
                        # cross section in the elbow frame, retaining surface relief.
                        # Keep a broad wrist across the palm and a softer inner taper.
                        width=.045+.012*bell((t-.29)/.26)-.011*fade((t-.38)/.54)
                        depth=.041+.013*bell((t-.32)/.27)-.015*fade((t-.40)/.56)
                        radius=((f/depth)**2+(lateral/width)**2+1e-6)**-.5
                        relief*=radius
                        # Fade across the inside elbow where both bones influence the mesh.
                        elbow_clearance=(p-e).dot((e-h).normalized())
                        hinge=fade((elbow_clearance+.015)/.052)
                        blend=fade(t/.26)*fade((1-t)/.2)*hinge
                        delta=(radius+relief-offset.length)*.58*blend
                        p+=radial*delta+offset*gain*(1-.58*blend)*fade(t/.16)*fade((1-t)/.18)*hinge
                    else:
                        p+=offset*(gain*fade((a-.14)/.07)*fade(t/.15)*fade((1-t)/.18)*fade((.105-offset.length)/.035))
                    break
        z=p.z-joints["spine"][0].z
        # Trapezius, scapular planes and paired spinal columns taper into the waist.
        back=fade((p.y-c.y-.012)/.055)*fade((.194-a)/.052)
        if back:
            trap=bell((z-.30+1.12*a)/.085)*bell(a/.115)
            lat=bell((a-.095-.24*z)/.051)*bell((z-.121)/.129)
            blade=bell((a-.104)/.059)*bell((z-.224-.27*a)/.047)
            spine=bell((a-.032)/.025)*bell((z-.055)/.17)
            p.y+=back*(.023*trap+.026*lat+.018*blade+.014*spine-.009*bell(a/.012)*bell((z-.15)/.17))
        mask=fade((.195-a)/.05)*fade((c.y-p.y-.014)/.05)
        if not mask or not -.14<z<.35:
            continue
        # Clavicular fan, paired pectorals, linea alba and oblique rib insertions.
        pec=exp(-((a-.08)/.088)**4-((z-.213-.13*a)/.066)**4)
        rectus=bell((a-.043)/.038)*sum(bell((z-b+.08*a)/.029) for b in (-.043,.025,.092))
        ribs=bell((a-.107)/.036)*sum(bell((z-b-.58*a)/.016) for b in (-.028,.013,.054))
        groove=bell(a/.009)*bell((z-.12)/.174)
        oblique=bell((a-.102-.32*z)/.031)*bell((z+.026)/.083)
        fold=bell((z-.148-.72*(a-.07)**2)/.012)*bell((a-.078)/.074)
        p.y-=mask*(.033*pec+.027*rectus+.016*ribs-.009*groove+.012*bell((z-.16)/.14)+.014*oblique-.007*fold)
    fig.data.update()
    area=fig.vertex_groups.new(name="Arm transitions")
    area.add([v.index for v in fig.data.vertices if .94<v.co.z<1.46 and abs(v.co.x)>.15],1,"REPLACE")
    smooth=fig.modifiers.new("Blend muscle insertions","SMOOTH")
    smooth.vertex_group=area.name
    smooth.iterations=4
    smooth.factor=.66
    bpy.context.view_layer.objects.active=fig
    bpy.ops.object.modifier_apply(modifier=smooth.name)
    # Soften the skinning crease locally without blurring the wrist or fingers.
    elbow=joints["farm.R"][0]
    crease=fig.vertex_groups.new(name="Raised elbow")
    for v in fig.data.vertices:
        weight=fade((.125-(v.co-elbow).length)/.066)
        if weight:
            crease.add([v.index],weight,"REPLACE")
    soften=fig.modifiers.new("Elbow transition","SMOOTH")
    soften.vertex_group=crease.name
    soften.iterations=9
    soften.factor=.62
    bpy.ops.object.modifier_apply(modifier=soften.name)


def occlusion(mesh,r):
    # Short cosine-weighted rays bake contact shadows into the stone once.
    mesh.update()
    tree=r.BVHTree.FromPolygons([v.co.copy() for v in mesh.vertices],
                                [tuple(f.vertices) for f in mesh.polygons])
    attr=mesh.color_attributes.new("AO","BYTE_COLOR","POINT")
    mesh.color_attributes.active_color=attr
    # Snapshot normals before writing colours to avoid repeated mesh cache rebuilds.
    normals=[v.normal.copy() for v in mesh.vertices]
    for v,n in zip(mesh.vertices,normals):
        u=n.orthogonal().normalized()
        b=n.cross(u)
        shade=0
        for i in range(16):
            angle=2.39996*i
            t=(i+.5)/16
            ray=n*(1-t)**.5+(u*cos(angle)+b*sin(angle))*t**.5
            dist=tree.ray_cast(v.co+n*.0006,ray,.085)[3]
            if dist is not None:
                shade+=1-dist/.085
        value=max(.17,1-shade/15)
        attr.data[v.index].color=(value,value,value,1)


def export(r):
    # Trace the skull in rest space so the hair follows the tilt of the head.
    locks = r.Geo("Curls")
    def curl(points,size):
        r.sweep(locks,[r.HD@p for p in points],
                lambda t:size*(.12+.88*sin(pi*t)**.55),sides=10,lobes=4,lobe_amp=.16,twist=.6)
    # Sweep continuous waves back from the temples over the crown.
    scalp=[]
    for j in range(49):
        t=j/48
        ring=[]
        for i in range(160):
            a=tau*i/160
            start=-.19+.57*cos(a)+.045*sin(7*a)
            phi=start+(pi*.5-start)*t
            phase=21*a+3*sin(10*t+2*a)+1.4*sin(7*a+4*t)
            radius=.102+(.005*sin(phase)+.002*sin(2*phase)+.006*cos(6*a+8*t))*(1-t)
            radius-=.032*exp(-(t/.055)**2)
            ring.append(r.HD@(Vector((0,r.HC.y,r.HC.z))+Vector((.93*sin(a)*cos(phi),
                        -1.05*cos(a)*cos(phi),sin(phi)))*radius))
        scalp.append(ring)
    locks.grid(scalp)
    # One continuous beard volume. Grooves sweep from sideburns into the chin
    # and roll underneath it instead of terminating in a row of pointed cones.
    rows=[]
    for j in range(41):
        t=j/40
        row=[]
        for i in range(128):
            a=tau*i/128
            s=sin(a)
            c=cos(a)
            wave=25*a+2.2*sin(12*t+3*a)+.7*sin(5*a)
            ridge=(.003*cos(wave)+.0015*cos(2*wave+.8)+.003*sin(7*a+11*t))*sin(pi*t)**.55
            width=.062+.009*sin(pi*t)-.022*t*t-.018*exp(-(t/.13)**2)
            depth=.045+.01*sin(pi*t)-.015*t*t
            x=(width+ridge)*s
            y=.038-.044*t-(depth+ridge)*c
            z=-.052-.086*t+.012*s*s+.013*(1-c)-.003*sin(a*9)*t
            if t>.81:
                roll=((t-.81)/.19)**2
                x*=1-.99*roll
                y+=roll*(.025-y)
                z+=.018*roll
            row.append(r.HD@(r.EYE+Vector((x,y,z))))
        rows.append(row)
    start=locks.grid(rows)
    locks.cap(start,128)
    locks.cap(start+40*128,128,reverse=True)
    for s in (-1,1):
        for k in range(3):
            curl([r.EYE+Vector((s*.045*t,-.032+.014*t-.005*sin(t*pi),-.04-.024*t*t-.004*k))
                  for t in (j/10 for j in range(11))],.006)
    locks.build()
    base = r.Geo("Plinth")
    r.lathe(base,[(0,-.196),(.313,-.196),(.313,-.16),(.27,-.14),(.24,-.1),
                  (.24,-.07),(.285,-.04),(.295,0),(0,0)],Vector(),r.U,32)
    base.build()
    trim = r.Geo("Trim")
    for z,rad in [(-.16,.313),(-.068,.252),(-.026,.295)]:
        r.torus(trim,r.U*z,r.U,rad,rad,.009,32,6)
    trim.build()
    mats = [bpy.data.materials.new(name) for name in ("BearerStone","Filigree")]
    for ob in r.PARTS:
        r.activate(ob)
        mod=ob.modifiers.new("Carving","DECIMATE")
        mod.ratio=.38 if ob==r.FIG else .19 if ob.name=="Chiton" else .55
        bpy.ops.object.modifier_apply(modifier=mod.name)
        ob.data.materials.clear()
        ob.data.materials.append(mats[int(ob.name in ("Trim","Armlet","Girdle"))])
    r.activate(r.FIG)
    for ob in r.PARTS:
        ob.select_set(True)
    bpy.ops.object.join()
    r.FIG.name="Firebearer"
    r.FIG.data.name="Firebearer"
    occlusion(r.FIG.data,r)
    transform=Matrix.Scale(1.64,4) @ Matrix.Translation((0,0,.196))
    r.FIG.data.transform(transform)
    # Export an attachment at the palm so posing changes also move the fire.
    palm=bpy.data.objects.new("Palm",None)
    bpy.context.scene.collection.objects.link(palm)
    palm.location=transform@((r.PJ["middle1.R"][0]+r.PJ["index1.R"][0])*.5+.026*r.U)
    palm.select_set(True)
    print("PALM",palm.location,r.PJ["_palm.R"])
    bpy.ops.export_scene.gltf(filepath=os.path.join(os.path.dirname(r.OUT),"firebearer.glb"),
                              use_selection=True,export_yup=True,export_vertex_color="ACTIVE")
