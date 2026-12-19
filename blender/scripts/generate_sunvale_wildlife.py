"""Eight Sunvale creatures. Run with Blender --background --python."""
import sys
from pathlib import Path
from math import cos, sin, tau
import bpy
from mathutils import Euler
sys.path.insert(0, str(Path(__file__).parent))
from generate_monsters import Monster, V, H, mix, loft, catmull, ellipsoid, blade, tuft, lin, assemble, export

INK, IVORY, GOLD = '16132e', 'fff3cc', 'ffb53d'
SIDES = (-1, 1)


class Beast(Monster):
    def __init__(self, name):
        super().__init__(name)
        self.skin = self.part()
        self.light = self.part('Glow', ao=0.)
        self.rock = self.part(smooth=False)

    def oval(self, p, radii, color, angle=0, lit=False, facets=0):
        axes = Euler((0,angle,0)).to_matrix().col
        mat = self.light if lit else self.rock if facets else self.skin
        ellipsoid(mat,p,*axes,*radii,lambda x,y,z: mix(H(color),H(INK),max(0,-z)*.22),
                  facets or 20,6 if facets else 12)

    def horn(self,p,d,length,r,a,b,bend=(0,0,0)):
        tuft(self.skin,p,d,length,r,lambda t:mix(H(a),H(b),t*t),bend)

    def leaf(self,p,d,length,w,a,b,bend=(0,0,0),axis=None):
        blade(self.skin,p,d,length,w,.27*w,lambda t:mix(H(a),H(b),t**1.5),
              axis or (-d[2],0,d[0]),bend=bend)

    def curve(self,pts,r,color,end=None,lit=False):
        end = r if end is None else end
        loft(self.light if lit else self.skin,catmull(pts, max(12,3*len(pts))),
             lambda t,a: ((r+(end-r)*t)*cos(a),(r+(end-r)*t)*sin(a)),10,
             lambda t,a,p:H(color))

    def gaze(self,x,y,z,w,h,color,tilt=0,slit=False):
        # Thin graphic markings, with a different pupil shape for each family.
        for s in SIDES:
            p = (s*x,y,z)
            self.oval(p,(w,.035,h),INK,-s*tilt,True)
            self.oval((s*x,y-.019,z),(w*.84,.023,h*.75),color,-s*tilt,True)
            if slit:
                self.oval((s*x,y-.039,z),(.14*w,.009,h*.61),INK,0,True)

    def save(self,flying=False):
        heights = [v.z for part in self.parts for v in part.v]
        floor = 0 if flying else min(heights)
        for part in self.parts:
            for v in part.v:
                v.z -= floor
        export(*assemble(self,(0,0,max(heights)-floor+.21),.18,False))


def morello():
    m = Beast('Morello')
    m.oval((0,0,.37),(.26,.22,.33),'ffdfac')
    m.oval((0,-.165,.41),(.204,.071,.156),'382039')
    m.gaze(.087,-.229,.42,.032,.069,'fff479')
    # Bell cap with flared ivory lip and a curl at the crown.
    for z,rx,rz,c in [(.56,.46,.085,IVORY),(.61,.474,.106,'c32942'),(.68,.39,.234,'ee4348')]:
        m.oval((0,0,z),(rx,rx*.91,rz),c)
    m.horn((0,0,.86),(.2,0,1),.18,.108,'eb354e','ff945a',(.13,0,-.081))
    for i in range(10):
        a = i*tau/10
        m.oval((.347*cos(a),.315*sin(a),.765),(.06,.06,.053),IVORY)
    for s in SIDES:
        m.oval((s*.115,-.055,.084),(.109,.154,.082),'602638')
        m.leaf((s*.176,0,.34),(s,0,-.4),.214,.073,'ffa34c','dd3252')
        m.oval((s*.145,-.223,.362),(.032,.014,.013),'ff8182',lit=True)
    m.save()


def brineclaw():
    m = Beast('Brineclaw')
    shell,red = '163454','e53532'
    m.oval((0,0,.48),(.56,.406,.32),shell,facets=12)
    for j in range(3):
        m.oval((0,-.305,.315+.07*j),(.28+.054*j,.089,.056),'f6b780')
    m.gaze(.177,-.385,.572,.124,.047,'61fff1',.32)
    for s in SIDES:
        for j in range(3):
            y = -.155+j*.235
            m.curve([(s*.35,y,.45),(s*(.68+j*.08),y,.37),(s*(.84+j*.09),y-.1,.027)],.093,shell,.025)
            m.oval((s*(.68+j*.08),y,.37),(.114,.112,.12),red,facets=8)
        m.curve([(s*.38,0,.48),(s*.9,-.09,.475),(s*.86,-.38,.69)],.126,shell)
        m.oval((s*.88,-.39,.75),(.302,.236,.274),red)
        m.horn((s*1.03,-.39,.83),(s*.22,0,1),.54,.166,red,'ff9147',(-s*.314,0,-.057))
        m.horn((s*.76,-.412,.79),(-s*.4,0,1),.383,.129,red,IVORY,(s*.117,0,0))
        for j in range(3):
            m.leaf((s*.23,-.08,.62),(s,.13,.43+j*.55),.45-j*.04,.111,red,GOLD)
    m.horn((0,-.21,.69),(0,-.23,1),.346,.077,GOLD,IVORY)
    m.save()


