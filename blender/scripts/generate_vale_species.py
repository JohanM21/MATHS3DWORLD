"""Six additional Sunvale species. Run in Blender after generate_monsters.py."""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from generate_monsters import portrait_eye, hit, basis, ellipsoid, loft, lin, decal, stick
from generate_monsters import (Monster, V, H, WHITE, mix, sstep, blob, egg, ball,
    cap, tube, tuft, blade, catmull, assemble, export, bpy, sin, cos, tau)

# Body radius, head centre, head radius, coat, tips and luminous markings.
species = {
    'Budbun': ((.219,.238,.256), (0,-.07,.42), .261,'ff96ab','bf365d','fff68a'),
    'Peapod': ((.256,.29,.198), (0,-.1,.35), .231,'7fb958','125455','eaff93'),
    'Emberlynx': ((.255,.56,.241), (0,-.48,.82), .278,'ed6730','421c37','ffdc55'),
    'Iceray': ((.39,.69,.19), (0,-.42,.68), .32,'36aaca','17275c','a7fff5'),
    'Solstag': ((.296,.68,.327), (0,-.57,1.52), .30,'364a83','101635','ffcd62'),
    'Vespera': ((.44,.42,.55), (0,-.14,1.49), .43,'7351a6','20183c','ff99da'),
}

