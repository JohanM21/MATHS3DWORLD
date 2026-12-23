"""Sunvale kingdom monsters: original creatures that will carry the maths cards.

  blender --background --python blender/scripts/generate_monsters.py
          [-- --only plusling,fractox,infinitail] [--preview <dir>]

One creature per tier, each wearing its maths symbol:
  Plusling   (pawn, cyan)    fluffy mochi puff with a glowing "+" antenna and "+" tail.
  Fractox    (knight, violet) chibi fox with a "÷" brow; its tail splits round a glowing fraction bar.
  Infinitail (queen, gold)   floating pearl serpent coiled into an "∞" with a halo, horns and mane.

Metres, Z-up, every monster faces -Y (= +Z in Godot), origin on the ground below it.
Exports godot/assets/models/monsters/<name>.glb: one mesh with materials MonsterFur / MonsterEye /
MonsterGlow, vertex colour 'Col' (albedo x baked AO), and an empty 'CardAnchor' where the card floats.
Organic bodies are metaballs (smooth blends between parts) decimated to a budget; fur tufts, ears,
tails, fins, horns and line work are lofted meshes; eyes, mouths and marks are projected on the skin.
"""
import bpy, bmesh, sys
from math import sin, cos, pi, tau, sqrt, radians
from pathlib import Path
from mathutils import Vector as V, Matrix, Euler
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/'godot/assets/models/monsters'
ARGV = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
MATS = ('Fur','Eye','Glow')


def clamp(x,a=0.,b=1.): return a if x<a else b if x>b else x
def sstep(e0,e1,x):
    t = clamp((x-e0)/(e1-e0)); return t*t*(3-2*t)
def H(h): return V(tuple(int(h[i:i+2],16)/255 for i in (0,2,4)))
def mix(a,b,t): return a.lerp(b,clamp(t))
def lin(n): return [i/(n-1) for i in range(n)]
WHITE = H('ffffff')


class Part:
    """Raw geometry for one material. closed parts get their normals recalculated outward."""
    def __init__(self, mat='Fur', smooth=True, closed=True, ao=1.):
        self.v, self.c, self.f = [], [], []
        self.mat, self.smooth, self.closed, self.ao = mat, smooth, closed, ao
    def add(self, p, c):
        self.v.append(V(p)); self.c.append(V(c)); return len(self.v)-1


class Monster:
    def __init__(self, name): self.name, self.parts = name, []
    def part(self, mat='Fur', **kw):
        p = Part(mat, **kw); self.parts.append(p); return p


# ---------------------------------------------------------------- metaballs
# Blender field: stiffness*(1-d²/R²)³, surface at 0.6. r below is the VISIBLE radius of a lone element.
def ball(c,r,s=2.): return dict(type='BALL',co=c,r=r,s=s)
def egg(c,semi,rot=None,s=2.):
    d = dict(type='ELLIPSOID',co=c,r=1.,size=semi,s=s)
    if rot: d['rot'] = rot
    return d
def cap(a,b,r,s=2.):
    a,b = V(a),V(b)
    return dict(type='CAPSULE',co=(a+b)/2,r=r,size=((b-a).length/2,1,1),
                rot=V((1,0,0)).rotation_difference((b-a).normalized()),s=s)

def blob(name, elems, res, target, col):
    """Metaball union -> mesh decimated to ~target tris, painted by col(p, n). Returns part + BVH."""
    mb = bpy.data.metaballs.new(name)
    mb.resolution = mb.render_resolution = res
    mb.threshold = .6
    ob = bpy.data.objects.new(name, mb); bpy.context.scene.collection.objects.link(ob)
    for e in elems:
        el = mb.elements.new(type=e['type'])
        el.co = V(e['co']); el.stiffness = e['s']
        el.radius = e['r']/sqrt(1-(.6/e['s'])**(1/3))
        if 'size' in e: el.size_x, el.size_y, el.size_z = e['size']
        if 'rot' in e: el.rotation = e['rot']
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bpy.data.objects.remove(ob); bpy.data.metaballs.remove(mb)
    tmp = bpy.data.objects.new(name+'Dec', me); bpy.context.scene.collection.objects.link(tmp)
    tris = sum(len(p.vertices)-2 for p in me.polygons)
    if tris > target:
        tmp.modifiers.new('dec','DECIMATE').ratio = target/tris
    dg = bpy.context.evaluated_depsgraph_get()
    me2 = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
    bpy.data.objects.remove(tmp); bpy.data.meshes.remove(me)
    part = Part()
    for v in me2.vertices: part.add(v.co, col(v.co, v.normal))
    part.f = [tuple(p.vertices) for p in me2.polygons]
    # Sample the original paint function along high-contrast boundaries.
    # Split shared edges once, including the neighbouring triangles, so a
    # cheek patch stays smooth without subdividing the whole animal.
    normals = [v.normal.copy() for v in me2.vertices]
    mids = {}
    for edge in me2.edges:
        i,j = edge.vertices
        if (part.c[i]-part.c[j]).length_squared < .064:
            continue
        mid = (part.v[i]+part.v[j])*.5
        normal = (normals[i]+normals[j]).normalized()
        mids[min(i,j),max(i,j)] = part.add(mid, col(mid,normal))
    if mids:
        faces = []
        for face in part.f:
            # Decimation may preserve a quad. Fan-split it before edge refinement.
            for k in range(1,len(face)-1):
                a,b,c = face[0],face[k],face[k+1]
                ab,bc,ca = [mids.get((min(i,j),max(i,j))) for i,j in ((a,b),(b,c),(c,a))]
                if not (ab or bc or ca):
                    faces.append((a,b,c))
                    continue
                while not ab or (ca and not bc):
                    a,b,c,ab,bc,ca = b,c,a,bc,ca,ab
                if ca:
                    faces.extend([(a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca)])
                elif bc:
                    faces.extend([(a,ab,c),(ab,b,bc),(ab,bc,c)])
                else:
                    faces.extend([(a,ab,c),(ab,b,c)])
        part.f = faces
    bpy.data.meshes.remove(me2)
    return part, BVHTree.FromPolygons(part.v, part.f)


# ---------------------------------------------------------------- curves and lofts
def catmull(ctrl, n):
    P = [V(c) for c in ctrl]; P = [P[0]*2-P[1]]+P+[P[-1]*2-P[-2]]
    segs, out = len(P)-3, []
    for i in range(n):
        u = i/(n-1)*segs; k = min(int(u), segs-1); t = u-k
        p0,p1,p2,p3 = P[k:k+4]
        out.append(.5*(2*p1+(p2-p0)*t+(2*p0-5*p1+4*p2-p3)*t*t+(3*p1-p0-3*p2+p3)*t**3))
    return out

def bezier(a,b,c,d,n):
    a,b,c,d = V(a),V(b),V(c),V(d)
    return [a*(1-t)**3+b*3*t*(1-t)**2+c*3*t*t*(1-t)+d*t**3 for t in lin(n)]

def arclen(pts):
    s = [0.]
    for a,b in zip(pts,pts[1:]): s.append(s[-1]+(b-a).length)
    return [x/s[-1] for x in s], s[-1]

