"""Extend the original valley. Run with Blender's Python after generate_vale.py."""
import json
import math
import struct
import zlib
import numpy as np
from generate_vale import OUT, png, smooth, noise

R = 4094
N = R + 1
# Name, subject, city x/z, height, destination, arrival height, roof, banner.
REALMS = [
    ["Sunvale", "Arithmetic", 64,-62,8, -128,368,88,"304e70","833435"],
    ["Saffron Expanse", "Number theory", -2500,-1920,32, -2500,-1850,32,"148986","df8141"],
    ["Cloudcrown", "Analysis", 0,-2680,178, 0,-2580,178,"435e98","ccdffa"],
    ["Emberfall", "Algebra", 2410,-1700,72, 2410,-1578,72,"422f41","f15329"],
    ["Jade Delta", "Probability", 2440,1900,7, 2440,2220,12,"207c69","ffa94d"],
    ["Roseweald", "Discrete maths", 0,2700,44, 0,2928,52,"974b60","ecb09a"],
    ["Prism Hollow", "Geometry", -2420,1940,64, -2420,2080,64,"564782","59cce2"],
]
# Road junctions host small settlements. All main routes approach a cardinal gate.
WEST = (-1540,-970,95)
NORTH = (240,-1580,146)
EAST = (1510,-960,113)
FORD = (1520,1000,46)
SOUTH = (-220,1550,83)
PASS = (-1590,1000,92)
CAMPS = [WEST,NORTH,EAST,FORD,SOUTH,PASS,(-1420,-2510,120),(1230,-2450,151),
         (3020,90,54),(1330,2790,29),(-1290,2820,58),(-3090,80,61),
         (-3410,-3020,54),(3470,-3110,138),(3260,3130,33),(-3250,3180,105),
         (140,-3530,320),(-180,3600,84)]
_,D,M,V,L,B,C = [tuple(row[2:5]) for row in REALMS]
# Off the main circuit. The map can mark each sight as a walking destination.
SIGHTS = [("The Sun Steps",-3150,-2450),("Starwatch",140,-3530),
          ("The Crucible",2580,-2690),("Beacon Isle",2690,2320),
          ("Rosewater Arches",0,3420),("Moonstone Grotto",-3330,2500)]
ROUTES = [
    [(-660,-344,58),(-840,-370,74),(-1160,-740,151),WEST,(-2050,-1060,61),(-2500,-1450,55)],
    [(201,-606,44),(178,-910,124),(267,-1210,189),NORTH,(0,-2080,157)],
    [(716,-472,40),(976,-526,114),(1210,-846,120),EAST,(1930,-1100,83),(2410,-1270,85)],
    [(655,391,37),(990,575,87),(1230,860,137),FORD,(1870,1370,32),(2030,1900,12),L],
    [(-68,565,45),(55,893,80),(-109,1140,137),SOUTH,(0,1960,71),B],
    [(-632,301,37),(-917,556,99),(-1240,670,156),PASS,(-1920,1550,88),(-2070,1940,64),C],
    [D,(-1890,-1920,51),CAMPS[6],(-760,-2660,190),(-380,-2680,184),M],
    [M,(520,-2680,202),CAMPS[7],(1610,-1930,125),(2010,-1700,77),V],
    [V,(3120,-1700,127),(3250,-730,95),CAMPS[8],(3210,810,40),(3060,1530,12),(2920,1900,8),L],
    [L,(2440,2520,8),(2020,2900,19),CAMPS[9],(570,2700,49),B],
    [B,(-540,2700,53),CAMPS[10],(-1880,2790,67),(-2420,2720,64),(-2420,2560,64),C],
    [C,(-3050,1940,82),(-3300,1020,124),CAMPS[11],(-3220,-900,54),(-3010,-1920,40),D],
    [D,(-2500,-2480,39),(-2820,-2800,52),CAMPS[12]],
    [V,(2410,-1980,132),(2130,-2240,255),(2180,-2590,390),(2400,-2800,518),(2580,-2690,635)],
    [(3120,-1700,127),(3370,-2220,140),CAMPS[13]],
    [(2920,1900,8),(3390,2360,14),CAMPS[14]],
    [(-2420,2720,64),(-2890,2850,86),CAMPS[15]],
    [M,(0,-3190,266),CAMPS[16]], [B,(0,3310,78),(0,3460,77),CAMPS[17]],
    [(-3010,-1920,40),(-3150,-2180,46),(-3150,-2350,52)],
    [(-3050,1940,82),(-3140,2190,86),(-3330,2330,86),(-3330,2700,86),CAMPS[15]],
    [(2440,2320,8),(2470,2320,8)],[(2596,2320,8),(2668,2320,17)],
]
for row, start in zip(REALMS[1:4], [ROUTES[0][-1],ROUTES[1][-1],ROUTES[2][-1]]):
    ROUTES.append([tuple(row[2:5]),tuple(row[5:8]),start])

