"""Title crests: MMO-style ornaments mounted round a Sunvale monster's maths card.

  blender --background --python blender/scripts/generate_title_crests.py [-- --preview <png>]

The existing problem card (task + expression) stays the title plate; these ornaments frame it,
richer for harder problems (tier 1 gets none):
  tier 2  Knight  polished silver, violet enamel, amethysts: swept blade wings, diamond crest.
  tier 3  Queen   gold, crimson enamel, rubies and pearls: layered feather wings, crowned
                  sun medallion with rays, scrolls, jewelled pendant.
Higher ranks for special cards (kingdom_field.gd picks them per species):
  rank 4  Celestial  platinum + sapphire + aquamarine: six seraph wings, star crown, rotating
                     halo of compass stars, sparkle stars orbiting the card.
  rank 5  Eclipse    obsidian + gold + iridescent violet + amber: dragon wings and tail spines,
                     horned eclipse crown with a dragon eye, rotating flame corona, orbiting shards.

Parts are built Z-up facing +Z (Y = image up) in card units (= metres of the unscaled 1.3 m card):
  wing     root at (0,0) = the card's left border at mid height (Godot mirrors it for the right)
  crown    base at (0,0) = middle of the card's top border
  pendant  top  at (0,0) = middle of the card's bottom border
  clasp    centre at (0,0), drawn IN FRONT of the card over each side border
  wing2    lower wing, root as wing;  halo  origin as crown, spins round its centre (behind all)
  orbit    centre at (0,0); the shader circles it round the card, in front
One Cycles render packs every part into godot/assets/ui/title_crests.png (RGBA + a dark outline
added here), a second pass writes title_crests_glow.png (gems 1, enamel ~0.3: what the shader
pulses) and title_crests.json gives each part's atlas uv rect, quad size and anchor, read by
math_problem.gd. --preview composes a mock card with both crests on a daylight sky.
"""
import bpy, bmesh, sys, json
from math import sin, cos, pi, tau, radians, hypot
from pathlib import Path
from mathutils import Vector as V
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/'godot/assets/ui'
ARGV = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
PX = 360            # atlas pixels per card unit (~2x the on-screen size up close)
PAD = .12           # clear margin round each part: room for the outline and the shader's aura
GUTTER = 8          # extra pixels between atlas rects
ATLAS_W = 2048
OUTLINE_PX = 5      # dark sticker outline so the metal reads against Sunvale's bright sky
OUTLINE = np.array([.055, .03, .035])


def clamp(x, a=0., b=1.): return a if x < a else b if x > b else x
def sstep(e0, e1, x):
    t = clamp((x-e0)/(e1-e0)); return t*t*(3-2*t)


# ---------------------------------------------------------------- materials
def material(name, color, metallic=0., rough=.3, coat=0., emit=None, strength=0., glow=0., chased=False):
    """Principled material; `glow` is its value in the glow mask (custom property)."""
    m = bpy.data.materials.new(name)
    try: m.use_nodes = True
    except Exception: pass
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = (*color, 1)
    b.inputs['Metallic'].default_value = metallic
    b.inputs['Roughness'].default_value = rough
    if coat: b.inputs['Coat Weight'].default_value = coat
    if emit:
        b.inputs['Emission Color'].default_value = (*emit, 1)
        b.inputs['Emission Strength'].default_value = strength
    if chased:   # fine hammered relief so flat metal faces catch broken highlights
        tc = nt.nodes.new('ShaderNodeTexCoord'); nz = nt.nodes.new('ShaderNodeTexNoise')
        nz.inputs['Scale'].default_value = 55.; nz.inputs['Detail'].default_value = 3.
        bump = nt.nodes.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = .08
        bump.inputs['Distance'].default_value = .002
        nt.links.new(tc.outputs['Object'], nz.inputs['Vector'])
        nt.links.new(nz.outputs['Fac'], bump.inputs['Height'])
        nt.links.new(bump.outputs['Normal'], b.inputs['Normal'])
    m['glow'] = glow
    return m


def palettes():
    gold = (1., .70, .30)
    # Deep, glossy enamel and gems (low emission: the Godot shader adds the pulsing glow).
    royal = dict(
        metal=material('Gold', gold, 1., .2, chased=True),
        enamel=material('Crimson', (.28, .004, .016), 0., .15, coat=1., emit=(.5, .01, .03), strength=.12, glow=.3),
        gem=material('Ruby', (.55, 0., .02), 0., .03, coat=1., emit=(.9, .02, .06), strength=.9, glow=1.),
        pearl=material('Pearl', (.95, .9, .86), 0., .18, coat=1., glow=.15))
    silver = dict(
        metal=material('Silver', (.86, .88, .95), 1., .16, chased=True),
        enamel=material('Violet', (.09, .015, .3), 0., .15, coat=1., emit=(.2, .05, .6), strength=.15, glow=.3),
        gem=material('Amethyst', (.32, .07, .8), 0., .03, coat=1., emit=(.5, .2, 1.), strength=.9, glow=1.),
        pearl=material('Moonstone', (.86, .9, 1.), 0., .18, coat=1., glow=.15))
    # Rank 4 Celestial: white platinum, gold trim, sapphire enamel, aquamarine diamonds.
    celestial = dict(
        metal=material('Platinum', (.93, .93, .9), 1., .13, chased=True),
        trim=material('PaleGold', (1., .78, .42), 1., .18, chased=True),
        enamel=material('Sapphire', (.015, .07, .42), 0., .12, coat=1., emit=(.1, .3, 1.), strength=.18, glow=.3),
        gem=material('Aquamarine', (.35, .78, 1.), 0., .02, coat=1., emit=(.45, .85, 1.), strength=1., glow=1.),
        pearl=material('Diamond', (.95, .97, 1.), 0., .05, coat=1., glow=.6))
    # Rank 5 Eclipse: glossy obsidian, bright gold, violet enamel (iridescent in Godot), amber eyes.
    eclipse = dict(
        metal=material('Obsidian', (.03, .026, .04), .7, .1, coat=1.),
        trim=material('EclipseGold', (1., .66, .3), 1., .17, chased=True),
        enamel=material('Void', (.3, .06, .52), 0., .12, coat=1., emit=(.5, .12, .95), strength=.22, glow=.3),
        gem=material('Amber', (1., .32, .04), 0., .02, coat=1., emit=(1., .4, .06), strength=1.1, glow=1.),
        pearl=material('Opal', (.86, .82, .96), 0., .1, coat=1., glow=.3))
    return {2: silver, 3: royal, 4: celestial, 5: eclipse}


# ---------------------------------------------------------------- 2D outlines
def area(pts): return .5*sum(pts[i][0]*pts[i-1][1]-pts[i-1][0]*pts[i][1] for i in range(len(pts)))
def mirror(pts): return [(-x, y) for x, y in pts]
def circle(cx, cy, r, n=48, ry=None):
    return [(cx+r*cos(tau*i/n), cy+(ry or r)*sin(tau*i/n)) for i in range(n)]


