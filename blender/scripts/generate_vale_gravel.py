"""Tileable 3 m trail surface. R is shade, GB relief and A exposed aggregate."""
import numpy as np
from generate_vale import OUT, png, noise

def gravel():
    n = 1024
    rng = np.random.default_rng(108)
    z,x = np.mgrid[:n,:n].astype(np.float32)
    def layer(size):
        return noise(x,z,size,n//size)
    earth = layer(32)*.45 + layer(8)*.25 + layer(4)*.21 + layer(2)*.15
    h = earth*1.6
    rock = np.zeros_like(h)
    tint = np.zeros_like(h)
    # Scatter flattened chips of different sizes. Wrap every footprint at the seam.
    for radius,count in [(2,14500),(5,2900),(11,540),(23,94),(38,19)]:
        v,u = np.mgrid[-radius:radius+1,-radius:radius+1]
        for i,j,angle,ratio,value in rng.random((count,5)):
            ix,iz = (u+int(i*n))%n,(v+int(j*n))%n
            cs,sn = np.cos(angle*6.28),np.sin(angle*6.28)
            a,b = (u*cs+v*sn)/radius,(u*sn-v*cs)/(radius*(.38+.53*ratio))
            d = abs(a)**2.4 + abs(b)**2.4 + .25*earth[iz,ix]
            cap = np.clip(1.-d,0.,1.)**.52
            h[iz,ix] += cap*radius*.39
            rock[iz,ix] = np.maximum(rock[iz,ix],np.minimum(cap*3,1))
            tint[iz,ix] += cap*(value-.44)
    dx,dz = [(np.roll(h,1,k)-np.roll(h,-1,k))*.5 for k in (1,0)]
    ao = np.maximum(0,(np.roll(h,3,1)+np.roll(h,-3,1)+np.roll(h,3,0)+np.roll(h,-3,0))*.25-h)
    shade = .5+.27*earth+.41*tint-.24*ao+.08*rng.normal(size=h.shape)
    data = np.stack([shade,.5+.48*dx,.5+.48*dz,rock],axis=2)
    png('trail_gravel.png',(np.clip(data,.004,1)*255).astype(np.uint8))

if __name__ == '__main__':
    gravel()