def original():
    # generate_vale.png emits unfiltered RGBA rows in a single IDAT chunk.
    raw = (OUT/'watershed.png').read_bytes()
    size = struct.unpack('>I',raw[33:37])[0]
    data = np.frombuffer(zlib.decompress(raw[41:41+size]),np.uint8).reshape(1793,-1)
    assert data.shape[1] == 1793*4+1 and not data[:,0].any()
    return data[:,1:].reshape(1793,1793,4)

def relief(x,z):
    # Reset the lattice for each strip so noise remains continuous across rows.
    import generate_vale as g
    g.rng = np.random.default_rng(819)
    n = lambda s: noise(x,z,s)
    long, mid, short, grit = n(418), n(154), n(61), n(21)
    ridge = 1-abs(noise(x+55*mid,z+32*short,221))
    folds = 21*mid+7*short+2*grit+.46*n(8)
    high = smooth(140,-140,.55*abs(z)-abs(x))
    east = smooth(-145,145,x)
    north = smooth(-130,130,-z)
    # Windward slopes and sharp dune lee sides, eroded flat-topped mesas.
    phase = x*.031+z*.017+mid*1.83+long*2.85
    dune = 38+23*long+14*np.sin(phase)+4*np.sin(phase*2)+3*short+grit
    dune += smooth(.31,.53,mid*.63+long*.54+short*.17)*126
    oasis = np.hypot((x+2870)*.68,z+1640)-138-17*short
    dune += (np.maximum(-8,.16*oasis)-dune)*smooth(156,0,oasis)
    # Radial spurs, a broken crater lip and a sunken lava lake.
    r = np.hypot(x-2640,z+2570)
    a = np.arctan2(z+2570,x-2640)
    flank = np.clip(1-(r-126)/905,0,1)
    cone = 91+536*flank**1.42+folds+36*long
    cone += flank*(26*np.sin(14*a+mid)+13*np.cos(23*a+short)+36*ridge)
    cone += (558+grit-cone)*smooth(140,90,r)
    cone += 247*np.maximum(0,1-np.hypot(x-3540,z+1410)/480)
    # A glacial spine above the treeline, with cirques between the ridges.
    ice = 186+folds+54*long+83*ridge
    for u,v,h,w in [(-720,-3360,636,610),(652,-3570,583,710),(-1150,-1930,360,450),
                    (927,-2260,368,470),(-398,-3060,358,430),(340,-3200,294,370)]:
        ice += np.maximum(0,1-np.hypot(x-u,z-v)/w)*h*(.53+.66*ridge+.13*short)
    # Delta channels open into a lake with islands and low headlands.
    channel = 2470+235*np.sin(.0036*z)+105*np.cos(.0093*z)+47*mid
    bank = np.minimum(abs(x-channel)-51,abs(x-2910-187*np.sin(.005*z)-60*mid)-28)
    bank = np.minimum(bank,np.hypot(.68*(x-2520),z-2220)-408-99*mid-38*short)
    bank = np.minimum(bank,np.hypot(.87*(x-1900),z-3300)-317-45*mid)
    for u,v,w in [(2110,2160,90),(2690,2320,78),(2790,2050,54),(1950,3250,96)]:
        bank = np.maximum(bank,w-np.hypot(x-u,z-v)+15*short)
    wet = 38+25*long+folds+82*smooth(.28,.71,mid+short*.16)
    wet += (np.maximum(-10,bank*.19)+.55*grit-wet)*smooth(192,2,bank)
    # Give the island beacons a level summit and walkable shores.
    for u,v,w in [(2110,2160,90),(2690,2320,78),(1950,3250,96)]:
        d = np.hypot(x-u,z-v)
        wet += (17-26*smooth(27,w+16,d+4*short)-wet)*smooth(w+40,w+8,d)
    grove = 68+37*long+folds+97*smooth(.14,.81,mid+.34*ridge)
    hollow = 74+34*long+folds+172*smooth(.58,1.08,ridge+.32*mid+.1*short)
    y = (dune*(1-east)+cone*east)*north+(hollow*(1-east)+wet*east)*(1-north)
    y = y*high+(ice*north+grove*(1-north))*(1-high)
    return y+smooth(3570,R,np.maximum(abs(x),abs(z)))*(268+173*ridge+68*mid)

