"""Sunvale locomotion. Bake one in-place cycle per GLB, travelling .5 m/s
in model space. Godot scales playback and forward speed together.
All control bones point down +Y so their local offsets are in Blender axes.
"""
import bpy
from math import sin, cos, pi, tau
from mathutils import Vector as V, Euler
from generate_monsters import sstep

# Hip height, half track, number of leg pairs, frames per complete stride.
LEGS = {
    'Flurrit': (.14,.105,1,16), 'Kilnuckle': (.73,.31,2,34),
    'Sabloom': (.47,.16,2,23), 'Orreryx': (.87,.245,2,46),
    'Plusling': (.14,.13,1,14), 'Peapod': (.18,.13,1,15),
    'Morello': (.18,.115,1,18), 'Minuck': (.105,.11,1,13),
    'Cactorial': (.12,.1,1,14), 'Limguin': (.10,.09,1,12),
    'Pavonode': (.34,.08,1,24), 'Pyrewing': (.82,.19,1,44),
    'Fractox': (.34,.09,2,23), 'Emberlynx': (.5,.205,2,32),
    'Solstag': (.82,.205,2,49), 'Voltusk': (.35,.25,2,24),
    'Citadillo': (.52,.59,2,32), 'Xalamander': (.18,.21,2,16),
    'Integribex': (.57,.12,2,36), 'Tessaleon': (.34,.17,2,22),
    'Zetaphinx': (.51,.25,2,34), 'Matrigon': (.96,.37,2,55),
    'Icosacorn': (.99,.19,2,58), 'Brineclaw': (.43,.84,3,18),
    'Ladybit': (.137,.22,3,12), 'Stochopus': (.28,.4,2,19),
}
# Flap about the shoulder, measured outward from the centreline.
WINGS = {'Iceray':(.36,.74,.34), 'Vespera':(.37,1.12,.32),
         'Vitrayl':(.34,1.65,.32), 'Rillisk':(.37,.84,.24),
         'Torravane':(.65,1.63,.18), 'Flurrit':(.32,.33,.23),
         'Nectara':(.23,1,.76), 'Infinitail':(.64,1.37,.14),
         'Monolith':(.62,1.6,.12), 'Bellugauss':(.5,1.13,.21),
         'Matrigon':(.74,1.79,.095), 'Pyrewing':(.34,1.12,.12),
         'Minuck':(.23,.36,.25), 'Limguin':(.22,.37,.24)}
# Rearward distance where the tail starts, and angular excursion.
TAIL = {'Matrigon':(1.25,.25), 'Fractox':(.34,.32), 'Emberlynx':(.63,.35),
        'Rillisk':(.49,.39), 'Orreryx':(.82,.27), 'Torravane':(1.18,.24),
        'Xalamander':(.51,.32), 'Icosacorn':(1.02,.18), 'Bellugauss':(.71,.32)}
HOP = {'Toadds':(.18,30), 'Budbun':(.14,26), 'Pipplet':(.13,24)}
FLOW = {'Medusol':38, 'Primamba':36, 'Escargon':28, 'Quillip':32}