def blade(spine, width, n=44, t0=0., t1=1.):
    """Closed outline round a spine(t) with half width(t); width 0 at an end makes a point."""
    left, right = [], []
    for k in range(n+1):
        t = t0+(t1-t0)*k/n
        (x, y), (x1, y1), (x2, y2) = spine(t), spine(max(0., t-1e-3)), spine(min(1., t+1e-3))
        tx, ty = x2-x1, y2-y1; ln = hypot(tx, ty) or 1e-9
        nx, ny, w = -ty/ln, tx/ln, max(0., width(t))
        left.append((x+nx*w, y+ny*w)); right.append((x-nx*w, y-ny*w))
    pts = left+right[::-1]
    out = []
    for p in pts:   # drop the doubled points a zero-width tip leaves
        if not out or hypot(p[0]-out[-1][0], p[1]-out[-1][1]) > 1e-5: out.append(p)
    if hypot(out[0][0]-out[-1][0], out[0][1]-out[-1][1]) < 1e-5: out.pop()
    return out


def leaf(wmax, base=.55, tip=2.2):
    """Feather / blade profile: a rounded body tapering to a sharp tip."""
    return lambda t: wmax*(base+(1-base)*sstep(0., .22, t))*max(0., 1-t**tip)**.6


def ray(angle, start, length, bend=0., origin=(0., 0.)):
    """Straight-ish spine from origin; bend curls the tip counter-clockwise."""
    dx, dy = cos(angle), sin(angle)
    return lambda t: (origin[0]+dx*(start+length*t)-dy*bend*length*t*t,
                      origin[1]+dy*(start+length*t)+dx*bend*length*t*t)


def volute(lead_from, centre, r0, turns, sense):
    """Scroll: a lead-in from lead_from to the bottom of a spiral round centre that winds
    `turns` times inward (sense -1 = clockwise). Returns spine(t)."""
    a0 = -pi/2
    start = (centre[0]+r0*cos(a0), centre[1]+r0*sin(a0))
    def sp(t):
        if t < .25:
            u = t/.25
            return (lead_from[0]+(start[0]-lead_from[0])*u, lead_from[1]+(start[1]-lead_from[1])*u)
        u = (t-.25)/.75
        a, r = a0+sense*turns*tau*u, r0*(1-.68*u)
        return (centre[0]+r*cos(a), centre[1]+r*sin(a))
    return sp


def rhombus(cx, cy, w, h, pinch=0., n=10):
    """Diamond with optionally concave (pinch > 0) sides."""
    tips = [(cx, cy+h/2), (cx-w/2, cy), (cx, cy-h/2), (cx+w/2, cy)]
    pts = []
    for i in range(4):
        (ax, ay), (bx, by) = tips[i], tips[(i+1) % 4]
        for k in range(n):
            u = k/n; mx, my = ax+(bx-ax)*u, ay+(by-ay)*u
            s = pinch*sin(pi*u)   # pull the side toward the centre
            pts.append((mx+(cx-mx)*s, my+(cy-my)*s))
    return pts


# ---------------------------------------------------------------- 3D pieces
class Part:
    def __init__(self, tier, kind, pivot=(0., 0.)):
        # pivot: local point the shader spins / swings the part around (default = its origin).
        self.tier, self.kind, self.objs, self.pivot = tier, kind, [], pivot


def slab(part, pts, mat, z=0., depth=.03, bevel=.012, segs=3):
    """Extruded outline with bevelled rim (flat shaded: crisp metal facets)."""
    if area(pts) < 0: pts = pts[::-1]
    n = len(pts)
    verts = [(x, y, z) for x, y in pts]+[(x, y, z+depth) for x, y in pts]
    faces = [list(range(n-1, -1, -1)), list(range(n, 2*n))]
    faces += [[i, (i+1) % n, n+(i+1) % n, n+i] for i in range(n)]
    me = bpy.data.meshes.new('Slab'); me.from_pydata(verts, [], faces); me.validate()
    me.materials.append(mat)
    ob = bpy.data.objects.new('Slab', me); bpy.context.scene.collection.objects.link(ob)
    if bevel:
        mod = ob.modifiers.new('Bevel', 'BEVEL')
        mod.width, mod.segments, mod.limit_method = bevel, segs, 'ANGLE'
        mod.angle_limit, mod.use_clamp_overlap = radians(30), True
    part.objs.append(ob)
    return ob


def ridge(part, spine, width, mat, z=0., depth=.02, slope=.55, n=44, t0=0., t1=1., bevel=.005):
    """Blade with a raised central ridge (height = slope x half width): its two flat facets
    catch the light differently, like a sword or a stylised feather."""
    L, S, R, H = [], [], [], []
    for k in range(n+1):
        t = t0+(t1-t0)*k/n
        (x, y), (x1, y1), (x2, y2) = spine(t), spine(max(0., t-1e-3)), spine(min(1., t+1e-3))
        tx, ty = x2-x1, y2-y1; ln = hypot(tx, ty) or 1e-9
        nx, ny, w = -ty/ln, tx/ln, max(.002, width(t))
        L.append((x+nx*w, y+ny*w)); R.append((x-nx*w, y-ny*w)); S.append((x, y)); H.append(slope*w)
    if area(L+R[::-1]) < 0: L, R = R, L   # keep the outline counter-clockwise
    ring = L+R[::-1]; m = len(ring); n1 = n+1
    verts = [(x, y, z) for x, y in ring]+[(x, y, z+depth) for x, y in ring]
    verts += [(x, y, z+depth+h) for (x, y), h in zip(S, H)]
    u = lambda i: m+i                    # top rim vertex of ring index i
    s = lambda k: 2*m+k                  # ridge vertex k
    r = lambda k: u(m-1-k)               # top rim vertex of R[k]
    faces = [list(range(m-1, -1, -1))]
    faces += [[i, (i+1) % m, u((i+1) % m), u(i)] for i in range(m)]
    for k in range(n):
        faces += [[u(k), u(k+1), s(k+1), s(k)], [r(k+1), r(k), s(k), s(k+1)]]
    faces += [[r(0), u(0), s(0)], [u(n), r(n), s(n)]]
    me = bpy.data.meshes.new('Ridge'); me.from_pydata(verts, [], faces); me.validate()
    me.materials.append(mat)
    ob = bpy.data.objects.new('Ridge', me); bpy.context.scene.collection.objects.link(ob)
    if bevel:
        mod = ob.modifiers.new('Bevel', 'BEVEL')
        mod.width, mod.segments, mod.limit_method = bevel, 2, 'ANGLE'
        mod.angle_limit, mod.use_clamp_overlap = radians(30), True
    part.objs.append(ob)
    return ob


