"""Species-specific silhouettes and secondary colours, in Blender metres."""
from generate_monsters import V, H, sin, cos, tau, lin, mix, sstep, loft, ellipsoid, tube, catmull

IVORY, GOLD, JADE, ICE = 'fff4d9', 'ffbd49', '27c698', 'a4ffff'
AXES = ((1,0,0),(0,1,0),(0,0,1))


def finish(m):
    skin, glow = m.part(), m.part('Glow', ao=0)
    name = m.name
    # Keep painted features and geometry together when lengthening the torso.
    # Only the back half stretches, leaving muzzle and eyes undistorted.
    stretch = {'Bellugauss':1.44,'Matrigon':1.19,'Emberlynx':1.21,
               'Fractox':1.14,'Xalamander':1.29,'Voltusk':1.25,
               'Solstag':1.17,'Icosacorn':1.18,'Integribex':1.15,
               'Citadillo':1.15,'Iceray':1.35,'Tessaleon':1.19}

    def bead(p, r, color, lit=False):
        c = H(color)
        ellipsoid(glow if lit else skin, p, *map(V, AXES),
                  *((r,)*3 if isinstance(r,float) else r), lambda x,y,z:c, 10, 7)

    def thread(pts, r, color, lit=False):
        tube(glow if lit else skin, catmull(pts,18), lambda t:r*(1-.64*t), H(color), 6)

    def sweep(control, width, depth, base, tip, axis=(1,0,0), scallop=0.):
        """A swept lock, pinion or veil with a folded ridge and painted margins."""
        pts = catmull(control,19)
        a,b = H(base),H(tip)
        def section(t,th):
            edge = 1-scallop*max(0,cos(19*t))**4
            w = (.54+.69*sin(3.65*t))*(1-t)**.38
            ridge = .26*abs(cos(th))
            return width*w*edge*cos(th), depth*w*(sin(th)+ridge)
        def pigment(t,th,p):
            u = abs(cos(th))
            c = mix(a,b,.8*sstep(.24,.91,t)+.25*sstep(.87,1,u))
            vein = .35*sstep(.34,.02,u)+.49*sstep(.073,.008,abs(t+.22*u-.65))
            return mix(c,b,vein)
        loft(skin,pts,section,12,pigment,U=[V(axis)]*len(pts))

    def toes(x,y,z,scale,colour,claw=None):
        for i in (-1,0,1):
            u = x+i*.057*scale
            v = y+.019*scale*abs(i)
            bead((u,v,z),(.041*scale,.064*scale,.037*scale),colour)
            if claw:
                fin((u,v-.023*scale,z),(.018*i*scale,-.085*scale,-.023*scale),
                    .022*scale,claw,IVORY,(0,0,.009*scale),axis=(1,0,0))

    # Curved, two-tone feathers with a raised spine and a contrasting dipped tip.
    def fin(p, delta, w, base, tip, bend=(0,0,0), axis=None, angular=False):
        d, b = V(delta), V(bend)
        u = V(axis or (-d.z,0,d.x)).normalized()
        a, c = H(base), H(tip)
        def section(t, angle):
            radius = (1-abs(2*t-1)) if angular else sin(t*3.14159)**.72
            return w*radius*cos(angle), w*.39*radius*sin(angle)
        def paint(t, angle, pos):
            shaft = sin(angle)**8
            edge = t+.12*cos(2*angle)
            band = sstep(.068,.017,abs(edge-.48))
            return mix(a,c,.22*t+.68*sstep(.64,.74,edge)+.24*shaft+.47*band)
        pts = [V(p)+d*t+b*t*(1-t)*4 for t in lin(9)]
        loft(skin,pts,section,4 if angular else 8,paint,U=[u]*len(pts))

    if name == 'Morello':
        # Tiny forest sprite sheltering a second, unopened cap.
        thread([(-.18,0,.8),(-.28,0,.99),(-.41,0,1.02)],.028,'623251')
        bead((-.41,0,1.02),(.091,.084,.067),'f94760')
        for i in range(14):
            a = tau*i/14
            bead((.39*cos(a),.35*sin(a),.556),(.07,.067,.053),IVORY)
    elif name == 'Peapod':
        for i in range(3):
            bead((.19+.051*i,.067,.67+.063*i),.048-.007*i,'ffbd55')
    elif name == 'Medusol':
        # Scalloped luminous ribs running down the bell.
        for i in range(8):
            a = tau*(i+.5)/8
            pts = [(.58*sin(t)*cos(a),.55*sin(t)*sin(a),1.415+.464*cos(t))
                   for t in [.1+1.32*u for u in lin(9)]]
            thread(pts,.014,'f7c7ff',True)
    elif name == 'Voltusk':
        thread([(0,.5,.5),(0,.83,.57),(0,.7,.74),(0,.98,.85)],.04,'35254d')
        fin((0,.9,.8),(0,.25,.24),.106,'ff821b','fff566',axis=(0,-1,1),angular=True)

    for s in (-1,1):
        if name == 'Plusling':
            # Downy cumulus mantle, tapering to raindrop primaries.
            for j in range(3):
                sweep([(s*.196,.013,.332),(s*.302,.048,.314-j*.034),
                       (s*(.47-.029*j),.097,.436-.113*j),(s*(.51-.054*j),.16,.52-.13*j)],
                      .061,.036,'52abdb','fffae5',(0,0,1))
            for j in range(2):
                bead((s*(.182+.056*j),-.021,.491-.046*j),(.057,.071,.056),'b3f5ff')
            # Little cloud ears, one long and one short lobe on each side.
            for j in range(2):
                fin((s*.19,0,.41-j*.056),(s*(.22-.045*j),.045,.16-.12*j),
                    .071,'40a1d9',IVORY,(0,0,-.035))
            bead((s*.21,-.105,.478),.027,IVORY)
        elif name == 'Fractox':
            for y in (-.194,.164):
                toes(s*.091,y,.027,.56,'594185')
            sweep([(s*.087,-.142,.521),(s*.154,-.148,.48),
                   (s*.22,-.058,.416),(s*.204,.067,.482)],
                  .048,.024,'fff1db','dc93ed',(0,0,1))
            for i in range(2):
                sweep([(s*.132,-.228,.895),(s*.164,-.214,1.005),
                       (s*(.225+.031*i),-.135,1.093-.06*i)],
                      .022,.011,'552c8a','ffd782')
            for j in range(3):
                fin((s*.13,-.27,.64-.048*j),(s*(.206-.033*j),.11,.04-.085*j),
                    .057,'6a40b6','ffc7ed',(0,-.04,-.034))
            for j in range(2):
                fin((s*.105,-.18,.43),(s*.14,.25,.06+.089*j),.048,'4a2c83','ffba64')
        elif name == 'Infinitail':
            # Side sails rising from the outer turn of the figure eight.
            for j in range(3):
                sweep([(s*.976,0,1.415-j*.076),(s*1.176,.063,1.481-j*.111),
                       (s*(1.337+.079*j),.204,1.723-.086*j),
                       (s*(1.357+.149*j),.19,2.035-.136*j)],
                      .086,.024,'137089','ffde91',(1,0,-s*.55),.18)
            # Luminous streamers follow the two lobes like comet trails.
            for j in range(2):
                pts = [(s*.87,.07,1.36),(s*(1.17+.08*j),.15,1.24),
                       (s*(1.33+.14*j),.23,.89),(s*(1.68+.19*j),.38,.83+.17*j)]
                thread(pts,.019-j*.007,['edab41','fff7b2'][j],True)
                fin(pts[-1],(s*.23,.08,.14),.052,'ffa242',IVORY)
        elif name == 'Budbun':
            for j in range(3):
                sweep([(s*.104,.074,.274),(s*(.216+.034*j),.12,.316),
                       (s*(.348+.041*j),.308,.45-j*.101),
                       (s*(.321+.062*j),.486,.541-.134*j)],
                      .091,.029,'bc325d','ffd6ad',(0,0,1),.18)
            toes(s*.132,-.266,.052,.85,'fff3db')
            for j in range(4):
                fin((s*.08,.14,.24),(s*(.19+.04*j),.17,.23-.1*j),
                    .091,'e04578','ffd1bf',(0,.04,.04))
            bead((s*.213,-.258,.45),.021,'fff4ab')
        elif name == 'Peapod':
            sweep([(s*.104,-.158,.183),(s*.205,-.243,.146),
                   (s*.289,-.24,.249),(s*.329,-.17,.41)],
                  .083,.027,'166872','cbef71',(1,0,-s*.5))
            for i in range(3):
                bead((s*(.303+.04*i),-.12+.08*i,.316+.036*i),
                     (.048,.051,.056),['f6e873','b2e460','77cb69'][i])
            fin((s*.1,.14,.24),(s*.15,.36,.19),.115,'155668','b3ee5e',
                (0,0,-.11),axis=(1,0,0))
        elif name == 'Emberlynx':
            for y in (-.521,.274):
                toes(s*.205,y,.058,1.29,'512746','dca764')
            for j in range(3):
                sweep([(s*.182,-.516,.78-j*.037),(s*.298,-.559,.747-j*.039),
                       (s*.379,-.494,.767-j*.073),(s*(.456-.047*j),-.38,.919-j*.139)],
                      .057,.031,'8c2940','ffba4c',(0,0,1),.16)
            # Layered fire along the shoulders tapers into the spine.
            for j in range(4):
                fin((s*.18,-.21+.135*j,.68),(s*.13,.36-.04*j,.35-.05*j),
                    .095,'a22b40','ffcc47',(0,0,-.105),axis=(0,1,-1))
            for j in range(2):
                thread([(s*.11,-.766,.71+j*.025),(s*.25,-.77,.72+j*.04),
                        (s*.45,-.66,.68+j*.09)],.009,'ffe3ab')
        elif name == 'Iceray':
            # Continuous web beneath the leading edge and trailing barbs.
            for j in range(2):
                sweep([(s*.234,-.483+.29*j,.712),(s*.522,-.351+.31*j,.854),
                       (s*.883,-.206+.254*j,1.048),(s*(1.28-.18*j),.238+.187*j,1.17)],
                      .312,.048,'1c376d','4ee5eb',(0,1,0),.16)
            for i in range(4):
                thread([(s*.312,-.676+.093*i,.626),(s*.374,-.561+.093*i,.588),
                        (s*.419,-.501+.084*i,.64)],.012,'145a81')
            for j in range(3):
                fin((s*.21,.19+.1*j,.7),(s*(.71-.2*j),.86,.13-.13*j),
                    .109,'24408e','85fff9',(0,0,-.15),axis=(1,-s*.6,0),angular=True)
        elif name == 'Solstag':
            # Split hooves and white fetlock hair above long cannon bones.
            for y in (-.503,.503):
                for i in (-1,1):
                    bead((s*.205+.039*i,y-.061,.063),(.044,.094,.059),'32244e')
                sweep([(s*.206,y,.37),(s*.244,y+.046,.241),(s*.22,y+.189,.153)],
                      .061,.038,'365999','ffdc83')
            for j in range(4):
                sweep([(s*.118,-.58,1.434-.079*j),(s*.245,-.641,1.352-.073*j),
                       (s*(.401+.04*j),-.495,1.162-j*.101),
                       (s*(.526+.04*j),-.11,1.303-j*.166)],
                      .106,.038,'233767','6fead8' if j%2==0 else 'ffc468',(0,0,1),.18)
            # A sweeping mantle of sunrise colours down the breast.
            for j in range(5):
                fin((s*.12,-.49,1.44-j*.11),(s*(.31-.04*j),.15,-.45),
                    .091,'263275','ffc361',(s*.085,-.115,0))
            for j in range(3):
                fin((s*.08,.49,1),(s*.11,.57-j*.115,-.26+j*.24),.106,
                    '20255d','ffce6b',(0,.07,.17),axis=(1,0,0))
        elif name == 'Vespera':
            for j in range(3):
                sweep([(s*.055,-.408,1.202-.123*j),(s*.159,-.448,1.042-.119*j),
                       (s*.181,-.354,.884-.126*j),(s*.111,-.291,.786-.14*j)],
                      .105,.041,'a762bc','fff1cd',(1,0,0),.22)
            for i in range(3):
                thread([(s*.129+.049*i,-.126,.641),(s*.118+.052*i,-.2,.523),
                        (s*.119+.048*i,-.251,.46)],.024,'ffab53')
            for j in range(3):
                fin((s*.12,.16,1.05),(s*(.33+.19*j),.51,-.89+.12*j),
                    .145,'3a2160','ff79c5',(s*.13,0,0))
            fin((s*.21,-.14,1.74),(s*.24,.12,.43),.078,'301848','ffa0cd')

        elif name == 'Morello':
            for j in range(3):
                sweep([(s*.102,-.135,.283),(s*.197,-.143,.21),(s*.28,-.097+.128*j,.149),
                       (s*.311,-.156+.192*j,.173)],.074,.031,'a33450','ffbb58',(0,1,0))
            thread([(s*.164,-.018,.382),(s*.285,-.011,.299),(s*.349,-.052,.34)],.029,'622744')
            bead((s*.344,-.048,.334),(.045,.054,.053),'ffdda5')
            fin((s*.05,-.156,.264),(s*.232,-.014,-.12),.061,'3e7866','b3ed83')
        elif name == 'Brineclaw':
            for j in range(3):
                y = -.155+j*.235
                sweep([(s*(.661+j*.08),y,.41),(s*(.817+.08*j),y,.291),
                       (s*(.866+.09*j),y-.058,.095)],.072,.061,'ae2947','ff994a')
                fin((s*(.68+j*.08),y,.37),(s*.135,.065,.185),.077,'872848','ffbf73',angular=True)
            for j in range(3):
                fin((s*(.743+.098*j),-.578,.622),(s*.058,-.026,.255),
                    .053,'9c2243','ffa04a',angular=True)
            for j in range(3):
                fin((s*(.94+.045*j),-.39,.79),(s*.36,0,.4-.21*j),
                    .082,'b31f48','ffca64',angular=True)
                bead((s*(.8+.085*j),-.615,.736+.038*j),.027,IVORY)
            thread([(s*.12,-.29,.708),(s*.22,-.28,1.04),(s*.63,-.18,1.22)],.019,'ff9055')
        elif name == 'Monolith':
            for i in range(3):
                fin((s*(.072+.092*i),-.329,1.88),(s*(.021+.102*i),.063,.485-.115*i),
                    .086,'322755','e1a551',angular=True)
                fin((s*(.107+.072*i),-.367,1.72),(s*.044,.023,-.219+i*.045),
                    .049,'634f87','ffca64',angular=True)
            for i in range(2):
                thread([(s*.841,-.186,1.159+i*.086),(s*1.012,-.297,1.076+i*.086),
                        (s*1.304,-.173,1.158+i*.086)],.028,'f1bc64')
            # Interlocked obsidian knuckles, gold fault lines and a second
            # articulated shoulder shell around the suspended rune.
            for j in range(3):
                x = s*(.915+j*.197)
                fin((x,-.384,.86),(0,-.078,-.43),.117,'1a1834','99839a',angular=True)
                fin((x,-.44,.776),(0,-.051,-.22),.036,'ca7f26','ffdb79',angular=True)
                fin((s*(.55+.14*j),-.204,1.39),(s*.325,0,.69-.084*j),
                    .172,'282547','c88e58',angular=True)
            for k in range(2):
                thread([(s*.11,-.448,1.56+k*.064),(s*.4,-.431,1.35+k*.064),
                        (s*.488,-.302,1.22+k*.064),(s*.26,-.321,.951+k*.064)],
                       .022,['d79d49','38ebda'][k],k==1)
            # Broken arch and keystones floating behind the sentinel.
            pts = [(s*.79*cos(t),.27,1.81+.79*sin(t)) for t in lin(12) for t in [t*1.41]]
            thread(pts,.04,GOLD)
            for i in [3,6,9,11]:
                x,y,z = pts[i]
                fin((x,y,z-.13),(0,0,.26),.086,'367097','76fff0',angular=True)
            for j in range(3):
                fin((s*(.94+j*.19),-.473,.54),(0,0,.208),.051,'595080',ICE,angular=True)
        elif name == 'Nectara':
            # Scalloped swallowtails with a bright eye at the end.
            sweep([(s*.336,.083,.614),(s*.582,.03,.441),(s*.782,.021,.236),
                   (s*.732,-.092,.041)],.109,.026,'612668','ff8c80',(1,0,-s*.6),.21)
            bead((s*.735,-.014,.263),(.041,.02,.061),'3be4dc')
            for j in range(3):
                sweep([(s*.072,-.084,.906),(s*.121,-.181,.804-j*.053),
                       (s*.224,-.146,.741-j*.118)],.063,.017,'9b3b76','ffda7c',(0,0,1))
            for i in range(5):
                a = .77-i*.393
                r = [1.32,1.12,.87,.96,1.12][i]
                for j in range(3):
                    t = r*(.73+.069*j)
                    bead((s*t*cos(a),.085*t-.079,.98+t*sin(a)),.03-.006*j,IVORY,True)
            fin((s*.048,-.13,1.07),(s*.29,-.105,-.27),.089,'ff9582','fff5ad')
            fin((s*.34,.02,.36),(s*.31,0,-.33),.086,'cc2d83','31fcd9')
        elif name == 'Voltusk':
            for y in (-.26,.352):
                for i in (-1,1):
                    bead((s*.254+.054*i,y-.093,.081),(.059,.122,.075),'473456')
                fin((s*.308,y,.208),(s*.151,.144,.139),.086,'543055','ffb652',angular=True)
            for j in range(3):
                sweep([(s*.219,-.421,.61-j*.082),(s*.361,-.458,.557-j*.078),
                       (s*.466,-.397,.527-j*.074),(s*.579,-.231,.653-j*.145)],
                      .091,.048,'542340','ff9c25',(0,0,1),.18)
            for i in range(3):
                fin((s*.24,-.31+.183*i,.55),(s*.31,.31,.05+.067*i),
                    .116,'382348','ffca21',angular=True)
            fin((s*.22,-.64,.35),(s*.22,-.06,-.17),.056,'ff9423',IVORY)
        elif name == 'Medusol':
            for j in range(3):
                sweep([(s*(.225+.101*j),.034,1.343),(s*(.389+.076*j),.144,.962),
                       (s*(.369+.118*j),.29,.571),(s*(.255+.049*j),.414,.218+j*.056)],
                      .106,.035,'4532a0','e899ff',(1,0,0),.29)
            pts = [(s*.45,0,1.39),(s*.72,.12,1.08),(s*.56,.19,.59),(s*.79,0,.36)]
            thread(pts,.043,'dd95ff')
            bead(pts[-1],(.059,.059,.105),'ffbfed',True)
        elif name == 'Citadillo':
            for j in range(3):
                fin((s*(.352+.209*j),-.662+.18*j,1.053),(s*.143,-.208,.48-j*.054),
                    .173,'286862','dbdc69',angular=True)
                fin((s*(.428+.109*j),-.65,.542),(s*.126,-.037,-.235),
                    .093,'143d43','85cc75',angular=True)
            thread([(s*.042,-1.266,.747),(s*.178,-1.219,.811),(s*.322,-1.096,.851)],
                   .045,'508956')
            # Layered cliff ledges and tiny trees below the crystal towers.
            for j in range(3):
                x,y = s*(.48+.071*j),.53-.337*j
                for k in range(3):
                    fin((x,y,1.04+k*.151),(0,0,.43-k*.045),.187-.029*k,
                        '104949','a6e365',angular=True)
                fin((s*.25,-.87,.71),(s*.32,.17,.22-j*.16),.09,'115052','ffc460')
        elif name == 'Pyrewing':
            for j in range(4):
                sweep([(s*.171,-.009,1.227-j*.073),(s*.547,-.084,1.427-j*.136),
                       (s*.976,-.077,1.554-j*.184),(s*(1.592-.108*j),.167,2.13-j*.342)],
                      .124,.039,'852453','ffbd45',(0,0,1),.21)
            sweep([(s*.083,-.556,2.214),(s*.234,-.492,2.244),(s*.372,-.226,2.271),
                   (s*.489,.097,2.457)],.071,.029,'d53440','ffac37',(0,0,1))
            for i in range(5):
                fin((s*.061,-.357,1.71-i*.116),(s*(.26+.034*i),.08,-.42),
                    .088,'ff6428','fff795',(s*.045,-.137,.05))
            for j in range(3):
                pts = [(s*.14,.16,1.12),(s*.46,.74,.62),(s*(1+.21*j),1.18,.26),
                       (s*(1.29+.17*j),1.45,.99-.28*j)]
                thread(pts,.062-.012*j,['ff9133','e32e50','ffcc44'][j])
                fin(pts[-1],(s*.19,.095,.46),.094,'f22b4d','ffec76',(0,0,-.064))

        elif name == 'Minuck':
            for j in range(3):
                sweep([(s*.176,-.084,.378),(s*.261,-.103,.301),
                       (s*(.343+.029*j),-.021,.231+j*.046),
                       (s*(.363+.057*j),.126,.238+j*.077)],
                      .061,.027,'e5892d','fff7b6',(0,0,1))
            sweep([(s*.041,-.06,.662),(s*.071,.036,.741),(s*.054,.18,.747),
                   (s*.034,.224,.679)],.054,.031,'b24b32','ffc945')
            # Soft swept-back flight feathers and two unruly curls.
            for j in range(3):
                fin((s*.18,-.045,.32-j*.037),(s*.14,.31-j*.05,.111-j*.063),
                    .062,'ffad26',IVORY,(s*.041,0,-.045),axis=(0,0,1))
            fin((s*.025,-.03,.65),(s*.062,.164,.149+s*.041),.045,'ffa832','fff693',(0,0,.06))
        elif name == 'Cactorial':
            # A skirt of agave leaves, each folded along its midrib.
            for j in range(4):
                sweep([(s*.103,-.026,.155),(s*.188,-.161+j*.114,.143),
                       (s*.254,-.211+j*.14,.087),(s*.289,-.251+j*.172,.11)],
                      .068,.023,'206451','b8e965',(0,1,0))
            for j in range(2):
                fin((s*.301,0,.543),(s*(.101-j*.188),.017,.104+.041*j),
                    .044,'c83671','ffba78')
            # Prickly pear buds on the upturned arms.
            bead((s*.333,0,.545),(.042,.041,.066),'f45286')
            for j in (-1,1):
                fin((s*.333,0,.49),(j*.083,0,.086),.032,'218654','d4f770')
            for j in range(3):
                fin((s*.123,0,.161),(s*.176,.13*j-.1,-.078+.033*j),
                    .052,'248352','d3eb64',(0,0,.037))
        elif name == 'Limguin':
            # Crested penguin: pale gold feathers swept out behind the eye.
            for j in range(2):
                sweep([(s*.108,-.123,.615),(s*.163,-.114,.645-j*.021),
                       (s*.214,-.036,.692-j*.034),(s*.254,.043,.669-.054*j)],
                      .024,.013,'ffb744','ffffdb',(0,0,1))
            sweep([(s*.173,-.032,.389),(s*.247,-.033,.339),
                   (s*.336,.014,.261),(s*.369,.123,.241)],
                  .079,.028,'273761','7475b1',(0,1,0))
            # Snowy ear warmers and trailing tassels.
            bead((s*.182,-.018,.548),(.059,.09,.085),'ac2b61')
            bead((s*.221,-.018,.548),(.039,.071,.066),'ff737d')
            for i in range(3):
                thread([(s*.218,-.043,.51),(s*.236,-.053,.45),
                        (s*(.226+.022*i),-.04,.392+.019*i)],.012,IVORY)
        elif name == 'Xalamander':
            for x,y in ((.224,-.184),(.212,.312)):
                toes(s*x,y-.039,.026,.64,'e36145')
            for j in range(3):
                sweep([(s*.113,-.269,.302),(s*.237,-.218,.321-j*.018),
                       (s*(.34+.048*j),-.083,.46-j*.083),
                       (s*(.353+.044*j),.089,.537-.096*j)],
                      .047,.018,'ac2452','ffbd49',(0,0,1),.29)
            for j in range(5):
                fin((s*.063,-.17+j*.097,.275),(s*.067,.117,.148-.017*j),
                    .047,'bb275e','ffbc38',axis=(0,1,-1))
                bead((s*.137,-.107+.065*j,.204),.015,'ff9645',True)
        elif name == 'Toadds':
            # Broad webbing on the hind feet and a pair of leaf-shaped crests.
            for j in range(3):
                fin((s*.27,-.036,.051),(s*(.032+.046*j),-.192+.024*j,-.033),
                    .041,'13856b','b4ee71',axis=(1,0,0))
            for j in range(2):
                sweep([(s*.163,-.098,.431),(s*.252,-.015,.484-.049*j),
                       (s*.325,.119,.505-j*.102),(s*.336,.189,.559-.134*j)],
                      .068,.029,'116359','b9de51',(0,0,1))
            # Inflated golden vocal sacs.
            bead((s*.209,-.205,.283),(.092,.077,.081),'ffbf46')
            bead((s*.225,-.267,.311),(.023,.011,.014),'fff8cb')
            for i in range(3):
                bead((s*.214+.045*(i-1),-.353,.03),.023,'ffc452')
        elif name == 'Ladybit':
            for j in range(3):
                bead((s*(.214+.031*j),-.184+.224*j,.06),
                     (.031,.041,.028),'ef5864')
            # Contrasting rim on each wing case.
            sweep([(s*.146,-.119,.235),(s*.232,-.013,.219),(s*.245,.204,.234),
                   (s*.116,.373,.248)],.046,.026,'ba2145','ffad56',(0,0,1))
            fin((s*.037,-.316,.381),(s*.036,.013,.094),.022,'2e2453','ffa653')
            for i in range(2):
                fin((s*.16,-.063,.292),(s*(.32-.043*i),.27,.25-.22*i),
                    .087,'acbafa','fff4bf',(0,0,.041))
            bead((s*.158,-.154,.284),.039,'ffc954')
        elif name == 'Escargon':
            sweep([(s*.087,-.285,.262),(s*.175,-.264,.315),
                   (s*.223,-.214,.395),(s*.223,-.133,.48)],
                  .051,.019,'6354af','7affe1',(1,0,-s*.55),.28)
            # Opalescent ruffle running along the foot.
            for j in range(7):
                fin((s*.081,-.235+.079*j,.064),(s*(.138-.009*j),.097,.087+.043*sin(j)),
                    .055,'7150ce','7ffff4',axis=(0,1,0))
        elif name == 'Primamba':
            for i in range(3):
                sweep([(s*.079,-.139,.524),(s*(.168+.019*i),-.074,.591),
                       (s*(.29+.022*i),-.096,.77-.057*i),
                       (s*(.272+.058*i),-.078,.967-.124*i)],
                      .069,.025,'633446','f4aa48',(1,0,-s*.39),.16)
            for i in range(2):
                fin((s*.126,-.142,.648+i*.083),(s*.086,-.041,.083),.041,
                    '138487','94ffe0',angular=True)
            for j in range(3):
                fin((s*.073,-.19,.942-.036*j),(s*(.116+.048*j),.082,.27-.076*j),
                    .046,'72334a','ffca51',angular=True)
        elif name == 'Integribex':
            for y in (-.2,.32):
                for i in (-1,1):
                    bead((s*.12+i*.027,y-.052,.041),(.025,.056,.039),'293052')
                fin((s*.118,y,.241),(s*.063,.116,-.076),.038,'7081b0','e1ffff')
            for j in range(3):
                sweep([(s*.086,-.325,.978-.067*j),(s*.175,-.266,.911-.066*j),
                       (s*.221,-.152,.831-.093*j),(s*.187,.023,.88-.124*j)],
                      .083,.048,'f0f7ff','6679b5',(0,0,1),.15)
            for j in range(4):
                fin((s*.077,-.294,.882-.069*j),(s*(.17-.022*j),.024,-.26),
                    .064,'fff9e6','79b8e4',(s*.027,-.064,0))
            fin((s*.025,-.469,.93),(s*.019,.07,-.231),.042,'e9eaff','6276ab',(0,-.049,0))
        elif name == 'Stochopus':
            # A flared mantle with contrasting tips above the arms.
            for j in range(4):
                sweep([(s*.208,-.111+j*.058,.365),(s*.261,-.169+j*.122,.318),
                       (s*.312,-.211+j*.147,.226),(s*.378,-.228+j*.164,.238)],
                      .068,.029,'9c295b','ffac80',(0,1,0))
            # Dumbo fins with two bands of gold pearls.
            fin((s*.222,.081,.773),(s*.33,.02,.231),.153,'b42e69','ffa69c',(0,0,.084))
            for j in range(4):
                bead((s*(.311+.054*j),.032,.918+.036*j),.024-j*.003,GOLD)
        elif name == 'Pavonode':
            for j in range(3):
                thread([(s*.08,-.003,.036),(s*.078,-.067,.023),
                        (s*.08+(j-1)*.056,-.125,.015)],.014,'bf7943')
                sweep([(s*.124,-.026,.663),(s*.211,-.074,.566-j*.042),
                       (s*.249,.031,.442-j*.047),(s*.228,.188,.386-j*.055)],
                      .073,.026,'243460','f66f9a' if j%2 else '60ebbe',(0,0,1))
            for j in range(4):
                fin((s*.036,-.151,.923-.068*j),(s*(.191+.027*j),-.021,-.245),
                    .054,'65238c','3bf8cb',(s*.043,-.063,.02))
            thread([(s*.091,-.185,1.008),(s*.139,-.19,.981),(s*.14,-.19,.9)],.009,GOLD)
            bead((s*.14,-.19,.9),(.019,.019,.034),JADE)
        elif name == 'Tessaleon':
            for y in (-.24,.34):
                toes(s*.174,y-.039,.028,.603,'3d9289',GOLD)
            for j in range(3):
                sweep([(s*.078,-.321,.481),(s*.156,-.317,.517-.037*j),
                       (s*.236,-.242,.573-.084*j),(s*.288,-.098,.659-.138*j)],
                      .061,.023,'124565','85ffc9' if j%2 else 'ffc554',(0,0,1))
            for j in range(6):
                fin((s*.028,-.173+j*.091,.562-.004*j),(s*.094,.083,.237-.021*j),
                    .064,'332885',['ff8569','ffdc64','64ffcb'][j%3],axis=(0,1,-.48),angular=True)
        elif name == 'Zetaphinx':
            toes(s*.221,-1.035,.069,1.37,'ffdfaf','d6a049')
            for j in range(5):
                sweep([(s*.203,-.063,.685),(s*.378,.047,.841-j*.068),
                       (s*.691,.248,1.065-j*.086),(s*(.82+.091*j),.542,1.546-.182*j)],
                      .128,.036,'123678','ffcc76' if j%2 else '39dabc',(0,0,1),.13)
            sweep([(s*.147,-.387,1.305),(s*.232,-.391,1.432),
                   (s*.28,-.352,1.518)],.08,.054,'234280','ffba54')
            # Lapidary lion's mane with alternating lapis and gold locks.
            for j in range(6):
                fin((s*.126,-.399,1.305-j*.089),(s*(.31-.025*j),.046,-.39),
                    .084,['234197','cf7532'][j%2],['44fbe3','ffe280'][j%2],(s*.067,-.084,.025))
        elif name == 'Matrigon':
            # A hooked jaw and ribbed wing shoulders frame the head.
            for j in range(3):
                sweep([(s*.159,-1.021,2.037),(s*.253,-1.061,2.049-.053*j),
                       (s*.358,-.906,2.102-.128*j),(s*.409,-.733,2.233-.202*j)],
                      .069,.043,'442241','f5ad57',(0,0,1))
                sweep([(s*(.351+.204*j),-.11,1.551+j*.184),
                       (s*(.503+.208*j),-.155,1.738+j*.186),
                       (s*(.51+.265*j),-.127,1.973+j*.179)],
                      .124,.066,'512038','ffb95a',(1,0,-s*.3))
            for i in range(3):
                fin((s*.298,-.551,1.353-i*.178),(s*.338,.088,-.292),
                    .13,'753146','ec9f4d',angular=True)
            for j in range(4):
                fin((s*.129,-.906,2.139-j*.088),(s*(.563-.075*j),.315,.17-.194*j),
                    .134,'66203e','ff9f3c',(s*.114,0,-.068),angular=True)
            for i in range(3):
                fin((s*.297,-.35+.3*i,1.158),(s*.409,.363,.095),
                    .158,'251e41','f88049',axis=(0,0,1),angular=True)
        elif name == 'Bellugauss':
            for j in range(3):
                sweep([(s*.127,-.413+j*.321,1.522),(s*.171,-.191+j*.297,1.681),
                       (s*.263,.082+j*.32,1.796),(s*.226,.45+j*.292,1.788)],
                      .127,.034,'253875','51e4fc',(0,-1,1),.18)
            sweep([(s*.11,1.341,1.208),(s*.432,1.532,1.192),
                   (s*.731,1.723,1.349),(s*1.019,1.819,1.671)],
                  .219,.048,'425aa7','87e9fc',(0,1,0))
            # Aurora flukes and bubble clusters swept back from the temples.
            for j in range(3):
                fin((s*.289,-.879,1.409-j*.065),(s*(.37-.075*j),.66,.35-.205*j),
                    .132,'7e8eea',ICE,(s*.119,0,-.096),axis=(0,0,1))
                bead((s*(.532+.091*j),-.478+.172*j,1.594+.09*j),.046-.009*j,ICE,True)
        elif name == 'Icosacorn':
            # Windblown aurora mane with long silky sections between the crystals.
            for j in range(5):
                sweep([(s*.062,-.721+.046*j,2.023-.111*j),
                       (s*.202,-.619+.076*j,1.996-.148*j),
                       (s*.319,-.205+.051*j,1.784-.171*j),
                       (s*(.296+.05*j),.329,1.867-.191*j)],
                      .143,.05,'59419d','61e6fe' if j%2 else 'ffb2ea',(0,0,1),.12)
            for j in range(3):
                sweep([(s*.042,.756,1.252),(s*.157,1.206,1.147),
                       (s*(.242+.067*j),1.43,.782+.096*j),
                       (s*(.26+.082*j),1.809,.591+.196*j)],
                      .114,.044,'6759bb','6ee9ff',(0,0,1))
            # Faceted fetlock fans and long, ribbon-like aurora trails.
            for y in (-.42,.61):
                for i in range(3):
                    fin((s*.19,y,.21),(s*.099,.269-.041*i,.114+.084*i),
                        .061,'7456cf',ICE,axis=(0,1,-1),angular=True)
            for i in range(2):
                pts = [(s*.078,-.735,1.94),(s*.34,-.393,1.788),
                       (s*(.49+.08*i),.36,1.244+.19*i),(s*.46,1.06,1.556+.31*i)]
                thread(pts,.026,['bd79ff','6aecff'][i])
                fin(pts[-1],(s*.022,.249,.127),.066,'8a51c9',ICE,axis=(0,0,1),angular=True)

    # Stagger the feet diagonally. Displace every layer by the same amount
    # at each joint, including claws and anklets, while keeping soles level.
    stance = {
        # hip height, track half-width, stride
        'Fractox':(.34,.09,.062), 'Emberlynx':(.49,.205,.157),
        'Solstag':(.79,.205,.172), 'Icosacorn':(.94,.19,-.213),
        'Integribex':(.56,.12,-.079), 'Matrigon':(.92,.37,-.148),
        'Voltusk':(.35,.25,.082), 'Tessaleon':(.31,.17,.064),
        'Pavonode':(.32,.08,.063), 'Pyrewing':(.87,.19,.175),
    }
    if name in stance or name in stretch:
        for part in m.parts:
            for v in part.v:
                if name in stance:
                    height,track,stride = stance[name]
                    weight = sstep(height,.11*height,v.z)
                    weight *= sstep(2.35,1.52,abs(v.x)/track)
                    side = sstep(-.68,.68,v.x/track)*2-1
                    front = 1 if name in ('Pavonode','Pyrewing') else 1-2*sstep(-track,track,v.y)
                    v.y += stride*weight*side*front
                v.y += max(0,v.y)*(stretch.get(name,1)-1)
