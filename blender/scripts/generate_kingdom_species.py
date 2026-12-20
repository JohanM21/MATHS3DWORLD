"""Sixteen more Sunvale kingdom creatures in a Pokemon / Pal style: chunky rounded silhouettes,
individual painted eyes, sculpted markings and a maths motif on each.

  blender --background --python blender/scripts/generate_kingdom_species.py [-- --only minuck,toadds]

  Realm (branch)            weak (pawn)              medium (knight)          legendary (queen)
  Sunvale (arithmetic)      Minuck    "-" duckling
  Saffron (number theory)   Cactorial "!" cactus     Primamba prime cobra     Zetaphinx "zeta" sphinx
  Cloudcrown (analysis)     Limguin   arrow penguin  Integribex integral ibex
  Emberfall (algebra)       Xalamander "x" newt                               Matrigon matrix dragon
  Jade Delta (probability)  Toadds    dice frog      Stochopus coin octopus   Bellugauss bell-curve sky whale
  Roseweald (discrete)      Ladybit   0/1 ladybug    Pavonode graph peacock
  Prism Hollow (geometry)   Escargon  crystal snail  Tessaleon hex chameleon  Icosacorn platonic unicorn

Same conventions and exports as generate_monsters.py: metres, Z-up, facing -Y, materials
MonsterFur / MonsterEye / MonsterGlow, vertex colour 'Col' (albedo x baked AO), empty 'CardAnchor'.
"""
import sys, random, bmesh
from bisect import bisect_right
from math import atan2, exp, sqrt, sin, cos, pi, tau, radians
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import generate_monsters as gm
from generate_monsters import (Monster, V, H, WHITE, mix, sstep, clamp, lin, blob, egg, ball, cap,
    catmull, bezier, arclen, loft, tube, tuft, blade, ellipsoid, basis, onto, hit, portrait_eye,
    decal, box_sdf, assemble, export, bpy, Euler, BVHTree, ARGV)

UP, FRONT, BACK, RIGHT = V((0,0,1)), V((0,-1,0)), V((0,1,0)), V((1,0,0))
SIDES = (1,-1)
PHI = (1+sqrt(5))/2


# ---------------------------------------------------------------- eye looks (see gm.EYE_STYLES)
# Aperture, gaze direction, iris and pupil dimensions are independent.
gm.EYE_STYLES.update({
    'Minuck':    (-.14,.86,.75,-.19,.52,.73,.38,.54,'fffbee','212348','409cee',.12),
    'Cactorial': (-.08,.72,.92,-.06,.78,.85,.39,.45,'fbef99','074645','74e692',.11),
    'Limguin':   (.18,.28,.86,-.12,.52,.86,.27,.54,'eefaff','121328','4283da',.27),
    'Xalamander':(.32,.44,.72,-.09,.92,.89,.16,.66,'3d182e','ff4d17','ffdf54',.18),
    'Toadds':    (0,.87,.79,0,.98,.91,.76,.19,'234146','ab5c13','ffdf54',.14),
    'Ladybit':   (.15,.9,.82,0,.98,.96,.53,.58,'181334','181045','6959ef',.16),
    'Escargon':  (-.14,.33,.79,-.08,.59,.79,.28,.56,'f9eeff','342249','b461ed',.18),
    'Tessaleon': (0,.97,.97,0,.77,.77,.27,.27,'142c46','1cc6a5','ffdf57',.19),
    'Bellugauss':(-.14,.38,.5,-.05,.78,.7,.42,.48,'102045','42338a','74dfff',.14),
    'Stochopus': (-.17,.37,.73,-.05,.84,.83,.57,.17,'f6ced8','bc4b20','ffe85c',.22),
    'Primamba':  (.49,.34,.75,-.14,.83,.92,.15,.89,'251632','cd143f','ff9837',.18),
    'Integribex':(.23,.39,.66,-.05,.72,.95,.5,.13,'e4faff','1a4f86','9fe8ff',.23),
    'Pavonode':  (.44,.59,.65,-.16,.5,.84,.26,.45,'fff3d3','500f68','ff5eb4',.24),
    'Zetaphinx': (.22,.48,.58,-.06,.54,.88,.21,.56,'113566','0aafa9','c4fff3',.28),
    'Matrigon':  (.48,.43,.98,-.12,.74,1,.15,.92,'58142b','ff4320','fff172',.29),
    'Icosacorn': (.12,.51,.65,-.09,.68,.85,.29,.45,'29184e','8056ef','d0ffff',.19),
})
gm.EYE_FLICK.update({'Pavonode','Zetaphinx','Icosacorn'})
gm.EYE_SLIT.update({'Primamba','Matrigon','Xalamander','Zetaphinx'})
gm.EYE_SHINE.update({'Minuck','Ladybit','Pavonode'})


# ---------------------------------------------------------------- small helpers
def mir(p, s):
    return V((s*p[0], p[1], p[2]))

def pitch(deg):
    return Euler((radians(deg),0,0)).to_quaternion()

def interp(ts, vals, t):
    i = min(max(bisect_right(ts, t)-1, 0), len(ts)-2)
    k = clamp((t-ts[i])/max(ts[i+1]-ts[i], 1e-9))
    return vals[i]+(vals[i+1]-vals[i])*k

def densify(pts, n, smooth=True):
    if smooth: return catmull(pts, n)
    pts = [V(p) for p in pts]; ts, _ = arclen(pts)
    return [interp(ts, pts, t) for t in lin(n)]

def circle(c, axis, r, n=32):
    axis = V(axis).normalized(); u = axis.orthogonal().normalized(); w = axis.cross(u)
    return [V(c)+(u*cos(tau*k/n)+w*sin(tau*k/n))*r for k in range(n+1)]

def skin(bvh, centre, d, reach=3.):
    """Outermost skin point seen from `reach` away along d, looking back at centre."""
    d, c = V(d).normalized(), V(centre)
    h = bvh.ray_cast(c+d*reach, -d, reach*2)
    assert h[0], f"skin ray missed: {tuple(c)} {tuple(d)}"
    return h[0], h[1]

def ring(bvh, centre, axis, gap, n=36, reach=1.):
    """Closed loop hugging the skin round centre, in the plane normal to axis."""
    axis = V(axis).normalized(); u = axis.orthogonal().normalized(); w = axis.cross(u)
    pts = []
    for k in range(n+1):
        d = u*cos(tau*k/n)+w*sin(tau*k/n)
        pts.append(skin(bvh, centre, d, reach)[0]+d*gap)
    return pts

def bvh_of(*parts):
    v, f = [], []
    for p in parts:
        o = len(v); v += p.v; f += [tuple(i+o for i in face) for face in p.f]
    return BVHTree.FromPolygons(v, f)

def crown(m, y, margin):
    """Card anchor just above the creature's highest point."""
    return (0, y, max(v.z for p in m.parts for v in p.v)+margin)


# ---------------------------------------------------------------- face features
def eyes(m, bvh, at, rx, ry, aim=(0,-1,0), up=UP):
    for s in SIDES:
        c, d = mir(at, s), mir(aim, s).normalized()
        portrait_eye(m, bvh, c+d*2, c, rx, ry, V((s,0,0)), up)

def stroke(m, bvh, pts, aim, r, colour, mat='Fur', lift=.0012, n=8, taper=(.12,.12), smooth=True):
    """Tube through pts after dropping them onto the skin, looking along -aim."""
    d = -V(aim).normalized(); out = []
    for q in densify(pts, max(12, 6*len(pts)), smooth):
        h = bvh.ray_cast(V(q)-d*4, d, 8)   # from far outside: marks may be drawn in front of the skin
        out.append(h[0]+h[1]*lift if h[0] else V(q))
    tube(m.part(mat, ao=.3 if mat == 'Fur' else 0.), out, r if callable(r) else (lambda t: r), colour, n, taper)
    return out

def dot(m, bvh, at, aim, r, colour, mat='Glow', lift=.0015, up=UP, aspect=1.):
    at, d = V(at), V(aim).normalized()
    return decal(m, bvh, at+d*2, at, lambda x,y: sqrt(x*x+(y/aspect)**2)-r, r*1.5*max(1, aspect),
                 H(colour) if isinstance(colour, str) else colour, mat, lift, up, n=28, rings=3)

def hexcell(u, v, size):
    """Pointy-top hex tiling: (cell id, 0 at the centre .. 1 on the edge)."""
    q, r = (sqrt(3)/3*u-v/3)/size, (2/3*v)/size
    x, z = q, r; y = -x-z
    rx, ry, rz = round(x), round(y), round(z)
    dx, dy, dz = abs(rx-x), abs(ry-y), abs(rz-z)
    if dx > dy and dx > dz: rx = -ry-rz
    elif dy > dz: ry = -rx-rz
    else: rz = -rx-ry
    du, dv = u-size*sqrt(3)*(rx+rz/2), v-size*1.5*rz
    d = max(abs(du), abs(du*.5+dv*sqrt(3)/2), abs(du*.5-dv*sqrt(3)/2))
    return (rx, rz), d/(size*sqrt(3)/2)


# ---------------------------------------------------------------- crystals and wings
SOLIDS = {
    'tetra': [(1,1,1),(1,-1,-1),(-1,1,-1),(-1,-1,1)],
    'cube': [(x,y,z) for x in (-1,1) for y in (-1,1) for z in (-1,1)],
    'octa': [(1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1)],
    'icosa': [p for a in (-1,1) for b in (-1,1) for p in ((0,a,b*PHI),(a,b*PHI,0),(b*PHI,0,a))],
}
SOLIDS['dodeca'] = SOLIDS['cube']+[p for a in (-1,1) for b in (-1,1)
                                   for p in ((0,a/PHI,b*PHI),(a/PHI,b*PHI,0),(b*PHI,0,a/PHI))]

def solid(m, kind, c, r, rot, fill, wire, wire_r=.007):
    """Glossy faceted Platonic solid (convex hull, one colour per face) with glowing edges."""
    c = V(c); pts = [rot@V(p).normalized()*r+c for p in SOLIDS[kind]]
    edge = min((a-b).length for i,a in enumerate(pts) for b in pts[i+1:])*1.02
    bm = bmesh.new()
    for p in pts: bm.verts.new(p)
    bmesh.ops.convex_hull(bm, input=list(bm.verts))
    part = m.part('Eye', smooth=False, ao=.15)
    for f in bm.faces:
        vs = [v.co.copy() for v in f.verts]
        n = (vs[1]-vs[0]).cross(vs[2]-vs[0]).normalized()
        if n.dot(sum(vs, V((0,0,0)))/len(vs)-c) < 0: n = -n
        col = fill(n)
        part.f.append(tuple(part.add(v, col) for v in vs))
    bm.free()
    g = m.part('Glow', ao=0.)
    for i,a in enumerate(pts):
        for b in pts[i+1:]:
            if (a-b).length < edge:
                tube(g, [a.lerp(b,t) for t in lin(4)], lambda t: wire_r, wire, 6)