def rig_motion(ob):
    name = ob.name
    legs = LEGS.get(name)
    wings, tail = WINGS.get(name), TAIL.get(name)
    if legs:
        hip, track, pairs, frames = legs
        clip = 'Walk'
    elif name in HOP:
        height, frames = HOP[name]
        clip = 'Hop'
    else:
        assert wings or name in FLOW, name
        frames = FLOW.get(name, 19 if name == 'Nectara' else 42)
        clip = 'Glide'
    controls = {'Body':(0,0,0)}
    for s in (-1,1):
        if legs:
            for j in range(pairs):
                controls[f'Foot{s}_{j}'] = (s*track,0,0)
                controls[f'Knee{s}_{j}'] = (s*track,0,hip*.5)
        if wings:
            controls[f'Wing{s}'] = (s*wings[0],0,wings[1])
    if tail:
        controls['Tail'] = (0,tail[0],0)
    if name in HOP or name in FLOW:
        controls['Base'] = (0,0,0)
    rig = bpy.data.objects.new(name+'Rig',bpy.data.armatures.new(name+'Bones'))
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for key, pivot in controls.items():
        b = rig.data.edit_bones.new(key)
        b.head, b.tail = pivot, V(pivot)+V((0,.1,0))
        if key != 'Body':
            b.parent = rig.data.edit_bones['Body']
    bpy.ops.object.mode_set(mode='OBJECT')
    ob.parent = rig
    ob.modifiers.new('Skin','ARMATURE').object = rig
    groups = {k:ob.vertex_groups.new(name=k) for k in controls}
    for v in ob.data.vertices:
        x,y,z = v.co
        s = 1 if x >= 0 else -1
        x = abs(x)
        weights = {}
        if legs and z < hip:
            # One continuous field binds fur, painted marks and claws together.
            w = sstep(hip,hip*.59,z)*sstep(.04,.5,x/track)
            if name == 'Stochopus':
                w = sstep(.18,.48,(x*x+y*y)**.5)
            if name == 'Pyrewing':
                w *= sstep(.55,.31,x)*sstep(.51,.21,y)
            if tail:
                w *= sstep(tail[0]+.08,tail[0]-.05,y)
            j = 0
            if pairs == 2:
                j = int(y > (.14 if name=='Citadillo' else .025))
                # The ape's knuckles land outside its hips.
                if name == 'Kilnuckle':
                    j = int(x < .495)
            elif pairs == 3:
                j = int(y > -.09)+int(y > .14)
            foot = sstep(.61,.26,z/hip)
            weights[f'Foot{s}_{j}'] = w*foot
            weights[f'Knee{s}_{j}'] = w*(1-foot)
        if wings:
            a = wings[0]
            w = sstep(.87*a,1.55*a,x)
            if name == 'Matrigon':
                # The outer plates stay rigid, even along the low trailing edge.
                w = sstep(.51,.91,x)*sstep(.58,.88,z)*sstep(-.78,-.31,y)
            elif name == 'Flurrit':
                w *= sstep(.54,.36,z)
            elif name == 'Vitrayl':
                # Keep the antennae and front claws separate from the wings.
                w *= sstep(.0,.11,y)
            elif name == 'Torravane':
                # Only the fins behind the shoulder flap.
                w *= sstep(-.77,-.44,y)*sstep(1.02,1.38,z)
            elif name in ('Pyrewing','Minuck','Limguin'):
                w *= sstep(.57*wings[1],.86*wings[1],z)
            if tail:
                w *= sstep(tail[0]+.1,tail[0]-.12,y)
            weights[f'Wing{s}'] = w*(1-sum(weights.values()))
        if tail:
            weights['Tail'] = sstep(tail[0],tail[0]+.3,y)*(1-sum(weights.values()))
        if name in HOP or name in FLOW:
            top = {'Medusol':.88,'Primamba':.65,'Escargon':.2,'Quillip':.64}.get(name,.21)
            weights['Base'] = sstep(top,top*.31,z)
        weights['Body'] = 1-sum(weights.values())
        for key, w in weights.items():
            if w > 1e-5:
                groups[key].add([v.index],w,'REPLACE')

    scene = bpy.context.scene
    scene.render.fps = 30
    scene.frame_start, scene.frame_end = 0, frames
    for frame in range(frames+1):
        u = frame/frames
        a = tau*u
        def pose(key, offset=(0,0,0), angles=(0,0,0)):
            bone = rig.pose.bones[key]
            bone.location = offset
            bone.rotation_quaternion = Euler(angles).to_quaternion()
            bone.keyframe_insert('location',frame=frame)
            bone.keyframe_insert('rotation_quaternion',frame=frame)

        if legs:
            stride = frames/60
            sway = (.083 if pairs==1 else .034)*sin(a)
            bob = stride*.054*(1-cos(2*a))
            pose('Body',(0,0,bob),(.024*sin(2*a),sway,.04*sin(a)))
            # The stance phase cancels world travel. During recovery the toe
            # lifts and the knee folds toward the chest (hock bends back).
            for s in (-1,1):
                for j in range(pairs):
                    t = (u + .5*(s<0) + j*(.36 if pairs==2 else .5)) % 1
                    swing = max(0,(t-.55)/.45)
                    step = stride*(t-.275-sstep(0,1,swing))
                    lift = stride*.16*sin(pi*swing)**2
                    # Counter the parent's sway at the planted paw.
                    rot = Euler((.024*sin(2*a),sway,.04*sin(a))).to_matrix().transposed()
                    foot = V((s*track,0,0))
                    pose(f'Foot{s}_{j}',rot@(foot+V((0,step,lift-bob)))-foot,rot.to_euler())
                    pose(f'Knee{s}_{j}',(0,.52*step+(.62 if j else -.62)*lift,.48*(lift-bob)))
        elif name in HOP:
            flight = sin(pi*min(1,u/.76))
            pose('Body',(0,0,height*flight),(.12*sin(a),0,0))
            pose('Base',(0,-.045*sin(a)*flight,.042*flight),(-.32*flight,0,0))
        elif name in FLOW:
            drift = .085 if name!='Escargon' else .026
            pose('Body',(drift*sin(a),0,0),(0,0,.13*cos(a)))
            pose('Base',(-1.6*drift*sin(a-.38),.031*cos(a),0),(0,0,-.24*cos(a)))
        else:
            pose('Body',(0,0,.042*sin(a)),(.042*cos(a),.035*sin(a),0))
        if wings:
            for s in (-1,1):
                flap = s*wings[2]*sin(a-.48)
                pose(f'Wing{s}',angles=(0,0,flap) if name=='Nectara' else (0,flap,0))
        if tail:
            wave = tail[1]*sin(a-.9)
            pose('Tail',angles=(wave,0,0) if name in ('Bellugauss','Rillisk') else (0,0,wave))
    scene.frame_set(0)
    return rig, clip