def bake():
    axis = np.arange(-R,R+1,2,dtype=np.float32)
    x,z = axis[None,:],axis[:,None]
    y = np.empty((N,N),np.float32)
    for j in range(0,N,256):
        y[j:j+256] = relief(x,z[j:j+256])
    old = original().astype(np.float32)
    core = slice((R-1792)//2,(R+1792)//2+1)
    blend = smooth(1570,1110,np.hypot(x[:,core],z[core]))
    y[core,core] += ((old[:,:,0]*256+old[:,:,1])/32-32-y[core,core])*blend
    road = np.zeros_like(y)
    road[core,core] = old[:,:,2]/255
    def area(u,v,s,t,pad):
        sl = np.s_[(min(v,t)+R-pad)//2:(max(v,t)+R+pad)//2+1,
                   (min(u,s)+R-pad)//2:(max(u,s)+R+pad)//2+1]
        return sl,x[:,sl[1]]-u,z[sl[0]]-v
    # Grade each route once, using the closest segment at switchbacks.
    distance = np.full_like(y,115)
    grade = y.copy()
    for route in ROUTES:
        u,v,h = route[0]
        if math.hypot(u,v)<1000:
            route[0] = (u,v,float(y[round((v+R)/2),round((u+R)/2)]))
        for (u,v,h),(s,t,k) in zip(route,route[1:]):
            sl,a,b = area(u,v,s,t,116)
            dx,dz = s-u,t-v
            f = np.clip((a*dx+b*dz)/(dx*dx+dz*dz),0,1)
            d = np.hypot(a-f*dx,b-f*dz)
            grade[sl] = np.where(d<distance[sl],h+f*(k-h),grade[sl])
            distance[sl] = np.minimum(distance[sl],d)
    for j in range(0,N,256):
        sl = slice(j,j+256)
        d = distance[sl]
        # Narrow raised causeways leave open water on either side.
        width = np.where(y[sl]<.5,31.,110.)
        y[sl] += (grade[sl]-y[sl])*smooth(width,8,d)
        road[sl] = np.maximum(road[sl],smooth(5.5,2.7,d))
    del distance,grade
    def pad(u,v,h,w,l,margin):
        sl,a,b = area(u,v,u,v,max(w,l)+margin+4)
        d = np.maximum(abs(a)-w,abs(b)-l)
        y[sl] += (h-y[sl])*smooth(margin,0,d)
        return sl,a,b
    # Each footprint follows its own settlement plan in vale_settlements.gd.
    # Only the trading port needs a grid. Smaller hamlets follow the passes.
    for row, (w,l) in zip(REALMS[1:],[(61,68),(93,108),(115,129),(340,65),(154,166),(154,147)]):
        pad(*row[2:5],w,l,103)
        pad(*row[5:8],16,12,53)
    def lane(dist,width=3):
        road[sl] = np.maximum(road[sl],smooth(width+1.6,width-.6,dist))
    sl,a,b = area(-2500,-1920,-2500,-1920,84)
    lane(np.hypot(a,b-23)-18)
    # A meltwater village with two narrow side streets and a bend at the church.
    sl,a,b = area(0,-2680,0,-2680,108)
    lane(np.hypot(np.maximum(abs(a)-54,0),b-34),2)
    lane(np.hypot(a+49+8*np.sin(b*.05),np.maximum(abs(b)-66,0)),2)
    sl,a,b = area(2410,-1700,2410,-1700,130)
    lane(np.hypot(np.maximum(abs(a)-92,0),b-55),5)
    lane(np.hypot(a-54,np.maximum(abs(b)-91,0)),4)
    # Long waterfront, descending quay, open harbour and lighthouse island.
    pad(2440,1826,7,340,141,100)
    sl,a,b = area(2440,1900,2440,1900,360)
    blocks = np.maximum(abs(a)-334,np.maximum(-210-b,b-60))
    streets = np.minimum(abs((a+25)%50-25),abs((b+26)%52-26))
    lane(np.maximum(blocks,streets),3)
    quay = np.maximum(abs(a)-337,abs(b-83)-22)
    lane(quay,2)
    harbour = smooth(46,70,b)*smooth(366,335,abs(a))*smooth(275,230,b)
    height = 7-5*smooth(66,98,b)-8*smooth(109,131,b)
    causeway = smooth(34,9,abs(a))
    height = height+(7+5*smooth(80,320,b)-height)*causeway
    island = np.hypot(a+140,b-192)
    height = height+(2-height)*smooth(46,25,island)
    y[sl] += (height-y[sl])*harbour
    # Marsh water sits just below a raised east-west levee and its south spur.
    sl,a,b = area(-2420,1940,-2420,1940,153)
    peat = np.hypot(a/143,b/125)+.037*np.sin(a*.12+b*.08)+.033*np.sin(b*.21)
    dry = np.minimum(abs(b),np.hypot(a,np.minimum(0,b)))
    dry = np.minimum(dry,np.hypot(a+32,b+53)-21)
    dry = np.minimum(dry,np.hypot(a-53,b-48)-15)
    y[sl] -= 1.24*smooth(.995,.85,peat)*smooth(7,14,dry)
    atlas_marsh = (sl,y[sl]<63.55)
    sl,a,b = area(0,2700,0,2700,170)
    lane(np.hypot(np.maximum(abs(a)-107,0),b-122))
    lane(np.hypot(abs(a)-93,np.maximum(abs(b)-125,0)))
    for camp in CAMPS:
        pad(*camp,43,43,90)
    # The cave has a level floor and open ends on the southern highway.
    pad(-2420,2370,64,87,211,91)
    pad(-3330,2500,86,83,164,92)
    pad(-3150,-2450,52,258,104,89)
    pad(0,3420,77,215,22,82)
    for u in [2470,2596]:
        pad(u,2320,8,7,9,16)
    # Keep a pool in the back grotto, below the causeway through the centre.
    sl,a,b = area(-3330,2500,-3330,2500,154)
    y[sl] -= 2.8*smooth(9,18,abs(a))*smooth(114,76,abs(b))
    shade = np.ones_like(y)
    for d in (1,3,7,14,31,63,120,203):
        for j in range(0,N,256):
            sl = slice(j,j+256)
            source = y[np.minimum(np.arange(j,min(j+256,N))+round(d*.47),N-1)]
            grade = (np.roll(source,d,1)-y[sl])/(2*d)
            shade[sl] = np.minimum(shade[sl],1-.51*smooth(.32,.85,grade))
    shade[core,core] += (old[:,:,3]/255-shade[core,core])*blend
    sl,a,b = area(-2420,2370,-2420,2370,212)
    shade[sl] *= 1-.39*smooth(199,139,abs(b))*smooth(69,32,abs(a))
    height = np.rint((y+32)*32).clip(0,65535).astype(np.uint16)
    out = np.empty((N,N,4),np.uint8)
    out[:,:,0],out[:,:,1],out[:,:,2],out[:,:,3] = height>>8,height&255,road*255,shade*255
    png('realms.png',out)
    (OUT/'realms.json').write_text(json.dumps(dict(realms=REALMS,camps=CAMPS,sights=SIGHTS)))
    # Draw the seven stone spans on the atlas, leaving water below the deck.
    sl,a,b = area(2470,2320,2596,2320,6)
    road[sl] = np.maximum(road[sl],(abs(b)<4)&(a>=0)&(a<=126))
    sl,wet = atlas_marsh
    y[sl][wet] = -1
    atlas(x[:,::4],z[::4],y[::4,::4],road)
    print('Sunvale',y.min(),y.max(),'metres')

def atlas(x,z,y,road):
    # Hillshade and fine contour bands come from the playable terrain.
    v,u = np.gradient(y/8)
    light = np.clip((.7+u*.76+v*.45)/np.sqrt(1+u*u+v*v),-.56,1.)
    light = .81+.34*light-.08*(np.mod(y,45)<2.7)
    zone = np.where(abs(x)<.55*abs(z),np.where(z<0,2,5),
                    np.where(x<0,np.where(z<0,1,6),np.where(z<0,3,4)))
    zone[np.hypot(x,z)<1350] = 0
    colors = np.array([[118,157,98],[221,162,94],[182,208,223],[145,88,79],
                       [75,164,137],[186,126,126],[127,115,171]],np.float32)
    rgb = colors[zone]*light[:,:,None]
    rgb += (235-rgb)*smooth(255,510,y[:,:,None])*.76
    r = np.hypot(x-2640,z+2570)
    rgb[zone==3] = colors[3]*light[zone==3,None]
    rgb[r<106] = [255,104,39]
    rgb[y<0] = [38,108,140]
    lanes = np.pad(road,((0,1),(0,1))).reshape(1024,4,1024,4).max(axis=(1,3))
    rgb[lanes>.31] = [255,227,163]
    png('vale_atlas.png',rgb.clip(0,255).astype(np.uint8))

if __name__ == '__main__':
    bake()