def matrix_wings(m):
    """Nine detached enamel keys per wing. Only the diagonal is lit.
    Sweep the grid up and away from the ribs so it also reads in profile."""
    obsidian, copper, aqua, mint = map(H, ('201644','ff9346','0dddbf','adfff4'))
    plates = m.part(smooth=False)
    fire = m.part('Glow',ao=0)
    for s in SIDES:
        def point(u,v):
            return V((s*(.83+.483*u+.14*v),.25+.13*u-.054*v,
                      1.15+.19*u+.465*v+.057*u*u))
        def rim(pts,r,c,lit=False):
            tube(fire if lit else plates,pts,lambda t:r,c,8)
        # Forked brackets extend beyond the outer corners.
        for u,du in ((-.61,.5),(2.64,-.5)):
            pts = [point(u+du,-.52),point(u,-.52),point(u,2.52),point(u+du,2.52)]
            rim(pts,.048,obsidian)
            rim([p+FRONT*.042 for p in pts],.018,copper,True)
        for i in range(3):
            for j in range(3):
                lit = i==j
                # Clipped corners, deep bevel, contrasting inset and a central gem.
                edge = [(-.44,-.31),(-.31,-.44),(.31,-.44),(.44,-.31),
                        (.44,.31),(.31,.44),(-.31,.44),(-.44,.31)]
                ink = aqua if lit else H(['b43155','ef4441','ff862f'][j])
                rows = []
                for size,depth,dye in ((.8,-.064,ink),(1,0,obsidian),(.88,.044,copper),
                                       (.77,.045,obsidian),(.65,.049,ink),(.24,.102,mint if lit else ink)):
                    row = [plates.add(point(i+x*size,j+y*size)+FRONT*depth,dye) for x,y in edge]
                    if rows:
                        old = rows[-1]
                        for k in range(8):
                            plates.f.append((old[k-1],old[k],row[k],row[k-1]))
                    rows.append(row)
                plates.f.extend([tuple(reversed(rows[0])),tuple(rows[-1])])
                if lit:
                    solid(m,'octa',point(i,j)+FRONT*.127,.109,Euler((0,0,0)).to_matrix(),
                          lambda n:mix(aqua,mint,.5+.48*n.z),mint,.006)
        for i in range(3):
            # Spilled sparks follow the outer edge.
            solid(m,'cube',point(3.04,i),.072+.019*i,Euler((.4,.7,s*.36)).to_matrix(),
                  lambda n:mix(obsidian,aqua,.5+.5*n.z),aqua,.006)


# ================================================================ Minuck (pawn, arithmetic)
def minuck():
    m = Monster('Minuck')
    lemon, gold, cream, bill, cyan = H('ffe46e'), H('f0b232'), H('fff8d6'), H('ff9c3a'), H('1aa6f0')
    hc = V((0,-.05,.5))
    def col(p, n):
        c = mix(lemon, gold, .5*sstep(-.1,.9,n.y)+.25*sstep(.62,.72,p.z))      # warmer back and crown
        c = mix(c, cream, sstep(1.1,.85,(p.x/.17)**2+((p.z-.22)/.15)**2)*sstep(-.05,-.16,p.y))  # belly
        # A swept cap and pale cheek bib follow the bill.
        x = abs(p.x)
        c = mix(c,cream,sstep(.49,.46,p.z-.14*x)*sstep(-.09,-.19,p.y))
        capline = .597+.041*sin(x*21)-.09*sstep(-.08,.15,p.y)
        c = mix(c,H('dc692f'),sstep(-.012,.012,p.z-capline))
        return mix(c, bill, sstep(.075,.055,p.z))                                  # webbed feet
    elems = [egg((0,.04,.25),(.25,.27,.21)), ball(hc,.2), egg((0,-.07,.37),(.17,.15,.1))]
    for s in SIDES: elems.append(egg((s*.11,-.1,.04),(.075,.11,.035)))
    body, bvh = blob('MinuckBlob', elems, .006, 14000, col)
    m.parts.append(body)
    eyes(m, bvh, (.085,-.05,.535), .05, .062, aim=(.25,-1,0))
    for s in SIDES:
        stroke(m,bvh,[(s*x,-1,z) for x,z in ((.036,.488),(.102,.466),(.171,.49))],
               FRONT,.007,H('d66b37'))
        for j in range(3):
            tuft(m.part(),(s*.101+j*.012,-.135,.038),((j-1)*.39,-1,-.11),
                 .115-.028*abs(j-1),.027,bill)
    fur = m.part()
    # Two-part bill, the upper one lighter on top.
    ellipsoid(fur, (0,-.24,.455), RIGHT, BACK, UP, .1, .09, .034, lambda x,y,z: mix(bill, H('ffc46a'), .5+.5*z))
    ellipsoid(fur, (0,-.22,.428), RIGHT, BACK, UP, .078, .075, .024, lambda x,y,z: H('e27a2c'))
    for s in SIDES:
        ellipsoid(fur,(s*.033,-.296,.48),RIGHT,BACK,UP,.008,.013,.004,
                  lambda x,y,z:H('984935'),12,6)
    # Glowing minus sign on the brow.
    decal(m, bvh, (0,-1,.64), (0,0,.64), lambda x,y: box_sdf(x,y,.034,.0001)-.0095, .06, cyan, 'Glow', .0015)
    for x in (-.045,0,.045):   # cowlick
        tuft(fur, (x,-.04,.68), (x*4,-.35,1), .085, .026, lemon, bend=(0,-.06,-.02))
    for dx,ln in ((0,.11),(-.05,.08),(.05,.08)):   # perky tail
        tuft(fur, (dx,.27,.3), (dx*3,1,.9), ln, .04, gold, bend=(0,0,.03))
    for s in SIDES:   # stubby wings
        blade(fur, (s*.235,.03,.34), (s*.35,.25,-1), .19, .085, .026, lambda t: mix(lemon,gold,t), (0,1,0),
              bend=(s*.03,0,0))
    return m, crown(m,-.05,.15), .16, True


# ================================================================ Cactorial (pawn, number theory)
def cactorial():
    m = Monster('Cactorial')
    green, deep, lime, pink, gold, spine = H('66bb5c'), H('2c7444'), H('dcf2a4'), H('ff77a3'), H('ffd34a'), H('fff4c8')
    def col(p, n):
        rib = .5+.5*cos(12*atan2(p.y, p.x))
        c = mix(deep, green, .3+.7*rib**.5)                                        # ribbed barrel
        c = mix(c, lime, sstep(1.1,.85,(p.x/.17)**2+((p.z-.37)/.17)**2)*sstep(-.08,-.16,p.y))  # face
        c = mix(c,deep,sstep(.098,.153,abs(p.x))*sstep(.3,.17,p.z))
        return mix(c, deep, sstep(.07,.04,p.z))
    elems = [egg((0,0,.34),(.25,.23,.31))]
    for s in SIDES:
        elems += [egg((s*.1,-.06,.045),(.075,.09,.045)),
                  cap((s*.2,0,.33),(s*.32,0,.37),.055), cap((s*.32,0,.37),(s*.335,0,.49),.05)]
    body, bvh = blob('CactorialBlob', elems, .006, 14000, col)
    m.parts.append(body)
    eyes(m, bvh, (.078,0,.44), .046, .056, aim=(.2,-1,0))
    # A puckered whistle and a row of seed freckles.
    dot(m,bvh,(0,0,.345),FRONT,.016,'482846','Fur',aspect=1.27)
    for s in SIDES:
        for i in range(3):
            dot(m,bvh,(s*(.083+.023*i),0,.365+.012*i),FRONT,.008,'e97755','Fur',aspect=.76)
    # Glowing "!" on the tummy (factorial).
    stroke(m, bvh, [(0,-1,.272),(0,-1,.212)], FRONT, lambda t: .0105*(1-.45*t), gold, 'Glow', taper=(.15,.12))
    dot(m, bvh, (0,0,.186), FRONT, .0105, gold)
    # Spines on the ridges, keeping the face clear.
    sp = m.part(ao=.4)
    for k in range(12):
        a = tau*k/12
        for z in (.14,.26,.38,.5,.6):
            if sin(a) < -.55 and .2 < z < .56: continue
            p, n = skin(bvh, (0,0,z), (cos(a),sin(a),0), 1.)
            tuft(sp, p-n*.004, n+V((0,0,.3)), .045, .009, spine, n=6)
    fur = m.part()
    top = skin(bvh, (0,0,.3), UP)[0]
    for k in range(6):   # crown flower
        a = tau*k/6+.3; d = V((cos(a), sin(a), .55))
        blade(fur, top+d*.01, d, .145, .07, .014, lambda t: mix(pink, H('ffc2d6'), t), V((-sin(a),cos(a),0)),
              bend=(0,0,-.02))
    ellipsoid(m.part('Glow', ao=0.), top+V((0,0,.014)), RIGHT, BACK, UP, .042, .042, .024, lambda x,y,z: gold)
    return m, crown(m,0,.15), .16, True