def gem(part, cx, cy, z, rx, mat, ry=None, sides=10, rot=pi/2):
    """Faceted cabochon seen from the front: girdle, star facets and a flat table."""
    ry = ry or rx; h = .5*min(rx, ry); st = tau/sides
    g = [(cx+rx*cos(rot+i*st), cy+ry*sin(rot+i*st), z) for i in range(sides)]
    c = [(cx+.56*rx*cos(rot+(i+.5)*st), cy+.56*ry*sin(rot+(i+.5)*st), z+h) for i in range(sides)]
    s = sides
    faces = [list(range(s-1, -1, -1)), list(range(s, 2*s))]
    for i in range(s):
        j = (i+1) % s
        faces += [[i, j, s+i], [s+i, j, s+j]]
    me = bpy.data.meshes.new('Gem'); me.from_pydata(g+c, [], faces); me.validate()
    me.materials.append(mat)
    ob = bpy.data.objects.new('Gem', me); bpy.context.scene.collection.objects.link(ob)
    part.objs.append(ob)


def bead(part, cx, cy, z, r, mat):
    me = bpy.data.meshes.new('Bead'); bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=r)
    bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    me.materials.append(mat)
    ob = bpy.data.objects.new('Bead', me); ob.location = (cx, cy, z)
    ob.scale.z = .6   # half-sunk into its setting
    bpy.context.scene.collection.objects.link(ob); part.objs.append(ob)


def scroll(part, mat, lead_from, centre, r0, w0, sense, z, turns=.85, depth=.025):
    sp = volute(lead_from, centre, r0, turns, sense)
    slab(part, blade(sp, lambda t: w0*(1-.55*t), n=60), mat, z, depth, .009)
    end = sp(1.)
    bead(part, end[0], end[1], z+depth, w0*.75, mat)


# ---------------------------------------------------------------- designs
# Blades, rays and spikes are ridged (two facets); plaques and medallions are domed slabs.
def wing(tier, P, primaries, secondaries, tail, bend, shape, kind='wing', root_scroll=True):
    """Fan of feathers / blades rising up and out from the root at (0,0) (left wing):
    gold rims round raised enamel panels, short bright coverts, a scroll over the roots."""
    part = Part(tier, kind)
    for i, (a, length, w) in enumerate(primaries):   # each lower feather overlaps the one above
        sp, prof, z = ray(radians(a), .1, length, bend), leaf(w, *shape), i*.03
        ridge(part, sp, prof, P['metal'], z, .02, .55)
        # Same slope, 3 cm in from the rim: the panel sits just proud of the metal everywhere.
        ridge(part, sp, lambda t, p=prof: p(t)-.03, P['enamel'], z+.022, .02, .55, t0=.13, t1=.8, bevel=.003)
    zc = len(primaries)*.03+.02
    for a, length, w in secondaries:   # coverts over the feather bases
        ridge(part, ray(radians(a), .08, length, bend*.7), leaf(w, .6, 1.8), P['metal'], zc, .015, .6)
    if tail:   # flourish sweeping down and curling back up
        a, length, w = tail
        ridge(part, ray(radians(a), .06, length, -.25), leaf(w, .5, 1.6), P['metal'], -.03, .015, .6)
    if root_scroll: scroll(part, P['metal'], (.02, .1), (-.2, .07), .1, .045, -1, zc+.08)
    return part


def royal_crown(P):
    part = Part(3, 'crown')
    c = (0., .33)
    for k in range(9):   # sun rays fanning behind the medallion, long and short in turn
        a = radians(25+k*16.25); long_ray = k % 2 == 0
        ridge(part, ray(a, .2, .56 if long_ray else .38, 0., c),
              lambda t, w=.05 if long_ray else .036: w*(1-t)**.9, P['metal'], 0., .012, .6)
    # Mounting rail along the card's top border, with a crimson inlay.
    rail = [(-.64, .05), (-.53, .1), (.53, .1), (.64, .05), (.53, 0.), (-.53, 0.)]
    slab(part, rail, P['metal'], .04, .03, .014)
    slab(part, [(-.48, .035), (.48, .035), (.48, .065), (-.48, .065)], P['enamel'], .07, .006, .003)
    for s in (1, -1):   # side scrolls flanking the medallion, curling outward
        scroll(part, P['metal'], (s*.2, .12), (s*.43, .25), .11, .045, s, .07)
        bead(part, s*.585, .07, .075, .026, P['pearl'])
    # Medallion: domed gold disc, crimson ring, gold bezel, ruby, ring of beads.
    slab(part, circle(*c, .27, 64), P['metal'], .08, .05, .035, 4)
    slab(part, circle(*c, .205, 64), P['enamel'], .13, .006, .003)
    slab(part, circle(*c, .152, 64), P['metal'], .136, .014, .007)
    gem(part, *c, .15, .125, P['gem'], sides=12)
    for k in range(12):
        a = tau*k/12+pi/12
        bead(part, c[0]+.238*cos(a), c[1]+.238*sin(a), .13, .021, P['metal'])
    # Crown on top: arched band, five spikes tipped with pearls, three rubies.
    band = [(x, .53+.03*(x/.27)**2) for x in np.linspace(-.27, .27, 16)]
    band += [(x, .615+.03*(x/.27)**2) for x in np.linspace(.27, -.27, 16)]
    for x, h in ((-.22, .13), (-.11, .19), (0., .27), (.11, .19), (.22, .13)):
        base = .6+.03*(x/.27)**2
        sp = ray(radians(90-x*60), 0., h, 0., (x, base))
        ridge(part, sp, lambda t: .046*(1-t)**.85, P['metal'], .14, .012, .6)
        tipx, tipy = sp(1.)
        bead(part, tipx, tipy+.012, .17, .03 if x == 0 else .024, P['pearl'])
    slab(part, band, P['metal'], .15, .035, .016)
    for x, r in ((-.135, .028), (0., .036), (.135, .028)):
        gem(part, x, .575+.03*(x/.27)**2, .185, r, P['gem'], sides=8)
    return part


def royal_pendant(P):
    part = Part(3, 'pendant')
    sp = lambda t: (0., .04-.4*t)
    prof = lambda t: .125*max(0., 1-t**1.6)**.8
    ridge(part, sp, prof, P['metal'], 0., .02, .5)
    ridge(part, sp, lambda t: prof(t)-.03, P['enamel'], .022, .02, .5, t0=.1, t1=.74, bevel=.003)
    gem(part, 0., -.11, .08, .055, P['gem'], ry=.072, sides=10)
    for s in (1, -1):
        scroll(part, P['metal'], (s*.06, -.03), (s*.17, .0), .055, .028, s, .06, .8, .02)
    bead(part, 0., -.375, .02, .026, P['pearl'])
    return part


def royal_clasp(P):
    part = Part(3, 'clasp')
    slab(part, rhombus(0., 0., .27, .54, .18), P['metal'], 0., .05, .03, 4)
    slab(part, rhombus(0., 0., .15, .33, .18), P['enamel'], .05, .006, .003)
    gem(part, 0., 0., .056, .058, P['gem'], ry=.075, sides=10)
    for y in (.28, -.28):
        bead(part, 0., y, .03, .024, P['pearl'])
    return part


