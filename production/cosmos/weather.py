"""Weather on the two periodic UV axes of the accepted v10 model."""
from pathlib import Path
import math
import numpy as np
from numba import njit,prange,set_num_threads,get_num_threads

# v10 sea loft and discs end to end, then the circumference at radius 0.82.
L,T=35.26569175665548,math.tau*.82
# Curved occlusions and warm-core systems. Columns are U,V, radius in world
# units, signed twist in radians, eye fraction, and angular offset. Their
# footprints wrap around either coordinate with the same periodicity as noise.
SYSTEMS=np.array([
    (.034,.45,.53,  3.0,.0, .3),
    (.095,.147,.38, -5.2,.09, 2.8),
    (.155,.81,.94,  4.1,.0,-1.7),
    (.239,.29,.26, -3.2,.0, .6),
    (.291,.635,.48, 6.7,.095, 2.4),
    (.341,.958,.31,-4.2,.0, 1.4),
    (.395,.282,.84, 5.2,.0,-.8),
    (.469,.805,.23,-2.6,.0, -2.2),
    (.517,.107,.78,-3.3,.0, .6),
    (.539,.477,.44, 5.1,.0, 1.6),
    (.618,.755,.45,-6.2,.095, 2.4),
    (.708,.181,.69, 6.3,.068,-2.5),
    (.726,.505,.29,-2.8,.0, .8),
    (.782,.897,.88, 3.35,.0,-.8),
    (.841,.373,.56,-4.3,.0, 1.6),
    (.899,.105,.87,-5.7,.072,-1.6),
    (.965,.79,.22, 3.2,.0,-.3),
    (.205,.11,.20, 2.8,.0, 2.6),
    (.428,.14,.19,-2.6,.0, .8),
    (.401,.881,.28, 2.2,.0,-.6),
    (.293,.041,.18, 3.5,.0, 1.2),
    (.272,.889,.23,-2.6,.0, .6),
    (.640,.064,.26, 3.3,.0,-1.4),
    (.697,.009,.16, 3.6,.0, .6),
    (.601,.121,.46,-2.4,.0, 2.2),
    (.829,.140,.31, 3.3,.0, .62),
    (.887,.911,.27, 4.5,.0, 2.3),
    (.924,.854,.26,-3.8,.0,-2.2),
],np.float64)
rng=np.random.default_rng(814421)
phase=rng.uniform(-math.pi,math.pi,32768)
GX,GY=np.cos(phase),np.sin(phase)
SHIFT=rng.random(32768)
@njit(inline='always')
def ramp(t):
    t=min(1.,max(0.,t))
    return t*t*(3.-2.*t)
@njit(inline='always')
def code(i,j,s):
    return ((i*27803)^(j*17477+5557)^(s*13033))&32767
@njit(fastmath=True)
def n(x,y,sx,sy,s):
    # Periodic gradient noise with mean ~0 and standard deviation ~1.
    nx,ny=max(2,round(L/sx)),max(2,round(T/sy))
    u,v=x*(nx/L)+SHIFT[s],y*(ny/T)+SHIFT[s+128]
    i,j=math.floor(u),math.floor(v)
    u-=i
    v-=j
    i,j=i%nx,j%ny
    i2,j2=(i+1 if i+1<nx else 0),(j+1 if j+1<ny else 0)
    a=code(i,j,s)
    b=code(i2,j,s)
    c=code(i,j2,s)
    d=code(i2,j2,s)
    X=u*u*u*(10.+u*(6.*u-15.))
    Y=v*v*v*(10.+v*(6.*v-15.))
    p=(GX[a]*u+GY[a]*v)*(1.-X)+(GX[b]*(u-1.)+GY[b]*v)*X
    q=(GX[c]*u+GY[c]*(v-1.))*(1.-X)+(GX[d]*(u-1.)+GY[d]*(v-1.))*X
    return (p+(q-p)*Y)*4.65
@njit(fastmath=True)
def cotton(x,y,sx,sy,s):
    # Soft cellular mounds; randomise plume radii as well as centres.
    nx,ny=round(L/sx),round(T/sy)
    x,y=x*(nx/L),y*(ny/T)
    ix,iy=math.floor(x),math.floor(y)
    d=2.
    for i in range(ix-1,ix+2):
        for j in range(iy-1,iy+2):
            h=code(i%nx,j%ny,s)
            u,v=x-i-SHIFT[h],y-j-SHIFT[h^26813]
            d=min(d,(u*u+v*v)*(.74+.75*SHIFT[h^7799]))
    return .99-3.85*min(.80,d)