def monolith():
    m = Beast('Monolith')
    stone,edge,rune = '403653','9583aa','45fbda'
    # Disconnected stone limbs orbit a suspended, diamond-shaped core.
    for j in range(3):
        m.oval((0,0,.83+.235*j),(.32+.15*j,.33+.069*j,.196),stone,facets=7)
    m.oval((0,0,1.77),(.423,.364,.396),stone,facets=8)
    m.oval((0,-.343,1.76),(.268,.048,.119),INK)
    m.oval((0,-.391,1.76),(.084,.019,.084),rune,lit=True,facets=4)
    for k in range(2):
        m.oval((0,-.483-.042*k,1.28),(.263-.099*k,.071,.307-.104*k),[GOLD,rune][k],facets=4,lit=k==1)
    for s in SIDES:
        m.oval((s*.762,0,1.53),(.387,.39,.408),edge,facets=6)
        m.oval((s*1.058,-.064,1.16),(.155,.164,.229),rune,lit=True)
        m.oval((s*1.13,-.147,.847),(.327,.336,.411),stone,facets=7)
        for j in range(3):
            m.oval((s*(.93+j*.197),-.31,.559),(.121,.174,.196),edge,facets=6)
            m.oval((s*(.56+.167*j),0,1.881),(.107,.12,.527-.105*j),stone,s*(.25+.22*j),facets=5)
        m.curve([(s*.82,-.36,1.61),(s*.72,-.39,1.53),(s*.82,-.36,1.45)],.022,rune,lit=True)
    m.save(True)


def nectara():
    m = Beast('Nectara')
    plum,rose = '502060','ef5097'
    m.oval((0,0,.891),(.149,.15,.457),plum)
    m.oval((0,-.035,1.19),(.237,.205,.226),'fff2d6')
    m.gaze(.097,-.22,1.182,.059,.089,'28e8cb',.15,True)
    for s in SIDES:
        for j in range(5):
            a = .77-j*.393
            d = (s*cos(a),.085,sin(a))
            length = [1.32,1.12,.87,.96,1.12][j]
            for k,c in enumerate([plum,rose,'ffb064']):
                m.leaf((0,-.057*k,.98),d,length*(1-.155*k),(.302-.068*k),c,[rose,'ff9275',IVORY][k])
        for a in (.77,-.41):
            for k,c in enumerate([GOLD,plum,'4aeedb']):
                m.oval((s*.76*cos(a),-.09-k*.02,.98+.76*sin(a)),(.127-.038*k,.028,.157-.046*k),c,s*a)
        m.curve([(s*.09,0,1.33),(s*.154,0,1.56),(s*.266,0,1.73),(s*.297,0,1.89)],.019,plum,.008)
        m.oval((s*.297,0,1.89),(.047,.047,.047),GOLD,lit=True)
        m.curve([(s*.095,0,.73),(s*.254,0,.4),(s*.424,0,.29),(s*.491,0,.14)],.034,rose,.008)
    m.save(True)


def voltusk():
    m = Beast('Voltusk')
    coal,bolt = '252443','facc34'
    m.oval((0,.07,.45),(.414,.579,.38),coal)
    m.oval((0,-.361,.479),(.39,.337,.326),bolt)
    m.oval((0,-.627,.425),(.253,.152,.181),'965357')
    m.gaze(.19,-.609,.613,.091,.052,'ff8c18',.295,True)
    m.curve([(-.027,-.47,.791),(-.084,-.565,.709),(.047,-.587,.722),(-.016,-.661,.621)],.019,IVORY,lit=True)
    for s in SIDES:
        m.oval((s*.085,-.77,.44),(.032,.018,.048),INK)
        m.horn((s*.17,-.637,.347),(s,.04,-.24),.354,.082,IVORY,GOLD,(-s*.104,0,.338))
        m.leaf((s*.223,-.32,.642),(s*.81,0,1),.355,.143,coal,bolt)
        for y in (-.26,.352):
            m.oval((s*.254,y,.209),(.129,.133,.227),coal)
            m.oval((s*.254,y,.074),(.14,.155,.079),'463047',facets=8)
    for j in range(6):
        m.horn((0,-.34+j*.145,.702),(0,.75,1),.529-.046*j,.14,coal,bolt,(0,.19,-.045))
    m.save()