# ================================================================ Limguin (pawn, analysis)
def limguin():
    m = Monster('Limguin')
    down, dusk, navy, white, beak, red, cyan = (H('bcc6e6'), H('8d97c4'), H('2b3566'), H('fdfcff'),
                                                H('ffb347'), H('ee4b5f'), H('a4f5ff'))
    hc = V((0,-.02,.55))
    def col(p, n):
        q = p-hc
        c = mix(down, dusk, .5*sstep(0,.9,n.y))
        c = mix(c, navy, sstep(-.09,-.05,q.z))                                     # navy cap
        lobes = min(sqrt((q.x-.055)**2+(q.z-.015)**2), sqrt((q.x+.055)**2+(q.z-.015)**2))-.088
        chin = (sqrt((q.x/.125)**2+((q.z+.045)/.085)**2)-1)*.1
        c = mix(c, white, sstep(.008,-.008,min(lobes, chin))*sstep(-.06,-.12,q.y))   # heart face
        c = mix(c, white, sstep(1.1,.85,(p.x/.17)**2+((p.z-.26)/.17)**2)*sstep(-.06,-.16,p.y))
        return mix(c, beak, sstep(.065,.045,p.z))
    elems = [egg((0,0,.3),(.25,.24,.28)), ball(hc,.19)]
    for s in SIDES: elems.append(egg((s*.09,-.09,.035),(.07,.095,.035)))
    body, bvh = blob('LimguinBlob', elems, .006, 14000, col)
    m.parts.append(body)
    eyes(m, bvh, (.072,-.02,.565), .046, .056, aim=(.15,-1,0))
    fur, g = m.part(), m.part('Glow', ao=0.)
    tuft(fur,(0,-.179,.509),(0,-1,.12),.109,.035,beak,bend=(0,0,-.038))
    tuft(fur,(0,-.19,.496),(0,-1,-.12),.073,.022,H('b95339'))
    for s in SIDES:
        blade(fur, (s*.225,0,.4), (s*.5,.1,-1), .21, .075, .028, lambda t: mix(navy, dusk, t*.7), (0,1,0),
              bend=(s*.04,0,0))
        tuft(fur, (s*.16,-.06,.47), (s,-.3,-.5), .06, .028, down)
    for x in (-.03,.03,0):
        tuft(fur, (x,0,.73), (x*5,.3,1), .07, .022, navy, bend=(0,-.04,-.02))
    # Striped knitted scarf with a hanging end.
    stripes = lambda t: mix(red, white, sstep(.42,.58,abs((t*12)%1-.5)*2))
    tube(fur, ring(bvh, (0,-.01,.43), UP, .012, 156), lambda t: .033, stripes, 12)
    blade(fur, (.13,-.16,.42), (.35,-.45,-1), .18, .06, .02, lambda t: mix(red, white, sstep(.4,.6,abs((t*3)%1-.5)*2)),
          (1,-.3,0))
    # Glowing arrow crest: x -> a, read left to right from the front.
    tube(fur, catmull([(0,0,.72),(0,-.01,.79),(0,-.02,.84)], 10), lambda t: .01, navy)
    A = V((0,-.02,.86)); T = A+V((.09,0,0))
    tube(g, [A+V((-.085+.175*t,0,0)) for t in lin(16)], lambda t: .013, cyan, 10, (.1,0))
    for dz in (.035,-.035):
        tube(g, [T.lerp(A+V((.05,0,dz)),t) for t in lin(10)], lambda t: .012, cyan, 10, (0,.1))
    return m, crown(m,-.02,.15), .16, True


# ================================================================ Xalamander (pawn, algebra)
def xalamander():
    m = Monster('Xalamander')
    plum, dusk, muzzle, lava, ember, gold = H('46283f'), H('2b1a31'), H('6f3f62'), H('ff7b3a'), H('ff4f6d'), H('ffc35a')
    hc = V((0,-.3,.26))
    def col(p, n):
        c = mix(plum, dusk, .6*sstep(.1,.85,n.z))
        c = mix(c, lava, sstep(-.1,-.5,n.z)*sstep(.24,.12,p.z))                   # molten belly
        q = p-hc
        # Black volcanic eye mask with a lava stripe above the brows.
        ridge = q.z-.36*abs(q.x)
        c = mix(c,H('ef5141'),sstep(.033,.008,abs(ridge-.067))*sstep(-.14,-.28,p.y))
        return mix(c, muzzle, sstep(1.1,.8,(q.x/.16)**2+((q.z+.035)/.09)**2)*sstep(-.06,-.12,q.y))
    elems = [egg(hc,(.2,.16,.14)), egg((0,-.14,.22),(.15,.11,.11)), egg((0,.03,.2),(.14,.24,.12)), ball((0,.24,.19),.11)]
    for s in SIDES:
        elems += [cap((s*.12,-.12,.17),(s*.21,-.15,.055),.045), egg((s*.225,-.18,.025),(.055,.065,.025)),
                  cap((s*.11,.24,.16),(s*.2,.28,.055),.045), egg((s*.215,.31,.025),(.055,.065,.025))]
    body, bvh = blob('XalamanderBlob', elems, .006, 15000, col)
    m.parts.append(body)
    eyes(m, bvh, (.1,-.3,.31), .05, .055, aim=(.35,-1,.15))
    stroke(m, bvh, [(x*.1,-1,.225+.022*x*x) for x in [2*t-1 for t in lin(9)]], FRONT, .0055, H('2a1022'))
    for s in SIDES:
        dot(m,bvh,(s*.041,-.3,.267),FRONT,.008,'291933','Fur',aspect=.62)
        tuft(m.part(),(s*.073,-.447,.24),(s*.25,0,-1),.027,.009,H('ffedcb'))
    # Glowing frilly gills (lava fronds).
    g = m.part('Glow', ao=0.)
    for s in SIDES:
        for d, ln in (((s,.45,.8),.15),((s,.6,.25),.17),((s,.55,-.3),.13)):
            d = V(d).normalized()
            blade(g, (s*.15,-.24,.33), d, ln, .045, .012, lambda t: mix(ember, gold, t), d.cross(BACK), bend=(0,.02,0))
    # Finned tail curling to one side.
    path = catmull([(0,.28,.2),(0,.48,.17),(.05,.68,.12),(.15,.84,.1),(.27,.92,.13)], 30)
    def tcol(t, th, p):
        c = mix(dusk, plum, .5-.5*cos(th))
        return mix(mix(c, lava, sstep(-.4,-.8,cos(th))), gold, sstep(.85,.95,t))
    loft(m.part(), path, lambda t,th: ((.095*(1-t)**.7+.01)*cos(th), (.075*(1-t)**.8+.008)*sin(th)), 20, tcol)
    # Italic x on the back, read upright from the front: ")(".
    c0 = V((0,.02,.4))
    for s in SIDES:
        stroke(m, bvh, [c0+V((s*x, y, 0)) for x,y in ((-.05,.055),(-.013,.03),(0,0),(-.013,-.03),(-.05,-.055))],
               UP, .0105, gold, 'Glow')
    for s in SIDES:   # lava freckles
        for y, z, r in ((-.05,.24,.018),(.1,.27,.022),(.2,.22,.015),(-.13,.27,.014)):
            dot(m, bvh, (0,y,z), (s,0,.5), r, lava)
    return m, crown(m,-.3,.16), .16, True


# ================================================================ Toadds (pawn, probability)
def toadds():
    m = Monster('Toadds')
    jade, deep, pale, die, pip = H('4cc795'), H('23876b'), H('dcf8e3'), H('fbfff4'), H('1c2a48')
    def col(p, n):
        c = mix(jade, deep, .65*sstep(.15,.9,n.z)*sstep(-.15,.1,p.y))
        c = mix(c, pale, sstep(-.1,-.55,n.y)*sstep(.31,.24,p.z)*sstep(.25,.17,abs(p.x)))   # throat
        c = mix(c,H('165b5f'),sstep(.032,.01,abs(p.z-.391-.34*abs(p.x)))*sstep(.035,.117,abs(p.x)))
        c = mix(c,H('c6eb63'),sstep(.061,.026,abs(p.x))*sstep(.41,.5,p.z))
        return mix(c, pale, sstep(-.4,-.8,n.z))
    elems = [egg((0,.06,.24),(.3,.27,.22)), egg((0,-.1,.34),(.27,.2,.16))]
    for s in SIDES:
        elems += [ball((s*.13,-.15,.47),.085),
                  cap((s*.17,-.18,.2),(s*.2,-.27,.045),.045), egg((s*.21,-.31,.025),(.06,.055,.025)),
                  egg((s*.25,.14,.13),(.12,.18,.1)), egg((s*.27,-.06,.025),(.065,.13,.025))]
    body, bvh = blob('ToaddsBlob', elems, .006, 15000, col)
    m.parts.append(body)
    eyes(m, bvh, (.13,-.15,.485), .052, .058, aim=(.25,-1,.25))
    decal(m, bvh, (0,-1,.296), (0,0,.296), lambda x,y: sqrt((x/.022)**2+((y+.006)/.017)**2)-1, .04,
          H('ff8fa8'), lift=.002)
    stroke(m, bvh, [(x*.15,-1,.305+.03*x*x) for x in [2*t-1 for t in lin(9)]], FRONT, .006, H('1d3b2c'))
    for s in SIDES:
        dot(m,bvh,(s*.046,-.1,.37),FRONT,.009,'153343','Fur',aspect=.59)
        stroke(m,bvh,[(s*x,0,z) for x,z in ((.051,.367),(.143,.366),(.206,.4))],
               FRONT,.009,H('b9ef89'))
    # Die face on the back (five) and three-pips on each flank.
    loc, X, Y, Z = decal(m, bvh, (0,.08,.9), (0,.08,.2), lambda x,y: box_sdf(x,y,.075,.075)-.03, .16, die,
                         'Fur', .0015, up=BACK)
    for x,y in ((0,0),(-.058,-.058),(.058,-.058),(-.058,.058),(.058,.058)):
        dot(m, bvh, loc+X*x+Y*y, Z, .019, pip, 'Fur', .0026, up=BACK)
    for s in SIDES:
        for y,z in ((-.04,.31),(.06,.25),(.16,.19)):
            dot(m, bvh, (0,y,z), (s,0,.2), .02, die)
    return m, crown(m,0,.16), .16, True


