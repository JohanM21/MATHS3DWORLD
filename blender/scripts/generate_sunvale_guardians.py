"""Sunvale's nine new encounters. Run in Blender with -- --only pipplet,flurrit
to rebuild selected species. Z up, face -Y, scales and realms in kingdom_field.gd.
"""
import sys
from pathlib import Path
from math import sin, cos, pi, tau, copysign
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
import generate_monsters as gm
from generate_monsters import (Monster, V, H, mix, sstep, lin, catmull, loft, tube,
    ellipsoid, assemble, export, bpy, ARGV, blob, egg, cap)
from generate_kingdom_species import (UP, FRONT, BACK, RIGHT, SIDES, mir, bvh_of,
    crown, eyes, stroke, dot, circle, interp)

# Opening, gaze, iris, pupil, sclera, iris ramp, liner. All paint is projected
# onto the bare facial surface before adding the brows, muzzle or head plumage.
gm.EYE_STYLES.update({
    'Pipplet':  (.13,.74,.85,-.06,.84,.91,.43,.57,'37203b','521e2b','ffac46',.135),
    'Quillip':  (.18,.48,.78,-.09,.70,.9,.27,.54,'fff5db','312075','26edec',.17),
    'Flurrit':  (.32,.54,.79,-.08,.88,.92,.41,.62,'29204d','8b3614','ffe358',.18),
    'Kilnuckle':(.42,.28,.54,-.14,.47,.77,.17,.48,'ffc24c','fc3b0d','fffabe',.19),
    'Sabloom':  (.36,.61,.8,-.10,.79,.96,.20,.89,'480d42','cf146a','ffec94',.21),
    'Rillisk':  (.32,.48,.74,-.12,.60,.90,.30,.57,'edfffe','5e133e','ff6749',.23),
    'Orreryx':  (.39,.44,.69,-.09,.73,.89,.16,.86,'38205c','a34412','fff789',.23),
    'Vitrayl':  (.28,.55,.81,-.08,.94,.96,.29,.62,'21143f','5431be','5ffff2',.20),
    'Torravane':(.43,.36,.63,-.12,.54,.88,.14,.87,'dfffff','078fa5','6dfff5',.19),
})
gm.EYE_FLICK.update(('Sabloom','Orreryx','Vitrayl'))
gm.EYE_SLIT.update(('Sabloom','Orreryx','Torravane'))
gm.EYE_SHINE.update(('Pipplet','Quillip','Flurrit','Vitrayl'))

INK, CREAM, GOLD = '211732','fff3cf','ffb732'