def knight_crown(P):
    part = Part(2, 'crown')
    c = (0., .3)
    rail = [(-.48, .045), (-.39, .09), (.39, .09), (.48, .045), (.39, 0.), (-.39, 0.)]
    slab(part, rail, P['metal'], 0., .028, .012)
    slab(part, [(-.34, .033), (.34, .033), (.34, .058), (-.34, .058)], P['enamel'], .028, .006, .003)
    for s in (1, -1):
        # Side blades sweeping out and slightly up from the diamond.
        ridge(part, ray(radians(90-s*78), .19, .3, s*.12, c), leaf(.05, .8, 3.), P['metal'], .01, .012, .6)
        scroll(part, P['metal'], (s*.13, .1), (s*.3, .2), .075, .03, s, .03, .8, .02)
    ridge(part, ray(pi/2, .27, .2, 0., c), lambda t: .044*(1-t)**.9, P['metal'], .01, .012, .6)
    bead(part, 0., c[1]+.49, .04, .022, P['pearl'])
    slab(part, rhombus(*c, .46, .58, .12), P['metal'], .05, .05, .032, 4)
    slab(part, rhombus(*c, .31, .41, .12), P['enamel'], .1, .006, .003)
    slab(part, rhombus(*c, .2, .27, .12), P['metal'], .106, .014, .007)
    gem(part, *c, .12, .085, P['gem'], ry=.115, sides=4)
    return part


def knight_pendant(P):
    part = Part(2, 'pendant')
    slab(part, rhombus(0., -.1, .19, .27, .15), P['metal'], 0., .04, .025, 4)
    gem(part, 0., -.1, .04, .05, P['gem'], ry=.07, sides=4)
    bead(part, 0., -.245, .02, .02, P['pearl'])
    return part


def knight_clasp(P):
    part = Part(2, 'clasp')
    slab(part, rhombus(0., 0., .21, .42, .15), P['metal'], 0., .045, .028, 4)
    slab(part, rhombus(0., 0., .13, .28, .15), P['enamel'], .045, .006, .003)
    gem(part, 0., 0., .051, .05, P['gem'], ry=.065, sides=4)
    return part


# ---------------------------------------------------------------- higher ranks (special cards)
def star(cx, cy, r_out, r_in, points, rot=pi/2):
    """Regular star polygon (alternating tip / notch radii)."""
    return [(cx+(r_out if i % 2 == 0 else r_in)*cos(rot+i*pi/points),
             cy+(r_out if i % 2 == 0 else r_in)*sin(rot+i*pi/points)) for i in range(2*points)]


def sparkle(cx, cy, r):
    """Four-point sparkle star (a strongly pinched diamond)."""
    return rhombus(cx, cy, 2*r, 2*r, .42)


def almond(cx, cy, rx, ry, n=14):
    """Pointed eye outline (two arcs meeting at the top and bottom)."""
    right = [(cx+rx*sin(pi*k/n), cy-ry+2*ry*k/n) for k in range(n+1)]
    return right+[(2*cx-x, y) for x, y in right[-2:0:-1]]


def ring(part, c, r, w, mat, z, depth=.012, pieces=4, gap=0.):
    """Annulus built from arc blades (a slab can't hold a hole); `gap` radians between pieces."""
    for k in range(pieces):
        a0, a1 = tau*k/pieces+gap/2, tau*(k+1)/pieces-gap/2
        sp = lambda t, a0=a0, a1=a1: (c[0]+r*cos(a0+(a1-a0)*t), c[1]+r*sin(a0+(a1-a0)*t))
        slab(part, blade(sp, lambda t: w, n=24), mat, z, depth, min(.006, w*.4), 2)


def line(a, b):
    return lambda t: (a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t)


# Rank 4 Celestial: six-winged seraph (upper + lower wings), star medallion under a
# star-tipped crown, a rotating halo of compass stars, sparkle stars orbiting the card.
def celestial_wing(P):
    part = wing(4, P, primaries=[(100, .95, .085), (116, 1.15, .1), (133, 1.28, .11), (150, 1.3, .115),
                                 (167, 1.2, .11), (184, .98, .1), (200, .7, .085)],
                secondaries=[(110, .6, .075), (127, .68, .08), (144, .7, .085), (161, .64, .08), (178, .52, .075)],
                tail=None, bend=.16, shape=(.5, 2.4))
    zc = 7*.03+.02
    for k, a in enumerate((118, 136, 154, 172)):   # gilded third row of short coverts
        ridge(part, ray(radians(a), .06, .3, .1), leaf(.06, .6, 1.6), P['trim'], zc+.05, .012, .6)
    for a in (112, 130, 148, 166, 184):   # aquamarines set along the covert line
        r = .36
        gem(part, r*cos(radians(a))-.02, r*sin(radians(a)), zc+.13, .028, P['gem'], sides=8)
    return part


def celestial_wing2(P):
    # The lower pair, curling outward under the card's side.
    return wing(4, P, primaries=[(200, .7, .08), (215, .78, .085), (230, .7, .08), (245, .54, .07)],
                secondaries=[(208, .38, .065), (223, .4, .065), (238, .34, .06)],
                tail=None, bend=-.12, shape=(.5, 2.4), kind='wing2', root_scroll=False)


def celestial_crown(P):
    part = Part(4, 'crown')
    c = (0., .36)
    rail = [(-.7, .05), (-.58, .11), (.58, .11), (.7, .05), (.58, 0.), (-.58, 0.)]
    slab(part, rail, P['metal'], .04, .03, .014)
    slab(part, [(-.53, .035), (.53, .035), (.53, .065), (-.53, .065)], P['enamel'], .07, .006, .003)
    for x in np.linspace(-.46, .46, 9):
        bead(part, x, .05, .078, .014, P['trim'])
    for s in (1, -1):   # small winged mounts flanking the star
        for k, (a, ln) in enumerate(((38, .44), (58, .38), (78, .3))):
            sp = ray(radians(90-s*a), 0., ln, s*.1, (s*.2, .15))
            ridge(part, sp, leaf(.045, .6, 2.), P['metal'], .07+k*.02, .012, .6)
            ridge(part, sp, lambda t: leaf(.045, .6, 2.)(t)-.02, P['enamel'], .084+k*.02, .01, .6, t0=.15, t1=.7, bevel=.002)
        bead(part, s*.63, .07, .085, .025, P['pearl'])
    # Eight-point star medallion: platinum star, sapphire star, gold bezel, aquamarine.
    slab(part, star(*c, .34, .17, 8), P['metal'], .15, .045, .02, 3)
    slab(part, star(*c, .26, .13, 8, pi/2+pi/8), P['trim'], .2, .01, .004, 2)
    slab(part, star(*c, .22, .1, 8), P['enamel'], .212, .006, .003)
    slab(part, circle(*c, .12, 48), P['trim'], .22, .018, .008)
    gem(part, *c, .24, .1, P['gem'], sides=12)
    # Crown band above the star: seven slender spikes tipped with sparkle stars.
    band = [(x, .6+.025*(x/.3)**2) for x in np.linspace(-.3, .3, 16)]
    band += [(x, .68+.025*(x/.3)**2) for x in np.linspace(.3, -.3, 16)]
    for x, h in ((-.27, .14), (-.18, .2), (-.09, .27), (0., .36), (.09, .27), (.18, .2), (.27, .14)):
        base = .66+.025*(x/.3)**2
        sp = ray(radians(90-x*70), 0., h, 0., (x, base))
        ridge(part, sp, lambda t: .03*(1-t)**.8, P['metal'], .2, .01, .6)
        tx, ty = sp(1.)
        r = .055 if x == 0 else .036
        slab(part, sparkle(tx, ty+r*.5, r), P['trim'], .23, .012, .004, 2)
        bead(part, tx, ty+r*.5, .245, r*.3, P['pearl'])
    slab(part, band, P['metal'], .24, .03, .014)
    for x in (-.2, -.1, 0., .1, .2):
        gem(part, x, .64+.025*(x/.3)**2, .27, .026 if x else .034, P['gem'], sides=8)
    return part