# ================================================================ Ladybit (pawn, discrete)
def ladybit():
    m = Monster('Ladybit')
    red, hi, ink, navy, cream, bead = H('e8363f'), H('ff7464'), H('1b1730'), H('2a2346'), H('ffe8d2'), H('ffe46b')
    hc, sc = V((0,-.22,.28)), V((0,.1,.3))
    def col(p, n):
        q = p-hc
        shell = sstep(-.12,-.07,p.y)*sstep(.13,.19,p.z)
        c = mix(navy, red, shell)
        c = mix(c, hi, shell*.45*sstep(.55,.95,n.z))
        c = mix(c, ink, shell*sstep(.011,.005,abs(p.x))*sstep(-.06,-.02,p.y))   # wing-case seam
        return mix(c, cream, sstep(1.05,.85,(q.x/.12)**2+((q.z+.015)/.105)**2)*sstep(-.07,-.12,q.y))
    elems = [egg(sc,(.27,.27,.23)), egg((0,.06,.15),(.21,.24,.1)), ball(hc,.165)]
    for s in SIDES:
        for a,b in (((.1,-.12,.13),(.2,-.19,.03)),((.16,.05,.13),(.27,.05,.03)),((.14,.22,.13),(.24,.3,.03))):
            elems += [cap(mir(a,s),mir(b,s),.026), ball(mir(b,s)+V((0,0,-.005)),.035)]
    body, bvh = blob('LadybitBlob', elems, .006, 15000, col)
    m.parts.append(body)
    eyes(m, bvh, (.065,-.22,.3), .05, .062, aim=(.2,-1,0))
    stroke(m,bvh,[(-.037,0,.236),(-.012,0,.227),(.017,0,.228),(.032,0,.241)],
           FRONT,.0045,H('4e2046'))
    for s in SIDES:
        for i in range(2):
            dot(m,bvh,(s*(.084+.019*i),-.22,.226+i*.005),FRONT,.008,'ff8674','Fur')
    # Binary spots: "1" bars and "0" rings over the wing cases.
    def spot(d, kind):
        d = V(d).normalized(); up = BACK if d.z > .9 else UP
        if kind == '1':
            decal(m, bvh, sc+d*2, sc+d*.05, lambda x,y: box_sdf(x,y,.011,.036)-.011, .07, ink, up=up)
        else:
            decal(m, bvh, sc+d*2, sc+d*.05, lambda x,y: sqrt((x/.038)**2+(y/.05)**2)-1, .07, ink, up=up)
            decal(m, bvh, sc+d*2, sc+d*.05, lambda x,y: sqrt((x/.017)**2+(y/.028)**2)-1, .05, red, lift=.0024, up=up)
    for d, kind in (((-.7,.15,.75),'1'),((-.55,.65,.6),'0'),((.7,.15,.75),'0'),((.55,.65,.6),'1'),
                    ((0,.95,.3),'1'),((-.9,-.25,.35),'0'),((.9,-.25,.35),'1')):
        spot(d, kind)
    fur, g = m.part(), m.part('Glow', ao=0.)
    for s in SIDES:   # antennae with glowing beads
        path = catmull([(s*.05,-.23,.43),(s*.09,-.26,.53),(s*.15,-.27,.6)], 14)
        tube(fur, path, lambda t: .011*(1-.4*t), ink)
        ellipsoid(g, path[-1], RIGHT, BACK, UP, .028, .028, .028, lambda x,y,z: bead)
    return m, crown(m,-.05,.16), .16, True


# ================================================================ Escargon (pawn, geometry)
def escargon():
    m = Monster('Escargon')
    lav, deep, sole, face, teal, violet, gold = (H('cbbdf3'), H('9c89da'), H('ffe6f2'), H('efe8ff'),
                                                 H('5fd3e6'), H('7a5ad6'), H('ffe08a'))
    hc = V((0,-.33,.34))
    def col(p, n):
        c = mix(lav, deep, .45*sstep(.2,.9,n.z)*sstep(-.2,0,p.y))
        c = mix(c, sole, sstep(.035,.015,p.z))
        q = p-hc
        return mix(c, face, sstep(1.1,.8,(q.x/.11)**2+((q.z+.03)/.09)**2)*sstep(-.05,-.1,q.y))
    elems = [egg((0,-.03,.085),(.15,.36,.085)), egg((0,.3,.06),(.09,.14,.05)),
             cap((0,-.2,.12),(0,-.3,.28),.11), ball(hc,.14)]
    body, bvh = blob('EscargonBlob', elems, .006, 13000, col)
    m.parts.append(body)
    eyes(m, bvh, (.058,-.33,.365), .044, .054, aim=(.15,-1,0))
    stroke(m,bvh,[(-.03,0,.291),(0,0,.298),(.03,0,.291)],FRONT,.004,H('483c7f'))
    for i in range(3):
        dot(m,bvh,(0,-.33,.398+i*.021),FRONT,.006+.002*i,teal)
    fur, g = m.part(), m.part('Glow', ao=0.)
    for s in SIDES:   # feelers with glowing tips
        path = catmull([(s*.045,-.35,.46),(s*.075,-.38,.56),(s*.11,-.4,.63)], 14)
        tube(fur, path, lambda t: .013*(1-.35*t), lav)
        ellipsoid(g, path[-1], RIGHT, BACK, UP, .027, .027, .027, lambda x,y,z: teal)
    # Faceted logarithmic-spiral shell (8-sided, flat shaded) with a golden seam on its rim.
    c0, k = V((0,.1,.43)), .19
    P, U, R = [], [], []
    for f in [3.4*pi*u for u in lin(110)]:
        e, u = exp(-k*f), V((0, sin(f), -cos(f)))
        P.append(c0+u*.27*e+V((.05*(1-e),0,0))); U.append(u); R.append(.155*e)
    ts, _ = arclen(P)
    def scol(t, th, p):
        pearl = sstep(.54,.92,cos(th*3+t*32))
        base = mix(teal, violet, sstep(0,.7,t))*(.82+.18*cos(th*2+t*9))
        return mix(base,H('f4d2ff'),.75*pearl)
    loft(m.part(smooth=False), P, lambda t,th: (interp(ts,R,t)*cos(th), interp(ts,R,t)*sin(th)), 8, scol, U=U)
    # Seat each pearl on the local cross-section of the spiral.
    for i in range(12,82,8):
        for s in SIDES:
            rad = .019-.00012*i
            ellipsoid(fur,P[i]+RIGHT*(s*R[i]),RIGHT,BACK,UP,rad,rad,rad,
                      lambda x,y,z:gold if i%16==4 else H('b0fff6'),10,6)
    tube(g, [p+u*r*1.02 for p,u,r in zip(P,U,R)], lambda t: .0065*(1-.6*t), gold, 6)
    return m, crown(m,-.1,.16), .16, True


# ================================================================ Primamba (knight, number theory)
def primamba():
    m = Monster('Primamba')
    sand, band, cream, teal, rim, red = H('e0a648'), H('7c4a1d'), H('f8e4b6'), H('3fe3d2'), H('a4652a'), H('ff4f6d')
    hc, H0 = V((0,-.23,.9)), V((0,-.14,.86))
    def hcol(p, n):
        c = mix(sand, band, .45*sstep(.3,.9,n.z)*sstep(-.02,.06,(p-hc).y))
        arch = p.z-.963+.28*abs(p.x)
        c = mix(c,band,sstep(.038,.013,abs(arch)))
        return mix(c, cream, sstep(-.2,-.6,n.z))
    helems = [egg(hc,(.12,.14,.095)), egg(hc+V((0,-.1,-.015)),(.09,.085,.068)), ball(hc+V((0,.08,-.03)),.08)]
    for s in SIDES: helems.append(ball(hc+V((s*.05,-.05,.07)),.05))
    head, hb = blob('PrimambaHead', helems, .005, 9000, hcol)
    # One coil on the sand rising into the neck: tail tip outside, neck at the front.
    coil = []
    for u in lin(120):
        a, r = -pi/2-tau*1.1*(1-u), .2+.22*(1-u)
        coil.append(V((r*cos(a), r*sin(a), .075+.03*u)))
    C = coil[-1]
    neck = bezier(C, C+V((.16,0,.02)), H0+V((0,.12,-.38)), H0, 40)
    path = coil[:-1]+neck
    ts, L = arclen(path)
    tn = ts[len(coil)-1]
    rad = lambda t: .012+.073*sstep(0,.45,t)-.01*sstep(tn,1,t)
    dorsal = [UP]*(len(coil)-1)+[UP.lerp(BACK, sstep(0,.6,i/(len(neck)-1))) for i in range(len(neck))]
    def bcol(t, th, p):
        stripe = sstep(.55,.8,cos(tau*t*L/.17))
        c = mix(sand, band, stripe*sstep(-.3,.2,cos(th)))
        c = mix(c, rim, .3*sstep(.5,1,cos(th))*(1-stripe))
        return mix(c, cream, sstep(-.25,-.6,cos(th)))
    body = m.part()
    pts, T, Us = loft(body, path, lambda t,th: (rad(t)*cos(th), rad(t)*sin(th)), 20, bcol, U=dorsal)
    m.parts.append(head)
    # Hood spreading sideways round the upper neck: cream front, banded back, dark rim.
    i0, i1 = len(coil)-1+int(len(neck)*.42), len(path)-3
    hp = [pts[i]+Us[i]*.02 for i in range(i0, i1)]
    def hsec(t, th):
        return ((.265*sin(pi*min(t,1)**.8)**.7+.015)*cos(th), .028*sin(th))
    def hcolr(t, th, p):
        c = mix(mix(sand, band, sstep(.6,.85,cos(tau*t*4))), cream, sstep(.1,-.3,sin(th)))
        return mix(c, band, sstep(.78,.95,abs(cos(th))))
    hood = m.part()
    loft(hood, hp, hsec, 20, hcolr, U=[RIGHT]*len(hp))
    # Prime rows on the hood front: 7, 5, 3, 2 glowing scales.
    hv = bvh_of(hood, body)
    for t, count in ((.42,7),(.58,5),(.73,3),(.86,2)):
        q = hp[int(t*(len(hp)-1))]
        for j in range(count):
            dot(m, hv, (((j-(count-1)/2)*.036), q.y, q.z), FRONT, .011, teal)
    eyes(m, hb, (.055,-.28,.93), .036, .028, aim=(.5,-1,.25))
    fur = m.part()
    for s in SIDES:
        dot(m,hb,(s*.028,-.33,.9),FRONT,.007,'562334','Fur',aspect=1.5)
        tuft(fur, (s*.046,-.404,.87), (0,-.25,-1), .068, .013, H('fffaf0'))
    tube(fur, [(0,-.41,.865),(0,-.45,.855),(0,-.49,.85)], lambda t: .006, red, 8)
    for s in SIDES:
        tube(fur, [V((0,-.49,.85)).lerp(V((s*.018,-.53,.855)),t) for t in lin(5)], lambda t: .005, red, 8, (0,.4))
    stroke(m, hb, [(x*.06,-1,.862+.015*x*x) for x in [2*t-1 for t in lin(9)]], FRONT, .004, band)
    return m, crown(m,-.2,.17), .2, True