def medusol():
    m = Beast('Medusol')
    blue,ice = '5752bf','84f9ff'
    for i in range(9):
        a = tau*i/9
        pts = [(.29*cos(a)+.082*sin(6*t+a),.29*sin(a)+.089*t,1.13-t*(.8+.161*cos(a*3))) for t in lin(13)]
        m.curve(pts,.046,blue,.01)
        m.oval(pts[-1],(.04,.04,.063),ice,lit=True)
    m.oval((0,0,1.071),(.367,.379,.313),'302457')
    for s in SIDES:
        m.curve([(s*.07,-.378,1.013),(s*.145,-.363,1.082),(s*.211,-.317,1.013)],.018,ice,lit=True)
        m.oval((s*.212,-.298,.976),(.045,.018,.019),'ffa4cb',lit=True)
    m.oval((0,0,1.346),(.584,.554,.136),ice,lit=True)
    m.oval((0,0,1.415),(.573,.548,.459),blue)
    for i in range(12):
        a = i*tau/12
        m.oval((.498*cos(a),.471*sin(a),1.416),(.124,.119,.162),'b284ef')
        m.oval((.47*cos(a),.45*sin(a),1.656),(.034,.034,.049),ice,lit=True)
    m.oval((0,0,1.891),(.105,.105,.23),'ff87cb',facets=5)
    m.save(True)


def citadillo():
    m = Beast('Citadillo')
    jade,moss = '18534d','72ac56'
    m.oval((0,.17,.612),(.796,.944,.51),jade)
    m.oval((0,.176,.767),(.898,1.03,.185),'d79c49')
    m.oval((0,.17,.84),(.844,.976,.638),moss,facets=12)
    m.oval((0,-.826,.652),(.384,.453,.34),jade)
    m.oval((0,-1.043,.531),(.326,.247,.165),'ebce8a')
    m.gaze(.189,-1.216,.709,.113,.048,'ffd13c',.17,True)
    for s in SIDES:
        for y in (-.42,.674):
            m.oval((s*.587,y,.334),(.252,.31,.352),jade)
            for j in range(3):
                m.horn((s*(.473+j*.115),y-.184,.147),(0,-1,-.28),.206,.073,'deb063',IVORY)
        for j in range(4):
            m.oval((s*.686,-.304+j*.318,.953),(.172,.212,.205),jade,facets=6)
    for x,y,z in [(0,.26,1.78),(-.39,.144,1.443),(.4,.094,1.572),(.07,-.269,1.381)]:
        m.oval((x,y,z),(.197,.211,.609),'5bc5a2',x*.86,facets=5)
        m.oval((x,y-.191,z),(.038,.033,.125),'fff883',lit=True)
    m.save()


def pyrewing():
    m = Beast('Pyrewing')
    wine,fire = '731e45','ff592b'
    m.oval((0,0,1.06),(.321,.452,.394),wine)
    m.curve([(0,-.177,1.16),(0,-.36,1.45),(0,-.268,1.793),(0,-.443,2.079)],.164,fire,.094)
    m.oval((0,-.467,2.126),(.214,.239,.21),IVORY)
    m.horn((0,-.643,2.081),(0,-1,-.15),.365,.093,GOLD,wine,(0,0,-.079))
    m.gaze(.11,-.669,2.158,.085,.037,'ff5415',.34,True)
    for s in SIDES:
        m.curve([(s*.142,0,.962),(s*.171,.09,.506),(s*.191,-.05,.076)],.051,wine,.034)
        for j in (-1,0,1):
            m.curve([(s*.191,-.05,.076),(s*.191+j*.065,-.16,.045),(s*.191+j*.116,-.27,.022)],.032,GOLD,.009)
        for j in range(8):
            d = (s,.13,1.36-j*.268)
            m.leaf((s*.217,.03,1.19-j*.054),d,1.38-j*.084,.159,wine,fire,(s*.095,0,.238))
            m.leaf((s*.176,-.081,1.17-j*.054),d,.909-j*.061,.119,fire,GOLD)
        for j in range(3):
            m.leaf((s*.11,-.4,2.23),(s*.45,.68,1-j*.4),.461,.079,fire,GOLD,(0,.181,0))
            m.leaf((s*.116,.21,.99),(s*(.35+j*.32),.58,-1),.981,.136,wine,fire)
    m.save()


if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for build in (morello,brineclaw,monolith,nectara,voltusk,medusol,citadillo,pyrewing):
        build()