def celestial_halo(P):
    c = (0., .36)
    part = Part(4, 'halo', pivot=c)
    ring(part, c, .52, .02, P['metal'], 0., .014, 4, .16)
    ring(part, c, .45, .007, P['trim'], 0., .008, 8, .05)
    for k in range(4):   # compass stars at the ring's joints
        a = tau*k/4
        x, y = c[0]+.52*cos(a), c[1]+.52*sin(a)
        slab(part, sparkle(x, y, .09), P['trim'], .02, .014, .005, 2)
        gem(part, x, y, .036, .024, P['gem'], sides=8)
    for k in range(8):   # diamonds between them, and fine outward ticks
        a = tau*k/8+tau/16
        gem(part, c[0]+.52*cos(a), c[1]+.52*sin(a), .016, .018, P['pearl'], sides=8)
    for k in range(24):
        a = tau*k/24+tau/48
        ridge(part, ray(a, .565, .07 if k % 2 else .045, 0., c), lambda t: .01*(1-t), P['trim'], 0., .006, .5, n=8, bevel=0)
    return part


def celestial_pendant(P):
    part = Part(4, 'pendant')
    for y in (-.03, -.065):
        bead(part, 0., y, .02, .018, P['trim'])
    for s in (1, -1):   # little feathers flaring under the star
        ridge(part, ray(radians(270+s*48), .06, .22, s*.15, (0., -.17)), leaf(.04, .6, 2.), P['metal'], 0., .01, .6)
    slab(part, sparkle(0., -.18, .14), P['metal'], .02, .04, .02, 3)
    slab(part, sparkle(0., -.18, .085), P['enamel'], .06, .006, .003)
    gem(part, 0., -.18, .07, .04, P['gem'], sides=10)
    bead(part, 0., -.33, .03, .02, P['trim'])
    gem(part, 0., -.41, .03, .042, P['pearl'], ry=.065, sides=8)   # hanging teardrop diamond
    return part


def celestial_clasp(P):
    part = Part(4, 'clasp')
    slab(part, star(0., 0., .2, .1, 8), P['metal'], 0., .045, .02, 3)
    slab(part, star(0., 0., .14, .07, 8, pi/2+pi/8), P['enamel'], .045, .006, .003)
    slab(part, circle(0., 0., .075, 32), P['trim'], .051, .014, .006)
    gem(part, 0., 0., .065, .058, P['gem'], sides=10)
    for y in (.26, -.26):
        slab(part, sparkle(0., y, .05), P['trim'], .02, .012, .004, 2)
    return part


def celestial_orbit(P):
    part = Part(4, 'orbit')
    slab(part, sparkle(0., 0., .1), P['trim'], 0., .016, .006, 2)
    slab(part, sparkle(0., 0., .055), P['metal'], .016, .01, .004, 2)
    gem(part, 0., 0., .026, .02, P['gem'], sides=8)
    return part


# Rank 5 Eclipse: obsidian dragon wings with iridescent membranes and gold talons, horned
# crown round an eclipsed sun with a dragon eye and a "diamond ring" flare, a corona of
# swirling flames rotating behind it, amber shards orbiting the card.
def eclipse_wing(P):
    part = Part(5, 'wing')
    wrist = (-.32, .4)
    fingers = [(85, .86), (114, 1.02), (143, .98), (172, .82), (200, .6)]
    tips = [(wrist[0]+l*cos(radians(a)), wrist[1]+l*sin(radians(a))) for a, l in fingers]
    def scallop(a, b, pull, n=8):
        pts = []
        for k in range(1, n):
            u = k/n; x, y = a[0]+(b[0]-a[0])*u, a[1]+(b[1]-a[1])*u
            s = pull*sin(pi*u)
            pts.append((x+(wrist[0]-x)*s, y+(wrist[1]-y)*s))
        return pts
    mem = [(0., 0.), wrist]
    for i, t in enumerate(tips):
        mem.append(t)
        mem += scallop(t, tips[i+1], .2) if i+1 < len(tips) else scallop(t, (0., 0.), .14)
    slab(part, mem, P['enamel'], 0., .014, .006, 2)
    for i in range(len(fingers)-1):   # dark veins through each membrane panel
        a = radians((fingers[i][0]+fingers[i+1][0])/2)
        ridge(part, ray(a, .12, .5*min(fingers[i][1], fingers[i+1][1]), .08, wrist),
              lambda t: .012*(1-t), P['metal'], .014, .006, .5, n=16, bevel=0)
    ridge(part, line((0., 0.), wrist), lambda t: .055-.02*t, P['metal'], .02, .02, .55)   # arm
    for (a, l), t in zip(fingers, tips):
        sp = ray(radians(a), .03, l-.03, .05, wrist)
        ridge(part, sp, lambda t: .036*(1-.7*t), P['metal'], .03, .016, .55)
        ridge(part, sp, lambda t: .009*(1-.6*t), P['trim'], .055, .006, .5, t0=.08, t1=.9, bevel=0)
        ridge(part, ray(radians(a), l, .12, .4, wrist), lambda t: .016*(1-t), P['trim'], .03, .012, .6, n=12)
    ridge(part, ray(radians(65), .03, .22, .55, wrist), lambda t: .036*(1-t)**.8, P['trim'], .06, .015, .6)   # wrist claw
    bead(part, *wrist, .08, .05, P['trim'])
    gem(part, *wrist, .1, .032, P['gem'], sides=8)
    slab(part, circle(-.04, .04, .1, 32), P['metal'], .06, .04, .025, 3)   # shoulder boss
    gem(part, -.04, .04, .1, .045, P['gem'], ry=.06, sides=8)
    return part


def eclipse_wing2(P):
    # Curved obsidian spines under the card's side, curling outward like a tail.
    part = Part(5, 'wing2')
    for k, (a, l) in enumerate(((210, .66), (230, .54), (250, .4))):
        sp = ray(radians(a), .04, l, -.32)
        ridge(part, sp, leaf(.06, .7, 1.4), P['metal'], k*.025, .018, .55)
        ridge(part, sp, lambda t: leaf(.06, .7, 1.4)(t)*.25, P['trim'], k*.025+.03, .006, .5, t0=.1, t1=.85, bevel=0)
    bead(part, -.03, -.03, .1, .04, P['trim'])
    return part