# ================================================================ Integribex (knight, analysis)
def integribex():
    m = Monster('Integribex')
    snow, slate, dusk, hoof, ivory, gold, ice, pink = (H('eef2f8'), H('8591ae'), H('5a6380'), H('2d3350'),
                                                       H('fff1cf'), H('d6a54a'), H('8fe9ff'), H('f2b8c6'))
    hc = V((0,-.36,1.0))
    def col(p, n):
        c = mix(snow, slate, sstep(.25,.75,n.z)*sstep(.62,.7,p.z)*sstep(-.3,-.15,p.y))   # saddle
        bridge = abs(p.x)-.064-.032*sin(17*p.z)
        c = mix(c,slate,sstep(.047,.012,abs(bridge))*sstep(-.29,-.46,p.y))
        c = mix(c, dusk, sstep(.36,.26,p.z))                                            # stockings
        return mix(c, hoof, sstep(.085,.06,p.z))
    elems = [egg((0,.05,.64),(.19,.36,.19)), ball((0,-.2,.66),.19), ball((0,.3,.66),.18),
             cap((0,-.26,.74),(0,-.33,.92),.12), ball(hc,.145), egg((0,-.49,.95),(.08,.085,.075))]
    for s in SIDES:
        for y, hind in ((-.2,False),(.32,True)):
            hip, knee = V((s*.11,y,.56)), V((s*.12,y+(.04 if hind else -.02),.33))
            ankle, foot = V((s*.12,y,.13)), V((s*.12,y-.015,.045))
            elems += [cap(hip,knee,.075 if hind else .068), cap(knee,ankle,.048), cap(ankle,foot,.044),
                      egg(foot,(.055,.065,.045))]
        elems.append(egg((s*.11,.3,.55),(.09,.14,.16)))
    body, bvh = blob('IntegribexBlob', elems, .008, 18000, col)
    m.parts.append(body)
    eyes(m, bvh, (.07,-.36,1.01), .04, .04, aim=(.45,-1,.05))
    loc, n = skin(bvh, (0,-.49,.975), FRONT)
    ellipsoid(m.part('Eye', ao=.4), loc-n*.006, *basis(n), .026, .017, .016, lambda x,y,z: H('2b2f4a'))
    stroke(m, bvh, [(x*.035,-1,.925+.01*x*x) for x in [2*t-1 for t in lin(7)]], FRONT, .004, H('4a4f6e'))
    # Glowing integral sign on the brow.
    S = [(.028,.055),(.012,.062),(.003,.045),(0,0),(-.003,-.045),(-.012,-.062),(-.028,-.055)]
    stroke(m, bvh, [(x*.75,-1,1.085+y*.75) for x,y in S], FRONT, .0065, ice, 'Glow')
    fur, horns, g = m.part(), m.part(), m.part('Glow', ao=0.)
    for s in SIDES:
        # Ringed horns sweeping back and curling: lower bound glows at the base, upper at the tip.
        B = V((s*.06,-.37,1.12))
        offs = [(0,0,0),(.02,.02,.1),(.07,.08,.22),(.13,.17,.31),(.19,.28,.34),(.23,.37,.3),(.24,.42,.22),(.22,.42,.15)]
        hp = catmull([B+V((s*a,b,c)) for a,b,c in offs], 40)
        hr = lambda t: (.042*(1-t)**.75+.007)*(1+.1*sstep(.6,1,cos(tau*t*9)))
        _, HT, _ = loft(horns, hp, lambda t,th: (hr(t)*cos(th), hr(t)*sin(th)), 12,
                        lambda t,th,p: mix(ivory, gold, sstep(.2,1,t)))
        tube(g, circle(hp[4], HT[4], hr(.1)+.006, 24), lambda t: .006, ice, 6)
        ellipsoid(g, hp[-1], RIGHT, BACK, UP, .016, .016, .016, lambda x,y,z: ice)
        blade(fur, (s*.12,-.33,1.07), (s,.35,.1), .11, .045, .018, lambda t: mix(snow, pink, sstep(.2,.6,t)*.6), (0,0,1))
    tuft(fur, (0,-.52,.885), (0,-.25,-1), .14, .034, snow, bend=(0,.03,0))   # beard
    tuft(fur, (0,.46,.73), (0,.6,1), .1, .035, slate)
    for x in (-.04,0,.04):
        tuft(fur, (x,-.36,.64), (x*3,-.4,-1), .12, .035, snow)
    return m, crown(m,-.25,.15), .22, True


# ================================================================ Stochopus (knight, probability)
def stochopus():
    m = Monster('Stochopus')
    coral, deep, under, gold, rim, glow = H('e2618a'), H('9a2f63'), H('ffc6cb'), H('ffd35a'), H('c0891d'), H('fff0a0')
    rng = random.Random(11)
    spots = [V((rng.uniform(-1,1), rng.uniform(-1,1), rng.uniform(-.2,1))).normalized() for _ in range(40)]
    mc = V((0,.1,.75))
    def col(p, n):
        d = (p-mc).normalized()
        sp = max(sstep(.975,.99,d.dot(s)) for s in spots)*max(sstep(.6,.66,p.z), sstep(-.4,-.2,n.y))
        c = mix(coral, deep, sp*sstep(.3,.5,p.z))                                 # random speckles
        c = mix(c,H('973065'),sstep(.062,.019,abs(p.z-.498+.037*cos(19*p.x))))
        return mix(c, under, sstep(-.3,-.7,n.z)*sstep(.42,.3,p.z))
    elems = [egg(mc,(.31,.31,.35),pitch(-15)), egg((0,-.03,.44),(.3,.27,.22)), egg((0,0,.29),(.29,.29,.11))]
    body, bvh = blob('StochopusBlob', elems, .008, 15000, col)
    m.parts.append(body)
    for s in SIDES:
        stroke(m,bvh,[(s*x,0,z) for x,z in ((.043,.927),(.12,.816),(.177,.777))],
               FRONT,.014,H('fa9f82'))
    eyes(m, bvh, (.11,-.03,.53), .076, .066, aim=(.25,-1,.05))
    stroke(m, bvh, [(x*.04,-1,.43+.012*x*x+.006*x) for x in [2*t-1 for t in lin(7)]], FRONT, .005, deep)
    for s in SIDES:
        for i in range(3):
            dot(m,bvh,(s*(.12+i*.041),0,.439+i*.014),FRONT,.011-i*.001,gold,'Fur')
    tent, coins, g = m.part(), m.part(ao=.3), m.part('Glow', ao=0.)
    rr = lambda t: .068*(1-t)**.8+.01
    tcol = lambda t,th,p: mix(coral, under, sstep(-.2,-.7,cos(th)))
    for k in range(8):
        a = -pi/2+tau*(k+.5)/8
        r, w = V((cos(a), sin(a), 0)), V((-sin(a), cos(a), 0))
        c, Lk = rng.choice(SIDES), rng.uniform(.88,1.1)
        if k == 1:   # the raised one (right side) flips a coin
            ctrl = [r*.2+UP*.34, r*.42+UP*.42, r*.55+UP*.66+w*.03, r*.6+UP*.86, r*.56+UP*.96-w*.04, r*.51+UP*.94]
        else:        # the others random-walk over the ground and curl at the tip
            ctrl = [r*.17+UP*.3, r*.34*Lk+UP*.09, r*.55*Lk+w*c*.05+UP*.045, r*.72*Lk+w*c*.12+UP*.05,
                    r*.78*Lk+w*c*.22+UP*.1, r*.7*Lk+w*c*.27+UP*.16, r*.63*Lk+w*c*.22+UP*.15]
        path = catmull(ctrl, 36)
        pts, T, Us = loft(tent, path, lambda t,th: (rr(t)*cos(th), rr(t)*sin(th)), 14, tcol)
        ts, _ = arclen(pts)
        for i in range(8, len(pts)-4, 4):   # gold coin suckers along the side
            t = ts[i]; W = T[i].cross(Us[i])
            D = (Us[i]*.35-W*c*.94).normalized()
            X, Y, _ = basis(D)
            ellipsoid(coins, pts[i]+D*rr(t)*.92, X, Y, D, rr(t)*.55, rr(t)*.55, rr(t)*.16,
                      lambda x,y,z: mix(gold, rim, sstep(.62,.85,sqrt(x*x+y*y))), 14, 6)
    r0 = V((cos(-pi/8), sin(-pi/8), 0))
    cc, N = r0*.58+UP*1.13, V((.25,-1,.3)).normalized()
    X, Y, _ = basis(N)
    ellipsoid(m.part(), cc, X, Y, N, .085, .085, .013, lambda x,y,z: mix(gold, H('ffe9a0'), .5+.5*z))
    tube(g, circle(cc, N, .087), lambda t: .007, glow, 8)
    tube(g, circle(cc-N*.014, N, .045), lambda t: .004, glow, 6)
    return m, crown(m,0,.15), .22, True


