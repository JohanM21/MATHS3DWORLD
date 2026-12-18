"""Bake the Sunvale watershed, roads and planting plan with Blender's Python + numpy."""
from pathlib import Path
import math, json, random, struct, zlib
import numpy as np

OUT=Path(__file__).resolve().parents[2]/'godot/assets/models/vale'
OUT.mkdir(exist_ok=True)
R=1792
CAPITALS=[(64,-62,8),(-556,-344,58),(612,-472,40)]
rng=np.random.default_rng(952)
rand=random.Random(44)

def png(name, data):
    def chunk(t,v):
        return struct.pack('>I',len(v))+t+v+struct.pack('>I',zlib.crc32(t+v))
    h,w,c=data.shape
    rows=np.column_stack([np.zeros(h,np.uint8),data.reshape(h,-1)])
    (OUT/name).write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>2I5B',w,h,8,6 if c==4 else 2,0,0,0))
                          +chunk(b'IDAT',zlib.compress(rows.tobytes(),5))+chunk(b'IEND',b''))

def smooth(a,b,t):
    f=np.clip((t-a)/(b-a),0,1)
    return f*f*(3-2*f)

def noise(x,z,period,wrap=0):
    # Reuse the same lattice over a seam when baking sky or ground textures.
    grid=rng.uniform(-1,1,(512,512)).astype(np.float32)
    u,v=x/period,z/period
    i,j=np.floor(u).astype(np.int32),np.floor(v).astype(np.int32)
    a,b=smooth(0,1,u-i.astype(np.float32)),smooth(0,1,v-j.astype(np.float32))
    w=min(wrap or 512,512)
    def row(y):
        return grid[y%512,i%w]*(1-a)+grid[y%512,(i+1)%w]*a
    return row(j)*(1-b)+row(j+1)*b