def eclipse_crown(P):
    part = Part(5, 'crown')
    c = (0., .38)
    rail = [(-.66, .05), (-.55, .11), (.55, .11), (.66, .05), (.55, 0.), (-.55, 0.)]
    slab(part, rail, P['metal'], .04, .03, .014)
    slab(part, [(-.5, .038), (.5, .038), (.5, .062), (-.5, .062)], P['trim'], .07, .005, .002)
    for s in (1, -1):
        # Great horns curling inward over the sun, ringed with gold; short horns below them.
        for ang, ln, w, bend, z in ((35, .74, .085, .55, .1), (62, .42, .06, .4, .07)):
            sp = ray(radians(90-s*ang), 0., ln, s*bend, (s*.2, .1))
            ridge(part, sp, leaf(w, .95, 1.3), P['metal'], z, .02, .55)
            ridge(part, sp, lambda t, w=w: leaf(w, .95, 1.3)(t)*.22, P['trim'], z+.04, .006, .5, t0=.05, t1=.8, bevel=0)
            for t in (.22, .42, .62):
                x, y = sp(t); bead(part, x, y, z+.05, w*.42*(1-t*.6), P['trim'])
        scroll(part, P['trim'], (s*.24, .12), (s*.48, .2), .09, .036, s, .08)
        bead(part, s*.6, .07, .08, .024, P['pearl'])
    # Eclipsed sun: domed obsidian disc inside a glowing amber ring, dragon eye, ring flare.
    slab(part, circle(*c, .26, 64), P['metal'], .14, .05, .035, 4)
    ring(part, c, .278, .018, P['gem'], .15, .02, 2)
    slab(part, almond(c[0], c[1], .1, .17), P['enamel'], .19, .008, .003)
    gem(part, c[0], c[1], .2, .03, P['gem'], ry=.13, sides=10)   # slit pupil
    for x, y, r in ((.2, .58, .045), (-.07, .2, .016), (.09, .17, .012)):
        bead(part, x, y, .2, r, P['pearl'])   # "diamond ring" flare + glints
    for x, h in ((-.1, .14), (0., .2), (.1, .14)):   # fangs topping the disc
        sp = ray(pi/2, 0., h, 0., (x, c[1]+.25))
        ridge(part, sp, lambda t: .035*(1-t)**.8, P['metal'], .12, .014, .6)
        tx, ty = sp(1.); bead(part, tx, ty+.01, .14, .02, P['gem'])
    return part


def eclipse_halo(P):
    c = (0., .38)
    part = Part(5, 'halo', pivot=c)
    ring(part, c, .31, .016, P['trim'], 0., .012, 4)
    for k in range(20):   # swirling corona flames, gold and iridescent in turn
        a = tau*k/20
        long_ray = k % 2 == 0
        ridge(part, ray(a, .3, .27 if long_ray else .17, .35, c), leaf(.045 if long_ray else .035, .9, 1.2),
              P['trim'] if long_ray else P['enamel'], .0 if long_ray else .015, .01, .6, n=20)
    for k in range(10):
        a = tau*k/10+tau/40
        bead(part, c[0]+.36*cos(a), c[1]+.36*sin(a), .03, .016, P['gem'])
    return part


def eclipse_pendant(P):
    part = Part(5, 'pendant')
    for y in (-.03, -.07, -.11):
        bead(part, 0., y, .02, .02, P['trim'])
    for s in (1, -1):   # fangs flaring from the shard's shoulders
        ridge(part, ray(radians(270+s*35), .0, .2, -s*.3, (s*.1, -.2)), leaf(.035, .8, 1.3), P['trim'], .0, .012, .6)
    slab(part, rhombus(0., -.3, .32, .44, .1), P['trim'], .0, .03, .015, 3)
    slab(part, rhombus(0., -.3, .26, .38, .1), P['metal'], .03, .04, .025, 3)
    slab(part, almond(0., -.3, .065, .11), P['enamel'], .07, .006, .003)
    gem(part, 0., -.3, .077, .02, P['gem'], ry=.085, sides=8)
    ridge(part, ray(-pi/2, .52, .13, 0.), lambda t: .03*(1-t), P['trim'], .0, .012, .6)
    return part


def eclipse_clasp(P):
    part = Part(5, 'clasp')
    slab(part, rhombus(0., 0., .3, .56, .16), P['trim'], 0., .03, .015, 3)
    slab(part, rhombus(0., 0., .24, .48, .16), P['metal'], .03, .04, .025, 3)
    ring(part, (0., 0.), .085, .012, P['trim'], .07, .012, 2)
    gem(part, 0., 0., .08, .072, P['gem'], sides=12)
    for y in (.3, -.3):   # gold talon tips
        ridge(part, ray(pi/2 if y > 0 else -pi/2, .0, .1, .5, (0., y)), lambda t: .03*(1-t), P['trim'], .02, .01, .6, n=12)
    return part


def eclipse_orbit(P):
    part = Part(5, 'orbit')
    slab(part, rhombus(0., 0., .13, .22, .22), P['trim'], 0., .016, .006, 2)
    slab(part, rhombus(0., 0., .09, .16, .22), P['enamel'], .016, .008, .003, 2)
    gem(part, 0., 0., .026, .022, P['gem'], ry=.04, sides=6)
    return part


# Per-rank extras for math_problem.gd: aura tint, iridescent enamel, orbit (extra x / y radius
# beyond the card border, radians per second), halo spin (radians per second).
RANK_FX = {
    4: {'aura': [.55, .85, 1.], 'orbit_path': [.32, .42, .55], 'spin': .12},
    5: {'aura': [.8, .35, 1.], 'iridescence': 1., 'orbit_path': [.36, .46, -.42], 'spin': -.2},
}


def build():
    P = palettes()
    return [
        celestial_wing(P[4]), celestial_wing2(P[4]), celestial_crown(P[4]), celestial_halo(P[4]),
        celestial_pendant(P[4]), celestial_clasp(P[4]), celestial_orbit(P[4]),
        eclipse_wing(P[5]), eclipse_wing2(P[5]), eclipse_crown(P[5]), eclipse_halo(P[5]),
        eclipse_pendant(P[5]), eclipse_clasp(P[5]), eclipse_orbit(P[5]),
        wing(3, P[3], primaries=[(108, 1.0, .1), (127, 1.2, .118), (147, 1.24, .125), (167, 1.08, .118), (188, .8, .1)],
             secondaries=[(118, .52, .085), (138, .56, .09), (158, .5, .085), (178, .4, .08)],
             tail=(214, .5, .05), bend=.13, shape=(.55, 2.2)),
        royal_crown(P[3]), royal_pendant(P[3]), royal_clasp(P[3]),
        # Knight blades: straighter, broad until near the sharp tip.
        wing(2, P[2], primaries=[(120, .78, .1), (146, .9, .11), (172, .76, .1), (196, .5, .085)],
             secondaries=[(133, .4, .075), (159, .38, .075)], tail=None, bend=.06, shape=(.8, 4.)),
        knight_crown(P[2]), knight_pendant(P[2]), knight_clasp(P[2]),
    ]