# ================================================================ Pavonode (knight, discrete)
def pavonode():
    m = Monster('Pavonode')
    rose, plum, ivory, pink, gold, teal, navy, leg, edge = (H('c0457a'), H('5a2a88'), H('f8eedc'), H('eaa2bb'),
                                                            H('ffd06b'), H('5ff0d8'), H('1d2a5a'), H('d8c3b6'), H('ffd8f2'))
    hc = V((0,-.17,1.04))
    def col(p, n):
        c = mix(rose, plum, sstep(.62,.8,p.z))
        c = mix(c, pink, .5*sstep(.6,.9,abs(n.x))*sstep(.65,.5,p.z))
        q = p-hc
        c = mix(c, ivory, sstep(1.1,.8,((abs(q.x)-.05)/.045)**2+((q.z-.005)/.04)**2)*sstep(-.03,-.07,q.y))
        return mix(c, leg, sstep(.36,.3,p.z))
    elems = [egg((0,.04,.52),(.17,.26,.2)), ball((0,-.1,.58),.15), cap((0,-.12,.66),(0,-.15,.95),.075), ball(hc,.12)]
    for s in SIDES:
        elems += [cap((s*.07,.06,.4),(s*.08,.08,.2),.034), cap((s*.08,.08,.2),(s*.08,.02,.03),.026),
                  egg((s*.08,-.02,.012),(.03,.06,.012))]
    body, bvh = blob('PavonodeBlob', elems, .007, 16000, col)
    m.parts.append(body)
    eyes(m, bvh, (.048,-.17,1.055), .039, .04, aim=(.21,-1,0))
    fur, g = m.part(), m.part('Glow', ao=0.)
    tuft(fur, (0,-.275,1.02), (0,-1,-.25), .065, .025, gold)
    for x in (-1,0,1):   # crest of node beads
        stalk = catmull([(x*.015,-.16,1.14),(x*.04,-.17,1.22),(x*.06,-.16,1.29)], 10)
        tube(fur, stalk, lambda t: .005, plum, 6)
        ellipsoid(g, stalk[-1], RIGHT, BACK, UP, .02, .02, .02, lambda x,y,z: teal)
    for s in SIDES:
        blade(fur, (s*.15,-.04,.62), (s*.25,1,-.35), .32, .11, .03, lambda t: mix(ivory, pink, t), (0,0,1))
        for dx in (-.4,0,.4):
            tuft(fur, (s*.08,-.02,.015), (dx,-1,0), .06, .012, leg)
    # Raised train: two rings of feathers whose eyespots are graph nodes joined by glowing edges.
    O = V((0,.22,.56)); rings = []
    for count, L, w, dy in ((13,.98,.09,0.),(9,.64,.08,-.03)):
        nodes = []
        for j in range(count):
            phi = radians(-78+156*j/(count-1))
            d = V((sin(phi), .32, cos(phi))).normalized()
            o = O+V((0,dy,0)); tip = o+d*L
            tube(fur, [o.lerp(tip,t) for t in lin(10)], lambda t: .006, ivory, 6)
            blade(fur, o+d*.1, d, L-.1, w, .01, lambda t: mix(ivory, pink, sstep(.2,1,t)), d.cross(BACK), 10)
            Yd = V((d.x, 0, d.z)).normalized(); Xd = Yd.cross(FRONT)
            e = tip+V((0,-.02,0))
            ellipsoid(fur, e, Xd, Yd, FRONT, .07, .085, .012, lambda x,y,z: gold, 16, 6)
            ellipsoid(g, e+V((0,-.008,0)), Xd, Yd, FRONT, .05, .062, .01, lambda x,y,z: teal, 16, 6)
            ellipsoid(fur, e+V((0,-.015,0)), Xd, Yd, FRONT, .022, .028, .008, lambda x,y,z: navy, 12, 6)
            nodes.append(e+V((0,-.022,0)))
        rings.append(nodes)
    link = lambda a, b: tube(g, [a.lerp(b,t) for t in lin(8)], lambda t: .006, edge, 6)
    for nodes in rings:
        for a, b in zip(nodes, nodes[1:]): link(a, b)
    outer, inner = rings
    for i, a in enumerate(inner):
        j = round(i*(len(outer)-1)/(len(inner)-1))
        link(a, outer[j])
        if j+1 < len(outer) and i % 2 == 0: link(a, outer[j+1])
    return m, crown(m,0,.15), .2, True


# ================================================================ Tessaleon (knight, geometry)
def tessaleon():
    m = Monster('Tessaleon')
    pal = [H(c) for c in ('35b3a6','64d6b4','6a5bd0','9a86ee','ffd166','f59a6b')]
    edge, belly, gem = H('1b2c48'), H('fff1d2'), H('ffe27a')
    def tile(p):
        cell, e = hexcell(p.y, atan2(p.x, p.z-.42)*.22, .058)
        h = ((cell[0]*92837111) ^ (cell[1]*689287499)) % 1024/1023
        g = clamp(sstep(-.5,.75,p.y)+(h-.5)*.18)*(len(pal)-1)
        i = min(int(g), len(pal)-2)
        return mix(mix(pal[i], pal[i+1], g-i), edge, sstep(.8,.93,e))
    def col(p, n):
        # Keep the tessellation on the back and tail. A band surrounds
        # each turret eye and leaves clear space for the mouth.
        orbit = ((abs(p.x)-.108)**2+(p.z-.55)**2)**.5
        face = mix(pal[0],pal[1],sstep(.65,.39,p.z))
        face = mix(face,edge,sstep(.092,.066,orbit))
        face = mix(face,gem,sstep(.063,.048,orbit))
        c = mix(face,tile(p),sstep(-.32,-.17,p.y))
        return mix(c, belly, sstep(-.35,-.7,n.z)*sstep(.45,.3,p.z))
    hc = V((0,-.36,.5))
    elems = [egg((0,.05,.42),(.14,.32,.22)), egg(hc,(.14,.16,.135)), egg((0,-.26,.64),(.075,.13,.1),pitch(25)),
             egg((0,-.44,.43),(.11,.1,.07)), egg((0,-.2,.47),(.12,.1,.13))]
    for s in SIDES:
        elems.append(ball((s*.1,-.39,.55),.062))   # turret eyes
        for y, r in ((-.17,.04),(.27,.044)):
            f = 1 if y < 0 else -1
            hip, elbow, hand = V((s*.1,y,.36)), V((s*.2,y-.04*f,.22)), V((s*.17,y-.07*f,.045))
            elems += [cap(hip,elbow,r), cap(elbow,hand,r*.85), egg(hand+V((0,0,-.02)),(.05,.062,.025))]
    body, bvh = blob('TessaleonBlob', elems, .007, 17000, col)
    m.parts.append(body)
    eyes(m, bvh, (.1,-.39,.55), .038, .04, aim=(.5,-1,.15))
    stroke(m, bvh, [(x*.09,-1,.44+.02*x*x) for x in [2*t-1 for t in lin(9)]], FRONT, .0045, edge)
    hexsdf = lambda x,y: max(abs(x), abs(.5*x+.866*y), abs(.5*x-.866*y))-.02
    for s in SIDES:
        decal(m, bvh, (s,-.26,.66), (0,-.26,.66), hexsdf, .04, gem, 'Glow', .0015)
    # Tail curling into a spiral under itself.
    base = catmull([(0,.3,.44),(0,.5,.4),(0,.66,.3),(0,.74,.18)], 20)
    C = V((0,.64,.18))
    spiral = [C+V((0, .1*(1-.82*u)*cos(-u*1.55*tau), .1*(1-.82*u)*sin(-u*1.55*tau))) for u in lin(36)[1:]]
    loft(m.part(), base+spiral, lambda t,th: ((.055*(1-t)**.7+.01)*cos(th), (.055*(1-t)**.7+.01)*sin(th)), 14,
         lambda t,th,p: tile(p))
    return m, crown(m,-.2,.16), .2, True


# ================================================================ Zetaphinx (queen, number theory)
def zetaphinx():
    m = Monster('Zetaphinx')
    sand, tan, cream, lapis, gold, teal, nose = (H('f1c47e'), H('c98b46'), H('fae9c6'), H('1f4f9a'),
                                                 H('ffcf5a'), H('3ff0de'), H('8a4048'))
    hc = V((0,-.42,1.2))
    def col(p, n):
        c = mix(sand, tan, .55*sstep(.4,.95,n.z)*sstep(-.3,0,p.y)*sstep(.5,.65,p.z))
        c = mix(c, cream, sstep(-.35,-.7,n.y)*sstep(1.0,.9,p.z)*sstep(.3,.4,p.z))   # chest
        c = mix(c, cream, sstep(.16,.1,p.z))                                          # paws, underside
        q = p-hc
        if q.length < .3 and p.z > .96:   # striped royal headcloth over the crown and behind the face
            cloth = max(sstep(.05,.09,q.z), sstep(-.1,-.04,q.y)*sstep(-.16,-.1,q.z))
            c = mix(c, mix(lapis, gold, sstep(.22,.72,cos(tau*p.z/.088))),
                    cloth*sstep(-.62,-.51,p.y))
            c = mix(c, cream, sstep(1.1,.8,(q.x/.11)**2+((q.z+.1)/.08)**2)*sstep(-.15,-.2,q.y))
        return c
    elems = [egg((0,.25,.42),(.36,.6,.32)), ball((0,-.25,.58),.34), egg((0,.72,.4),(.38,.36,.33)),
             cap((0,-.28,.75),(0,-.38,1.05),.22), ball(hc,.23), egg((0,-.62,1.11),(.13,.1,.095))]
    for s in SIDES:
        elems += [ball((s*.13,-.53,1.1),.09),
                  cap((s*.2,-.35,.52),(s*.22,-.44,.14),.106), egg((s*.22,-.5,.08),(.127,.16,.08)),
                  egg((s*.28,.65,.36),(.16,.27,.25)), cap((s*.28,.62,.34),(s*.29,.71,.12),.1),
                  egg((s*.29,.64,.074),(.119,.155,.074))]
    body, bvh = blob('ZetaphinxBlob', elems, .013, 26000, col)
    m.parts.append(body)
    eyes(m, bvh, (.085,-.42,1.23), .056, .045, aim=(.4,-1,0))
    loc, n = skin(bvh, (0,-.62,1.155), FRONT)
    ellipsoid(m.part('Eye', ao=.4), loc-n*.008, *basis(n), .036, .022, .02, lambda x,y,z: nose)
    stroke(m, bvh, [(.035*u,-1,1.085-.012*sin(pi*abs(u))) for u in [2*t-1 for t in lin(11)]], FRONT, .005, H('7a4a2a'))
    stroke(m, bvh, [(0,-1,1.13),(0,-1,1.085)], FRONT, .005, H('7a4a2a'))
    decal(m, bvh, (0,-1,1.37), (0,0,1.37), lambda x,y: abs(x)/.022+abs(y)/.03-1, .04, teal, 'Glow', .0015)
    fur, g = m.part(), m.part('Glow', ao=0.)
    for s in SIDES:
        # Headcloth lappets over the chest.
        blade(fur, (s*.17,-.5,1.08), (s*.1,-.2,-1), .5, .1, .028,
              lambda t: mix(lapis, gold, sstep(-.3,.3,cos(t*pi*11))), (1,0,0))
        # Raised feathered wings: long primaries, short coverts.
        for j in range(7):
            d = V((s*(.6-.06*j), .3+.13*j, 1-.11*j)).normalized()
            blade(fur, (s*.2,0,.64), d, 1.15-.08*j, .14, .03,
                  lambda t: mix(mix(sand, lapis, sstep(.35,.7,t)), gold, sstep(.85,1,t)), d.cross(BACK), bend=(0,.1,-.05))
            if j < 5:
                blade(fur, (s*.21,-.03,.66), d, .5-.04*j, .12, .03, lambda t: mix(cream, sand, t), d.cross(BACK))
    # Sun disc behind the head with a glowing zeta and a ring of rays.
    D = V((0,-.12,1.78))
    ellipsoid(fur, D, RIGHT, UP, BACK, .27, .27, .018, lambda x,y,z: mix(gold, H('ffe9a6'), sstep(.9,.4,sqrt(x*x+y*y))))
    tube(g, circle(D, BACK, .285), lambda t: .016, gold, 10)
    for k in range(16):
        rd = RIGHT*cos(tau*k/16)+UP*sin(tau*k/16)
        blade(fur, D+rd*.28, rd, .2 if k % 2 == 0 else .12, .035, .012, lambda t: mix(gold, H('fff1c0'), t), rd.cross(BACK))
    zeta = [(-.08,.16),(.07,.16),(-.02,.08),(-.09,-.02),(-.08,-.1),(0,-.13),(.06,-.15),(.07,-.21),(.03,-.25)]
    tube(g, catmull([D+V((x,-.03,z)) for x,z in zeta], 60), lambda t: .016, teal, 10, (.04,.06))
    tail = catmull([(0,1.02,.35),(.12,1.26,.42),(.4,1.29,.81),(.58,1.1,.94),(.6,.9,.82)],30)
    tube(fur, tail, lambda t: .055-.02*t, lambda t: mix(sand, tan, t))
    tuft(fur, tail[-1], tail[-1]-tail[-3], .16, .07, lambda t: mix(lapis, gold, t))
    return m, crown(m,-.2,.18), .35, True