@njit(fastmath=True)
def weather(x,y):
    # Micro-turbulence sits outside the major air masses and is not stretched
    # by the large-scale vortex transform.
    q=x+.006*n(x,y,.043,.039,1)+.0023*n(x,y,.016,.018,2)+.00092*n(x,y,.006,.007,3)
    r=y+.006*n(x,y,.037,.049,4)+.0023*n(x,y,.015,.017,5)+.00092*n(x,y,.008,.006,6)
    xf=q+.022*n(q,r,.199,.196,7)
    yf=r+.024*n(q,r,.23,.166,8)
    u=xf
    v=yf
    cycl=0.
    near=0.
    eye=0.
    # Stretched bands of moist and dry air are painted in each storm's
    # upstream coordinates, then carried by its local angular velocity.
    for j in range(len(SYSTEMS)):
        x0,y0,R,spin,core,theta=SYSTEMS[j]
        dx=x-L*x0
        dx-=round(dx/L)*L
        if abs(dx)>R*1.72:continue
        dy=y-T*y0
        dy-=round(dy/T)*T
        if abs(dy)>R*1.72:continue
        if dx*dx+dy*dy>(R*1.72)**2:continue
        # Core is compact and round. Outer band is sheared by the air
        # surrounding it, then stretched towards a neighbouring front.
        radial=math.sqrt(dx*dx+dy*dy)/R
        perturb=.27+.70*ramp(radial*3.1)
        dx=(dx+(xf-x)*perturb)/R
        dy=(dy+(yf-y)*perturb)/R
        cs,sn=math.cos(theta),math.sin(theta)
        ax=cs*dx+sn*dy
        ay=-sn*dx+cs*dy
        t0=ramp(radial*1.6)
        ax+=t0*(.094*n(xf,yf,.62,.47,68)+.17*ay)
        ay+=t0*(.088*n(xf,yf,.54,.71,69)+.07*ax)
        rho=math.sqrt(ax*ax+ay*ay)
        if rho>=1.55:continue
        mask=ramp(1.55-radial)*ramp(1.6-rho)
        # Different velocity laws for compact warm systems and open fronts.
        rolloff=1.+(.52 if core>0. else .77)*SHIFT[331+j]
        angle=spin*(1-ramp(rho/1.55))**(1.85*rolloff)
        sn1,cs1=math.sin(angle),math.cos(angle)
        mx=ax*cs1-ay*sn1
        my=ax*sn1+ay*cs1
        u+=mask*R*((mx-ax)*cs-(my-ay)*sn)
        v+=mask*R*((mx-ax)*sn+(my-ay)*cs)
        # A long colliding front and intermittent secondary cloudlets.
        # Evaluate after advection, so the shape needn't repeat per turn.
        jx=mx+.095*n(mx,my,.58,.41,53+j)
        jy=my+.058*n(mx,my,.38,.31,71+j)
        upstream=n(jx,jy,.49,.30,87+j)
        breakup=n(xf,yf,.22,.19,119)+.6*n(q,r,.084,.063,120)
        turbulence=.38*upstream+.29*breakup
        if core>0.:
            ridge=1.38*math.exp(-((jy+.09+.183*jx-.19*jx*jx)*5.45)**2)
            ridge+=1.02*math.exp(-((jx+.45+jy*.43)*6.81)**2)*ramp(1.05+jy*1.7)
            ridge+=.84*math.exp(-((jy-.42-jx*.23)*8.03)**2)*ramp(.64+jx*1.64)
            # Narrow eye, uneven core and turbulent edges.
            ridge+=.95*ramp((.55-rho)*3.16)+1.08*ramp((core+.149-rho)/.114)
            ridge+=.44*n(jx,jy,.71,.38,122+j)+.21*mx-.15
            # A narrow, turbulent opening with wind-shredded wisps in the
            # eyewall. Confine this adjustment to the old eye footprint.
            if rho<core+.022:
                old=1.-ramp((rho-core+.014)/.036)
                dist=math.sqrt((ax+.12*ay)**2*.81+ay*ay*1.16)
                dist+=.0041*n(x,y,.017,.022,188)+.0025*n(q,r,.008,.013,189)
                strand=ramp(.23+.52*n(q,r,.025,.006,190))
                cut=1.-ramp((dist-.414*core+.0125)/.025)
                eye=max(eye,min(old,cut*(.96-.19*strand)))
        else:
            thickness=3.63+SHIFT[219+j]*3.42
            ridge=1.88*math.exp(-((jy-.21*jx+.35*jx*jx+.035)*thickness)**2)
            ridge+=1.15*math.exp(-((jx+.27)*3.43)**2-((jy+.027)*2.1)**2)
            ridge+=.61*n(jx,jy,.81,.56,122+j)-.43
        # Drier sectors and small eddies interrupt the leading edge.
        cycl+=mask*(ridge*(.79+.31*ramp(.55+.35*breakup))+turbulence)
        near=max(near,mask)
    a=u+.093*n(u,v,.78,.62,9)+.033*n(u,v,.33,.32,10)
    b=v+.094*n(u,v,.94,.71,11)+.026*n(u,v,.42,.26,12)
    # Large dry and moist air masses scattered around the entire tube.
    wx=a+.38*n(a,b,3.8,1.94,15)
    wy=b+.23*n(a,b,3.2,1.39,16)
    climate=.82*n(wx,wy,2.38,1.37,17)+.47*n(wx,wy,1.49,.95,18)
    climate+=.31*n(a,b,.72,.56,19)
    # Sharp filamentary structures and incoming streaks, curved by the flow.
    jet=b+.22*n(a,b,2.4,1.93,20)
    j=n(a,jet,1.65,.43,21)
    f=n(a,jet,.84,.126,22)
    front=1.12*math.exp(-3.3*(j+.21*f)**2)-.35+.32*f
    # Convection breaks the bands into discrete banks of cumulus.
    m=.39*n(a,b,.36,.25,23)+.28*n(a,b,.18,.104,24)
    m+=.21*n(u,v,.092,.057,25)+.12*n(u,v,.044,.03,26)
    c=.27*cotton(q,r,.049,.043,28)+.24*cotton(q,r,.024,.021,29)+.15*cotton(q,r,.011,.010,30)
    c+=.11*n(q,r,.009,.007,31)+.06*n(x,y,.004,.004,32)
    # Oceanic high-pressure pocket near Lilac. It is feathered over the sea
    # and meanders along the terminator, never coinciding with political rims.
    ix=(x/L-.75)*L
    iy=(y/T-.205)*T
    ix-=round(ix/L)*L
    iy-=round(iy/T)*T
    dry=0.
    if abs(ix)<2. and abs(iy)<2.:
        dx=ix+.17*iy+.12*n(a,b,.76,.58,171)
        dy=iy+.23*n(a,b,1.35,.81,172)
        dry=ramp((1.06-math.sqrt((dx/.93)**2+(dy/1.48)**2))*1.74)
        dry*=.85+.22*ramp(.6+n(a,b,.74,.46,173))
    value=climate*(.67-.46*near)+front*(.75-.38*near)+cycl+m*(1.-.32*near)+c-1.42*dry
    d=(1.-eye)*ramp((value-.39)*.55)
    # Thin streaked edges and high-frequency perforations sharp at cloud scale.
    d*=.73+.27*ramp(.44+.68*c+.07*value)
    # High veil blown a short way downstream: narrow wisps with independent
    # high-frequency detail follow the same jet, not a rescaled lower deck.
    qj=jet+.021*n(u,v,.32,.11,34)
    s=.64*n(a,qj,.52,.057,35)+.49*n(a,qj,.335,.021,36)+.35*n(u,qj,.21,.012,37)
    s+=.21*n(a,qj,.08,.008,38)+.13*n(x,y,.028,.007,39)
    cirrus=.57*climate+.48*front+.23*m+.41*cycl+.38*n(a,qj,1.15,.42,40)-.76*dry
    thin=ramp((cirrus+.63*s-.61)*.675)
    return d,(1.-eye)*thin
