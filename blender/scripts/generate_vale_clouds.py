"""Light a bank of cumulus clouds from the west, seamless over 360 degrees."""
from generate_vale import png, noise, smooth
import numpy as np

def sky():
    rng=np.random.default_rng(576)
    w,h=4096,1024
    z,x=np.mgrid[0:h,0:w].astype(np.float32)
    def octave(p,v=z):
        return noise(x,v,p,w//p)
    def wisps(v):
        return .54*octave(64,v)+.27*octave(32,v)+.14*octave(16,v)+.05*octave(8,v)
    # Blue stores a separate, tileable sheet of high, wind-streaked cloud.
    # Warp the strands along their length and retain fine, broken edges.
    def cirrus():
        gen=np.random.default_rng(349)
        def octave(u,v,p):
            rows,cols=h//p,w//p
            grid=gen.uniform(-1,1,(rows,cols)).astype(np.float32)
            i=np.floor(u/p).astype(np.int32)
            j=np.floor(v/p).astype(np.int32)
            a=smooth(0,1,u/p-i.astype(np.float32))
            b=smooth(0,1,v/p-j.astype(np.float32))
            def row(k):
                return grid[k%rows,i%cols]*(1-a)+grid[k%rows,(i+1)%cols]*a
            return row(j)*(1-b)+row(j+1)*b
        drift=octave(x,z,256)*95+octave(x,z,64)*16+octave(x,z,16)*3
        u=x+drift*.54
        v=z*2+drift+x*.25
        mass=octave(u,v,256)*.45+octave(u,v,128)*.32
        fringe=sum(octave(u,v,p)*a for p,a in [(64,.21),(32,.16),(16,.11),(8,.08),(4,.05),(2,.026)])
        return smooth(.055,.84,mass+fringe)
    high=cirrus()
    alpha=np.zeros_like(z)
    lit=np.zeros_like(z)
    for layer in range(3):
        mass=np.full_like(z,-120.)
        for _ in range([40,21,10][layer]):
            u=rng.integers(0,w)
            y=rng.uniform(35,110)+layer*92
            size=rng.uniform(38,136)*(1+layer*.23)
            for _ in range(16):
                r=rng.uniform(.17,.8)*size
                a=int(u+rng.normal()*size)
                b=int(y+rng.normal()*.36*size-r*.2)
                rows=slice(max(0,b-int(r)-68),min(h,max(0,b+int(r)+68)))
                cols=np.arange(a-int(r)-68,a+int(r)+69)
                d=np.hypot((np.arange(h)[rows,None]-b),(cols-a)*.9)
                patch=np.s_[rows,cols%w]
                mass[patch]=np.maximum(mass[patch],r-d)
        detail=wisps(z)
        mass+=detail*51+4*octave(4)+1.4*octave(2)
        cover=smooth(-15,8,mass)*smooth(8+layer*67,54+layer*96,z)
        # Diffuse underside with highlights along the sun-facing scallops.
        dx=np.sin(x*2*np.pi/w+1.98)
        light=.16+.64*smooth(0,75,mass-np.roll(mass,-46,axis=0)+22)
        light+=.24*smooth(0,21,mass-np.roll(mass,-14,axis=0)+4)
        light+=.13*dx*(np.roll(mass,-5,axis=1)-np.roll(mass,5,axis=1))*.05
        light+=.24*smooth(41,0,mass)+.12*detail
        lit=lit*(1-cover)+cover*np.clip(light,.0,1.15)
        alpha=alpha+(1-alpha)*cover
    png('clouds.png',np.clip(np.stack([alpha,lit,high],axis=-1)*255,0,255).astype(np.uint8))
sky()