# ================================================================ Matrigon (queen, algebra)
def matrigon():
    m = Monster('Matrigon')
    scale_c, back, plate, grid, horn, horn_tip, ember = map(H,
        ('35306c','131639','ffc062','40ffe4','fff0c8','fb7537','ffbd3a'))
    hc = V((0,-.95,2.1))
    gl = lambda c: sstep(.8,.98,cos(tau*c/.213))
    def col(p, n):
        a = V((abs(n.x),abs(n.y),abs(n.z))); a = a/(a.x+a.y+a.z)
        g = a.x*max(gl(p.y),gl(p.z))+a.y*max(gl(p.x),gl(p.z))+a.z*max(gl(p.x),gl(p.y))   # matrix grid
        c = mix(mix(scale_c, back, .6*sstep(.3,.9,n.z)), grid, .66*g*sstep(2.02,1.58,p.z)*sstep(.36,.86,p.z))
        # Copper bridge plates separate the brow horns from the muzzle.
        bridge = abs(p.x) - .053 - .035*cos(27*p.z)
        c = mix(c,H('9f3d37'),sstep(.012,-.014,bridge)*sstep(2.024,2.18,p.z))
        under = max(sstep(-.35,-.7,n.z), sstep(-.5,-.8,n.y)*sstep(1.55,1.4,p.z)*sstep(.75,.85,p.z)*sstep(.3,.2,abs(p.x)))
        bands = mix(plate, H('a97436'), sstep(.6,.9,cos(tau*p.z/.085)))
        return mix(c, bands, under*sstep(.25,.4,p.z))
    elems = [egg((0,.15,1.0),(.42,.7,.42)), ball((0,-.4,1.15),.42), ball((0,.7,.95),.36),
             cap((0,-.55,1.35),(0,-.75,1.75),.22), cap((0,-.75,1.75),(0,-.88,2.0),.19),
             egg(hc,(.22,.28,.2)), egg((0,-1.2,2.02),(.15,.2,.12)), egg((0,-1.12,1.93),(.14,.18,.08))]
    for s in SIDES:
        elems += [ball((s*.12,-1.03,2.21),.08),
                  cap((s*.32,-.4,1.05),(s*.38,-.45,.6),.16), cap((s*.38,-.45,.6),(s*.37,-.5,.18),.12),
                  egg((s*.37,-.62,.09),(.15,.2,.09)),
                  egg((s*.34,.7,.85),(.2,.32,.32)), cap((s*.36,.55,.5),(s*.36,.85,.3),.12),
                  cap((s*.36,.85,.3),(s*.36,.78,.1),.1), egg((s*.36,.7,.08),(.15,.22,.08))]
    body, bvh = blob('MatrigonBlob', elems, .016, 32000, col)
    m.parts.append(body)
    eyes(m, bvh, (.12,-1.02,2.15), .076, .052, aim=(.55,-1,.12))
    fur, horns, g = m.part(), m.part(), m.part('Glow', ao=0.)
    for s in SIDES:
        # Stagger the armour down the neck. Each scute grows from the actual
        # surface, with a copper bevel and a darker basal plate.
        for row in range(7):
            z = 1.91-.088*row
            for col in range(3):
                d = V((s,-.68+.72*col,0)).normalized()
                p,n = skin(bvh,(0,-.851+.046*row,z+.026*(col%2)),d)
                blade(fur,p-n*.025,n*.46+V((0,.63,-1)),.185,.08,.034,
                      lambda t:mix(H('402447'),plate,sstep(.64,.89,t)),(0,1,.6),n=6)
        # Hooked claws and segmented greaves anchor the heavy forequarters.
        for y in (-.62,.7):
            for toe in (-1,0,1):
                tuft(horns,(s*.37+.095*toe,y-.109,.097),(.14*toe,-1,.24),
                     .229-.038*abs(toe),.052,lambda t:mix(plate,horn,t),(0,0,-.12))
        for k in range(4):
            blade(fur,(s*.418,-.47,.74-.117*k),(s*.48,-.4,-1),.29,.138,.07,
                  lambda t:mix(H('532038'),plate,sstep(.67,.8,t)),(0,1,0),n=6)
        loc, n = skin(bvh, (s*.05,-1.2,2.08), FRONT)
        ellipsoid(m.part('Eye', ao=.4), loc-n*.006, *basis(n), .022, .013, .012, lambda x,y,z: H('120d1e'))
        tuft(fur, (s*.08,-1.33,1.97), (0,-.2,-1), .06, .016, horn)
        # Paired bracket horns contain the floating missing matrix entry.
        path = [V((s*x,y,z)) for x,y,z in ((.1,-.9,2.23),(.31,-.83,2.38),
                (.31,-.74,2.69),(.158,-.74,2.69))]
        tube(horns,path,lambda t:.085-.041*t,lambda t:mix(H('ed473e'),plate,t),8)
        tube(g,[p+FRONT*(.078-.011*k) for k,p in enumerate(path)],lambda t:.015,grid)
        # Long catfish feelers curl below the jaw.
        whisker = catmull([(s*.115,-1.24,2.015),(s*.32,-1.38,1.96),
                          (s*.6,-1.21,1.74),(s*.78,-.97,1.9),(s*.7,-.99,1.99)],28)
        tube(horns,whisker,lambda t:.026-.015*t,lambda t:mix(plate,grid,t))
        tuft(horns,whisker[-1],(-s,-.28,.6),.124,.043,grid)
        tuft(horns, (s*.18,-.98,2.05), (s,.8,.25), .17, .035, lambda t: mix(horn, horn_tip, t))
    # Sawn tooth line and central ridge of overlapping copper scales.
    stroke(m,bvh,[(x,-2,z) for x,z in ((-.16,2.0),(-.116,1.97),(-.053,1.982),
           (0,1.97),(.053,1.982),(.116,1.97),(.16,2.0))],FRONT,.009,H('170b22'))
    for i in range(4):
        p,n = skin(bvh,(0,-1.03,2.112+.039*i),FRONT)
        blade(horns,p-n*.012,n*.63+UP,.104+.028*i,.044+.009*i,.031,
              lambda t:mix(H('8c3530'),plate,sstep(.25,.91,t)),RIGHT,8)
    for s in SIDES:
        for j in range(2):
            p,n = skin(bvh,(s*(.113+.023*j),-1.11,1.976),FRONT)
            tuft(horns,p-n*.003,(s*.17,-.29,-1),.072-.016*j,.014,horn)
        stroke(m,bvh,[(s*x,-2,z) for x,z in ((.052,2.183),(.108,2.228),(.18,2.251))],
               FRONT,.014,plate)
    # Matrix emblem on the chest: [ : : ].
    for sg in SIDES:
        stroke(m, bvh, [(sg*x,-2,1.2+y) for x,y in ((-.085,.13),(-.13,.13),(-.13,-.13),(-.085,-.13))], FRONT,
               .015, grid, 'Glow', taper=(0,0), smooth=False)
    for x,y in ((-.04,.055),(.04,.055),(-.04,-.055),(.04,-.055)):
        dot(m, bvh, (x,-.4,1.2+y), FRONT, .022, grid)
    # Glowing dorsal plates along the neck and back.
    for k, y in enumerate([-.62+.18*i for i in range(9)]):
        p, n = skin(bvh, (0,y,1.3), UP)
        blade(g, p-n*.02, n+V((0,.35,0)), .17+.1*sin(pi*k/8), .11, .025, lambda t: mix(H('ff5a2a'), ember, t), BACK)
    # Tail with grid rings and a glowing blade at the tip.
    tail = catmull([(0,.95,1.0),(0,1.4,.78),(.12,1.85,.47),(.35,2.15,.3),(.62,2.26,.26)], 50)
    tts, TL = arclen(tail)
    rt = lambda t: .26*(1-t)**.9+.035
    def tcol(t, th, p):
        c = mix(scale_c, back, .6*sstep(.3,.9,cos(th)))
        c = mix(c, grid, .85*max(sstep(.86,.97,cos(tau*t*TL/.19)), sstep(.9,.98,cos(th*6))))
        return mix(c, plate, sstep(-.5,-.8,cos(th)))
    pts, T, Us = loft(fur, tail, lambda t,th: (rt(t)*cos(th), rt(t)*sin(th)), 20, tcol)
    for i in range(6, len(pts)-6, 7):
        blade(g, pts[i]+Us[i]*rt(tts[i])*.8, Us[i]+T[i]*.4, .14*(1-tts[i])+.06, .09, .02,
              lambda t: mix(H('ff5a2a'), ember, t), T[i])
    # A cube captured inside its own wireframe shadow, echoed by the crown.
    for centre, r in ((pts[-1],.209),(V((0,-.81,2.536)),.135)):
        rot = Euler((.39,.66,.29)).to_matrix()
        solid(m,'cube',centre,r,rot,lambda n:mix(H('074e6a'),grid,.52+.48*n.z),H('baffef'),.009)
        corners = [rot@V(v).normalized()*r*1.41+centre for v in SOLIDS['cube']]
        for i,a in enumerate(corners):
            for b in corners[:i]:
                if (b-a).length < r*1.7:
                    tube(horns,[a,b],lambda t:.013,plate,6)
    matrix_wings(m)
    return m, crown(m,-.6,.15), .35, True