# ---------------------------------------------------------------- atlas layout + render
def bounds(objs):
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    pts = [o.matrix_world@V(c) for o in objs for c in o.evaluated_get(dg).bound_box]
    return (min(p.x for p in pts), min(p.y for p in pts)), (max(p.x for p in pts), max(p.y for p in pts))


def pack(parts):
    """Shelf-pack every part's padded bounds into the atlas; move its objects there."""
    items = []
    for part in parts:
        (x0, y0), (x1, y1) = bounds(part.objs)
        w, h = int(np.ceil((x1-x0+2*PAD)*PX)), int(np.ceil((y1-y0+2*PAD)*PX))
        items.append((part, (x0, y0, x1, y1), w, h))
    items.sort(key=lambda it: -it[3])
    x = y = shelf = 0
    for it in items:
        if x+it[2] > ATLAS_W: x, y, shelf = 0, y+shelf+GUTTER, 0
        it[0].rect = (x, y, it[2], it[3])   # pixels, top-down
        x, shelf = x+it[2]+GUTTER, max(shelf, it[3])
    H = (y+shelf+63)//64*64
    layout = {'px_per_unit': PX, 'atlas': [ATLAS_W, H]}
    for part, (x0, y0, x1, y1), w, h in items:
        rx, ry, _, _ = part.rect
        # Rect centre in world units (camera centred on the atlas, Y up).
        cx, cy = (rx+w/2-ATLAS_W/2)/PX, (H/2-(ry+h/2))/PX
        bx, by = (x0+x1)/2, (y0+y1)/2
        for o in part.objs: o.location += V((cx-bx, cy-by, 0))
        entry = {'uv': [rx/ATLAS_W, ry/H, w/ATLAS_W, h/H], 'size': [w/PX, h/PX],
                 'anchor': [round(-bx, 5), round(-by, 5)],   # local origin seen from the quad centre
                 'hinge': [round(part.pivot[0]-bx, 5), round(part.pivot[1]-by, 5)]}   # spin / swing centre
        if part.kind == 'pendant': entry['drop'] = round(-y0, 5)   # reach below the card border
        layout.setdefault(str(part.tier), {})[part.kind] = entry
    for rank, fx in RANK_FX.items():
        layout[str(rank)].update(fx)
    return layout


def studio(scene):
    """Directional lighting only, so every atlas cell is lit the same: a vertical
    gradient world (bright above, dark below) gives the metal its bulk, two sun lamps
    give the bevels their glints."""
    world = bpy.data.worlds.new('Studio'); scene.world = world
    try: world.use_nodes = True
    except Exception: pass
    nt = world.node_tree
    bg = next(n for n in nt.nodes if n.type == 'BACKGROUND')
    tc = nt.nodes.new('ShaderNodeTexCoord'); sep = nt.nodes.new('ShaderNodeSeparateXYZ')
    mr = nt.nodes.new('ShaderNodeMapRange'); ramp = nt.nodes.new('ShaderNodeValToRGB')
    mr.inputs['From Min'].default_value, mr.inputs['From Max'].default_value = -1., 1.
    nt.links.new(tc.outputs['Generated'], sep.inputs['Vector'])
    nt.links.new(sep.outputs['Y'], mr.inputs['Value'])
    nt.links.new(mr.outputs['Result'], ramp.inputs['Fac'])
    nt.links.new(ramp.outputs['Color'], bg.inputs['Color'])
    els = ramp.color_ramp.elements
    stops = [(0., (.01, .008, .006)), (.36, (.05, .04, .03)), (.5, (.34, .3, .26)), (.6, (.7, .66, .6)),
             (.75, (1.05, 1., .94)), (.9, (1.15, 1.1, 1.05)), (1., (.9, .9, .95))]   # tops ~1: gold stays gold
    els[0].position, els[0].color = stops[0][0], (*stops[0][1], 1)
    els[1].position, els[1].color = stops[-1][0], (*stops[-1][1], 1)
    for pos, col in stops[1:-1]:
        e = els.new(pos); e.color = (*col, 1)
    bg.inputs['Strength'].default_value = 1.
    for name, d, energy, col in (('Key', (-.35, .75, .6), 2.4, (1., .97, .9)),
                                 ('Fill', (.65, -.15, .75), 1.4, (.9, .92, 1.)),
                                 ('Kick', (.1, -.8, .55), .8, (1., .85, .7))):
        ld = bpy.data.lights.new(name, 'SUN'); ld.energy = energy; ld.color = col; ld.angle = radians(28)   # wide discs: a flat facet never fills with one blown-out glint
        lo = bpy.data.objects.new(name, ld)
        lo.rotation_euler = V(d).normalized().to_track_quat('Z', 'Y').to_euler()
        scene.collection.objects.link(lo)


def render(scene, layout, path, mask=False):
    W, H = layout['atlas']
    scene.render.resolution_x, scene.render.resolution_y = W, H
    scene.render.resolution_percentage = 50 if mask else 100
    scene.render.film_transparent = not mask
    scene.cycles.samples = 16 if mask else 160
    scene.cycles.use_denoising = not mask
    s = scene.render.image_settings
    s.file_format, s.color_mode, s.color_depth = 'PNG', 'BW' if mask else 'RGBA', '8'
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def to_mask(scene):
    """Swap every material for a flat emission of its `glow` value; black world."""
    cache = {}
    for ob in scene.objects:
        if ob.type != 'MESH': continue
        for slot in ob.material_slots:
            g = float(slot.material.get('glow', 0.))
            if g not in cache:
                m = bpy.data.materials.new(f'Mask{g}')
                try: m.use_nodes = True
                except Exception: pass
                nt = m.node_tree; nt.nodes.clear()
                em = nt.nodes.new('ShaderNodeEmission'); outn = nt.nodes.new('ShaderNodeOutputMaterial')
                em.inputs['Color'].default_value = (g, g, g, 1)
                nt.links.new(em.outputs['Emission'], outn.inputs['Surface'])
                cache[g] = m
            slot.material = cache[g]
    bg = next(n for n in scene.world.node_tree.nodes if n.type == 'BACKGROUND')
    for l in list(bg.inputs['Color'].links): scene.world.node_tree.links.remove(l)
    bg.inputs['Color'].default_value = (0, 0, 0, 1)


def load(path):
    img = bpy.data.images.load(str(path))
    w, h = img.size; px = np.empty(w*h*4, np.float32); img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    return px.reshape(h, w, 4)   # bottom row first


def save(arr, path):
    h, w = arr.shape[:2]
    img = bpy.data.images.new(Path(path).stem, w, h, alpha=True)
    img.pixels.foreach_set(np.ascontiguousarray(arr, np.float32).ravel())
    img.filepath_raw, img.file_format = str(path), 'PNG'
    img.save(); bpy.data.images.remove(img)