def oval(part, p, radii, color, n=14, tilt=0):
    # Local X tilts down toward the right.
    x = RIGHT*cos(tilt)-UP*sin(tilt)
    z = UP*cos(tilt)+RIGHT*sin(tilt)
    paint = color if callable(color) else lambda x,y,z: H(color)
    ellipsoid(part, p, x, BACK, z, *radii, paint, n, max(7,n//2))


def curve(part, points, r, base, tip=None, n=8):
    tube(part,catmull(points,18),r if callable(r) else lambda t:r,
         lambda t:mix(H(base),H(tip or base),t),n,(.08,.09))


def jewel(part, p, w, h, color, depth=None):
    oval(part,p,(w,depth or w*.58,h),color,8)


def hoops(part, p, axis, radius, width, color, count=40):
    tube(part,circle(p,axis,radius,count),lambda t:width,H(color),8)


def form(part, rows, color, axis=RIGHT, n=16, power=1.):
    """Sculpt a changing cross-section along a centreline. Each station
    defines its centre and two independent radii. Power < 1 cuts flatter planes.
    """
    pts = [V(r[:3]) for r in rows]
    ts,_ = gm.arclen(pts)
    def signed(x):
        return copysign(abs(x)**power,x) if power != 1 else x
    def section(t,a):
        return (interp(ts,widths,t)*signed(cos(a)),interp(ts,depths,t)*signed(sin(a)))
    widths,depths = [r[3] for r in rows],[r[4] for r in rows]
    paint = color if callable(color) else lambda t,a,p:H(color)
    loft(part,pts,section,n,paint,U=[V(axis)]*len(pts))


def vane(part, path, width, depth, axis, base, tip, edge=None, band=None, n=10):
    """A swept, keeled plate. The tip tapers to a single vertex.
    Painted leading edges follow the bends all the way to the point."""
    pts = catmull(path,17)
    def section(t,a):
        k = interp([0,.18,.38,.68,1],[.48,.93,1,.58,0],t)
        return width*k*cos(a), depth*k*(sin(a)+.21*abs(cos(a)))
    def paint(t,a,p):
        u = abs(cos(a))
        c = mix(H(base),H(tip),sstep(.16,.88,t+.08*u))
        if edge:
            c = mix(c,H(edge),sstep(.76,.97,u))
        if band:
            c = mix(c,H(band),sstep(.081,.022,abs(t+.17*u-.55)))
        return c
    loft(part,pts,section,n,paint,U=[V(axis)]*len(pts))


def skull(m, rings, color, gaze, w, h):
    # Horizontal slices describe the cheeks, temples and brow as one mesh.
    # The cross sections stay horizontal even as the muzzle projects.
    # This keeps the upper and lower lids on the same continuous surface.
    skin = m.part(ao=.54)
    slices = catmull(rings,4*(len(rings)-1)+1)
    zs = [r[0] for r in slices]
    offsets = [r[1] for r in slices]
    form(skin,[(0,0,z,wid,d) for z,y,wid,d in slices],color,n=48,power=.91)
    for v in skin.v:
        v.y += interp(zs,offsets,v.z)
    b = bvh_of(skin)
    eyes(m,b,gaze,w,h)
    return b


def mirror_rows(s, rows):
    return [(s*x,y,z,w,d) for x,y,z,w,d in rows]


def pipplet():
    # An orchard dormouse. The split leaf tail curves over the back like a sail.
    m = Monster('Pipplet')
    f = m.part()
    red, peach, bark, leaf = 'ae2443','ff7748','502239','2c9475'
    form(f,[(0,.092,.078,.093,.091),(0,.067,.166,.201,.194),(0,.053,.281,.209,.204),
            (0,.026,.363,.154,.155),(0,.012,.498,.144,.139)],red,n=28)
    vane(f,[(0,-.093,.393),(0,-.159,.265),(0,-.111,.123)],.145,.056,RIGHT,CREAM,peach)
    b = skull(m,[(.312,-.093,.085,.081),(.362,-.085,.202,.169),(.422,-.061,.271,.213),
        (.496,-.065,.247,.21),(.589,-.042,.212,.18),(.663,-.013,.129,.114),(.698,.01,0,0)],
        lambda t,a,p:mix(H(CREAM),mix(H(red),H(peach),t),sstep(.408,.451,p.z+.022*cos(4*a))),
        (.124,0,.485),.054,.069)
    for s in SIDES:
        P = lambda *p:mir(p,s)
        # Curled leaf ears, with a contrasting inner fold.
        for dy,w,depth,color,tip in [(0,.143,.073,bark,red),(-.035,.112,.053,peach,CREAM)]:
            vane(f,[P(.119,.006+dy,.56),P(.236,.027+dy,.682),P(.304,.067+dy,.824),
                 P(.269,.145+dy,.923)],w,depth,RIGHT,color,tip,red,n=18)
        for j in range(2):
            vane(f,[P(.176,-.068,.616),P(.262,-.043,.645),P(.275+.038*j,-.019,.765-.064*j)],
                 .041,.029,RIGHT,red,CREAM)
            vane(f,[P(.161,-.129,.422-.026*j),P(.247,-.091,.434-.045*j),
                    P(.34-.047*j,-.009,.489-.085*j)],.048,.033,UP,CREAM,peach)
        oval(f,P(.151,.073,.164),(.103,.14,.139),red,18)
        oval(f,P(.133,-.047,.062),(.089,.145,.062),bark,20)
        for k in (-1,0,1):
            oval(f,P(.133+k*.044,-.15+.012*abs(k),.044),(.026,.05,.031),peach)
        form(f,mirror_rows(s,[(.121,-.043,.352,.045,.04),(.195,-.113,.284,.068,.054),
             (.168,-.181,.217,.048,.053),(.12,-.211,.208,.032,.039)]),peach)
        for k in (-1,0,1):
            oval(f,P(.129+k*.021,-.207,.21-.008*k),(.017,.027,.02),CREAM)
        for i in range(3):
            dot(m,b,P(.151+i*.022,0,.41+.009*i),FRONT,.009-.001*i,red)
        stroke(m,b,[(0,0,.426),P(.031,0,.407),P(.068,0,.423)],FRONT,.005,H(INK),'Glow')
    oval(f,(0,-.278,.435),(.027,.018,.016),bark)
    for z in (.551,.619):
        dot(m,b,(0,0,z),FRONT,.011,CREAM)
    stroke(m,b,[(-.037,0,.584),(0,0,.584),(.037,0,.584)],FRONT,.008,H(CREAM),'Glow')
    curve(f,[(0,.22,.174),(.242,.349,.187),(.391,.386,.328),(.38,.312,.484)],
          lambda t:.029+.017*t,bark,red)
    vane(f,[(.382,.322,.389),(.408,.288,.562),(.336,.29,.709),
            (.419,.395,.848)],.115,.069,RIGHT,leaf,'88d849','d4f350',CREAM)
    for j in range(2):
        vane(f,[(0,-.1,.594),(-.024,-.024,.703),(-.122+.167*j,.088,.784-.019*j)],
             .071,.029,RIGHT,red,peach,CREAM)
    return m,crown(m,0,.15),.087,True


def quillip():
    # Indigo cuttlefish, with two split fountain nibs and a long folded mantle.
    m = Monster('Quillip')
    f, g = m.part(),m.part('Glow',ao=0)
    plum, lilac, cyan, lilypad = '281c56','7952d7','58ffe9','dd94ff'
    b = skull(m,[(.435,0,.067,.071),(.482,0,.175,.149),(.546,0,.239,.181),
        (.65,0,.244,.21),(.731,.014,.206,.209),(.864,.056,.16,.16),(.95,.1,0,0)],
        lambda t,a,p:mix(H(plum),H(lilac),sstep(.39,.81,t)),(.116,0,.603),.068,.076)
    vane(f,[(0,0,.676),(0,.05,.858),(.008,.147,1.049),
            (.083,.284,1.172),(.222,.374,1.196),(.313,.444,1.11)],
         .228,.167,RIGHT,lilac,plum,lilypad,cyan,20)
    for s in SIDES:
        P = lambda *p:mir(p,s)
        stroke(m,b,[P(.031,0,.692),(0,0,.72),P(-.031,0,.748)],FRONT,.009,H(cyan),'Glow')
        for j in range(3):
            dot(m,b,P(.108+j*.028,0,.511+.011*j),FRONT,.009-.002*j,cyan)
            vane(f,[P(.137,.02,.722),P(.247,.121,.839-.082*j),
                    P(.311+.052*j,.236,.991-.164*j),P(.282+.089*j,.441,1.148-.204*j)],
                 .089,.038,RIGHT,plum,lilac,cyan,lilypad)
            y = -.082+.093*j
            curve(f,[P(.058+j*.04,y,.487),P(.053+j*.068,y,.37),
                     P(.109+j*.09,y,.202+.032*j),P(.165+j*.099,y-.047,.257+.021*j),
                     P(.126+j*.109,y-.066,.302+.027*j)],
                  lambda t:.057*(1-.82*t),plum,lilac,12)
        curve(f,[P(.167,-.066,.51),P(.313,-.109,.408),P(.468,-.172,.477),
                 P(.502,-.219,.383)],lambda t:.042-.014*t,lilac,plum,12)
        for k in range(2):
            hoops(f,P(.5,-.218,.391+.021*k),UP,.031,.009,GOLD,16)
        vane(f,[P(.5,-.216,.392),P(.503,-.24,.311),P(.459,-.31,.153)],
             .077,.026,RIGHT,GOLD,CREAM,plum)
        jewel(g,P(.502,-.268,.309),.015,.026,plum)
        curve(f,[P(.5,-.268,.309),P(.483,-.287,.237),P(.459,-.31,.153)],.005,plum)
        oval(g,P(.457,-.31,.103),(.014,.014,.024),cyan)
    vane(f,[(0,-.181,.562),(0,-.21,.536),(0,-.206,.49)],.026,.018,RIGHT,INK,plum)
    for part in m.parts:
        for v in part.v:
            v.z += .06
    return m,crown(m,0,.15),.095,False


def flurrit():
    # A snowy kestrel owl with split ear plumes and a swept mantle.
    m = Monster('Flurrit')
    f = m.part()
    blue, mist, snow, midnight = '37589c','7acafa','fffaf1','1f2856'
    form(f,[(0,.052,.086,.092,.089),(0,.036,.171,.171,.143),(0,.021,.312,.223,.181),
            (0,.03,.441,.241,.179),(0,.022,.522,.154,.144)],blue,n=24)
    for s in SIDES:
        P = lambda *p:mir(p,s)
        oval(f,P(.105,-.027,.073),(.074,.079,.073),'d37927')
        for k in (-1,0,1):
            x = .105+k*.044
            oval(f,P(x,-.084+.018*abs(k),.04),(.027,.069,.04),GOLD)
            vane(f,[P(x,-.116,.057),P(x,-.152,.044),P(x,-.174,.008)],.02,.024,RIGHT,blue,midnight)
        for j in range(5):
            vane(f,[P(.157,.005,.433),P(.285+j*.013,.014+.049*j,.347),
                    P(.331+j*.021,.142+.058*j,.19+.021*j),P(.279+j*.041,.331+.049*j,.117+.024*j)],
                 .075,.051,RIGHT,midnight,blue,mist,snow)
        for j in range(3):
            vane(f,[P(.175,-.048,.441),P(.241+j*.04,-.071+.05*j,.393),
                    P(.287+j*.049,.055+.047*j,.244+.026*j)],.073,.04,RIGHT,snow,mist,blue)
            vane(f,[P(.142,0,.66),P(.232+.025*j,.041,.783-.063*j),
                  P(.294+.045*j,.182,.98-.123*j)],.063,.041,RIGHT,blue,midnight,mist,snow)
            vane(f,[P(.039,.099,.272),P(.054+.051*j,.327,.217),
                  P(.056+.087*j,.601-.044*j,.168)],.079,.044,RIGHT,midnight,blue,mist,snow)
        for j in range(3):
            vane(f,[P(.018,-.131,.475),P(.115+.044*j,-.162+.02*j,.397),
                    P(.073+.092*j,-.163+.054*j,.223+.065*j)],.074,.042,RIGHT,snow,mist,blue)
    vane(f,[(0,-.13,.442),(0,-.194,.305),(0,-.142,.129)],.093,.045,RIGHT,snow,blue,mist,midnight)
    b = skull(m,[(.393,-.071,.068,.093),(.469,-.059,.227,.179),
        (.573,-.068,.268,.209),(.677,-.049,.239,.202),(.735,-.014,.166,.155),(.785,.021,0,0)],
        lambda t,a,p:mix(H(snow),H(blue),sstep(.55,.623,p.z-.14*abs(p.x))),
        (.124,0,.566),.075,.085)
    for s in SIDES:
        P = lambda *p:mir(p,s)
        vane(f,[P(.011,-.272,.624),P(.127,-.235,.699),P(.234,-.163,.706),
                P(.33,-.041,.762)],.046,.029,UP,snow,mist,midnight)
        for j in range(2):
            vane(f,[P(.159,-.158,.512),P(.227,-.128,.503-.04*j),
                    P(.312,-.021,.561-.095*j)],.041,.027,UP,snow,mist,blue)
    vane(f,[(0,-.231,.581),(0,-.302,.544),(0,-.343,.497),(0,-.316,.432)],.05,.041,RIGHT,GOLD,'bf4e19')
    return m,crown(m,0,.15),.092,True


def kilnuckle():
    # A knuckle-walking caldera ape. Split basalt overlaps the hot underlayer
    # like cooled lava, largest at the mantle and at the striking knuckles.
    m = Monster('Kilnuckle')
    f, g, stone = m.part(),m.part('Glow',ao=0),m.part(smooth=False)
    coal, slate, ash, rust = '241d31','43374c','786077','9f3030'
    lava, flame, bone = 'fa4918','ffc346','ffe5b4'
    core,_ = blob('Mantle',[egg((0,.125,.78),(.405,.574,.402)),
        egg((0,-.077,.988),(.63,.42,.427)),egg((0,.097,1.193),(.468,.356,.309))]
        +[egg((s*.49,-.021,1.06),(.322,.367,.321)) for s in SIDES],.038,3800,
        lambda p,n:mix(H(coal),H(rust),sstep(.64,1.33,p.z)*.84))
    m.parts.append(core)
    for s in SIDES:
        P = lambda *p:mir(p,s)
        # Haunch, bent hock and a rear foot with splayed toes.
        form(f,mirror_rows(s,[(.216,.36,.91,.136,.14),(.273,.356,.761,.211,.242),
             (.302,.266,.501,.176,.198),(.319,.436,.28,.126,.146),(.307,.397,.115,.126,.144),
             (.303,.325,.061,.137,.157)]),slate)
        for k in (-1,0,1):
            x = .309+k*.092
            oval(f,P(x,.258,.086),(.064,.142,.086),coal,14)
            vane(f,[P(x,.19,.075),P(x,.135,.064),P(x,.078,.023)],.044,.034,RIGHT,ash,bone)
        # A long humerus and bowed forearm meet at an outward-pointing elbow.
        fore = -.47+.091*s
        form(f,mirror_rows(s,[(.432,.006,1.175,.178,.197),(.634,.053,1.019,.271,.272),
             (.833,.109,.784,.185,.199),(.899,-.037,.61,.233,.247),
             (.842,fore+.083,.343,.215,.218),(.803,fore,.218,.204,.188)]),coal)
        # Tilted forearm cuffs narrow towards the wrist. Their orange gaps
        # and longitudinal cracks follow the arm instead of sitting on top.
        for j in range(3):
            t = j*.33
            c = P(.875-.044*t,-.042+(fore+.042)*t,.65-.382*t)
            d = V((-.046*s,fore+.042,-.382)).normalized()
            r = .268-.026*j
            form(stone,[(*v,w,w*.96) for v,w in [(c-d*.139,r*.73),(c-d*.103,r*1.04),
                 (c-d*.059,r*1.13),(c+d*.074,r),(c+d*.116,r*.78)]],
                 lambda t,a,p:mix(H(slate),H(ash),.28+.26*cos(a)-.26*t),n=10,power=.8)
            form(g,[(*(c+d*offset),r*k,r*.96*k) for offset,k in
                    [(.018,1.036),(.026,1.053),(.054,1.039),(.061,1.)]],
                 lava if j else flame,n=10,power=.8)
            vane(stone,[c+RIGHT*s*r*.57,c+P(.278,.066,.136),c+P(.407-.038*j,.141,.233)],
                 .106,.081,BACK,slate,coal,ash,n=6)
        form(f,mirror_rows(s,[(.823,fore,.393,.176,.139),(.814,fore,.258,.297,.226),
             (.81,fore-.027,.158,.268,.203),(.81,fore,.067,.21,.156)]),coal,power=.71)
        for j in range(3):
            x,y = .634+.172*j,fore-.136+.034*abs(j-1)
            form(f,mirror_rows(s,[(x,y+.035,.314,.069,.081),(x,y,.247,.097,.118),
                 (x,y-.018,.103,.093,.122),(x,y+.006,.026,.076,.098),(x,y+.01,0,.058,.081)]),
                 slate,n=12,power=.64)
            vane(stone,[P(x,y-.07,.206),P(x,y-.134,.14),P(x,y-.136,.043)],
                 .069,.043,RIGHT,ash,coal,n=8)
            vane(g,[P(x-.048,y-.12,.254),P(x,y-.143,.216),P(x+.048,y-.113,.271)],
                 .014,.01,UP,flame,lava)
        oval(f,P(.574,fore-.045,.202),(.099,.123,.123),slate,12)
        # A broken, sloping breastplate links the pauldrons to the rib seams.
        for j in range(2):
            vane(stone,[P(.239,-.329,1.119-.098*j),P(.429,-.396,1.179-.133*j),
                   P(.664,-.318,1.259-.149*j),P(.821,-.218,1.298-.142*j)],
                 .114,.085,UP,coal,rust,slate,lava,8)
        # The mantle breaks into blades, swept away from the head.
        for j in range(3):
            y = -.192+.21*j
            vane(stone,[P(.31,y,1.115),P(.55,y,1.323),P(.78-.044*j,y+.06,1.44+.084*j),
                 P(.982-.082*j,y+.156,1.483+.116*j)],.197,.173,BACK,coal,slate,rust,lava,8)
            vane(f,[P(.39,y,1.167),P(.699,y,1.222),P(.953,y+.028,1.049),
                    P(1.038,y+.087,.912)],.182,.116,BACK,rust,coal,lava,n=8)
        for j in range(3):
            z = .867-.114*j
            vane(f,[P(.017,-.449+.065*j,z-.113),P(.249,-.429+.049*j,z),
                    P(.506-.058*j,-.269,z+.047)],.109,.087,UP,coal,slate,rust)
            vane(g,[P(.014,-.544+.058*j,z-.105),P(.154,-.553+.061*j,z-.064),
                    P(.376-.052*j,-.475+.04*j,z+.039)],.023,.017,UP,lava,flame)
    # A flat sagittal crest and projecting lower jaw put the eyes deep in shadow.
    skull(m,[(.808,-.52,.118,.128),(.916,-.526,.251,.206),(1.064,-.514,.296,.243),
             (1.182,-.508,.316,.257),(1.264,-.487,.306,.25),(1.374,-.42,.217,.227),
             (1.427,-.371,.091,.128),(1.446,-.34,0,0)],coal,(.161,-.5,1.173),.101,.085)
    form(f,[(0,-.669,.727,.074,.072),(0,-.704,.798,.196,.137),
            (0,-.698,.899,.256,.187),(0,-.692,.952,.249,.197),
            (0,-.686,1.019,.19,.169),(0,-.64,1.063,.115,.139)],'604250',power=.66)
    form(f,[(0,-.833,.999,.073,.042),(0,-.846,1.042,.131,.079),
            (0,-.831,1.071,.123,.073),(0,-.741,1.098,.059,.043)],coal,power=.72)
    for s in SIDES:
        P = lambda *p:mir(p,s)
        oval(f,P(.066,-.921,1.046),(.038,.013,.021),'110f1b',14,-s*.29)
        curve(f,[P(-.025,-.897,.949),P(.121,-.878,.942),P(.218,-.821,.916)],.012,'120e1c')
        vane(f,[P(.177,-.801,.886),P(.218,-.865,.98),P(.251,-.846,1.104)],
             .052,.052,RIGHT,'b28c65',bone)
        # Hooded brows join the crown and continue along the cheek.
        vane(stone,[P(.013,-.752,1.191),P(.151,-.735,1.291),P(.317,-.592,1.375),
                    P(.424,-.407,1.481)],.067,.06,UP,rust,coal,lava,n=8)
        for j in range(3):
            vane(f,[P(.215,-.596,1.111-.064*j),P(.342,-.576,1.087-.068*j),
                    P(.443-.04*j,-.412,.997-.097*j)],.094,.067,UP,rust,coal,'da4623')
        vane(f,[P(.021,-.745,1.208),P(.073,-.599,1.406),P(.118,-.27,1.561),
                P(.167,.087,1.668)],.113,.092,RIGHT,rust,coal,lava,flame)
        vane(f,[P(.063,-.771,.855),P(.125,-.748,.722),P(.102,-.681,.612)],.084,.069,RIGHT,slate,coal,rust)
    vane(stone,[(0,-.768,1.161),(0,-.751,1.281),(0,-.509,1.479),(0,-.231,1.638)],
         .068,.062,RIGHT,coal,rust,lava,flame,n=8)
    return m,crown(m,0,.15),.19,True


def sabloom():
    # A flower mantis with recurved blades and a forked orchid crown.
    m = Monster('Sabloom')
    f, g = m.part(),m.part('Glow',ao=0)
    fir, mint, rose, ivory, burgundy = '143846','4cddb2','ef3477','fff3db','83124a'
    form(f,[(0,.338,.521,.098,.073),(0,.121,.502,.16,.135),(0,-.029,.694,.084,.093),
            (0,-.075,.926,.152,.113),(0,-.108,1.074,.095,.082),(0,-.186,1.26,.069,.083)],
         lambda t,a,p:mix(H(fir),H(mint),t))
    vane(f,[(0,.087,.517),(0,.38,.631),(0,.752,.803),(0,.91,1.131)],.19,.166,RIGHT,fir,mint,rose,ivory)
    for s in SIDES:
        P = lambda *p:mir(p,s)
        for j in range(2):
            knee = P(.346+j*.113,-.23+.659*j,.446)
            ankle = P(.321+j*.143,-.349+.941*j,.077)
            form(f,[(*P(.081,.171*j,.525),.048,.053),(*P(.243,-.136+.436*j,.561),.074,.069),
                 (*knee,.054,.052),(*knee.lerp(ankle,.45),.035,.037),(*ankle,.028,.028)],fir,axis=RIGHT)
            vane(f,[knee,knee+P(.045,.018,.08),knee+P(.157,.047,.212)],.068,.046,BACK,rose,ivory)
            vane(f,[knee,knee.lerp(ankle,.37)+RIGHT*.018*s,ankle],.043,.044,RIGHT,mint,fir,ivory)
            form(f,[(*ankle,.041,.046),(*(ankle+FRONT*.054-UP*.031),.055,.046),
                    (*(ankle+FRONT*.2-UP*.071),0,0)],burgundy)
        for j in range(3):
            vane(f,[P(.092,-.002,.717),P(.24+.09*j,.312,.884-.074*j),
                    P(.252+.157*j,.757-.071*j,1.006-.181*j),
                    P(.212+.224*j,1.086-.063*j,1.207-.287*j)],.149,.051,RIGHT,burgundy,rose,ivory,mint)
        # One continuous scythe curves up from the elbow to a hooked ivory edge.
        form(f,mirror_rows(s,[(.079,-.08,.94,.096,.073),(.222,-.119,.913,.087,.073),
            (.352,-.07,.72,.061,.071),(.482,-.19,.656,.049,.051)]),fir,axis=BACK)
        vane(f,[P(.472,-.161,.613),P(.697,-.255,.839),P(.796,-.338,1.19),
                P(.68,-.469,1.419),P(.621,-.56,1.587)],.129,.052,RIGHT,burgundy,rose,ivory,mint)
        vane(f,[P(.48,-.178,.663),P(.632,-.289,.899),P(.693,-.371,1.182),
                P(.621,-.56,1.587)],.046,.043,RIGHT,rose,ivory,ivory)
        for j in range(3):
            vane(f,[P(.672+.032*j,-.281-.044*j,.812+.097*j),P(.593,-.32-.044*j,.862+.097*j),
                    P(.534,-.36-.04*j,.942+.096*j)],.041,.026,UP,burgundy,ivory)
            vane(f,[P(.046,-.139,1.053),P(.131+.064*j,-.174,.892+.046*j),
                    P(.11+.136*j,-.149,.633+.122*j)],.093,.052,RIGHT,ivory,rose,burgundy,mint)
        for j in range(2):
            vane(f,[P(.113,-.119,1.284),P(.268,-.087,1.461-.141*j),
                    P(.366+.124*j,.174,1.758-.276*j)],.091,.055,RIGHT,rose,ivory,burgundy)
        stem = P(.184,-.123,1.606)
        curve(f,[P(.061,-.19,1.343),stem,P(.132,-.068,1.826)],.014,fir,mint)
        curve(f,[stem,P(.252,-.107,1.686),P(.246,-.083,1.76)],.011,fir,mint)
        for p in (P(.132,-.068,1.826),P(.246,-.083,1.76)):
            jewel(g,p,.016,.048,GOLD)
    skull(m,[(1.063,-.269,.032,.066),(1.167,-.238,.155,.138),
        (1.259,-.203,.258,.167),(1.347,-.169,.272,.153),(1.422,-.124,.131,.118),(1.481,-.08,0,0)],
        lambda t,a,p:mix(H(ivory),H(mint),sstep(.55,.74,t)),(.131,0,1.264),.088,.077)
    for s in SIDES:
        vane(f,[(s*.043,-.353,1.227),(s*.086,-.338,1.161),(s*.026,-.355,1.091)],.03,.026,RIGHT,fir,burgundy)
    vane(f,[(0,-.38,1.251),(0,-.332,1.38),(0,-.183,1.587)],.047,.041,RIGHT,rose,burgundy,GOLD)
    return m,crown(m,0,.15),.13,True


def rillisk():
    # A hunting sailfish. Its brow flows straight into the dorsal blade.
    m = Monster('Rillisk')
    f = m.part()
    ocean, teal, foam, coral = '12264d','087fb3','cbfff8','ff4d37'
    path = [(0,-.88,.874),(0,-.391,.865),(0,.218,.776),(0,.671,.696),(0,1.101,.857)]
    def shape(t,a):
        r = interp([0,.17,.3,.5,.75,1],[.082,.297,.359,.289,.121,.054],t)
        return r*cos(a),r*.88*sin(a)
    def paint(t,a,p):
        c = mix(H(ocean),H(teal),1-abs(cos(a)))
        c = mix(c,H(ocean),sstep(.13,.01,abs(sin(t*22-1.6*cos(a))))*sstep(.24,.43,t))
        return mix(c,H(foam),sstep(-.2,-.37,cos(a)))
    head = m.part()
    loft(head,catmull(path,81),shape,48,paint)
    b = bvh_of(head)
    # Aim across the flank of the continuous tapered body.
    eyes(m,b,(.115,-.509,.92),.093,.084,aim=(.86,-1,0))
    for j in range(5):
        vane(f,[(0,-.474+.21*j,1.037-.054*j),(0,-.239+.191*j,1.32-.092*j),
                (0,.047+.17*j,1.507-.112*j),(0,.405+.127*j,1.697-.15*j)],
             .176,.044,BACK,teal,ocean,coral,foam)
    for s in SIDES:
        P = lambda *p:mir(p,s)
        for j in range(4):
            vane(f,[P(.196,-.18+.072*j,.83),P(.586,-.19+.167*j,.77-.052*j),
                   P(.886-.093*j,.137+.113*j,.902-.127*j),
                   P(1.235-.127*j,.477+.161*j,1.232-.214*j)],.148,.051,BACK,ocean,teal,foam,coral)
        vane(f,[P(.101,-.722,.977),P(.202,-.532,1.047),P(.356,-.246,1.152),
                P(.481,-.041,1.293)],.049,.039,UP,teal,coral,GOLD)
        vane(f,[(0,1.073,.865),(0,1.192,.891+s*.207),(0,1.486,.92+s*.492)],
             .167,.052,BACK,ocean,teal,foam,coral)
        for j in range(3):
            vane(f,[P(.214,-.355,.741+.06*j),P(.322,-.276,.66+.068*j),
                   P(.393,-.134,.535+.102*j)],.061,.026,UP,teal,foam,ocean)
        stroke(m,b,[P(.052,-.825,.821),P(.132,-.74,.789),P(.199,-.55,.817)],
               (s*.79,-1,0),.009,H(INK),'Glow')
        for x,z in ((.09,1.038),(.149,1.073),(.183,1.023)):
            dot(m,b,P(x,-.38,z),FRONT,.013,foam)
    vane(f,[(0,-.767,.885),(0,-.988,.907),(0,-1.426,1.045)],.089,.061,RIGHT,teal,foam,ocean,coral)
    return m,crown(m,0,.15),.147,False


def orreryx():
    # Solar jackal with twin comet tails and a broken corona.
    m = Monster('Orreryx')
    f, g, metal = m.part(),m.part('Glow',ao=0),m.part('Eye')
    night, cobalt, sun, white = '211944','463f96','ffdc69','fff6e3'
    # A deep rib cage, tucked waist, powerful haunches and raised hocks.
    body,_ = blob('Jackal',[egg((0,-.309,1.08),(.324,.601,.385)),
          egg((0,.219,1.084),(.251,.612,.247)),egg((0,.586,1.052),(.317,.337,.323)),
          cap((0,-.463,1.139),(0,-.782,1.652),.233)],.034,3800,
          lambda p,n:mix(H(night),H(cobalt),.39+.34*n.z))
    m.parts.append(body)
    for s in SIDES:
        P = lambda *p:mir(p,s)
        for j in range(2):
            x = .235+.017*j
            y = (-.565 if j==0 else .701)+s*(.113-.238*j)
            hock = P(x,y+.094,.368)
            form(f,mirror_rows(s,[(x*.84,-.396+1.01*j,1.218,.098,.127),
                  (x,-.406+.924*j,.966,.151,.183+.048*j),
                  (x,-.423+.839*j,.733,.119,.146),
                  (x,y+.122,.432,.072,.088),(x,y,.129,.072,.093)]),
                  lambda t,a,p:mix(H(night),H(cobalt),.26+.26*cos(a)),n=18)
            oval(f,P(x,y-.071,.094),(.109,.161,.094),night,18)
            for k in (-1,0,1):
                u = x+.059*k
                oval(f,P(u,y-.171+.026*abs(k),.056),(.045,.091,.056),white)
                vane(metal,[P(u,y-.205,.077),P(u,y-.239,.068),P(u,y-.29,.028)],.026,.028,RIGHT,GOLD,sun)
            for k in range(2):
                hoops(metal,P(x,y+.037+.023*k,.216+.051*k),
                      V((0,.122,.303)),.084,.018 if k==0 else .009,GOLD,22)
            vane(f,[P(x,y+.071,.271),hock+BACK*.105,hock+BACK*.281+UP*.197],
                 .084,.042,UP,cobalt,white,sun)
            vane(f,[P(x,y-.056,.219),P(x,y-.053,.351),P(x,y+.023,.523)],
                 .052,.04,RIGHT,night,cobalt,GOLD)
        for j in range(3):
            vane(f,[P(.179,-.361+.246*j,1.196),P(.316,-.225+.259*j,1.058),
                    P(.287,.036+.26*j,.981)],.084,.055,UP,cobalt,night,GOLD)
        # Comet tails and long layered neck fur share the same gold leading edge.
        vane(f,[P(.076,.551,.965),P(.325,.946,1.193),P(.573,1.356,1.144),
                P(.642,1.753,1.57+.27*s),P(.486,1.993,1.811+.27*s)],
             .236,.147,UP,cobalt,white,GOLD,sun,16)
        vane(f,[P(.097,.559,.94),P(.204,1.053,.88),P(.433,1.69,1.016)],
             .14,.086,UP,night,GOLD,sun)
        for j in range(4):
            vane(f,[P(.124,-.609,1.533-.082*j),P(.336,-.389+.056*j,1.542-.116*j),
                    P(.54-.041*j,-.124+.066*j,1.61-.158*j),P(.561-.042*j,.183+.03*j,1.801-.19*j)],
                 .137,.101,UP,white,'9992db',sun)
        for j in range(3):
            vane(f,[P(.054,-.714,1.472),P(.161+.093*j,-.791,1.296),
                    P(.073+.168*j,-.871+.079*j,.68+.167*j)],.143,.085,RIGHT,white,'9284cf',sun)
        for dy,w,depth,base,tip in [(0,.126,.086,night,GOLD),(-.057,.087,.038,'8c364c',sun)]:
            vane(f,[P(.137,-.697+dy,1.803),P(.288,-.568+dy,2.095),
                    P(.39,-.398+dy,2.322),P(.384,-.243+dy,2.528)],
                 w,depth,RIGHT,base,tip,night,GOLD,16)
        for j in range(3):
            vane(f,[P(.143,-.858,1.734-.061*j),P(.302,-.723,1.732-.072*j),
                    P(.491-.034*j,-.473,1.897-.171*j)],.092,.056,UP,night,cobalt,GOLD)
    skull(m,[(1.511,-.864,.071,.135),(1.602,-.842,.198,.232),
          (1.726,-.809,.269,.274),(1.833,-.777,.238,.243),
          (1.923,-.742,.158,.17),(1.984,-.718,0,0)],
          lambda t,a,p:mix(H(white),H(night),sstep(1.661,1.707,p.z)),(.133,-.75,1.766),.082,.072)
    form(f,[(0,-.911,1.66,.189,.112),(0,-1.067,1.642,.142,.096),
            (0,-1.239,1.645,.086,.061),(0,-1.297,1.671,.049,.03)],white,power=.84)
    oval(f,(0,-1.279,1.681),(.073,.051,.041),INK)
    for s in SIDES:
        P = lambda *p:mir(p,s)
        vane(f,[P(.057,-1.068,1.811),P(.15,-.98,1.852),P(.306,-.695,1.938)],
             .031,.032,UP,sun,GOLD)
        vane(f,[P(.073,-1.013,1.742),P(.145,-.977,1.703),P(.235,-.952,1.596)],
             .027,.017,RIGHT,night,cobalt,GOLD)
        curve(f,[P(.019,-1.299,1.645),P(.089,-1.211,1.618),P(.136,-1.086,1.623),
                 P(.185,-.95,1.653)],.006,INK)
        curve(metal,[P(0,-.886,1.307),P(.232,-.82,1.339),P(.35,-.64,1.385)],.024,GOLD,sun)
    vane(metal,[(0,-1.097,1.753),(0,-.997,1.889),(0,-.697,2.142)],.052,.051,RIGHT,GOLD,sun,white)
    for dy,r,col in [(0,.083,GOLD),(-.041,.051,night),(-.065,.033,sun)]:
        jewel(metal,(0,-.89+dy,1.243),r,r*2.15,col)
    # A broken solar corona rises from two shoulder roots. The tick marks
    # grow into swept blades as they approach the zenith.
    center = V((0,.108,1.592))
    for s in SIDES:
        def arc(a,r):
            return center+V((s*r*sin(a),.18*cos(a),r*cos(a)))
        for r,w,part,col in [(1.037,.046,metal,GOLD),(.964,.011,g,sun)]:
            tube(part,[arc(.147+t*2.55,r) for t in lin(49)],
                 lambda t:w*sin(t*pi)**.48,H(col),10)
        for j in range(9):
            a = .239+j*.254
            vane(f,[arc(a+.139,1.03),arc(a,1.122),arc(a-.166,1.356+.114*(j%2))],
                 .065+.024*(j%2),.049,arc(a,1)-center,night,cobalt,GOLD,sun)
        vane(f,[P(.209,-.248,1.191),arc(2.369,.768),arc(2.116,1.047)],
             .112,.071,UP,cobalt,night,GOLD)
    return m,crown(m,0,.17),.25,True


def vitrayl():
    # Each wing pane has its own raised glass centre. The dark leading is
    # shared by the panes and the outside rim, so it reads even at distance.
    m = Monster('Vitrayl')
    f, g, glass = m.part(),m.part('Glow',ao=0),m.part('Eye')
    ink, violet, cyan, pink = '211948','6643df','36fafa','ff62b3'
    form(f,[(0,.152,.137,0,0),(0,.03,.544,.157,.128),
            (0,.017,.881,.128,.114),(0,.014,1.15,.202,.165),
            (0,-.03,1.347,.153,.136)],ink)
    for i in range(5):
        z = .374+.143*i
        vane(f,[(0,-.064,z+.176),(0,-.128,z+.071),(0,-.103,z-.073)],
             .097+.012*i,.051,RIGHT,violet,ink,cyan,pink)
    for s in SIDES:
        side = lambda *p:mir(p,s)
        for upper in (True,False):
            # Two polygon fans, with a second tier of pointed lancets.
            hub = side(.874,.213,1.667) if upper else side(.801,.23,.902)
            outline = ([(.136,1.19),(.376,1.758),(.73,2.334),(1.44,2.513),
                        (2.062,2.939),(1.813,2.011),(2.103,2.074),(1.554,1.434),
                        (1.228,1.306),(.594,1.137)]
                       if upper else [(.129,1.113),(.646,1.231),(1.218,1.332),
                        (1.815,1.154),(1.448,.776),(1.05,.51),(.793,.138),(.431,.689)])
            edge = [side(x,.142+x*.118,z) for x,z in outline]
            def pane(points,color):
                c = sum(points,V((0,0,0)))/len(points)
                front = glass.add(c+FRONT*.061,H(color))
                back = glass.add(c-FRONT*.061,H(color))
                ids = [glass.add(p,mix(H(color),H(ink),.4)) for p in points]
                for a,b in zip(ids,ids[1:]+ids[:1]):
                    glass.f.extend([(front,a,b),(back,b,a)])
            def bar(a,b,width):
                tube(f,[a,b],lambda t:width,H(ink),8)
            for j,p in enumerate(edge):
                q = edge[(j+1)%len(edge)]
                a,b = hub.lerp(p,.61),hub.lerp(q,.61)
                pane([hub,a,b],(cyan,'357dea','b0fff6')[j%3] if upper else (pink,'ac62ef')[j%2])
                pane([a,p,q,b],(violet,pink,'6958f9','23addb')[j%4])
                bar(hub,p,.016)
                bar(a,b,.016)
                bar(p,q,.033)
                oval(f,p,(.034,.034,.034),ink,10)
                oval(g,a+FRONT*.022,(.025,.025,.025),CREAM,10)
                if j in (2,3,4,5):
                    jewel(g,(a+b+p+q)*.25+FRONT*.069,.042,.076,CREAM)
            for d,r,col in ((.058,.194,ink),(.079,.16,GOLD),(.088,.133,ink),(.11,.089,cyan if upper else pink)):
                jewel(f if col==ink else g,hub+FRONT*d,r*.75,r*1.58,col,.026)
        # Swallowtail streamers continue the lower wings below the body.
        for j in range(2):
            vane(f,[side(.318,.211,.986),side(.54+.24*j,.149,.672),
                  side(.489+.47*j,.231,.373),side(.767+.53*j,.42,.122+.144*j),
                  side(.813+.749*j,.731,-.136+.563*j)],.123,.042,RIGHT,violet,ink,pink,cyan)
        for j in range(2):
            curve(f,[side(.119,-.048,1.181-.13*j),side(.292,-.239,1.027-.133*j),
                     side(.373,-.356,1.197-.275*j)],.032,ink,violet)
            vane(f,[side(.319,-.317,1.108-.186*j),side(.378,-.363,1.204-.275*j),
                    side(.367,-.389,1.368-.4*j)],.039,.02,RIGHT,GOLD,CREAM)
        curve(f,[side(.084,-.047,1.561),side(.203,-.073,1.914),
                 side(.439,-.024,2.139),side(.467,.008,2.361)],.018,ink,violet)
        for j in range(5):
            vane(f,[side(.218+.046*j,-.072,1.931+.054*j),side(.312+.048*j,-.11,1.998+.059*j),
                    side(.573+.021*j,-.119,2.018+.102*j)],.042,.019,UP,violet,pink,cyan)
        for j in range(3):
            vane(f,[side(.047,-.077,1.366),side(.174+.062*j,-.153,1.267+.038*j),
                    side(.139+.139*j,-.125,.926+.168*j)],.106,.054,RIGHT,CREAM,'f3aed9',violet)
        vane(f,[side(.09,-.117,1.53),side(.179,-.098,1.737),side(.119,-.042,1.992)],
             .059,.037,RIGHT,ink,violet,GOLD)
    skull(m,[(1.297,-.165,.037,.058),(1.389,-.111,.147,.117),
        (1.496,-.091,.204,.171),(1.609,-.077,.163,.126),(1.716,-.036,0,0)],
        ink,(.099,-.11,1.462),.067,.109)
    vane(f,[(0,-.268,1.448),(0,-.199,1.619),(0,-.143,1.884)],
         .046,.036,RIGHT,GOLD,CREAM,pink)
    # Leave room for the bottom wing tips at the low point of a flap.
    for part in m.parts:
        for v in part.v:
            v.z += .51
    return m,crown(m,0,.15),.17,False


def torravane():
    # A storm front in the shape of a sea serpent. The crest, fins, claws
    # and tail share one forked lightning silhouette.
    m = Monster('Torravane')
    f, g, enamel = m.part(),m.part('Glow',ao=0),m.part('Eye')
    navy, blue, teal, ice = '111d43','264eb0','099cbd','d4f7ff'
    flash, brass, light = '5cfff7','d58a32','ffdf78'
    def spine(t):
        return V((.55*sin(t*2.35*pi)*sin(t*pi),-1.18+4.09*t,1.336+.672*cos(2.42*tau*t+.13)))
    def radius(t):
        return interp([0,.09,.19,.33,.51,.76,1],[.253,.436,.411,.283,.264,.14,.04],t)
    ts = lin(111)
    def scales(t,a,p):
        band = abs(sin(16*pi*t+1.6*cos(a)))
        col = mix(H(navy),H(blue),.6+.38*cos(a))
        col = mix(col,H(teal),sstep(.36,.026,band))
        return mix(col,H(ice),sstep(-.4,-.54,cos(a)))
    loft(f,[spine(t) for t in ts],lambda t,a:(radius(t)*cos(a),radius(t)*.94*sin(a)),40,scales,U=[UP]*len(ts))
    # A raised dorsal ridge follows the actual tangent even over the arch.
    for j in range(14):
        t = .072+j*.064
        d = (spine(t+.005)-spine(t-.005)).normalized()
        up = (UP-d*UP.dot(d)).normalized()
        p = spine(t)+up*radius(t)*.66
        k = 1.15-t*.84
        vane(f,[p,p+(up*.243+d*.042)*k,p+(up*.487+d*.354)*k],
             .143*k,.068*k,d,navy,teal,flash,ice)
    for s in SIDES:
        P = lambda *p:mir(p,s)
        end = spine(1)
        vane(f,[end,end+P(.283,.291,.133),end+P(.52,.539,.262),end+P(.77,.896,.736)],
             .213,.065,UP,blue,teal,ice,flash)
        vane(f,[end,end+P(.21,.17,-.097),end+P(.413,.71,-.147)],
             .093,.053,UP,navy,blue,flash)
        # Scapular fans sweep back, with an open notch in each leading edge.
        for j in range(4):
            t = j/3
            root = P(.231,-.782+.183*t,1.635-.457*t)
            vane(f,[root,P(.714,-.47+.197*t,1.857-.67*t),
                 P(1.192-.12*t,-.159+.21*t,1.926-.796*t),
                 P(1.571-.167*t,.153+.276*t,2.288-1.537*t),
                 P(1.894-.273*t,.438+.473*t,2.968-2.451*t)],
                 .223-.061*t,.078,UP,blue,navy,teal,flash,12)
            vane(f,[root,P(.652,-.564+.149*t,1.721-.57*t),P(1.199-.197*t,-.382,1.94-1.202*t)],
                 .152,.069,UP,ice,teal,ice)
        vane(enamel,[P(.291,-.863,1.737),P(.784,-.546,2.017),P(1.274,-.129,2.129),
                    P(1.693,.163,2.63),P(1.906,.48,3.055)],.108,.088,UP,brass,light,ice)
        vane(g,[P(.363,-.968,1.694),P(.814,-.611,1.989),P(1.283,-.218,2.115)],
             .021,.028,UP,ice,flash)
        # Elbow, wrist, palm and curling talons.
        form(f,mirror_rows(s,[(.214,-.714,1.413,.153,.187),(.494,-.646,1.228,.164,.174),
             (.621,-.562,.899,.089,.092),(.659,-.768,.833,.099,.108),
             (.717,-1.035,.868,.121,.113),(.72,-1.255,.784,.159,.094),
             (.726,-1.327,.756,.122,.061)]),navy)
        for j in range(2):
            vane(f,[P(.691,-.953-.166*j,.971),P(.751,-.726-.146*j,1.052),
                    P(.837,-.506-.142*j,1.193)],.115,.067,RIGHT,blue,teal,ice)
        for k in (-1,0,1):
            x = .721+k*.101
            vane(enamel,[P(x,-1.259,.787),P(x+.022*k,-1.411,.736),
                 P(x+.041*k,-1.471,.604),P(x+.042*k,-1.421,.532+.047*abs(k))],
                 .055,.054,RIGHT,brass,ice,light)
    # Long wedge skull with recessed temples, a separate lower jaw and a
    # beaked maxilla. The profile descends from the crown to the end of the bill.
    skull(m,[(1.721,-1.238,.141,.182),(1.835,-1.274,.263,.337),
           (1.976,-1.243,.354,.416),(2.087,-1.236,.361,.382),
           (2.183,-1.191,.298,.336),(2.263,-1.104,.202,.247),(2.319,-1.05,0,0)],
           navy,(.212,-1.24,2.033),.115,.096)
    form(f,[(0,-1.253,1.815,.228,.133),(0,-1.484,1.761,.237,.119),
            (0,-1.739,1.746,.171,.089),(0,-1.94,1.798,.105,.047),
            (0,-2.047,1.827,0,0)],ice,power=.72)
    form(f,[(0,-1.408,1.822,.234,.071),(0,-1.685,1.803,.183,.058),
            (0,-1.936,1.823,.117,.037),(0,-2.003,1.838,0,0)],'210f26',power=.78)
    form(f,[(0,-1.319,1.955,.205,.117),(0,-1.515,1.939,.174,.117),
            (0,-1.716,1.923,.14,.084),(0,-1.927,1.921,.109,.073),
            (0,-2.034,1.887,.089,.066),(0,-2.071,1.802,0,0)],
            lambda t,a,p:mix(H(ice),H(blue),sstep(-.36,-.18,sin(a))),power=.72)
    for s in SIDES:
        P = lambda *p:mir(p,s)
        vane(f,[P(.084,-1.862,1.97),P(.071,-1.928,1.985),P(.045,-2.006,1.964)],
             .017,.014,UP,navy,navy)
        for j in range(2):
            x,y = .183-.029*j,-1.669-.136*j
            vane(f,[P(x,y,1.866),P(x,y-.02,1.805),P(x-.021,y+.01,1.703+.044*j)],
                 .027,.032,RIGHT,ice,'ffffff')
        # The angular superciliary plate continues into the branching horn.
        vane(f,[P(.071,-1.596,2.06),P(.223,-1.521,2.153),P(.382,-1.297,2.245),
                P(.502,-.947,2.497)],.067,.073,UP,blue,teal,ice)
        vane(enamel,[P(.226,-1.28,2.125),P(.389,-1.022,2.323),
              P(.48,-.749,2.694),P(.695,-.55,2.882),P(.812,-.339,3.136)],
             .109,.083,RIGHT,brass,light,ice,n=8)
        vane(enamel,[P(.444,-.81,2.544),P(.639,-.716,2.614),P(.976,-.477,2.917)],
             .072,.045,UP,brass,light,n=8)
        for j in range(4):
            z = 2.013-.092*j
            vane(f,[P(.209,-1.358,z),P(.405,-1.216,z+.031),P(.677,-1.071,z+.183-.119*j),
                    P(.891-.079*j,-.767,z+.436-.213*j)],.123,.067,UP,ice,blue,teal,flash)
        vane(f,[P(.144,-1.701,1.87),P(.331,-1.453,1.88),P(.487,-1.321,2.015)],
             .046,.041,UP,brass,light)
        # Long bent streamers replace isolated floating emblems.
        vane(f,[P(.193,-1.609,1.84),P(.479,-1.795,1.653),P(.824,-1.602,1.539),
                P(1.217,-1.292,1.64),P(1.653,-.794,2.121)],.048,.022,UP,brass,light,ice)
        vane(g,[P(.26,-1.566,1.957),P(.365,-1.387,1.992),P(.456,-1.206,2.081)],
             .016,.017,UP,ice,flash)
    vane(f,[(0,-1.954,2.003),(0,-1.629,2.069),(0,-1.319,2.298),
            (0,-1.014,2.483),(0,-.7,2.593)],.078,.08,RIGHT,blue,navy,teal)
    for s in SIDES:
        vane(f,[(s*.028,-1.612,2.095),(s*.108,-1.431,2.225),(s*.171,-1.164,2.323),
                (s*.212,-.931,2.461)],.073,.066,RIGHT,teal,navy,flash)
    vane(enamel,[(0,-1.666,2.045),(0,-1.537,2.192),(0,-1.298,2.367),
                 (0,-1.096,2.559),(0,-1.061,2.753)],.084,.071,RIGHT,teal,blue,ice)
    for j in range(4):
        z = 1.635-.162*j
        y = -1.383+.087*j
        vane(f,[(0,y+.031,z+.087),(0,y,z-.085),(0,y+.051,z-.294)],
             .255-.018*j,.079,RIGHT,ice,teal,blue)
        for s in SIDES:
            vane(f,[(s*.057,y-.093,z-.09),(s*.164,y-.086,z-.041),
                    (s*.292,y+.046,z+.077)],.027,.023,UP,blue,teal,flash)
    # Tuck the tail behind the shoulders so the encounter radius and the
    # distance used to place the card stay close to the previous model.
    for part in m.parts:
        for v in part.v:
            v.y -= .31*max(0.,v.y-1.21)
    return m,crown(m,0,.15),.204,False


if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    only = ARGV[ARGV.index('--only')+1].split(',') if '--only' in ARGV else None
    for build in (pipplet,quillip,flurrit,kilnuckle,sabloom,rillisk,orreryx,vitrayl,torravane):
        if not only or build.__name__ in only:
            export(*assemble(*build()))