def valley():
    axis=np.arange(-R,R+1,2,dtype=np.float32)
    x,z=axis[None,:],axis[:,None]
    n=lambda p: noise(x,z,p)
    def mound(cx,cz,rx,rz):
        return np.exp(-(((x-cx)/rx)**2+((z-cz)/rz)**2))
    base=24+15*n(175)+10*n(80)+3*n(38)+1.2*n(18)+.35*n(8)
    base+=52*mound(-36,448,180,115)+22*mound(-442,320,220,150)
    base+=60*mound(441,135,210,170)+48*mound(-307,-212,150,156)
    # Buttresses and broken ridges around a continuous high alpine rim.
    r=np.hypot(x,z)
    a=np.arctan2(z,x)
    crest=1310+93*np.sin(7*a)+100*n(390)
    rock=1-abs(noise(x+32*n(96),z+43*n(110),185))
    for scale,k in [(82,.42),(38,.22),(18,.11),(8,.052),(4,.024)]:
        rock+=k*(.5-abs(noise(x+z*.27,z,scale)))
    rise=smooth(685,1450,r+120*n(225))
    peaks=np.zeros_like(base)
    for i in range(34):
        t=i*math.tau/34
        dist=rand.uniform(1030,1510)
        peaks=np.maximum(peaks,rand.uniform(280,620)*np.clip(1-np.hypot(x-dist*math.cos(t),z-dist*math.sin(t))/rand.uniform(275,590),0,1))
    for cx,cz,h,w in [(-403,-1010,600,514),(398,-1250,520,476),(-822,8,300,274),(852,-90,368,303),(-1195,780,430,510)]:
        peaks=np.maximum(peaks,h*np.clip(1-np.hypot(x-cx,z-cz)/w,0,1))
    base+=rise*(74+rock*69-abs(r-crest)*.09)+peaks*(.29+.17*rock)
    base+=smooth(1560,1792,np.maximum(abs(x),abs(z)))*76
    # Cut a lake with broad bays and low spits across the valley floor.
    offset=smooth(15,240,abs(x-64))
    centre=112+offset*(58*np.sin(x*.009)+38*n(195))
    width=59+offset*(27+68*np.cos(x*.006)**2+23*n(82))
    bank=abs(z-centre)-width-4*n(17)
    bank=np.minimum(bank,np.hypot((x+180)*.66,z-89)-153-14*n(68))
    y=base+(np.maximum(-9,bank*.19)+.65*n(22)-base)*(1-smooth(5,165,bank))*(1-smooth(640,988,abs(x)))
    y=np.maximum(y,13*mound(-150,93,42,29)+10*mound(293,170,54,46)-6)
    y+=.3*n(9)+.09*n(4)
    # Keep a gentle approach behind the player and a clear view over the lake.
    u,v=x+128,z-368
    front=.95*v-.3*u
    lookout=88+np.minimum(0,front)*.43-.063*u
    hill=smooth(186,11,np.hypot(u*.88,v))
    y+=(lookout-y)*hill
    for cx,cz,h in CAPITALS:
        pad=np.maximum(abs(x-cx)-98,abs(z-cz)-86)
        y+=(h-y)*(1-smooth(0,46 if h==8 else 128,pad))
    for end in [40,184]:
        d=np.hypot(x-64,z-end)
        y+=(8-y)*(1-smooth(8,29,d))
    for u,v in [(-72,331),(166,299),(-358,325),(374,300),(-171,319),(-190,318),(254,351)]:
        pad=y[(v+R)//2,(u+R)//2]
        y+=(pad-y)*(1-smooth(7,18,np.hypot(x-u,z-v)))
    road=np.zeros_like(y)
    def trail(points,width):
        for (u,v),(s,t) in zip(points,points[1:]):
            # Only touch the strip containing this section of road.
            ix=slice((min(u,s)+R)//2-8,(max(u,s)+R)//2+9)
            iz=slice((min(v,t)+R)//2-8,(max(v,t)+R)//2+9)
            dx,dz=s-u,t-v
            X,Z=x[:,ix]-u,z[iz]-v
            k=np.clip((dx*X+dz*Z)/(dx*dx+dz*dz),0,1)
            dist=np.hypot(X-dx*k,Z-dz*k)
            road[iz,ix]=np.maximum(road[iz,ix],smooth(width+2,width-.65,dist))
    trail([(0,414),(7,393),(32,370),(41,352),(36,335),(11,304),(8,289),(19,270),(58,246),(67,222),(64,184)],1.9)
    trail([(0,414),(-55,497),(-68,565),(-231,601),(-320,557)],1.82)
    trail([(-165,488),(-133,458),(-106,423),(-102,392),(-120,365),(-103,338),(-78,318),(-80,306)],1.85)
    trail([(-632,301),(-560,330),(-345,302),(-271,314),(-170,283),(-80,306),(11,304),(132,338),(278,310),(362,340),(581,342),(655,391)],2.5)
    trail([(-556,-344),(-556,-192),(-492,-161),(-432,-178),(-346,-126),(-277,-112),(-175,-143),(-88,-68),(-34,-62),(162,-62),(236,-101),(339,-103),(390,-201),(468,-225),(612,-305),(612,-472)],3.8)
    trail([(64,40),(64,-330),(177,-434),(201,-606)],4)
    for cx,cz,h in CAPITALS:
        trail([(cx-100,cz),(cx+100,cz)],4)
        trail([(cx,cz-90),(cx,cz+90)],4)
        for side in [-1,1]:
            trail([(cx+side*64,cz+78),(cx+side*64,cz-78)],3)
            trail([(cx+side*88,cz+side*48),(cx-side*88,cz+side*48)],3)
    # Grade steep stretches of road while leaving the flat bridgeheads intact.
    edges=np.argwhere(road>.1)
    j,i=edges.T
    for _ in range(10):
        mean=(y[j+1,i]+y[j-1,i]+y[j,i+1]+y[j,i-1])*.25
        y[j,i]+=(mean-y[j,i])*.78
    road*=smooth(-1,1,y)
    # Bake long-distance terrain shadows from the upper left and crevice shade.
    shade=np.ones_like(y)
    for d in [1,2,4,8,16,24,36,52,74,96,132,176,232]:
        p=np.roll(y,(-round(d*.47),d),(0,1))
        shade=np.minimum(shade,1-.48*smooth(.37,.84,(p-y)/(2*d)))
    shade*=.94+.06*n(114)
    shade*=1-.24*smooth(.24,.54,n(205))
    for cx,cz,h in CAPITALS:
        d=np.maximum(abs(x-cx)-92,abs(z-cz)-80)
        shade*=1-.36*smooth(6,0,abs(d))
        shade*=1-.22*smooth(5,0,np.maximum(abs(x-cx)-42,abs(z-cz+36)-27))
    plan=plant(y,road,shade,x,z)
    (OUT/'layout.json').write_text(json.dumps(plan,separators=(',',':')))
    # Two channels preserve steps of 1/32 m even on the highest peaks.
    height=np.rint((y+32)*32).clip(0,65535).astype(np.uint16)
    png('watershed.png',np.stack([height>>8,height&255,road*255,shade*255],axis=-1).astype(np.uint8))
    # Tileable noise for stone, leaves, ground cover and water.
    v,u=np.mgrid[0:512,0:512].astype(np.float32)
    def layer(p):
        return noise(u,v,p,512//p)
    fine=layer(16)*.47+layer(8)*.26+layer(4)*.17+layer(2)*.1
    png('pigment.png',np.clip(127.5+np.stack([fine,layer(4)*.68+layer(2)*.32,layer(64)*.72+layer(32)*.28],axis=2)*146,0,255).astype(np.uint8))
    print('Spawn, road, range',y[1080,832],y[1048,902],y.min(),y.max(),len(plan))

def plant(y,road,shade,x,z):
    plan=[]
    def place(kind,u,v,s,angle=None):
        i,j=round((u+R)/2),round((v+R)/2)
        h=y[j,i]
        # Bilinear root height. Sink the trunk foot into the slope.
        i,j=int((u+R)/2),int((v+R)/2)
        a,b=(u+R)/2-i,(v+R)/2-j
        h=(1-b)*((1-a)*y[j,i]+a*y[j,i+1])+b*((1-a)*y[j+1,i]+a*y[j+1,i+1])
        plan.append([kind,round(u,2),round(float(h),2),round(v,2),round(s,2),round(rand.random()*6.28 if angle is None else angle,2)])
        tree=kind not in ('Boulder','Reef','Thicket')
        radius=s*(4 if tree else 1.82)
        k=math.ceil(radius*1.94)+2
        sl=np.s_[j-k:j+k+1,i-k:i+k+1]
        dx=x[:,i-k:i+k+1]-u
        dz=z[j-k:j+k+1]-v
        # A soft grounding shadow survives past the directional cascades.
        reach=radius*(2.18 if tree else .6)
        d=np.hypot((dx-.89*reach)*.79,dz+.41*reach)
        shade[sl]*=(1-.57*smooth(radius*1.45,radius*.38,d))*(1-.56*smooth(radius*1.06,0,np.hypot(dx,dz)))
    # Reserve open views through the trees at the overlook.
    for kind,u,v,s in [('Elm',-139,364,1.55),('Amber',-116,367,1.28),
                       ('Pine',-150,355,1.45),('Pine',-144,354,1.),
                       ('Boulder',-134,366,.88),('Boulder',-135,367,.51),
                       ('Boulder',-117,369,.91),('Boulder',-118,368,.53),
                       ('Elm',-12,407,1.48),('Elm',-19,403,.98),('Amber',14,405,1.1),
                       ('Pine',20,401,1.38),('Pine',24,396,1),('Boulder',-8,406,1.52),
                       ('Boulder',9,408,1.08),('Boulder',10,406,.68),('Amber',-26,372,1.3),
                       ('Pine',-38,367,1.46),('Elm',55,347,1.36),('Elm',-59,304,1.58)]:
        place(kind,u,v,s)
    for cx,cz,h in CAPITALS:
        for i in [-1,1]:
            for dz in [17,39,58,72]:
                place('Bloom',cx+i*9,cz+dz,.75+rand.random()*.23)
            for dx in [-76,-55,-28,28,55,76]:
                place('Elm',cx+dx,cz+i*8,.72)
    forest=noise(x,z,90)*.66+noise(x,z,32)*.34
    for _ in range(43000):
        u,v=rand.uniform(-1080,1080),rand.uniform(-1050,1050)
        j,i=round((v+R)/2),round((u+R)/2)
        h=y[j,i]
        if h<.8 or h>124 or road[j-1:j+2,i-1:i+2].max()>.22: continue
        if abs(u)<31 and abs(v-410)<39: continue
        if any(abs(u-cx)<106 and abs(v-cz)<94 for cx,cz,_ in CAPITALS): continue
        if any(math.hypot(u-cx,v-cz)<rad for cx,cz,rad in CLEARINGS): continue
        if abs(u-64)<13 and 18<v<224: continue
        if rand.random()<.083:
            place('Boulder',u,v,rand.uniform(.55,2.95))
        elif forest[j,i]>.21 or rand.random()<.045:
            tree='Pine' if h>69 or forest[j,i]>.38 else rand.choice(['Pine','Elm','Elm','Amber','Elm'])
            place(tree,u,v,rand.uniform(.61,1.47))
    # Broken granite shelves along the old glacial shore. Keep the landings
    # and road grades clear. The largest stacks stay visible across the lake.
    for X,Z,length,scale in [(-148,91,36,2.4),(-281,-44,93,4.5),(-389,211,113,3.8),
                            (184,36,71,2.75),(374,24,148,5.1),(-53,42,33,1.66),
                            (323,231,157,4.3),(-7,197,47,1.66),(596,128,63,4.02),
                            (-430,302,63,3.5),(-603,188,128,5.9)]:
        for i in range(length//4):
            u=X+rand.uniform(-.5,.5)*length
            v=Z+rand.uniform(-8,8)+5*math.sin(u*.081)
            j,k=round((v+R)/2),round((u+R)/2)
            if y[j,k]<-3.1 or road[j-5:j+6,k-5:k+6].max()>.16: continue
            if any(abs(u-cx)<102 and abs(v-cz)<89 for cx,cz,_ in CAPITALS): continue
            place('Reef',u,v,rand.uniform(.49,1.24)*scale)
    for kind,u,_,v,s,angle in plan.copy():
        if kind in ('Thicket','Bloom') or abs(u)>855 or abs(v)>830: continue
        if any(abs(u-cx)<104 and abs(v-cz)<91 for cx,cz,_ in CAPITALS): continue
        if rand.random()<.54 and kind not in ('Boulder','Reef'): continue
        for _ in range(rand.randint(1,3)):
            a,b=u+rand.uniform(-5,5),v+rand.uniform(-5,5)
            j,k=round((b+R)/2),round((a+R)/2)
            if y[j,k]>.27 and road[j,k]<.24 and (abs(a-64)>12 or b>205):
                place('Thicket',a,b,rand.uniform(.35,1.37))
    for u,v in [(-132,366),(-136,368),(-139,370),(-119,366),(-118,371)]:
        place('Thicket',u,v,rand.uniform(.53,.87))
    return plan

def leaves():
    # One cutout cluster, red for the silhouette and green for leaf light.
    gen=random.Random(497)
    image=np.zeros((256,256,3),np.uint8)
    for i in range(268):
        a=i*2.4
        r=gen.random()**.59*105
        u,v=int(128+math.sin(a)*r),int(128+math.cos(a)*r)
        t=a+gen.uniform(-1.12,1.12)
        y,x=np.mgrid[-22:22,-22:22]
        X=x*math.sin(t)+y*math.cos(t)
        Y=x*math.cos(t)-y*math.sin(t)
        d=np.abs(X/gen.uniform(10,21))**1.45+np.abs(Y/gen.uniform(4.5,9.5))**1.45
        image[v-22:v+22,u-22:u+22][d<1]=[255,gen.randint(60,228),0]
    png('spray.png',image)

CLEARINGS=[(-128,360,33),(-72,331,21),(166,299,19),(-358,325,20),(374,300,20),
           (32,304,26),(-179,319,30),(254,351,26)]
if __name__=='__main__':
    valley()
    leaves()