def dilate(a, r):
    d = a.copy()
    for i in range(r):
        m = d.copy()
        m[1:] = np.maximum(m[1:], d[:-1]); m[:-1] = np.maximum(m[:-1], d[1:])
        m[:, 1:] = np.maximum(m[:, 1:], d[:, :-1]); m[:, :-1] = np.maximum(m[:, :-1], d[:, 1:])
        if i % 2:   # diagonals every other step: a rounder outline
            m[1:, 1:] = np.maximum(m[1:, 1:], d[:-1, :-1]); m[:-1, :-1] = np.maximum(m[:-1, :-1], d[1:, 1:])
            m[1:, :-1] = np.maximum(m[1:, :-1], d[:-1, 1:]); m[:-1, 1:] = np.maximum(m[:-1, 1:], d[1:, :-1])
        d = m
    return d


def outline(arr):
    """Composite a dark rim under the art (straight alpha in, straight alpha out)."""
    a = arr[..., 3]
    d = dilate(a, OUTLINE_PX)
    d = (d+np.roll(d, 1, 0)+np.roll(d, -1, 0)+np.roll(d, 1, 1)+np.roll(d, -1, 1))/5   # soften 1 px
    rim = d*(1-a)
    out_a = a+rim
    rgb = (arr[..., :3]*a[..., None]+OUTLINE*rim[..., None])/np.maximum(out_a, 1e-6)[..., None]
    return np.dstack([rgb, out_a])


# ---------------------------------------------------------------- preview mock-up
def preview(path, atlas, layout):
    """Mock card (3.2 units wide) with each tier's crest, on a daylight sky gradient."""
    H = atlas.shape[0]
    cw, ch = 3.2, 1.3
    cols, rows = int(8.6*PX), int(3.5*PX)
    y = np.linspace(0, 1, rows*4)[:, None, None]
    canvas = np.broadcast_to(np.array([.75, .86, .97])*(1-y*.35)+np.array([.25, .45, .75])*y*.35,
                             (rows*4, cols, 3)).copy()

    def paste(img, cx, cy, flip):
        if flip: img = img[:, ::-1]
        h, w = img.shape[:2]
        x0, y0 = int(round(cx*PX-w/2)), int(round(cy*PX-h/2))
        sub = canvas[y0:y0+h, x0:x0+w]
        al = img[:sub.shape[0], :sub.shape[1], 3:4]
        sub[:] = sub*(1-al)+img[:sub.shape[0], :sub.shape[1], :3]*al

    def cell(entry):
        u, v, du, dv = entry['uv']
        x0, w = int(round(u*ATLAS_W)), int(round(du*ATLAS_W))
        top, h = int(round(v*H)), int(round(dv*H))
        return atlas[H-top-h:H-top, x0:x0+w]   # atlas rows are bottom-up

    def card(ox, oy, tint):
        hh, ww = int(ch*PX), int(cw*PX)
        yy, xx = np.mgrid[0:hh, 0:ww].astype(np.float32)
        p = np.dstack([(xx-ww/2)/PX, (yy-hh/2)/PX])
        b = np.array([cw/2-.12, ch/2-.12])
        q = np.abs(p)-b+.12
        d = np.linalg.norm(np.maximum(q, 0), axis=2)+np.minimum(q.max(2), 0)-.12
        inside = (d < 0).astype(np.float32)
        line = (np.abs(d) < .012).astype(np.float32)
        glow = np.clip(1-np.maximum(d, 0)/.12, 0, 1)**2*(1-inside)*.5
        fill = np.array([.1, .05, .2])
        rgba = np.zeros((hh, ww, 4), np.float32)
        rgba[..., :3] = np.where(line[..., None] > 0, tint, np.where(inside[..., None] > 0, fill, tint))
        rgba[..., 3] = np.maximum(np.maximum(inside*.66, line), glow)
        for ty, tw, th in ((.31, 1.2, .1), (-.12, 1.9, .2)):   # stand-ins for the task / expression text
            m = (np.abs(p[..., 1]-ty) < th/2) & (np.abs(p[..., 0]) < tw/2)
            rgba[m, :3] = .95; rgba[m, 3] = 1.
        paste(rgba, ox, oy, False)

    for row, (tier, tint) in enumerate(((2, np.array([.95, .45, 1.])), (3, np.array([1., .78, .32])),
                                        (4, np.array([1., .78, .32])), (5, np.array([1., .78, .32])))):
        L = layout[str(tier)]
        ox, oy = cols/PX/2, (row+.5)*rows/PX-.25   # canvas rows are bottom-up: rank 5 on top
        hx, hy, mid = cw/2-.12, ch/2-.12, oy
        def at(kind, px_, py_, flip):
            if kind not in L: return
            a = L[kind]['anchor']
            paste(cell(L[kind]), px_-(-a[0] if flip else a[0]), py_-a[1], flip)
        at('halo', ox, mid+hy, False)
        at('wing2', ox-hx, mid, False); at('wing2', ox+hx, mid, True)
        at('wing', ox-hx, mid, False); at('wing', ox+hx, mid, True)
        at('crown', ox, mid+hy, False); at('pendant', ox, mid-hy, False)
        card(ox, oy, tint)
        at('clasp', ox-hx, mid, False); at('clasp', ox+hx, mid, True)
        if 'orbit' in L:   # three orbit stops, as the shader would place them
            ex, ey = L['orbit_path'][0]+hx, L['orbit_path'][1]+hy
            for k in range(3):
                a = .5+tau*k/3
                paste(cell(L['orbit']), ox+ex*cos(a), mid+ey*sin(a), False)
    save(np.dstack([canvas, np.ones(canvas.shape[:2])]), path)
    print("PREVIEW", path)


if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.use_adaptive_sampling = True
    scene.render.filter_size = 1.0   # crisp edges (the atlas is downsampled on screen anyway)
    scene.view_settings.view_transform = 'Standard'
    OUT.mkdir(parents=True, exist_ok=True)
    parts = build()
    layout = pack(parts)
    W, H = layout['atlas']
    cd = bpy.data.cameras.new('Cam'); cd.type = 'ORTHO'; cd.ortho_scale = max(W, H)/PX   # Blender fits the larger side
    cam = bpy.data.objects.new('Cam', cd); cam.location = (0, 0, 5)
    scene.collection.objects.link(cam); scene.camera = cam
    studio(scene)
    atlas_png = OUT/'title_crests.png'
    render(scene, layout, atlas_png)
    atlas = outline(load(atlas_png))
    save(atlas, atlas_png)
    to_mask(scene)
    render(scene, layout, OUT/'title_crests_glow.png', mask=True)
    (OUT/'title_crests.json').write_text(json.dumps(layout, indent=1))
    print("ATLAS", W, H, "->", OUT)
    if '--preview' in ARGV:
        preview(ARGV[ARGV.index('--preview')+1], atlas, layout)