def loft(part, pts, sec, n=16, col=None, ref=V((0,0,1)), U=None):
    """Sweep sec(t, θ) -> (du, dw) along pts. U: optional per-point section 'up' (θ = 0).
    A ring whose offsets are all ~0 collapses to a tip vertex. col(t, θ, p) paints."""
    pts = [V(p) for p in pts]
    T = [(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized() for i in range(len(pts))]
    if U is None:   # parallel transport keeps the section from twisting
        if abs(ref.dot(T[0])) > .95: ref = V((1,0,0)) if abs(T[0].x) < .9 else V((0,1,0))
        U, u = [], (ref-T[0]*ref.dot(T[0])).normalized()
        for i in range(len(pts)):
            if i: u = T[i-1].rotation_difference(T[i])@u
            u = (u-T[i]*u.dot(T[i])).normalized(); U.append(u)
    else:
        U = [(V(u)-T[i]*V(u).dot(T[i])).normalized() for i,u in enumerate(U)]
    ts, _ = arclen(pts)
    col = col or (lambda t,th,p: WHITE)
    rings = []
    for i,(p,t) in enumerate(zip(pts,ts)):
        u = U[i]; w = T[i].cross(u)
        offs = [sec(t, tau*j/n) for j in range(n)]
        if max(abs(a)+abs(b) for a,b in offs) < 1e-6:
            rings.append([part.add(p, col(t,0.,p))])
        else:
            rings.append([part.add(p+u*a+w*b, col(t,tau*j/n,p+u*a+w*b)) for j,(a,b) in enumerate(offs)])
    if len(rings[0]) > 1: part.f.append(tuple(reversed(rings[0])))
    for r0,r1 in zip(rings,rings[1:]):
        for j in range(n):
            jj = (j+1)%n
            if len(r0) == 1: part.f.append((r1[jj], r1[j], r0[0]))
            elif len(r1) == 1: part.f.append((r0[j], r0[jj], r1[0]))
            else: part.f.append((r0[j], r0[jj], r1[jj], r1[j]))
    if len(rings[-1]) > 1: part.f.append(tuple(rings[-1]))
    return pts, T, U

def tube(part, pts, r, color, n=8, taper=(0,0)):
    """Round tube; taper=(a,b) rounds the start/end into tips."""
    def sec(t,th):
        k = 1.
        if taper[0]: k *= sqrt(clamp(t/taper[0]))
        if taper[1]: k *= sqrt(clamp((1-t)/taper[1]))
        return (r(t)*k*cos(th), r(t)*k*sin(th))
    loft(part, pts, sec, n, lambda t,th,p: color(t) if callable(color) else color)

def tuft(part, base, d, length, r0, color, bend=(0,0,0), n=12):
    """Fur clump: curved cone with a slightly fat middle, pointed tip."""
    base, d, bend = V(base), V(d).normalized(), V(bend)
    pts = [base+d*length*t+bend*t*t for t in lin(9)]
    def sec(t,th):
        r = r0*(1-t)**.6*(1+.9*t*(1-t)); return (r*cos(th), r*sin(th))
    loft(part, pts, sec, n, lambda t,th,p: color(t) if callable(color) else color)

def blade(part, base, d, length, width, thick, color, width_dir, n=12, bend=(0,0,0)):
    """Flat fin / feather / ear blade; width along width_dir, tip at the end."""
    base, d, bend = V(base), V(d).normalized(), V(bend)
    pts = [base+d*length*t+bend*t*t for t in lin(12)]
    def sec(t,th):
        w = width*sin(pi*(.15+.85*t))*(1-t)**.15; h = thick*(1-t)**.5
        return (w*cos(th), h*sin(th))
    loft(part, pts, sec, n, lambda t,th,p: color(t), U=[V(width_dir)]*len(pts))

def ellipsoid(part, c, X, Y, Z, rx, ry, rz, col, nu=24, nv=16):
    """Lat-long ellipsoid with its poles on ±Z; col(x, y, z) gets unit-sphere coordinates."""
    c = V(c)
    south = part.add(c-Z*rz, col(0,0,-1)); rings = []
    for i in range(1,nv):
        ph = pi*i/nv; z, s = -cos(ph), sin(ph)
        rings.append([part.add(c+X*(rx*s*cos(tau*j/nu))+Y*(ry*s*sin(tau*j/nu))+Z*(rz*z),
                               col(s*cos(tau*j/nu), s*sin(tau*j/nu), z)) for j in range(nu)])
    north = part.add(c+Z*rz, col(0,0,1))
    for j in range(nu):
        jj = (j+1)%nu
        part.f.append((south, rings[0][jj], rings[0][j]))
        part.f.append((rings[-1][j], rings[-1][jj], north))
    for r0,r1 in zip(rings,rings[1:]):
        for j in range(nu):
            jj = (j+1)%nu; part.f.append((r0[j], r0[jj], r1[jj], r1[j]))


# ---------------------------------------------------------------- surface details
def basis(n, up=V((0,0,1))):
    Z = V(n).normalized(); Y = (up-Z*up.dot(Z)).normalized(); return Y.cross(Z), Y, Z

def onto(bvh, q, Z, lift, depth=.25):
    """Drop q onto the skin along -Z (from just above it)."""
    h = bvh.ray_cast(q+Z*.06, -Z, depth)
    return (h[0]+h[1]*lift) if h[0] else q+Z*lift

def hit(bvh, origin, target):
    d = (V(target)-V(origin)).normalized(); h = bvh.ray_cast(V(origin), d)
    assert h[0], f"surface ray missed: {origin} -> {target}"
    return h[0], h[1]

def iris_fn(outer, top, bottom, pupil, size=0., slit=1., ring=None):
    """Anime eye colours by unit-disc coords: dark rim, top-to-bottom iris gradient, pupil."""
    def f(x,y,z):
        if z < 0: return outer
        r = sqrt(x*x+y*y)
        c = mix(top, bottom, sstep(.45,-.75,y))
        if ring: c = mix(c, ring, sstep(.55,.68,r)*sstep(.82,.7,r)*.55)
        c = mix(c, outer, sstep(.8,.92,r))
        if size:
            c = mix(c, pupil, sstep(1.08,.92,sqrt((x/(size*slit))**2+(y/size)**2)))
        return c
    return f

def eye(m, bvh, origin, target, rx, ry, rz, iris, up=V((0,0,1)), glints=((-.36,.38,.3),(.36,-.34,.12))):
    """Glossy lens sunk into the skin so its rim sits at the face; returns its frame."""
    loc, nrm = hit(bvh, origin, target)
    d = (V(target)-V(origin)).normalized()
    X, Y, Z = basis(nrm*.7-d*.3, up)
    hs = []
    for k in range(16):
        q = loc+X*rx*cos(tau*k/16)+Y*ry*sin(tau*k/16)
        h = bvh.ray_cast(q+Z*.08, -Z, .3)
        if h[0]: hs.append((h[0]-loc).dot(Z))
    c = loc+Z*max(sum(hs)/len(hs)-.25*rz, -.5*rz)
    ellipsoid(m.part('Eye', ao=.35), c, X, Y, Z, rx, ry, rz, iris, nu=44, nv=30)
    g = m.part('Glow', ao=0.)
    for hx,hy,hr in glints:   # white catch-lights, same side on both eyes
        z = sqrt(max(0.,1-hx*hx-hy*hy))
        p = c+X*rx*hx+Y*ry*hy+Z*rz*z
        nl = (X*(hx/rx)+Y*(hy/ry)+Z*(z/rz)).normalized()
        Xh,Yh,_ = basis(nl, Y)
        ellipsoid(g, p, Xh, Yh, nl, hr*rx, hr*ry*1.1, rz*.1, lambda x,y,z: WHITE, 16, 8)
    return c, X, Y, Z

# Painted eye looks by creature name: lid tilt, upper and lower lid heights, iris centre and
# radii, pupil radii, sclera, iris shadow, iris light, lash weight (half-eye units).
# Module level so other creature scripts (generate_kingdom_species.py) can add their own.
EYE_STYLES = {
    'Fractox':   (.48,.62,.94,-.17,.57,1.08,.18,.89,'fff3d4','9c3618','ffc338',.20),
    'Emberlynx': (.68,.38,.96,-.13,.61,1.09,.16,.78,'fff4d8','046282','50ebff',.27),
    'Solstag':   (.18,.71,.64,-.10,.72,.89,.52,.155,'fff2c8','a55217','ffd665',.16),
    'Vespera':   (.38,.83,.97,-.07,.91,1.05,.26,.62,'281036','c53a44','ffcd55',.23),
    'Iceray':    (.24,.68,.74,-.08,.81,1,.25,.57,'143463','18bded','afffff',.14),
    'Peapod':    (.06,.8,.93,-.12,.8,1,.48,.54,'f9d55f','173f45','36907a',.105),
    'Budbun':    (-.14,1.,.91,-.16,.68,.94,.41,.69,'fff6ec','702550','fa7892',.16),
    'Infinitail':(.47,.38,.72,-.14,.47,1.05,.145,.88,'cefaff','0c6591','21f6da',.21),
}
EYE_FLICK = {'Fractox','Solstag','Infinitail'}   # softer lid arch + winged outer lash
EYE_SLIT = {'Fractox','Infinitail'}              # pupil tapers to a point (cat / dragon)
EYE_SHINE = {'Budbun','Peapod','Vespera','Escargon','Cactorial','Bellugauss'}

def portrait_eye(m,bvh,origin,target,rx,ry,outer,up=V((0,0,1))):
    """Paint the eye directly on the face. X always travels toward the temple."""
    loc,normal = hit(bvh,origin,target)
    X,Y,Z = basis(normal*.72+(V(origin)-V(target)).normalized()*.28,up)
    side = 1 if X.dot(outer)>0 else -1
    X *= side
    tilt,high,low,cx,iw,ih,pw,ph,white,shade,light,weight = EYE_STYLES[m.name]
    name = m.name
    ink = H('100e21')
    # A smaller opening leaves room for the bony orbit on a mature face.
    brow = {'Matrigon':'712838','Primamba':'b57635','Integribex':'73819d',
            'Solstag':'344775','Emberlynx':'441626','Fractox':'55337e',
            'Limguin':'333764','Stochopus':'b12e66','Infinitail':'d79543',
            'Zetaphinx':'244577','Xalamander':'6e3355'}
    if name in brow:
        ry *= .98
    if name in ('Bellugauss','Cactorial','Escargon','Peapod'):
        rx *= .92
        ry *= .9
    # Reuse the unlit vertex-colour slot to keep graphic shapes readable in shade.
    paint = m.part('Glow',closed=False,ao=0.)
    def lids(x):
        arch = sqrt(max(0,1-x*x))
        if m.name in EYE_FLICK:
            arch = (1-x*x)**.81
        if name in ('Emberlynx','Primamba','Matrigon','Limguin','Xalamander',
                    'Kilnuckle','Torravane','Orreryx','Sabloom','Rillisk','Flurrit'):
            # A cut inner corner and a rounded sweep to the temple.
            arch = min((1+x)*1.22,(1-x)*2.55,1.05-.23*x*x)
            return tilt*x-low*arch, tilt*x+high*arch*(1+.25*x)
        if name in ('Ladybit','Iceray','Icosacorn'):
            arch = min(1.,(1-abs(x))*1.65)
        if name in ('Stochopus','Escargon','Integribex'):
            return tilt*x-low*arch, tilt*x+high*min(1,4*(1-abs(x)))
        if name == 'Bellugauss':
            return tilt*x-.63*arch, tilt*x+.27*arch**2
        if m.name == 'Vespera':
            return tilt*x-low*arch, min(.42+.64*x,high*arch+.38*x)
        return tilt*x-low*arch,tilt*x+high*arch
    def point(x,y):
        q = loc+X*(rx*x)+Y*(ry*y)
        # A low convex cornea that meets the skin at both corners.
        bulge = max(0,1-x*x-y*y*.83)
        return onto(bvh,q,Z,max(.0018,rx*.04)) + Z*(rx*.092*bulge)
    # Separate colour boundaries keep the ink crisp. Collapse clipped columns
    # to one vertex so the hidden portions of the iris produce no triangles.
    def strip(xs,edges,colour,steps=4):
        last = None
        for x in xs:
            a,b = edges(x)
            row = []
            for v in (lin(steps) if b-a>1e-6 else [0.]):
                y = a+(b-a)*v
                row.append(paint.add(point(x,y),colour(x,y,v)))
            if len(row)==1:
                row *= steps
            if last:
                for j in range(len(row)-1):
                    face = tuple(dict.fromkeys((last[j],row[j],row[j+1],last[j+1])))
                    if len(face)>2:
                        paint.f.append(face if side>0 else face[::-1])
            last = row
    # Include pupil and iris tangencies exactly for smooth clipped edges.
    xs = sorted(set([-cos(pi*t) for t in lin(41)]+
                    [cx+w*s for w in (pw,iw) for s in (-1,1) if abs(cx+w*s)<1]))
    def boundary(x,w,h):
        a,b = lids(x)
        u = (x-cx)/w
        extent = h*sqrt(max(0,1-u*u))
        if name in ('Iceray','Icosacorn') or (name=='Vespera' and w==pw):
            extent = h*max(0,1-abs(u))
        if name in ('Solstag','Toadds','Stochopus','Integribex') and w==pw:
            extent = h*max(0,1-u**6)**.25
        if m.name in EYE_SLIT and w==pw:
            extent = h*max(0,1-abs(u))**.75
        return min(b,max(a,-extent)),max(a,min(b,extent))
    def bands(x):
        a,b = lids(x)
        ia,ib = boundary(x,iw,ih)
        pa,pb = boundary(x,pw,ph)
        return a,ia,pa,pb,ib,b
    white,shade,light = map(H,(white,shade,light))
    sclera = lambda x,y,t: mix(white,H('706480'),.28*sstep(.0,.8,y))
    def iris(x,y,t):
        u,v = (x-cx)/iw,y/ih
        r = sqrt(u*u+v*v)
        c = mix(shade,light,sstep(.46,-.45,y))
        if name in ('Tessaleon','Vespera','Toadds','Ladybit'):
            c = mix(c,light,sstep(.13,.035,abs(r-.66)))
        if name in ('Iceray','Zetaphinx','Matrigon','Infinitail'):
            c = mix(c,light,.36)
        # Refracted arc along the bottom, inked limbus and upper lid shadow.
        _,b = lids(x)
        bloom = sstep(.18,.02,abs(r-.67))*sstep(.04,-.43,y)
        c = mix(c,mix(light,WHITE,.55),.88*bloom)
        c = mix(c,ink,.44*sstep(.32,.02,b-y))
        return mix(c,ink,.8*sstep(.78,.97,r))
    def pupil(x,y,t):
        return mix(ink,shade,.34*sstep(-.17,.29,y))
    black = lambda x,y,t: ink
    for j,col in enumerate((sclera,iris,pupil,iris,sclera)):
        strip(xs,lambda x:bands(x)[j:j+2],col,7 if j in (1,3) else 4)
    strip(xs,lambda x:(lids(x)[0]-weight*(.27+.35*x*x),lids(x)[0]),black)
    strip(xs,lambda x:(lids(x)[1],lids(x)[1]+weight*(1+.42*x)),black)
    if m.name in EYE_FLICK:
        strip([1+.3*t for t in lin(10)],
              lambda x:(tilt+(x-1)*1.4,tilt+weight*1.42+(x-1)*(1.4-weight*1.42/.3)),black)
    if name in brow:
        # A tapered ridge projects above the painted lid and catches side light.
        crest = [point(x,lids(x)[1]+weight+.15) for x in [-.96+1.95*t for t in lin(18)]]
        tube(m.part(),crest,lambda t:ry*(.058+.104*sin(pi*t)),
             lambda t:mix(H(brow[name]),ink,.45*t),8,(.22,.35))
    if name in ('Zetaphinx','Pavonode','Budbun','Icosacorn'):
        for i in range(2):
            x = .68+i*.16
            start = lids(x)[1]+weight*.5
            tube(paint,[point(x+t*.29,start+t*(.57-i*.12)) for t in lin(8)],
                 lambda t:ry*.105*(1-t),ink,6)
    # Catchlights follow the visible opening even on a half-closed lid.
    # Squarer glints for faceted eyes, reflected colour for the lower fleck.
    bright = name in EYE_SHINE
    for j in range(2 if bright else 1):
        x = cx + side*iw*(.34 if j else -.26)
        a,b = lids(x)
        y = a+(b-a)*(.22 if j else .72)
        if name=='Vespera' and not j:
            y = .146
        r = min(rx*(.081 if j else .166 if bright else .105), ry*(b-a)*.16)
        p = point(x,y)+Z*rx*.012
        color = mix(light,WHITE,.56) if j else WHITE
        facets = 4 if name in ('Ladybit','Iceray','Icosacorn','Tessaleon') else 14
        ellipsoid(m.part('Glow',ao=0.),p,X*side,Y,Z,r,r*(1.12 if bright else .77),r*.36,
                  lambda x,y,z:color,facets,6)

def decal(m, bvh, origin, target, sdf, ext, color, mat='Fur', lift=.0012, up=V((0,0,1)),
          centre=(0.,0.), n=72, rings=6):
    """Flat marking that follows the skin; sdf(x,y) < 0 inside, star-shaped about centre."""
    loc, nrm = hit(bvh, origin, target)
    X, Y, Z = basis(nrm, up)
    cx, cy = centre; outline = []
    for j in range(n):
        dx, dy = cos(tau*j/n), sin(tau*j/n); lo, hi = 0., ext
        for _ in range(26):
            mid = (lo+hi)/2
            if sdf(cx+mid*dx, cy+mid*dy) < 0: lo = mid
            else: hi = mid
        outline.append((cx+lo*dx, cy+lo*dy))
    p = m.part(mat, closed=False, ao=.6 if mat == 'Fur' else 0.)
    put = lambda x,y: p.add(onto(bvh, loc+X*x+Y*y, Z, lift), color)
    ctr = put(cx, cy)
    rr = [[put(cx+(x-cx)*k/rings, cy+(y-cy)*k/rings) for x,y in outline] for k in range(1,rings+1)]
    for j in range(n):   # wound counter-clockwise in X/Y so the face points out along Z
        jj = (j+1)%n; p.f.append((ctr, rr[0][j], rr[0][jj]))
        for r0,r1 in zip(rr,rr[1:]): p.f.append((r0[j], r1[j], r1[jj], r0[jj]))
    return loc, X, Y, Z

def stick(bvh, pts, axis_of, lift):
    """Project points radially (away from axis_of(p)) onto the outermost skin."""
    out = []
    for p in pts:
        p = V(p); o = axis_of(p); d = (p-o).normalized()
        h = bvh.ray_cast(o+d, -d, 2.)
        out.append(h[0]+h[1]*lift if h[0] else p)
    return out

def box_sdf(x,y,hx,hy):
    qx, qy = abs(x)-hx, abs(y)-hy
    return sqrt(max(qx,0)**2+max(qy,0)**2)+min(max(qx,qy),0)
def plus_sdf(arm, w, rnd):
    return lambda x,y: min(box_sdf(x,y,arm-rnd,w-rnd), box_sdf(x,y,w-rnd,arm-rnd))-rnd


# ---------------------------------------------------------------- assembly / export
def material(kind):
    name = 'Monster'+kind
    if name in bpy.data.materials: return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    try: m.use_nodes = True
    except Exception: pass
    nt = m.node_tree; nodes = nt.nodes
    bsdf = next((n for n in nodes if n.type == 'BSDF_PRINCIPLED'), None) or nodes.new('ShaderNodeBsdfPrincipled')
    out = next((n for n in nodes if n.type == 'OUTPUT_MATERIAL'), None) or nodes.new('ShaderNodeOutputMaterial')
    nt.links.new(bsdf.outputs[0], out.inputs['Surface'])
    vc = nodes.new('ShaderNodeVertexColor'); vc.layer_name = 'Col'
    nt.links.new(vc.outputs['Color'], bsdf.inputs['Base Color'])
    def put(k,v):
        if k in bsdf.inputs: bsdf.inputs[k].default_value = v
    if kind == 'Fur':
        put('Roughness',.7); put('Sheen Weight',.45); put('Sheen Roughness',.4); put('Specular IOR Level',.25)
    elif kind == 'Eye':
        put('Roughness',.06); put('Coat Weight',1.); put('Coat Roughness',.02); put('Specular IOR Level',.9)
    else:
        nt.links.new(vc.outputs['Color'], bsdf.inputs['Emission Color']); put('Emission Strength',1.)
    return m

def assemble(m, anchor, ao_dist, ground=True):
    # Finish before AO so the new layers cast contact shadows on the coat.
    from monster_details import finish
    finish(m)
    verts, faces, cols, mats, smooth, closed, aow = [], [], [], [], [], [], []
    for p in m.parts:
        o = len(verts); verts += p.v; cols += p.c; aow += [p.ao]*len(p.v)
        for f in p.f:
            faces.append(tuple(i+o for i in f)); mats.append(MATS.index(p.mat))
            smooth.append(p.smooth); closed.append(p.closed)
    anchor = V(anchor)
    anchor.z = max(anchor.z, max(v.z for v in verts) + .15)
    if ground:   # rest the lowest point of the creature on z = 0
        dz = min(v.z for v in m.parts[0].v)
        verts = [v-V((0,0,dz)) for v in verts]; anchor.z -= dz
    me = bpy.data.meshes.new(m.name); me.from_pydata(verts, [], faces)
    bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
    bmesh.ops.recalc_face_normals(bm, faces=[bm.faces[i] for i,c in enumerate(closed) if c])
    bm.to_mesh(me); bm.free()
    me.polygons.foreach_set('material_index', mats)
    me.polygons.foreach_set('use_smooth', smooth)
    me.update()
    # Baked ambient occlusion: cosine-weighted hemisphere rays darken creases, armpits, under the head.
    tree = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
    dirs = []
    for i in range(16):
        z = 1-(i+.5)/16; r = sqrt(1-z*z); a = i*2.39996
        dirs.append(V((r*cos(a), r*sin(a), z)))
    wsum, up = sum(d.z for d in dirs), V((0,0,1))
    attr = me.color_attributes.new('Col', 'BYTE_COLOR', 'POINT')
    for i,v in enumerate(me.vertices):
        c = cols[i]
        if aow[i] > 0:
            q = up.rotation_difference(v.normal); o = v.co+v.normal*.003; occ = 0.
            for d in dirs:
                h = tree.ray_cast(o, q@d, ao_dist)
                if h[0]: occ += d.z*(1-h[3]/ao_dist)
            ao = 1-occ/wsum
            c = c*(1-aow[i]*(1-(.42+.58*ao)))
        attr.data[i].color_srgb = (c.x, c.y, c.z, 1.)
    me.color_attributes.active_color = attr
    ob = bpy.data.objects.new(m.name, me); bpy.context.scene.collection.objects.link(ob)
    for k in MATS: me.materials.append(material(k))
    a = bpy.data.objects.new(m.name+'CardAnchor', None)
    a.empty_display_size = .1; a.location = anchor; a.parent = ob
    bpy.context.scene.collection.objects.link(a)
    tris = sum(len(p.vertices)-2 for p in me.polygons)
    print(f"MONSTER {m.name}: {len(me.vertices)} verts, {tris} tris, card anchor {tuple(round(x,2) for x in anchor)}")
    return ob, a

def export(ob, a):
    from monster_motion import rig_motion
    rig, clip = rig_motion(ob)
    OUT.mkdir(parents=True, exist_ok=True)
    for o in bpy.context.scene.objects: o.select_set(False)
    ob.select_set(True); a.select_set(True); rig.select_set(True)
    a.name = 'CardAnchor'   # glTF node name Godot looks for
    bpy.ops.export_scene.gltf(filepath=str(OUT/f'{ob.name.lower()}.glb'), export_format='GLB',
                              use_selection=True, export_vertex_color='ACTIVE',
                              export_materials='EXPORT', export_yup=True,
                              export_animation_mode='ACTIVE_ACTIONS',
                              export_nla_strips_merged_animation_name=clip)
    a.name = ob.name+'CardAnchor'


# ================================================================ Plusling (pawn)
def plusling():
    m = Monster('Plusling')
    cyan, deep, cream, sole = H('93e4f1'), H('52b7d8'), H('fdf8ee'), H('f6c3cd')
    teal, glow, navy = H('2f8fb6'), H('55e6ff'), H('1b2142')
    def col(p, n):
        c = mix(cyan, deep, sstep(.42,.66,p.z))
        face = (p.x/.215)**2+((p.z-.285)/.225)**2         # cream face/belly oval, front only
        c = mix(c, cream, sstep(1.12,.88,face)*sstep(-.04,-.15,p.y))
        c = mix(c, deep, sstep(.27,.33,abs(p.x))*sstep(.36,.30,p.z))   # little paws
        c = mix(c, teal, sstep(.11,.07,p.z)*sstep(.05,.09,abs(p.x)))   # feet
        return mix(c, sole, sstep(.03,.012,p.z)*sstep(-.6,-.9,n.z))   # pink soles
    tilt = lambda s: Euler((0,s*radians(30),0)).to_quaternion()
    elems = [egg((0,0,.335),(.30,.28,.285)), ball((0,-.01,.235),.20)]
    for s in (1,-1):
        elems += [egg((s*.13,-.075,.06),(.08,.105,.05)), egg((s*.29,-.03,.25),(.05,.045,.08),tilt(s))]
    body, bvh = blob('PluslingBlob', elems, .006, 14000, col)
    m.parts.append(body)

    # Sweep each cheek into a curl with two short brow marks.
    for s in (-1,1):
        brow = [V((s*(.074+.059*t),-1,.46+.014*sin(pi*t)-.008*t)) for t in lin(12)]
        tube(m.part(),stick(bvh,brow,lambda p:V((p.x,0,p.z)),.002),lambda t:.006,
             H('306796'),8,(.4,.4))
    # Big glossy night-sky eyes with a cyan glow pooling at the bottom.
    iris = iris_fn(navy, H('2b3870'), H('46d2ea'), navy, size=.44, slit=.84, ring=H('7be6f4'))
    for s in (1,-1):
        eye(m, bvh, (s*.105,-1,.365), (s*.105,0,.365), .052, .072, .029, iris,
            glints=((-.3,.38,.235),(.29,-.39,.102)))
        decal(m, bvh, (s*.62,-.9,.265), (0,0,.285), plus_sdf(.024,.0085,.003), .05, H('ff94b0'))
    # Open smile with a tongue.
    mouth = lambda x,y: max(sqrt((x/.032)**2+((y-.006)/.028)**2)-1, y-.006)
    decal(m, bvh, (0,-1,.262), (0,0,.262), mouth, .06, H('5c2236'), centre=(0,-.008))
    tongue = lambda x,y: max(sqrt((x/.017)**2+((y+.014)/.0105)**2)-1, mouth(x,y)+.002)
    decal(m, bvh, (0,-1,.262), (0,0,.262), tongue, .05, H('ff8fa8'), lift=.0022, centre=(0,-.014))

    fur = m.part('Fur')
    # "+" antenna on a curly stem, ringed by a cowlick.
    stem = catmull([(0,.03,.56),(0,.0,.66),(0,-.035,.735)], 14)
    tube(fur, stem, lambda t: .012-.003*t, teal)
    g = m.part('Glow', ao=0.)
    P = V((0,-.04,.80))
    for a,b in ((P-V((.062,0,0)),P+V((.062,0,0))), (P-V((0,0,.062)),P+V((0,0,.062)))):   # crisp "+" bars
        tube(g, [a.lerp(b,t) for t in lin(16)], lambda t: .016, glow, 14, (.1,.1))
    for x,y in ((-.05,0),(.05,0),(0,.05),(-.03,.035),(.03,.035)):   # cowlick curling forward
        tuft(fur, (x,.02+y,.585), (x*4,-.25+y*5,1), .075, .034, deep, bend=(0,-.05,-.01))
    # "+" tail: two fat cream bars on the rump.
    T0 = V((0,.285,.23))
    for d in (V((.085,0,0)), V((0,0,.085))):
        tube(fur, [(T0-d).lerp(T0+d,t) for t in lin(16)], lambda t: .027, cream, 14, (.2,.2))
    return m, (0,0,1.05), .2, True


# ================================================================ Fractox (knight)
def fractox():
    m = Monster('Fractox')
    violet, dark, cream, sock = H('8f6ddb'), H('5d41a8'), H('f9efe3'), H('3a2961')
    pink, gold = H('f5a9c9'), H('ffd56a')
    def col(p, n):
        c = mix(violet, dark, sstep(.36,.52,p.z)*sstep(-.12,.14,p.y)*sstep(0.,.6,n.z))   # saddle
        c = mix(c, dark, sstep(.79,.85,p.z)*.55)                                          # crown
        muzzle = sstep(-.30,-.36,p.y)*sstep(.668,.635,p.z)
        jaw = sstep(.635,.585,p.z)*sstep(-.2,-.28,p.y)
        cheek = sstep(.11,.155,abs(p.x))*sstep(.675,.625,p.z)*sstep(-.13,-.19,p.y)
        chest = sstep(-.05,-.13,p.y)*sstep(.30,.36,p.z)*sstep(.57,.51,p.z)*sstep(.12,.07,abs(p.x))
        belly = sstep(-.2,-.6,n.z)*sstep(.36,.30,p.z)*sstep(.15,.08,abs(p.x))
        c = mix(c, cream, max(muzzle, jaw, cheek, chest, belly))
        return mix(c, sock, sstep(.145,.115,p.z))                                         # dark socks
    pitch = lambda a: Euler((radians(a),0,0)).to_quaternion()
    elems = [egg((0,.05,.38),(.14,.23,.14),pitch(-6)), ball((0,-.10,.41),.13), ball((0,.21,.37),.13),
             cap((0,-.13,.46),(0,-.18,.58),.085),
             egg((0,-.20,.68),(.19,.17,.16)),
             egg((0,-.355,.615),(.072,.10,.058),pitch(8)),
             egg((0,-.165,.47),(.095,.065,.085))]   # chest fluff
    for s in (1,-1):
        elems += [egg((s*.14,-.23,.61),(.075,.075,.065)),
                  ball((s*.085,-.10,.33),.06), cap((s*.09,-.11,.30),(s*.092,-.14,.07),.042),
                  egg((s*.09,-.165,.035),(.05,.07,.036)),
                  egg((s*.09,.22,.30),(.065,.10,.10)), cap((s*.09,.25,.24),(s*.09,.21,.07),.04),
                  egg((s*.09,.19,.035),(.05,.07,.036))]
    body, bvh = blob('FractoxBlob', elems, .006, 20000, col)
    m.parts.append(body)

    # Amber almond eyes above the muzzle.
    for s in (1,-1):
        portrait_eye(m,bvh,(s*.089,-1,.712),(s*.089,0,.712),.061,.043,V((s,0,0)))
        decal(m,bvh,(s*.096,-1,.775),(s*.096,0,.775),
              lambda x,y: (x/.024)**2+(y/.008)**2-1,.035,cream)
    # Glossy nose, "ω" mouth, glowing "÷" on the brow.
    loc, nrm = hit(bvh, (0,-1,.648), (0,0,.648))
    X,Y,Z = basis(nrm)
    ellipsoid(m.part('Eye', ao=.4), loc-Z*.007, X, Y, Z, .03, .021, .019, lambda x,y,z: H('2b1d3e'))
    axis = lambda p: V((0,-.25,p.z))
    wpts = [(.03*u, -.45, .607-.010*sin(pi*abs(u))) for u in [-1+2*t for t in lin(21)]]
    tube(m.part('Fur', ao=.3), stick(bvh, wpts, axis, .0012), lambda t: .0042, H('3a2453'), 8, (.1,.1))
    tube(m.part('Fur', ao=.3), stick(bvh, [(0,-.45,.632),(0,-.45,.607)], axis, .0012), lambda t: .0042,
         H('3a2453'), 8, (.0,.3))
    for z in (.823,.771):
        decal(m, bvh, (0,-1,z), (0,0,z), lambda x,y: sqrt(x*x+y*y)-.009, .02, gold, 'Glow', .0015)
    decal(m, bvh, (0,-1,.797), (0,0,.797), lambda x,y: box_sdf(x,y,.026,.0008)-.0055, .045, gold, 'Glow', .0015)

    fur = m.part('Fur')
    for s in (1,-1):
        # Tall ears: violet back, pink front, dark tips; a cream tuft inside.
        base, d = V((s*.095,-.17,.79)), V((s*.42,.10,1)).normalized()
        pts = [base+d*.29*t+V((0,.035,0))*t*t for t in lin(16)]
        def sec(t,th):
            w = .082*(1-t)**.85*(1+.3*sin(pi*t)); return (w*cos(th), .032*(1-t)**.7*sin(th))
        def ecol(t,th,p):
            inner = sstep(-.25,-.6,sin(th))*sstep(.92,.62,abs(cos(th)))*sstep(.8,.62,t)*sstep(.04,.14,t)
            return mix(mix(violet, pink, inner), sock, sstep(.68,.78,t))
        loft(fur, pts, sec, 24, ecol, ref=V((1,0,0)))
        tuft(fur, (s*.10,-.20,.80), (s*.3,-.45,1), .1, .021, cream, bend=(0,-.02,0))
        # Spiky cheek ruff.
        for dz,up,ln in ((.035,.2,.1),(-.005,-.08,.115),(-.045,-.36,.09)):   # cheek ruff swept back
            tuft(fur, (s*.15,-.225,.61+dz), (s,.55,up), ln, .04, cream, bend=(0,.03,-.01))
        # Long ear brushes, a three-layer cravat, and gold ankle cuffs.
        for j in range(3):
            tuft(fur,(s*(.12+j*.017),-.195,.85+j*.018),(s*.42,-.19,1),
                 .123-j*.016,.019,lambda t:mix(cream,pink,t))
            tuft(fur,(s*.045,-.184,.509-j*.028),(s*(1.-j*.32),-.56,-1),
                 .154,.041,lambda t:mix(cream,H('cbaae9'),sstep(.62,1,t)),(0,.034,0))
        for y in (-.133,.22):
            tube(fur,[V((s*.092+.044*cos(a),y+.044*sin(a),.118+.009*cos(2*a)))
                      for a in [tau*i/24 for i in range(25)]],lambda t:.006,gold)
    for j in range(5):
        tuft(fur,((j-2)*.025,-.18,.81),(.45,-1,.7),.12-.014*abs(j-2),.027,
             lambda t:mix(dark,H('d3b0ff'),t),bend=(-.016,0,-.054))

    # Two tails part above and below a glowing fraction bar: numerator / denominator.
    def tcol(t,th,p):
        u = t+.045*cos(5*th+4*t)
        c = mix(dark,violet,sstep(.1,.45,t))
        c = mix(c,sock,sstep(.48,.53,u))
        return mix(mix(c,gold,sstep(.54,.57,u)),cream,sstep(.59,.64,u))
    def tsec(t,th):
        r = (.04*(1-t)+.095*sin(pi*t**.8)**.8)*(1+.09*cos(6*th+8*t)); return (r*cos(th), r*sin(th))
    for ctrl in ([(0,.30,.44),(0,.47,.50),(0,.60,.62),(0,.66,.80),(0,.60,.96),(0,.50,1.0)],
                 [(0,.30,.40),(0,.47,.42),(0,.60,.33),(0,.68,.20),(0,.64,.08)]):
        side = 1 if ctrl[0][2] > .42 else -1
        loft(fur, catmull([(side*.071*i,y,z) for i,(_,y,z) in enumerate(ctrl)], 44),
             tsec, 28, tcol, ref=V((1,0,0)))
    bar = [V((-.2,.60,.47)).lerp(V((.2,.60,.47)),t) for t in lin(24)]
    tube(m.part('Glow', ao=0.), bar, lambda t: .025, gold, 16, (.12,.12))
    return m, (0,-.1,1.28), .25, True


# ================================================================ Infinitail (queen, legendary)
def infinitail():
    m = Monster('Infinitail')
    pearl, lilac, gold, pale = H('f7f3ec'), H('dcd5f2'), H('e6b347'), H('fff1c4')
    plate, groove, ember = H('f4d993'), H('c99a3d'), H('f39a4e')
    a, b, z0 = 1.0, .21, 1.35
    def lem(t):   # lemniscate of Bernoulli standing in the x/z plane; strands cross at depth ±b
        s, c = sin(t), cos(t); d = 1+s*s; return V((a*c/d, b*s, z0+a*s*c/d))

    # Head frame: looks forward (-Y), a little inward and down.
    Hc = V((-.22,-.42,z0+.62))
    F = V((.12,-1,-.16)).normalized(); R = F.cross(V((0,0,1))).normalized(); U = R.cross(F)
    rot = Matrix((R,F,U)).transposed().to_quaternion()
    L = lambda x,y,z: Hc+R*x+F*y+U*z

    # Spine: head -> neck -> front crossing, then once round the ∞ to the tail tip.
    C = lem(1.5*pi); Hb = L(0,-.05,-.09)
    neck = bezier(Hb, Hb+V((.05,.12,-.24)), C+V((-.17,-.02,.17)), C, 40)
    body = [lem(1.5*pi+(tau-1.0)*s) for s in lin(400)][1:]
    path = neck+body
    us, Ltot = arclen(path)
    un = us[len(neck)-1]
    def rad(u):
        if u < .25: return .072+.036*sstep(0.,.25,u)
        return .108*((1-u)/.75)**.8
    # Dorsal direction: back of the neck -> +Y at the crossings -> outward on each lobe.
    Dh, Y = V((0,.55,.85)).normalized(), V((0,1,0))
    D = []
    for i,p in enumerate(path):
        if i < len(neck): D.append(Dh.lerp(Y, i/(len(neck)-1)).normalized()); continue
        lc = V((.6*a if p.x > 0 else -.6*a, p.y, z0))
        w = sstep(.05,.32,abs(p.x))
        D.append(((p-lc).normalized()*w+Y*(1-w)).normalized())
    def bsec(t,th):
        r = rad(t)*(1+.07*max(0.,cos(th))**6); return (r*cos(th), r*sin(th))
    def bcol(t,th,p):
        # Scalloped midnight scales graduate to pearl at the belly.
        wave = cos(tau*t*Ltot/.13+1.6*cos(10*th))
        c = mix(H('16385a'),H('32b6be'),.4+.3*wave)
        c = mix(c, pale, sstep(.66,.95,wave)*.62)
        c = mix(c,pearl,sstep(.5,-.28,cos(th)))
        c = mix(c, gold, sstep(.83,.95,cos(th)))                     # dorsal stripe
        band = .5+.5*cos(tau*t*Ltot/.045)
        c = mix(c, mix(plate, groove, band**6), sstep(-.35,-.58,cos(th)))   # belly plates
        return mix(c, gold, sstep(.93,.99,t))
    fur = m.part('Fur')
    pts, T, Us = loft(fur, path, bsec, 32, bcol, U=D)
    W = [t.cross(u) for t,u in zip(T,Us)]
    idx = lambda u: min(range(len(us)), key=lambda i: abs(us[i]-u))

    # Gold crest fins sweep tailward along the outside of the loops.
    fins = m.part('Fur')
    u, step = un+.02, .085/Ltot
    while u < .93:
        i = idx(u); r = rad(u); h = .5*r+.03
        blade(fins, pts[i]+Us[i]*r*.55, Us[i]+T[i]*.85, h, .42*h, .006,
              lambda t: mix(gold, pale, t*.9), T[i], 10)
        u += step
    # Glowing rune rings round the body.
    g = m.part('Glow', ao=0.)
    for u in (.34,.55,.76):
        i = idx(u); r = rad(u)*1.01
        ring = [pts[i]+(Us[i]*cos(k)+W[i]*sin(k))*r for k in [tau*t*1.02 for t in lin(40)]]
        tube(g, ring, lambda t: .0085, H('ffd977'), 8)
    # Tail fan.
    i = len(pts)-1
    for k,ln in ((-.9,.12),(-.45,.16),(0.,.2),(.45,.16),(.9,.12)):
        blade(fins, pts[i]-T[i]*.03, T[i]+Us[i]*k, ln, .04, .006,
              lambda t: mix(gold, pale, sstep(.3,1,t)), Us[i], 10)
    # Feathered neck wings.
    i = idx(un*.45); r = rad(us[i])
    for s in (1,-1):
        S = W[i]*s
        for j,ln in enumerate((.36,.30,.24)):
            d = S*.85+Us[i]*(.45-.25*j)+T[i]*(.3+.35*j)
            blade(fins, pts[i]+S*r*.7, d, ln, .058, .008,
                  lambda t: mix(mix(pearl, gold, sstep(.2,.7,t)), ember, sstep(.85,1,t)*.6), Us[i], 12,
                  bend=-Us[i]*.04)

    # Head: cranium, snout, jaw, brows and cheeks blended as metaballs.
    def hcol(p, n):
        lx, ly, lz = (p-Hc).dot(R), (p-Hc).dot(F), (p-Hc).dot(U)
        c = mix(pearl, plate, sstep(-.045,-.085,lz))                                  # throat
        c = mix(c, gold, sstep(.04,.07,lz)*sstep(.025,.05,abs(lx))*sstep(-.02,.04,ly))  # brows
        c = mix(c, gold, sstep(.035,.015,abs(lx))*sstep(.06,.09,ly)*sstep(-.005,.015,lz))  # snout bridge
        return c
    lr = lambda *xyz: L(*xyz)
    helems = [dict(egg(lr(0,0,0),(.125,.14,.115)), rot=rot), dict(egg(lr(0,-.07,.01),(.11,.11,.10)), rot=rot),
              dict(egg(lr(0,.15,-.035),(.075,.13,.06)), rot=rot), ball(lr(0,.245,-.04),.05),
              dict(egg(lr(0,.10,-.085),(.075,.11,.04)), rot=rot), cap(lr(0,-.04,-.05),lr(0,-.07,-.13),.068)]
    for s in (1,-1):
        helems += [ball(lr(s*.065,.07,.065),.045), ball(lr(s*.085,0,-.05),.055)]
    head, hb = blob('InfinitailHead', helems, .005, 9000, hcol)
    m.parts.insert(0, head)

    for s in (1,-1):
        o, tg = Hc+F*.8+R*s*.45+U*.05, Hc+F*.08+R*s*.065+U*.035
        portrait_eye(m,hb,o,tg,.052,.034,-F,U)
        for j in range(4):
            blade(fins,L(s*.08,-.035,.035-.04*j),R*s-F*.7+U*(.25-.35*j),
                  .28-j*.022,.043,.012,lambda t:mix(H('103350'),H('42dace'),t),U,
                  bend=-F*.15+U*.07)
    # Glowing ∞ on the forehead.
    loc, nrm = hit(hb, Hc+F+U*.13, Hc+F*.05+U*.095)
    X,Yb,Z = basis(nrm, U)
    inf = []
    for t in [tau*k/60 for k in range(62)]:
        s_, c_ = sin(t), cos(t); d = 1+s_*s_
        inf.append(onto(hb, loc+X*(.05*c_/d)+Yb*(.05*s_*c_/d), Z, .002))
    tube(m.part('Glow', ao=0.), inf, lambda t: .005, H('5fe6ff'), 8)
    # Mouth lines and nostrils.
    axis = lambda p: Hc+F*(p-Hc).dot(F)-U*.04
    for s in (1,-1):
        mp = [L(s*(.045+.035*t), .27-.24*t, -.066+.006*t) for t in lin(16)]
        tube(m.part('Fur', ao=.3), stick(hb, mp, axis, .0012), lambda t: .0034, H('6e4a22'), 8, (.15,.3))
        p = stick(hb, [L(s*.022,.272,-.012)], lambda p: Hc+F*.1, 0.)[0]
        Xn,Yn,Zn = basis((p-(Hc+F*.1)), U)
        ellipsoid(m.part('Eye', ao=.4), p-Zn*.002, Xn, Yn, Zn, .0075, .005, .004, lambda x,y,z: H('3a2410'), 12, 8)

    crown = m.part('Fur', smooth=False)   # faceted crystal horns
    hair = m.part('Fur')
    for s in (1,-1):
        horn = catmull([L(s*.06,-.03,.09),L(s*.08,-.12,.18),L(s*.10,-.27,.24),L(s*.11,-.42,.25)], 14)
        loft(crown, horn, lambda t,th: (.03*(1-t)**.9*cos(th), .03*(1-t)**.9*sin(th)), 6,
             lambda t,th,p: mix(gold, pale, t), ref=U)
        horn = catmull([L(s*.09,-.05,.03),L(s*.14,-.13,.06),L(s*.17,-.24,.05)], 10)
        loft(crown, horn, lambda t,th: (.018*(1-t)*cos(th), .018*(1-t)*sin(th)), 6,
             lambda t,th,p: mix(gold, pale, t), ref=U)
        # Long whiskers drifting back, each ending in a glowing bead.
        wh = catmull([L(s*.06,.22,-.05),L(s*.13,.20,-.08),L(s*.25,.08,-.12),L(s*.36,-.08,-.22),
                      L(s*.42,-.20,-.36),L(s*.45,-.28,-.50)], 40)
        tube(hair, wh, lambda t: .008*(1-.6*t), lambda t: mix(gold, pale, t), 8, (.05,0))
        bx,by,bz = basis(wh[-1]-wh[-2], U)
        ellipsoid(m.part('Glow', ao=0.), wh[-1], bx, by, bz, .014, .014, .017, lambda x,y,z: H('ffe9a8'), 12, 8)
    # Mane of feathers fanning back from the crown.
    for k in range(11):
        ph = -1.95+3.9*k/10
        rd = U*cos(ph)+R*sin(ph)
        blade(hair, Hc-F*.06+rd*.07, -F*.9+rd*.65, .27-.06*abs(ph)/1.95, .05, .009,
              lambda t: mix(mix(pearl, gold, sstep(.35,.8,t)), ember, sstep(.88,1,t)*.5),
              F.cross(rd), 12, bend=rd*.03)
    # Halo with eight beads, behind the head.
    hc = Hc-F*.15+U*.10
    halo = [hc+(R*cos(t)+U*sin(t))*.31 for t in [tau*x*1.01 for x in lin(97)]]
    tube(m.part('Glow', ao=0.), halo, lambda t: .0105, H('ffc94a'), 10)
    for k in range(8):
        c = hc+(R*cos(k*pi/4)+U*sin(k*pi/4))*.31
        rd = (c-hc).normalized()
        blade(crown,c-rd*.028,rd,.15 if k%2==0 else .088,.028,.012,
              lambda t:mix(gold,pale,t),F.cross(rd),6)
        ellipsoid(m.part('Glow', ao=0.), c, R, U, F, .021, .021, .021, lambda x,y,z: H('fff0b0'), 12, 8)
    return m, Hc+U*.62, .3, False


# ================================================================ preview
def preview(folder, made):
    folder = Path(folder); folder.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.view_settings.view_transform = 'Standard'
    try: scene.eevee.taa_render_samples = 64
    except Exception: pass
    world = bpy.data.worlds.new('Sky'); scene.world = world
    try: world.use_nodes = True
    except Exception: pass
    bg = next(n for n in world.node_tree.nodes if n.type == 'BACKGROUND')
    bg.inputs['Color'].default_value = (.55,.72,.92,1); bg.inputs['Strength'].default_value = .9
    for nm,rot,e,c in (('Sun',(52,0,-38),3.4,(1,.95,.86)),('Fill',(62,0,150),.9,(.75,.85,1))):
        ld = bpy.data.lights.new(nm,'SUN'); ld.energy = e; ld.color = c; ld.angle = radians(4)
        lo = bpy.data.objects.new(nm, ld); lo.rotation_euler = [radians(x) for x in rot]
        scene.collection.objects.link(lo)
    bpy.ops.mesh.primitive_plane_add(size=60)
    gm = bpy.data.materials.new('Meadow')
    try: gm.use_nodes = True
    except Exception: pass
    gb = next(n for n in gm.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    gb.inputs['Base Color'].default_value = (.17,.32,.09,1); gb.inputs['Roughness'].default_value = .95
    bpy.context.active_object.data.materials.append(gm)
    avatar = []
    try:   # the player avatar for scale
        bpy.ops.import_scene.gltf(filepath=str(ROOT/'godot/assets/characters/Avatar1.glb'))
        for o in bpy.context.selected_objects:
            if o.parent is None: o.location = V((-2.7,.35,0))
        avatar = [o for o in bpy.context.selected_objects]
    except Exception as ex: print("avatar skipped:", ex)

    place = {'Plusling': ((-1.75,0,0),.25), 'Fractox': ((-.85,.05,0),.35), 'Infinitail': ((1.15,.8,0),.12)}
    for name,(ob,_) in made.items():
        ob.location, ob.rotation_euler.z = V(place[name][0]), -place[name][1]
    cd = bpy.data.cameras.new('Cam'); cam = bpy.data.objects.new('Cam', cd)
    scene.collection.objects.link(cam); scene.camera = cam
    def shot(tag, loc, tgt, lens, res):
        cd.lens = lens; cam.location = V(loc)
        cam.rotation_euler = (V(tgt)-V(loc)).to_track_quat('-Z','Y').to_euler()
        scene.render.resolution_x, scene.render.resolution_y = res
        scene.render.filepath = str(folder/f'monsters_{tag}.png')
        bpy.ops.render.render(write_still=True); print("PREVIEW", scene.render.filepath)
    if len(made) == 3:
        shot('lineup', (-.55,-6.4,1.45), (-.55,0,.95), 32, (1600,900))
    views = {'Plusling': [('front',(-.75,-1.55,.62),(0,0,.36),50), ('back',(1.0,1.25,.85),(0,0,.36),50)],
             'Fractox': [('front',(-1.0,-1.85,.95),(0,-.05,.55),50), ('back',(1.5,2.0,1.05),(0,.3,.5),45)],
             'Infinitail': [('front',(-.55,-3.9,1.75),(0,0,1.5),40), ('head',(-1.05,-1.6,2.25),(-.22,-.42,1.98),55)]}
    for o in avatar: o.hide_render = True
    for name,(ob,_) in made.items():
        mw = ob.matrix_world
        for other,(o2,_) in made.items(): o2.hide_render = other != name
        for tag,loc,tgt,lens in views[name]:
            shot(f'{name.lower()}_{tag}', mw@V(loc), mw@V(tgt), lens, (1000,1000))


if __name__ == '__main__':
    sys.path.insert(0, str(Path(__file__).parent))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    only = ARGV[ARGV.index('--only')+1].split(',') if '--only' in ARGV else ['plusling','fractox','infinitail']
    made = {}
    for build in (plusling, fractox, infinitail):
        if build.__name__ not in only: continue
        m, anchor, ao, ground = build()
        ob, a = assemble(m, anchor, ao, ground)
        export(ob, a)
        made[m.name] = (ob, a)
    if '--preview' in ARGV:
        preview(ARGV[ARGV.index('--preview')+1], made)