# ================================================================ Bellugauss (queen, probability)
def bellugauss():
    m = Monster('Bellugauss')
    white, sky, lav, gold, cyan, line = H('f5f8ff'), H('c6d8f6'), H('e3defc'), H('ffd86b'), H('7ff6ff'), H('6b7fb8')
    def col(p, n):
        # Indigo dorsal mantle breaking into pale waves above the eyes.
        edge = 1.28+.12*cos(4*p.y)+.045*sin(10*p.y)+.19*sstep(-.55,-1.1,p.y)
        sea = mix(H('252552'),H('398cbd'),sstep(.22,0,p.z-edge))
        base = mix(white,lav,.8*sstep(-.3,-.8,n.z))
        return mix(base,sea,sstep(-.024,.024,p.z-edge))
    elems = [ball((0,-.95,1.3),.42), egg((0,-1.3,1.12),(.22,.15,.13)), egg((0,-.75,1.16),(.45,.4,.43)),
             egg((0,-.1,1.15),(.56,.85,.52)), egg((0,.75,1.17),(.3,.45,.27)), cap((0,1.0,1.18),(0,1.38,1.22),.12)]
    body, bvh = blob('BellugaussBlob', elems, .014, 26000, col)
    m.parts.append(body)
    eyes(m, bvh, (.211,-1.05,1.24), .092, .089, aim=(.5,-1,0))
    stroke(m, bvh, [(x*.24,-2,1.05+.05*x*x) for x in [2*t-1 for t in lin(9)]], FRONT, .011, line)
    fur, g = m.part(), m.part('Glow', ao=0.)
    fin = lambda t: mix(white, mix(sky, gold, sstep(.8,1,t)), sstep(.3,1,t))
    for s in SIDES:
        # Ventral pleats follow the throat. Large layered flippers sweep aft.
        for k in range(1,6):
            pts = []
            for t in lin(22):
                p,n = skin(bvh,(0,-.94+1.49*t,1.18),(s*k*.21,0,-1))
                pts.append(p+n*.003)
            tube(fur,pts,lambda t:.009,line,6,(.14,.14))
        for k in range(4):
            blade(fur,(s*.38,-.46+k*.12,1.06),(s,.65,-.52),1.31-k*.19,.153,.058,
                  lambda t:mix(H('273c87'),cyan,sstep(.52,.96,t)),(0,1,0),
                  bend=(0,.34,.31))
        blade(fur, (s*.42,-.55,.95), (s*.8,.35,-.45), .5, .19, .04, fin, (0,1,0), bend=(0,.06,0))
        blade(fur, (s*.04,1.36,1.22), (s,.55,.08), .93, .3, .075, fin, (0,1,0), bend=(0,.28,.16))
    for k in range(5):
        tuft(fur, (0,-.3+k*.18,1.64-.02*k), (0,.5,1), .06, .035, sky)
    # Gaussian arc above the back, pearls at the mean and at one and two sigma.
    sig, yb = .42, -.15
    bell = lambda x: V((x, yb, 1.84+.68*exp(-x*x/(2*sig*sig))))
    tube(g, [bell(x) for x in [-1.45+2.9*t for t in lin(70)]], lambda t: .02, gold, 10, (.03,.03))
    for k in (-2,-1,0,1,2):
        r = .05 if k == 0 else .038
        ellipsoid(g, bell(k*sig), RIGHT, BACK, UP, r, r, r, lambda x,y,z: WHITE if k == 0 else H('fff2c0'))
    # Bioluminescent freckles, normally distributed along the flanks.
    rng = random.Random(5)
    for _ in range(26):
        y = clamp(rng.gauss(-.15,.38), -.9, .8); el = radians(rng.uniform(-10,55)); s = rng.choice(SIDES)
        dot(m, bvh, (0,y,1.15), (s*cos(el),0,sin(el)), .012+.026*exp(-(y+.15)**2/(2*.38**2)), cyan)
    return m, crown(m,-.15,.18), .35, False


# ================================================================ Icosacorn (queen, geometry)
def icosacorn():
    m = Monster('Icosacorn')
    coat, mist, peri, muzzle, cyan, violet, pale, hoof = (H('ece6ff'), H('d3dbfb'), H('b9c2f7'), H('f0d2e6'),
                                                          H('62e6ff'), H('9b7bff'), H('eafcff'), H('7fe6ff'))
    hc = V((0,-.84,1.96))
    def col(p, n):
        c = mix(coat, mist, .5*sstep(.2,-.6,n.z))
        c = mix(c, mix(cyan, violet, .5+.5*n.y), .16*sstep(.3,1,abs(n.x)))   # prismatic sheen
        c = mix(c, peri, sstep(.75,.35,p.z))
        c = mix(c,H('6d60b1'),sstep(.42,.21,p.z))
        saddle = p.z-1.28+.13*cos(3*p.y)
        c = mix(c,H('715aba'),sstep(-.042,.17,saddle)*sstep(-.4,-.05,p.y))
        q = p-hc
        c = mix(c, muzzle, sstep(1.1,.8,(q.x/.1)**2+((q.z+.11)/.09)**2)*sstep(-.12,-.2,q.y))
        return mix(c, hoof, sstep(.13,.1,p.z))
    elems = [egg((0,.1,1.15),(.3,.62,.32)), ball((0,-.42,1.22),.3), ball((0,.6,1.17),.3),
             cap((0,-.5,1.35),(0,-.7,1.8),.17), egg(hc,(.16,.2,.17)), egg((0,-1.03,1.84),(.11,.16,.11),pitch(25))]
    for s in SIDES:
        for y, hind in ((-.42,False),(.62,True)):
            top, knee = V((s*.17,y,1.0)), V((s*.19,y+(.1 if hind else -.02),.58))
            fet, hf = V((s*.19,y+(0 if hind else -.03),.17)), V((s*.19,y-.02,.065))
            elems += [cap(top,knee,.1 if hind else .09), cap(knee,fet,.06), cap(fet,hf,.06), egg(hf,(.08,.09,.065)),
                      egg((s*.16,y+(0 if hind else .04),1.0),(.13,.24 if hind else .2,.28))]
    body, bvh = blob('IcosacornBlob', elems, .014, 30000, col)
    m.parts.append(body)
    eyes(m, bvh, (.077,-.86,2.0), .064, .059, aim=(.6,-1,.1))
    fur, crystal, g = m.part(), m.part('Eye', smooth=False, ao=.3), m.part('Glow', ao=0.)
    for s in SIDES:
        loc, n = skin(bvh, (s*.045,-1.03,1.8), FRONT)
        ellipsoid(m.part('Eye', ao=.4), loc-n*.004, *basis(n), .016, .01, .009, lambda x,y,z: H('7a5a8a'))
        blade(fur, (s*.1,-.76,2.05), (s*.35,.2,1), .14, .05, .02, lambda t: mix(coat, muzzle, sstep(.2,.6,t)), (0,1,0))
        for y in (-.42,.62):   # glowing fetlock rings
            tube(g, ring(bvh, (s*.19,y-.02,.2), UP, .008, 24, .15), lambda t: .012, cyan, 6)
    stroke(m, bvh, [(x*.05,-1,1.76+.01*x*x) for x in [2*t-1 for t in lin(7)]], FRONT, .0045, H('9a7aa8'))
    # Spiral crystal horn with a glowing thread wound round it.
    hb, hd = V((0,-.92,2.08)), V((0,-.5,1)).normalized()
    hr = lambda t: .045*(1-t)+.004
    loft(crystal, [hb+hd*.5*t for t in lin(20)],
         lambda t,th: (hr(t)*(1+.25*cos(3*th+t*14))*cos(th), hr(t)*(1+.25*cos(3*th+t*14))*sin(th)), 12,
         lambda t,th,p: mix(pale, cyan, t))
    P2 = hd.cross(RIGHT)
    tube(g, [hb+hd*.5*t+(RIGHT*cos(t*tau*3.5)+P2*sin(t*tau*3.5))*hr(t)*1.2 for t in lin(60)], lambda t: .004, cyan, 6)
    shard = lambda t: mix(cyan, violet, t)
    # Crystal mane along the neck crest, and a crystal tail.
    A0, A1 = V((0,-.76,1.92)), V((0,-.45,1.38))
    for i, t in enumerate(lin(9)):
        p, n = skin(bvh, A0.lerp(A1,t), (0,.914,.406))
        s = 1 if i % 2 else -1
        d = (n*.6+V((s*.25,.7,.3))).normalized()
        blade(crystal, p-n*.02, d, .4+.08*sin(i*1.7), .095, .04, shard, RIGHT, n=4)
    for k in range(8):
        a = -.6+1.2*k/7
        blade(crystal, (0,.86,1.3), (sin(a)*.5,.8,-.45-.4*cos(a*2)), .55+.3*cos(a*2), .08, .03, shard, RIGHT, n=4)
    # Platonic solids: the icosahedron crowns the horn, the other four float round the body.
    face = lambda n: mix(cyan, violet, .5+.5*n.z)*(.8+.2*n.x)
    solid(m, 'icosa', (0,-1.08,2.82), .17, Euler((.4,.3,.2)).to_matrix(), face, pale, .008)
    for kind, a, z in (('tetra',.9,1.95),('cube',2.3,2.1),('octa',-.9,1.95),('dodeca',-2.3,2.1)):
        solid(m, kind, (sin(a)*.95,-.1-cos(a)*.95,z), .1, Euler((a,.5,a*.7)).to_matrix(), face, pale, .005)
    return m, crown(m,-.9,.15), .35, True


BUILDS = (minuck, cactorial, limguin, xalamander, toadds, ladybit, escargon,
          primamba, integribex, stochopus, pavonode, tessaleon,
          zetaphinx, matrigon, bellugauss, icosacorn)

if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    only = ARGV[ARGV.index('--only')+1].split(',') if '--only' in ARGV else None
    for build in BUILDS:
        if only and build.__name__ not in only: continue
        m, anchor, ao, ground = build()
        export(*assemble(m, anchor, ao, ground))