@njit(parallel=True)
def bake(w,h):
    low=np.empty((h,w),np.float32)
    high=np.empty_like(low)
    for j in prange(h):
        y=(j+.5)*T/h
        for i in range(w):
            low[j,i],high[j,i]=weather((i+.5)*L/w,y)
    return low,high

def stats(lo,hi):
    out={}
    for name,q in [('low',lo),('high',hi),('optical',lo+(1.-lo)*.42*hi)]:
        out[name]=dict(mean=round(float(q.mean()),4),above=[round(float((q>k).mean()),4) for k in (.02,.10,.25,.5,.75,.9)])
    return out

def verify(lo,hi):
    h,w=lo.shape
    scale=[]
    for q in (lo,hi):
        assert np.isfinite(q).all() and q.min()>=0 and q.max()<=1
        for a in (q,q.T):
            seam=float(np.mean(abs(a[0]-a[-1])))
            typical=float(np.mean(abs(a[1::61]-a[:-1:61])))
            scale.append(round(seam/typical,3))
    err=0.
    for t in (np.arange(200)+.5)/200:
        y,x=t*T,t*L
        for (u,v) in [(0,y),(x,0),(x,y)]:
            p=np.array(weather(u,v))
            for alt in (weather(u+L,v),weather(u,v+T)):
                err=max(err,float(abs(p-alt).max()))
    return dict(maxPeriodicError=err,seamAcrossVsInside=scale)

if __name__=='__main__':
    set_num_threads(min(8,get_num_threads()))
    h,w=1792,12288
    density,high=bake(w,h)
    ss=stats(density,high)
    vv=verify(density,high)
    print('RESULT',L,T,w,h,ss,vv,flush=True)
    assert vv['maxPeriodicError']<2e-6
    assert .24<ss['optical']['above'][1]<.37
    out = Path(__file__).resolve().parents[2] / 'build/cosmos'
    out.mkdir(exist_ok=True, parents=True)
    np.savez(out/'weather.npz', density=density, high=high)
