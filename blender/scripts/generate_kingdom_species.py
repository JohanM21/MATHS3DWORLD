"""Sixteen more Sunvale kingdom creatures in a Pokemon / Pal style: chunky rounded silhouettes,
big glossy painted eyes with catch-lights, clean colour blocks and one glowing maths symbol each.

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
def cute(shade, light, white='fffdf8', pw=.46, ph=.58, iw=.78, ih=.88):
    """Round Pokemon eye: the iris fills most of it, big pupil, thin lashes."""
    return (0., .96, .92, 0., iw, ih, pw, ph, white, shade, light, .13)

gm.EYE_STYLES.update({
    'Minuck':     cute('1d2448','3fa7e8'),
    'Cactorial':  cute('3a1d0c','ffb347'),
    'Limguin':    cute('101634','5ac8ff', pw=.5, ph=.62),
    'Xalamander': cute('5a2408','ffd25a', pw=.42, ph=.56),
    'Toadds':     cute('17301f','ffe066', pw=.5, ph=.5),
    'Ladybit':    cute('13122a','4e8cff', pw=.5, ph=.62),
    'Escargon':   cute('2a1650','b28cff'),
    'Tessaleon':  cute('0f4a44','8fffc8', pw=.36, ph=.44, iw=.72, ih=.8),
    'Bellugauss': cute('14244a','6fd8ff', white='f8fbff'),
    'Stochopus':  (.08,.52,.9,0.,.76,1.12,.52,.15,'fff8ee','6a3a08','ffcf4a',.17),   # sly lids, bar pupil
    'Primamba':   (.5,.55,.82,-.1,.56,1.06,.15,.84,'fff6dc','7a4a06','ffd84a',.2),
    'Integribex': (.25,.7,.85,-.05,.62,.95,.32,.5,'f4fbff','1a4f86','9fe8ff',.17),
    'Pavonode':   (.3,.66,.82,-.06,.64,.98,.34,.52,'fff8f0','5a1f6e','ff8fd8',.18),
    'Zetaphinx':  (.32,.62,.8,-.08,.6,1.,.3,.5,'fffbe8','0a5a6e','4ff0e0',.25),
    'Matrigon':   (.55,.48,.8,-.1,.55,1.1,.14,.86,'fff1d0','8a2a08','ffb84a',.22),
    'Icosacorn':  (.22,.72,.85,-.06,.66,1.,.36,.55,'fbf8ff','3b1f7a','c9a4ff',.2),
})
gm.EYE_FLICK.update({'Primamba','Integribex','Pavonode','Zetaphinx','Matrigon','Icosacorn'})
gm.EYE_SLIT.update({'Primamba','Matrigon'})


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
def eyes(m, bvh, at, rx, ry, aim=(0,-1,0), up=UP, shine=1.):
    """Mirrored painted eyes (at = right eye, inside the head) plus Pokemon catch-lights:
    a big oval high in the iris and a small one low, on the same world side for both eyes."""
    tilt, high, low, cx, iw, ih = gm.EYE_STYLES[m.name][:6]
    top, bot = min(high, ih), min(low, ih)
    for s in SIDES:
        c, d = mir(at, s), mir(aim, s).normalized()
        o = c+d*2
        portrait_eye(m, bvh, o, c, rx, ry, V((s,0,0)), up)
        if not shine: continue
        loc, n = hit(bvh, o, c)
        X, Y, Z = basis(n*.72+d*.28, up)
        side = 1 if X.dot(V((s,0,0))) > 0 else -1
        X = X*side
        g = m.part('Glow', ao=0.)
        for a, b, kx, ky in ((-.4, .45*top, .3*iw, .28*top), (.38, -.45*bot, .13*iw, .13*bot)):
            x = cx+a*iw*side
            p = onto(bvh, loc+X*(rx*x)+Y*(ry*(b+tilt*x)), Z, rx*.06)
            ellipsoid(g, p, X, Y, Z, rx*kx*shine, ry*ky*shine, rx*.02, lambda x,y,z: WHITE, 16, 6)

def smile(m, bvh, at, w, h, aim=FRONT, up=UP, inner='5c2236', tongue='ff8fa8'):
    """Open smile (lower half-ellipse below `at`) with a tongue, painted on the face."""
    at = V(at); o = at+V(aim)*2
    mouth = lambda x,y: max(sqrt((x/w)**2+(y/h)**2)-1, y)
    decal(m, bvh, o, at, mouth, w*1.7, H(inner), up=up, centre=(0,-h*.4))
    if tongue:
        tg = lambda x,y: max(sqrt((x/(w*.56))**2+((y+h*.64)/(h*.4))**2)-1, mouth(x,y)+h*.08)
        decal(m, bvh, o, at, tg, w*1.3, H(tongue), lift=.0024, up=up, centre=(0,-h*.66))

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

def blush(m, bvh, at, r, aim=(.5,-1,0), colour='ff9db4'):
    for s in SIDES:
        c, d = mir(at, s), mir(aim, s).normalized()
        decal(m, bvh, c+d*2, c, lambda x,y: sqrt((x/r)**2+(y/(r*.62))**2)-1, r*1.4, H(colour), n=36, rings=3)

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

def web(m, la, lb, colour, k=12, rows=7, sag=.22, thick=.014):
    """Two-sided wing membrane between polylines la and lb (both start at the wrist),
    trailing edge scalloped toward the wrist."""
    A, B = densify(la, k, False), densify(lb, k, False)
    root = A[0]
    grid = [[A[j].lerp(B[j], i/rows).lerp(root, sag*sin(pi*i/rows)*(j/(k-1))**2)
             for j in range(k)] for i in range(rows+1)]
    part = m.part('Fur', closed=False, ao=.45)
    front, back = [], []
    for i in range(rows+1):
        fr, br = [], []
        for j in range(k):
            du = grid[min(i+1,rows)][j]-grid[max(i-1,0)][j]
            dv = grid[i][min(j+1,k-1)]-grid[i][max(j-1,0)]
            n = du.cross(dv)
            n = n.normalized() if n.length > 1e-9 else V((0,0,0))
            col = colour(i/rows, j/(k-1))
            fr.append(part.add(grid[i][j]+n*thick*.5, col)); br.append(part.add(grid[i][j]-n*thick*.5, col))
        front.append(fr); back.append(br)
    for i in range(rows):
        for j in range(k-1):
            part.f.append((front[i][j], front[i][j+1], front[i+1][j+1], front[i+1][j]))
            part.f.append((back[i][j], back[i+1][j], back[i+1][j+1], back[i][j+1]))


# ================================================================ Minuck (pawn, arithmetic)
def minuck():
    m = Monster('Minuck')
    lemon, gold, cream, bill, cyan = H('ffe46e'), H('f0b232'), H('fff8d6'), H('ff9c3a'), H('1aa6f0')
    hc = V((0,-.05,.5))
    def col(p, n):
        c = mix(lemon, gold, .5*sstep(-.1,.9,n.y)+.25*sstep(.62,.72,p.z))      # warmer back and crown
        c = mix(c, cream, sstep(1.1,.85,(p.x/.17)**2+((p.z-.22)/.15)**2)*sstep(-.05,-.16,p.y))  # belly
        return mix(c, bill, sstep(.075,.055,p.z))                                  # webbed feet
    elems = [egg((0,.04,.25),(.25,.27,.21)), ball(hc,.2), egg((0,-.07,.37),(.17,.15,.1))]
    for s in SIDES: elems.append(egg((s*.11,-.1,.04),(.075,.11,.035)))
    body, bvh = blob('MinuckBlob', elems, .006, 14000, col)
    m.parts.append(body)
    eyes(m, bvh, (.085,-.05,.535), .05, .062, aim=(.25,-1,0))
    blush(m, bvh, (.135,-.05,.46), .03)
    fur = m.part()
    # Two-part bill, the upper one lighter on top.
    ellipsoid(fur, (0,-.24,.455), RIGHT, BACK, UP, .1, .09, .034, lambda x,y,z: mix(bill, H('ffc46a'), .5+.5*z))
    ellipsoid(fur, (0,-.22,.428), RIGHT, BACK, UP, .078, .075, .024, lambda x,y,z: H('e27a2c'))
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
        return mix(c, deep, sstep(.07,.04,p.z))
    elems = [egg((0,0,.34),(.25,.23,.31))]
    for s in SIDES:
        elems += [egg((s*.1,-.06,.045),(.075,.09,.045)),
                  cap((s*.2,0,.33),(s*.32,0,.37),.055), cap((s*.32,0,.37),(s*.335,0,.49),.05)]
    body, bvh = blob('CactorialBlob', elems, .006, 14000, col)
    m.parts.append(body)
    eyes(m, bvh, (.078,0,.44), .046, .056, aim=(.2,-1,0))
    smile(m, bvh, (0,0,.355), .03, .026)
    blush(m, bvh, (.135,0,.385), .026)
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
    blush(m, bvh, (.12,-.02,.5), .024)
    fur, g = m.part(), m.part('Glow', ao=0.)
    tuft(fur, (0,-.19,.505), (0,-1,-.2), .065, .03, beak)
    for s in SIDES:
        blade(fur, (s*.225,0,.4), (s*.5,.1,-1), .21, .075, .028, lambda t: mix(navy, dusk, t*.7), (0,1,0),
              bend=(s*.04,0,0))
        tuft(fur, (s*.16,-.06,.47), (s,-.3,-.5), .06, .028, down)
    for x in (-.03,.03,0):
        tuft(fur, (x,0,.73), (x*5,.3,1), .07, .022, navy, bend=(0,-.04,-.02))
    # Striped knitted scarf with a hanging end.
    stripes = lambda t: mix(red, white, sstep(.42,.58,abs((t*12)%1-.5)*2))
    tube(fur, ring(bvh, (0,-.01,.43), UP, .012, 40), lambda t: .033, stripes, 12)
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
        return mix(c, muzzle, sstep(1.1,.8,(q.x/.16)**2+((q.z+.035)/.09)**2)*sstep(-.06,-.12,q.y))
    elems = [egg(hc,(.2,.16,.14)), egg((0,-.14,.22),(.15,.11,.11)), egg((0,.03,.2),(.14,.24,.12)), ball((0,.24,.19),.11)]
    for s in SIDES:
        elems += [cap((s*.12,-.12,.17),(s*.21,-.15,.055),.045), egg((s*.225,-.18,.025),(.055,.065,.025)),
                  cap((s*.11,.24,.16),(s*.2,.28,.055),.045), egg((s*.215,.31,.025),(.055,.065,.025))]
    body, bvh = blob('XalamanderBlob', elems, .006, 15000, col)
    m.parts.append(body)
    eyes(m, bvh, (.1,-.3,.31), .05, .055, aim=(.35,-1,.15))
    stroke(m, bvh, [(x*.1,-1,.225+.022*x*x) for x in [2*t-1 for t in lin(9)]], FRONT, .0055, H('2a1022'))
    blush(m, bvh, (.14,-.3,.24), .025, colour='ff8a9a')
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
    blush(m, bvh, (.17,-.1,.33), .028)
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
    smile(m, bvh, (0,-.22,.235), .026, .022)
    blush(m, bvh, (.105,-.22,.25), .022)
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
    smile(m, bvh, (0,-.33,.292), .026, .022)
    blush(m, bvh, (.092,-.33,.31), .02)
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
        return mix(teal, violet, sstep(0,.7,t))*(.82+.18*cos(th*2+t*9))
    loft(m.part(smooth=False), P, lambda t,th: (interp(ts,R,t)*cos(th), interp(ts,R,t)*sin(th)), 8, scol, U=U)
    tube(g, [p+u*r*1.02 for p,u,r in zip(P,U,R)], lambda t: .0065*(1-.6*t), gold, 6)
    return m, crown(m,-.1,.16), .16, True


# ================================================================ Primamba (knight, number theory)
def primamba():
    m = Monster('Primamba')
    sand, band, cream, teal, rim, red = H('e0a648'), H('7c4a1d'), H('f8e4b6'), H('3fe3d2'), H('a4652a'), H('ff4f6d')
    hc, H0 = V((0,-.23,.9)), V((0,-.14,.86))
    def hcol(p, n):
        c = mix(sand, band, .45*sstep(.3,.9,n.z)*sstep(-.02,.06,(p-hc).y))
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
        return ((.19*sin(pi*min(t,1)**.8)**.7+.015)*cos(th), .028*sin(th))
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
        tuft(fur, (s*.03,-.39,.86), (0,-.25,-1), .05, .009, H('fffaf0'))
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
        return mix(c, under, sstep(-.3,-.7,n.z)*sstep(.42,.3,p.z))
    elems = [egg(mc,(.31,.31,.35),pitch(-15)), egg((0,-.03,.44),(.3,.27,.22)), egg((0,0,.29),(.29,.29,.11))]
    body, bvh = blob('StochopusBlob', elems, .008, 15000, col)
    m.parts.append(body)
    eyes(m, bvh, (.11,-.03,.53), .076, .066, aim=(.25,-1,.05))
    stroke(m, bvh, [(x*.04,-1,.43+.012*x*x+.006*x) for x in [2*t-1 for t in lin(7)]], FRONT, .005, deep)
    blush(m, bvh, (.17,-.03,.45), .03)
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
    eyes(m, bvh, (.058,-.17,1.055), .037, .037, aim=(.45,-1,0))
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
        return mix(tile(p), belly, sstep(-.35,-.7,n.z)*sstep(.45,.3,p.z))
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
            c = mix(c, mix(lapis, gold, sstep(-.25,.25,cos(tau*p.z/.055))), cloth)
            c = mix(c, cream, sstep(1.1,.8,(q.x/.11)**2+((q.z+.1)/.08)**2)*sstep(-.15,-.2,q.y))
        return c
    elems = [egg((0,.25,.42),(.36,.6,.32)), ball((0,-.25,.58),.34), egg((0,.72,.4),(.38,.36,.33)),
             cap((0,-.28,.75),(0,-.38,1.05),.22), ball(hc,.23), egg((0,-.62,1.11),(.13,.1,.095))]
    for s in SIDES:
        elems += [ball((s*.13,-.53,1.1),.09),
                  cap((s*.2,-.35,.32),(s*.22,-.85,.12),.1), egg((s*.22,-.95,.08),(.12,.15,.08)),
                  egg((s*.32,.62,.28),(.15,.34,.22)), egg((s*.3,.2,.07),(.1,.16,.07))]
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
    tail = catmull([(0,1.02,.35),(.12,1.15,.18),(.4,1.0,.07),(.58,.7,.07),(.6,.45,.1)], 30)
    tube(fur, tail, lambda t: .055-.02*t, lambda t: mix(sand, tan, t))
    tuft(fur, tail[-1], tail[-1]-tail[-3], .16, .07, lambda t: mix(lapis, gold, t))
    return m, crown(m,-.2,.18), .35, True


# ================================================================ Matrigon (queen, algebra)
def matrigon():
    m = Monster('Matrigon')
    scale_c, back, plate, grid, horn, horn_tip, web_in, web_out, ember = (H('2c2342'), H('1b1530'), H('d9a35a'),
        H('ff8a3d'), H('f3ead2'), H('d4a24a'), H('6e1c3a'), H('ff6a3d'), H('ffb347'))
    hc = V((0,-.95,2.1))
    gl = lambda c: sstep(.86,.97,cos(tau*c/.19))
    def col(p, n):
        a = V((abs(n.x),abs(n.y),abs(n.z))); a = a/(a.x+a.y+a.z)
        g = a.x*max(gl(p.y),gl(p.z))+a.y*max(gl(p.x),gl(p.z))+a.z*max(gl(p.x),gl(p.y))   # matrix grid
        c = mix(mix(scale_c, back, .6*sstep(.3,.9,n.z)), grid, .85*g)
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
    eyes(m, bvh, (.12,-1.02,2.15), .058, .04, aim=(.55,-1,.12))
    fur, horns, g = m.part(), m.part(), m.part('Glow', ao=0.)
    for s in SIDES:
        loc, n = skin(bvh, (s*.05,-1.2,2.08), FRONT)
        ellipsoid(m.part('Eye', ao=.4), loc-n*.006, *basis(n), .022, .013, .012, lambda x,y,z: H('120d1e'))
        tuft(fur, (s*.08,-1.33,1.97), (0,-.2,-1), .06, .016, horn)
        hp = catmull([(s*.1,-.9,2.24),(s*.18,-.72,2.4),(s*.25,-.47,2.5),(s*.28,-.25,2.64)], 30)
        loft(horns, hp, lambda t,th: ((.06*(1-t)**.8+.006)*cos(th), (.06*(1-t)**.8+.006)*sin(th)), 12,
             lambda t,th,p: mix(horn, horn_tip, sstep(.3,1,t)))
        tuft(horns, (s*.18,-.98,2.05), (s,.8,.25), .17, .035, lambda t: mix(horn, horn_tip, t))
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
    blade(g, pts[-1]-T[-1]*.06, T[-1], .32, .15, .02, lambda t: mix(grid, ember, t), T[-1].cross(Us[-1]))
    # Membrane wings on four fingers, the last panel joining the flank.
    for s in SIDES:
        S, E, W = V((s*.3,-.15,1.5)), V((s*.72,0,1.92)), V((s*1.0,.12,2.25))
        tips = [V((s*1.55,.32,2.34)), V((s*1.65,.58,1.92)), V((s*1.5,.85,1.48)), V((s*1.1,.95,1.15))]
        tube(fur, catmull([S,E,W], 20), lambda t: .075-.03*t, scale_c, 10)
        fingers = []
        for tip in tips:
            f = catmull([W, W.lerp(tip,.5)+V((0,-.05,.06)), tip], 16)
            tube(fur, f, lambda t: .035*(1-t)+.008, scale_c, 8, (0,.15))
            fingers.append(f)
        wc = lambda u, v: mix(web_in, web_out, sstep(.25,1,v)*.85+.15*u)
        for a, b in zip(fingers, fingers[1:]): web(m, a, b, wc)
        web(m, fingers[-1], [W, E, S, V((s*.3,.6,1.22))], wc)
        tuft(fur, W, (s*.3,-.6,.6), .14, .03, horn)
    return m, crown(m,-.6,.15), .35, True


# ================================================================ Bellugauss (queen, probability)
def bellugauss():
    m = Monster('Bellugauss')
    white, sky, lav, gold, cyan, line = H('f5f8ff'), H('c6d8f6'), H('e3defc'), H('ffd86b'), H('7ff6ff'), H('6b7fb8')
    def col(p, n):
        return mix(mix(white, sky, .55*sstep(.35,.95,n.z)), lav, .6*sstep(-.3,-.8,n.z))
    elems = [ball((0,-.95,1.3),.42), egg((0,-1.3,1.12),(.22,.15,.13)), egg((0,-.75,1.16),(.45,.4,.43)),
             egg((0,-.1,1.15),(.56,.85,.52)), egg((0,.75,1.17),(.3,.45,.27)), cap((0,1.0,1.18),(0,1.38,1.22),.12)]
    body, bvh = blob('BellugaussBlob', elems, .014, 26000, col)
    m.parts.append(body)
    eyes(m, bvh, (.22,-1.05,1.24), .07, .078, aim=(.5,-1,0))
    stroke(m, bvh, [(x*.24,-2,1.05+.05*x*x) for x in [2*t-1 for t in lin(9)]], FRONT, .011, line)
    blush(m, bvh, (.3,-1.0,1.1), .045, aim=(.6,-1,0))
    fur, g = m.part(), m.part('Glow', ao=0.)
    fin = lambda t: mix(white, mix(sky, gold, sstep(.8,1,t)), sstep(.3,1,t))
    for s in SIDES:
        blade(fur, (s*.42,-.55,.95), (s*.8,.35,-.45), .5, .19, .04, fin, (0,1,0), bend=(0,.06,0))
        blade(fur, (s*.04,1.36,1.22), (s,.55,.08), .5, .23, .045, fin, (0,1,0), bend=(0,.12,0))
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
    eyes(m, bvh, (.08,-.86,2.0), .05, .046, aim=(.6,-1,.1))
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
