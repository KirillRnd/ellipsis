"""Parametric fields for Blender materials. All outputs derived from math, no source artwork."""
from pathlib import Path
import numpy as np
from scipy import ndimage as nd
from PIL import Image
from math import pi
out = Path(__file__).resolve().parents[2] / 'build/cosmos/fields'
rng=np.random.default_rng(1284)
def save(name,f):
    Image.fromarray((np.clip(f,0,1)*255+.5).astype('uint8')).save(out/(name+'.png'))
def grid(w,h):
    global X,Y,W,H
    W,H=w,h
    Y,X=np.mgrid[0:h,0:w].astype('f')
    X=(X+.5)/w
    Y=(Y+.5)/h
def field(nx,ny):
    return nd.map_coordinates(rng.normal(0,1,(ny,nx)).astype('f'),(Y*ny,X*nx),order=3,mode='grid-wrap')
def fb(nx,ny,layers=5,p=.57):
    return sum(field(nx*2**i,ny*2**i)*p**i for i in range(layers))
def line(x,w):
    return np.exp(-np.square(x/w))
def sat(x):return np.clip(x,0,1)
def mix(a,b,x):
    return np.asarray(a)*(1-x[...,None])+np.asarray(b)*x[...,None]
def cyclic(x):return (x+.5)%1-.5
def water():
    # Periodic surface wavelengths. The crests refract in more than one direction.
    grid(3072,768)
    v=fb(6,7,5)
    q=fb(13,17,5)
    n=fb(15,86,5)
    t=fb(28,186,3)
    w=fb(8,41,4)
    # This layer was added after the belt textures. Keep their noise sequence stable.
    belt_state=rng.bit_generator.state
    low=fb(8,6,5,.44)
    rng.bit_generator.state=belt_state
    def roll(u):
        return nd.map_coordinates(u,((Y+.034*low+.012*q)*H,(X+.006*v)*W),order=1,mode='grid-wrap')
    n=roll(n); w=roll(w); t=roll(t)
    h=.5+n*.042+w*.05+t*.033+v*.025
    # Fine crossed glints with large quiet areas of clear, deep water.
    glints=line(np.sin((Y*6+X*6+.34*low+.12*q+.018*w)*pi),.095)
    glints+=.74*line(np.sin((Y*8-X*7+.39*v+.16*q+.037*n)*pi),.11)
    luminous=sat(.36+.23*v+.11*w)
    crest=sat((.38*n+.2*t+.45*w-.92)*1.6)+.45*line(w-.84,.068)+.26*line(n+.5*w,.12)
    c=mix([.024,.082,.235],[.06,.62,.78],sat(.37+.13*q+.12*v+.06*w+.024*n))
    c=mix(c,[.19,.88,1.],sat(glints*luminous*.75))
    c=mix(c,[.69,.95,1.],sat(crest*.61))
    save('sea',c)
    save('sea_h',h)
def land(k,col):
    grid(1650,192)
    n=fb(10,2,7,.61)
    q=fb(21,3,6,.64)
    ice=fb(50,6,5)
    # The country wraps in X. Only the two edges across Y touch adjacent seas.
    kshore=.057+sat(.36+.2*n+.074*q+.034*ice)*.12
    shore=np.minimum(Y,1-Y)-kshore
    d=np.minimum(shore*12,n+.19*q+2.18)
    coast=sat(d*11)
    base=np.array([int(col[i:i+2],16)/255 for i in [0,2,4]])
    sea=mix([.031,.137,.242],[.08,.41,.61],sat(.54+.24*n+.07*q+.055*ice))
    sea=mix(sea,[.29,.75,.82],sat(.76+d*1.1)*.86)
    mountains=sat(.3+.23*q+.084*ice)
    rock=(.74+.145*n+.16*mountains)[...,None]*base
    rock=mix(rock,[.92,.8,.67],sat((.45*ice+q+.5*n-1.42)*.44)*.67)
    color=mix(sea,rock,coast)
    crests=line(d,.074)*.78+.21*line(d+.32,.05)
    # River beds and tiny lit settlements in the preparatory, non-canonical terrain.
    roads=line(q,.055)*.62+line(n-.47,.036)*.6
    villages=sat((ice+q*.22-.82)*.82)*sat(2.5*d+.46)
    dots=sat((rng.random(d.shape)-.58)*5)*villages
    light=sat(crests+roads*coast+dots*.87)
    color=mix(color,[1,.87,.61],light)
    h=.14+.25*coast+.22*mountains*coast+.09*dots+.04*ice
    c=nd.sobel(h,0)*.09-nd.sobel(h,1)*.056
    save('belt%02d'%k,color+c[...,None])

if __name__=='__main__':
    out.mkdir(exist_ok=True, parents=True)
    water()
    palette='966e62 dc4740 f58027 ecb43e f09d22 f5d948 aabc51 31976b 23b3a5 72c8f5 269dde 315fca 7561b6 9845c6 7d8098 88888c'.split()
    for k,color in enumerate(palette):
        if k != 13:
            land(k,color)
