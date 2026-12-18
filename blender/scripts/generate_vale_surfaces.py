"""Generate Sunvale's tileable relief and vegetation masks with Blender's bundled Python."""
from generate_vale import png, smooth
import numpy as np
from math import sin, cos, pi, tau
import random

def surfaces():
    # R: diffuse variation plus cavity shadow. GB: signed normal slopes. A: material mix.
    rng=np.random.default_rng(5150)
    y,x=np.mgrid[:1024,:1024].astype(np.float32)
    def f(period):
        # The lattice repeats every 512 rows, so map both axes explicitly.
        g=rng.normal(size=(1024//period,1024//period)).astype(np.float32)
        i,j=(x/period).astype(np.int32),(y/period).astype(np.int32)
        u=smooth(0,1,x/period-i)
        v=smooth(0,1,y/period-j)
        m=len(g)
        return ((1-u)*g[j,i]+u*g[j,(i+1)%m])*(1-v)+v*((1-u)*g[(j+1)%m,i]+u*g[(j+1)%m,(i+1)%m])
    def relief(name,h,albedo,mask):
        nx=(np.roll(h,1,1)-np.roll(h,-1,1))*.5
        ny=(np.roll(h,1,0)-np.roll(h,-1,0))*.5
        length=np.sqrt(1+nx*nx+ny*ny)
        rgba=np.stack([albedo,.5+.5*nx/length,.5+.5*ny/length,mask],axis=2)
        png(name+'.png',(np.clip(rgba,.004,1)*255).astype(np.uint8))
    grit=rng.standard_normal(x.shape).astype(np.float32)
    rough=f(8)*.46+f(4)*.33+f(2)*.21
    veins=f(64)*.58+f(32)*.27+f(16)*.15
    chips=f(4)
    # Uneven hand-dressed courses. Joints and spalled edges catch raking light.
    for slate in [False,True]:
        px,py=(64,64) if slate else (128,64)
        wobble=.36 if slate else 1.15
        X=x+wobble*(rough+veins)
        Y=y+wobble*(chips*.21+rough+veins)
        row=np.floor(Y/py).astype(np.int32)
        X+=px*(row%2)*.5
        if not slate: X+=rng.uniform(-28,28,16)[row%16]
        index=np.floor(X/px).astype(np.int32)
        variation=rng.uniform(-1,1,(16,16))[row%16,index%(1024//px)]
        u=X%px; v=Y%py
        a=np.minimum(u,px-u); b=np.minimum(v,py-v)
        if slate:
            edge=np.minimum(a,b+1.6-.23*np.maximum(0,8-a))
            joint=smooth(0,3.8,edge)
            h=joint*2.7+v/py*4+rough*.25+grit*.08
            l=.38+.25*joint+.12*variation-.21*np.exp(-v/10)+rough*.05+grit*.023
            mask=.52+variation*.35+veins*.09
            relief('slate',h,l,mask)
        else:
            edge=np.minimum(a,b)-.13*np.maximum(11-a,0)*np.maximum(11-b,0)
            edge+=np.minimum(chips,0)*1.24
            joint=smooth(.3,5.1,edge)
            height=(2.51+variation*.85)*joint+.72*rough+.11*grit+veins*.81
            color=.32+joint*(.31+.084*variation)+.058*rough+.036*grit+.035*veins
            patina=.5+.24*variation+.14*veins+.13*rough
            relief('ashlar',height,color,patina)
    # Striated granite, quartz seams and shattered ledges. Shared by terrain and boulders.
    band=y+x*.28+veins*19+rough*3
    rift=np.minimum(abs(f(128)+veins*.43+rough*.13),abs(np.sin(tau*(band-x*.28)/256)+.075*rough))
    cut=smooth(0,.14,rift)
    crystal=smooth(.87,1.3,veins+.5*chips)
    height=cut*1.6+rough*1.02+grit*.18+veins*2.5
    relief('gneiss',height,.36+.22*cut+.08*veins+.059*grit+.11*crystal+.045*rough,.47+.19*rough+.12*veins+.16*crystal)
    # Tangential timber grain with fine checks and occasional knots.
    bend=f(128)*4+f(64)*1.8+rough*.29
    lines=np.sin((x+bend)*tau/12)
    dark=smooth(.7,.99,lines)
    relief('oak',lines*.39+rough*.42+grit*.11,.69-.21*dark+.095*veins+.05*grit+.09*rough,.5+.15*veins)

# Atlas painter for cutouts. Red is coverage, green is ambient shade, blue is
# a variation channel. Coordinates use an upward Y axis like the plant meshes.
random.seed(47)
U=random.uniform

def ell(img,x,y,rx,ry,angle,value,taper=1.7):
    c,s=cos(angle),sin(angle)
    dx,dy=int(abs(rx*c)+abs(ry*s))+1,int(abs(rx*s)+abs(ry*c))+1
    x0=max(0,int(x)-dx); x1=min(img.shape[1],int(x)+dx+1)
    y0=max(0,int(y)-dy); y1=min(img.shape[0],int(y)+dy+1)
    if x0>=x1 or y0>=y1: return
    Y,X=np.ogrid[y0:y1,x0:x1]
    X=X-x; Y=Y-y
    d=abs((X*c+Y*s)/rx)**taper+abs((Y*c-X*s)/ry)**taper
    img[y0:y1,x0:x1][d<1]=value

def stroke(img,p,q,r,shade):
    x,y=p; a,b=q
    ell(img,(x+a)/2,(y+b)/2,np.hypot(a-x,b-y)*.56,r,np.arctan2(b-y,a-x),(255,shade,0),2.6)

def frond(pine):
    # A branch with smaller veins and paired leaves. Use a narrower secondary
    # fan for spruce. Transparent space between the tips reveals the sky.
    sprig=np.zeros((512,512,3),np.uint8)
    for k in range(7):
        a=(k-3)*.286+U(-.08,.08)
        length=U(245,416)
        p=(256,26)
        q=(256+sin(a)*length*.68,22+cos(a)*length)
        stroke(sprig,p,q,2.4,65)
        for t in np.linspace(.29,1,11):
            x,y=p[0]+(q[0]-p[0])*t,p[1]+(q[1]-p[1])*t
            for sign in [-1,1]:
                phi=a+sign*U(.48,1.27)
                size=U(34,80)*(1.36-t*.65)
                X,Y=x+sin(phi)*size,y+cos(phi)*size
                stroke(sprig,(x,y),(X,Y),1.2,76)
                for j in range(11 if pine else 5):
                    h=U(.12,1)
                    tilt=phi+(-1 if j%2 else 1)*U(.3,.98)
                    leaf=U(9,18) if pine else U(8,16)
                    ell(sprig,x+h*(X-x)+sin(tilt)*leaf,y+h*(Y-y)+cos(tilt)*leaf,leaf,2.3 if pine else leaf*U(.34,.59),pi/2-tilt,
                        (255,max(0,min(255,int(69+Y*.23+U(-49,78)))),random.randint(30,253)),1.44)
    return sprig

def blossom():
    # A flowering twig is more transparent at its edges, with dark stems,
    # green buds and tiny five-petal flowers. Blue separates the materials.
    img=np.zeros((512,512,3),np.uint8)
    clusters=[]
    for j in range(7):
        a=(j-3)*.29+U(-.1,.1)
        p=(256,16)
        q=(256+sin(a)*U(153,205),cos(a)*U(321,428))
        stroke(img,p,q,2.4,54)
        for t in np.linspace(.21,1,7):
            x,y=p[0]+(q[0]-p[0])*t,p[1]+(q[1]-p[1])*t
            for sign in (-1,1):
                tilt=a+sign*U(.43,1.35)
                r=U(25,70)*(1.29-t*.68)
                u,v=x+r*sin(tilt),y+r*cos(tilt)
                stroke(img,(x,y),(u,v),1.45,72)
                ell(img,u,v,17,6,pi/2-tilt,(255,152,45))
                if 36<u<476 and 36<v<476:
                    clusters.append((u,v))
    for u,v in clusters:
        depth=U(67,175)+.12*v
        for _ in range(random.randint(4,9)):
            x,y=u+U(-23,23),v+U(-19,22)
            r=U(6,12)
            tone=depth+U(-38,32)
            start=U(0,tau)
            for i in range(5):
                a=start+i*tau/5
                ell(img,x+.51*r*cos(a),y+.51*r*sin(a),.58*r,.43*r,a,
                    (255,int(np.clip(tone+sin(a)*19,40,255)),238),2.3)
            ell(img,x,y,.26*r,.26*r,0,(255,85,155))
            ell(img,x,y,.12*r,.12*r,0,(255,218,101))
    return img

def branch_atlas():
    random.seed(47)
    return [blossom(),frond(False),frond(True)]

def clump():
    img=np.zeros((256,256,3),np.uint8)
    for i in range(66):
        x=U(18,238)
        h=U(71,216)*(1-.24*abs(x-128)/128)
        lean=(x-128)*.18+U(-39,39)
        w=U(1.3,3.78)
        tip=random.randint(128,254)
        for y in range(int(h)):
            k=y/h
            mid=x+lean*k*k
            half=w*(1-k**2)
            img[y,max(0,int(mid-half)):max(0,int(mid+half+1))]=(255,int(47+tip*.69*k),tip)
        if i%11==0:
            for j in range(9):
                ell(img,x+lean+(j/9)*lean*.32+(-1 if j%2 else 1)*2,h+j*3,5,1.63,1.56-lean*.009,(255,239,255))
    return img
if __name__=='__main__':
    surfaces()
    png('branches.png',np.hstack(branch_atlas()))
    # Preserve the grass pattern when changing the tree atlas.
    random.seed(561)
    png('blades.png',np.hstack([clump(),clump(),clump(),clump()]))