def build(name, params):
    size, head, r, *colors = params
    coat, dark, light = map(H, colors)
    m = Monster(name)
    h = V(head)
    z = {'Solstag':.89,'Emberlynx':.56,'Iceray':.7,'Vespera':1.04}.get(name,.3)
    profile = {'Solstag':(.78,1.2,1.1),'Iceray':(1.45,1.25,.62),
               'Vespera':(1.1,.88,.88),'Peapod':(1.18,1,.91)}.get(name,(1,1,1))
    parts = [egg((0,0,z),size), egg(h,tuple(r*k for k in profile))]
    floating = name in ('Iceray','Vespera')
    if name == 'Solstag':
        parts.append(cap((0,-.35,.86),h,.205))
        parts.append(cap(h+V((0,-.17,-.025)),h+V((0,-.48,-.18)),.129))
    if name == 'Emberlynx':
        parts.extend([ball(h+V((s*.072,-.237,-.113)),.081) for s in (-1,1)])
    if name == 'Budbun':
        parts.append(ball((0,.24,.25),.132))
    for s in (-1,1):
        if name in ('Solstag','Emberlynx'):
            for y in (-1,1):
                hoof = name == 'Solstag'
                foot = V((s*.205,y*size[1]*.75,.084))
                joint = foot+V((0,.11 if y>0 else .03,z*.36))
                shoulder = V((s*.17,y*size[1]*.62,z))
                knee = shoulder+V((0,-.115 if y>0 else .052,-z*.32))
                parts.extend([cap(foot,joint,.054 if hoof else .068),cap(joint,knee,.075),
                              cap(knee,shoulder,.118),egg(shoulder,(.159,.21,.23)),
                              egg(foot,(.078 if hoof else .11,.12,.08))])
                if not hoof:
                    parts.extend(ball(foot+V((j*.059,-.088,-.02)),.051) for j in (-1,0,1))
        elif not floating:
            parts.extend([egg((s*.132,-.142,.074),(.094,.16,.069)),
                          cap((s*.174,-.042,.305),(s*.204,-.154,.192),.065)])
            if name == 'Budbun':
                parts.append(egg((s*.157,.106,.181),(.129,.136,.154)))
    def color(p,n):
        c = mix(dark,coat,sstep(.12,z,p.z))
        q = (p-h)/r
        if name == 'Emberlynx':
            flank = sstep(-.4,-.23,p.y)*sstep(.31,.72,p.z)
            stripe = cos(23*p.y+8*p.z+6*abs(p.x))
            c = mix(c,dark,sstep(.8-.96*flank,.93-.68*flank,stripe)*flank)
            # Distinct swept cheek marks, with a split blaze between the ears.
            u = abs(q.x)
            c = mix(c,dark,sstep(.19,.07,abs(q.z-.74*u+.23))*sstep(.22,.38,u))
            c = mix(c,dark,sstep(.14,.02,abs(u-.42*q.z))*sstep(.28,.62,q.z))
            c = mix(c,light,sstep(.13,.04,u)*sstep(.12,.67,q.z))
            c = mix(c,H('ffc757'),sstep(.05,.016,abs(p.z-.175)))
        if name == 'Peapod':
            orbit = ((abs(q.x)-.48)**2+(q.z-.085)**2)**.5
            c = mix(c,dark,sstep(.345,.273,orbit))
            c = mix(c,light,sstep(.135,.04,abs(q.x))*sstep(.05,.49,q.z))
        if name == 'Budbun':
            petal = abs(q.x)-.59+.42*q.z
            c = mix(c,H('ce467c'),sstep(.216,.04,abs(petal))*sstep(.08,.38,q.z))
            c = mix(c,H('fff1e0'),sstep(.116,.032,abs(q.x))*sstep(.28,.63,q.z))
        if name == 'Solstag':
            # A moonlit saddle with tapered gold dapples along the ribs.
            side = sstep(.15,.31,abs(p.x))*sstep(.63,.94,p.z)
            c = mix(c,H('22949a'),side*.72)
            spots = cos(39*p.y+5*p.z)+cos(42*p.z-5*p.y)
            c = mix(c,light,side*sstep(.98,1.72,spots))
            c = mix(c,dark,sstep(.245,.112,abs(q.z+.39-.86*abs(q.x))))
            c = mix(c,light,sstep(.19,.035,abs(q.x))*sstep(-.6,.35,q.z))
            c = mix(c,light,sstep(.05,.01,abs(p.z-.234)))
        if name == 'Iceray':
            crest = abs(abs(p.x)-.2-.17*sin(5*p.y))
            top = mix(dark,coat,.55+.45*cos(13*p.y+10*abs(p.x)))
            return mix(mix(top,light,sstep(.049,.016,crest)),
                       H('daf9ff'),sstep(.69,.61,p.z))
        if name == 'Vespera':
            c = mix(c,dark,.72*sstep(.97,1.1,cos(31*p.z+8*abs(p.x))+abs(p.x)))
            orbit = ((abs(q.x)-.425)**2+(q.z-.045)**2)**.5
            c = mix(c,H('e6caef'),sstep(.57,.48,orbit))
            return mix(c,dark,sstep(.40,.32,orbit))
        mask = (q.x/.78)**2+((q.z+.42)/.51)**2
        return mix(c,H('fff4db'),sstep(1.05,.86,mask)*sstep(-.2,-.55,q.y))
    body,bvh = blob(name+'Body',parts,.012,12500,color)
    m.parts.append(body)
    fur, glow = m.part(), m.part('Glow')
    def plume(base,d,length,w,a,b,bend=(0,0,0),axis=None):
        # A raised midrib, dark edge and chevron near each feather tip.
        direction = V(d).normalized()
        path = [V(base)+direction*length*t+V(bend)*t*t for t in lin(15)]
        def section(t,th):
            return (w*sin(3.14159*(.12+.88*t))**.8*cos(th),w*(1-t)*.38*sin(th))
        def pigment(t,th,p):
            u = abs(cos(th))
            c = mix(a,b,sstep(.35,.91,t))
            c = mix(c,dark,.72*sstep(.84,1,u))
            return mix(c,b,.84*max(sstep(.15,0,u),sstep(.067,.01,abs(t-.64+.15*u))))
        loft(fur,path,section,16,pigment,U=[V(axis or (-d[2],0,d[0]))]*len(path))
    ink = H('191436')
    # Eye spacing, height and aspect ratio follow each skull.
    ex,ez,rx,ry = {'Solstag':(.45,.1,.3,.232),'Emberlynx':(.445,.18,.316,.242),
                   'Vespera':(.43,.055,.30,.32),'Iceray':(.76,.065,.331,.197),
                   'Peapod':(.48,.1,.212,.242),'Budbun':(.423,.09,.233,.292)}[name]
    for s in (-1,1):
        centre = h+V((s*r*ex,0,r*ez))
        portrait_eye(m,bvh,centre+V((0,-2,0)),centre,r*rx,r*ry,V((s,0,0)))
        if name == 'Budbun':
            for j in range(4):
                plume((s*.065,-.14,.28),(s*(1-j*.26),-.55,.35-j*.34),
                      .248,.069,H('fce1c4'),coat,(0,-.086,0))
            for j in range(3):
                plume((s*.2,-.08,.36+j*.034),(s,.45,.18+j*.32),
                      .17,.043,coat,H('fff1de'))
            # One folded ear and one listening ear with a deep inner petal.
            bend = (s*(.238 if s<0 else -.067),.049,-.307 if s<0 else -.032)
            plume((s*.093,0,.55),(s*.39,0,1),.587,.121,dark,coat,bend)
            plume((s*.093,-.035,.565),(s*.39,0,1),.513,.071,WHITE,H('ffc177'),
                  tuple(k*.78 for k in bend))
        if name == 'Peapod':
            # Overlapping seed husks and curled vine feelers.
            for j in range(4):
                plume((s*(.14+j*.047),-.255+j*.107,.12),(s*.48,.18,1),
                      .39-j*.038,.13,dark,coat,(-s*.105,0,.032))
            for j in range(3):
                plume((s*.06,-.21,.19),(s*.94,-.26,.22+j*.27),
                      .31,.074,dark,coat,(0,-.095,0))
            vine = [V((s*(.19+.108*cos(t)),.05,.674+.115*sin(t)))
                    for t in [-1.57+4.8*u for u in lin(26)]]
            tube(fur,catmull([(s*.045,.05,.49),(s*.11,.05,.555),vine[0]],9)+vine[1:],
                 lambda t:.015*(1-.79*t),dark)
            plume((0,0,.54),(s*.55,0,1),.421,.118,dark,coat,(s*.129,.02,-.18+.082*s))
            for i in range(3):
                plume((s*.23,0,.31),(s,0,.8-.6*i),.26,.08,dark,light)
        if name == 'Emberlynx':
            plume((s*.21,-.48,.962),(s*.35,0,1),.29,.118,dark,coat)
            plume((s*.22,-.523,.986),(s*.35,0,1),.208,.066,coat,H('ffb55b'))
            for j in range(3):
                tuft(fur,(s*(.29-.025*j),-.35,1.066),(s*.55,0,1),
                     .225-j*.03,.027,dark,(s*.085,.094,0))
                plume((s*.115,-.54,.647-j*.048),(s*(.52-.2*j),-.45,-1),
                      .313-j*.02,.089,dark,H('ffd1a0'))
            for i in range(3):
                plume((s*.21,-.49,.768),(s,.24,.49-i*.59),.28,.083,
                      dark,coat,(0,.075,.05))
            # One forked, curling torch tail grows from the hips.
            if s==1:
                path = catmull([(0,.34,.57),(.13,.68,.56),(.363,.821,.675),
                                (.509,.744,.952),(.456,.592,1.135)],32)
                tube(fur,path,lambda t:.091-.045*t,
                     lambda t:mix(dark,coat,sstep(-.3,.52,cos(28*t))),12)
                for j in (-1,0,1):
                    plume(path[-6],(.51*j,-.21,1),.513-.106*abs(j),.105,
                          H('bb253e'),light,(-.157,-.07,0))
        if name == 'Iceray':
            for i in range(7):
                plume((s*.23,-.33+i*.115,.69),(s,.22+i*.099,.75),1.18-i*.132,
                      .196,dark,light,(0,.28,-.22),(0,1,0))
            tuft(fur,(s*.32,-.54,.671),(s*.41,-1,.21),.55,.084,
                 lambda t:mix(dark,light,t),(s*.1,.08,.23))
            for i in range(3):
                plume((s*.2,-.1+i*.12,.79),(s*.3,.4,1),.29-i*.047,.066,coat,light)
            tuft(fur,(s*.15,.35,.72),(s*.25,1,0),1.1,.09,coat,(0,0,.46))
        if name == 'Solstag':
            for j in range(5):
                plume((s*.19,-.55,1.34-j*.088),(s*.38,-.45,-1),
                      .4,.104,dark,light if j==4 else H('5da4cb'))
            for j in range(3):
                tuft(fur,(s*(.46+j*.102),-.5,1.96+j*.046),(s*.8,.15,1),
                     .53-j*.07,.039,lambda t:mix(H('a75832'),light,t),(s*.11,0,.055))
            plume((s*.21,-.5,1.62),(s,0,.55),.42,.12,coat,light)
            for i in range(3):
                tuft(glow,(s*(.22+i*.14),-.52,1.78+i*.125),(s*.5,0,1),
                     .6-i*.1,.045,light,(-s*.22,0,0))
            tube(glow,catmull([(s*.14,-.5,1.7),(s*.43,-.52,1.94),(s*.77,-.5,2.1),
                               (s*.87,-.48,2.48)],18),lambda t:.065*(1-t),light)
            for i in range(5):
                plume((s*.23,-.38,1.25-i*.09),(s*.5,.2,-1),.4,.116,coat,light)
        if name == 'Vespera':
            for j in range(5):
                plume((s*.28,.015,1.31-j*.084),(s,.05,.93-j*.34),
                      1.07-j*.082,.175,coat,H('f5b697'),(0,-.08,0))
                plume((s*.125,-.33,1.26-j*.105),(s*.75,-.24,-1),
                      .37,.102,dark,H('c38bdc'))
            plume((s*.038,-.515,1.592),(s,.1,.39),.483,.075,
                  H('ffe4b2'),coat,(s*.075,.21,.05))
            for i in range(7):
                plume((s*.32,.1,1.3-i*.07),(s,.2,1.1-i*.26),1.67-i*.105,
                      .21,dark,coat if i%2 else light,(0,.16,.18))
            plume((s*.19,0,1.72),(s*.68,0,1),.58,.15,dark,light)
            for i in range(3):
                plume((s*.07,.12,.87),(s*(.2+i*.4),.25,-1),.81,.15,coat,dark)
    if name == 'Vespera':
        tuft(fur,(0,-.476,1.51),(0,-1,-.38),.183,.074,
             lambda t:mix(H('ffbd55'),ink,t),(0,0,-.11))
    elif name == 'Iceray':
        smile = [(x,-1.2,.622+.38*x*x) for x in [-.162+.324*t for t in lin(23)]]
        tube(fur,stick(bvh,smile,lambda p:V((p.x,-.42,p.z)),.002),lambda t:.006,dark,8,(.1,.1))
        for j in range(3):
            plume((0,-.41+j*.21,.78),(0,.64,1),.42-j*.08,.082,dark,light,axis=(0,1,0))
    else:
        nose = h+V((0,0,-r*{'Solstag':.58,'Emberlynx':.29}.get(name,.18)))
        loc,n = hit(bvh,nose+V((0,-2,0)),nose)
        # Species-specific muzzles. The stag has a broad split nose, the
        # lynx a crooked snarl and the seedling a small closed smile.
        width,depth,drop = {'Budbun':(.112,.078,.156),'Emberlynx':(.176,.112,.196),
                            'Peapod':(.122,.084,.173),'Solstag':(.23,.139,.229)}[name]
        nose_part = m.part('Eye')
        nx,ny,nz = basis(n)
        ellipsoid(nose_part,loc,nx,ny,nz,r*width,r*depth,r*.086,
                  lambda x,y,z:ink if name!='Budbun' else dark)
        # Taper the nose towards the jaw.
        for p in nose_part.v:
            p += nx*((p-loc).dot(nx)*(p-loc).dot(ny)*.39/(depth*r))
        jaw = nose+V((0,0,-r*drop))
        axis = lambda p: V((p.x,h.y,p.z))
        def lips(t):
            if name=='Solstag': return .308*t,.04*t*t
            if name=='Peapod': return .225*t,.108*t*t
            if name=='Emberlynx': return .309*t,.082*abs(t)**3+.04*t+.026*cos(6*t)
            return .176*t,.048*(abs(t)*2-1)**2
        line = [jaw+V((r*x,-1,r*y)) for x,y in map(lips,[2*t-1 for t in lin(31)])]
        tube(fur,stick(bvh,line,axis,.003),lambda t:r*.018,ink,8,(.17,.17))
        if name in ('Emberlynx','Budbun'):
            tube(fur,stick(bvh,[nose.lerp(jaw,t)+V((0,-1,0)) for t in lin(8)],axis,.003),
                 lambda t:r*.014,ink)
        for s in (-1,1):
            if name=='Solstag':
                p = loc+s*nx*(r*.126)+nz*(r*.069)
                ellipsoid(fur,p,nx,ny,nz,r*.048,r*.032,r*.023,lambda x,y,z:H('0c0b22'),12,6)
            if name=='Emberlynx':
                p = stick(bvh,[line[5 if s<0 else -6]],axis,.004)[0]
                tuft(fur,p,(s*.185,-.28,-1),r*.113,r*.039,H('fff3db'))
            if name in ('Emberlynx','Peapod'):
                for j in range(3):
                    mark = h+V((s*r*(ex+.07*j),0,r*(-.31+.073*j)))
                    decal(m,bvh,mark+V((0,-2,0)),mark,
                          lambda x,y: (x*x+y*y)**.5-r*(.047-j*.008),r*.09,light,n=24,rings=3)
    if name == 'Budbun':
        for j in range(6):
            a = tau*j/6
            plume((.156,-.191,.654),(cos(a),-.19,sin(a)),.127,.048,dark,H('ffb1b8'))
        ellipsoid(glow,(.156,-.214,.654),*basis(V((0,-1,0))),.04,.04,.031,lambda x,y,z:light)
    return assemble(m,(0,head[1],max(v.z for part in m.parts for v in part.v)+.2),.22,not floating)

bpy.ops.wm.read_factory_settings(use_empty=True)
for name, params in species.items():
    export(*build(name,params))
