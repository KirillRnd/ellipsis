"""Blender atlas packing. Cut only on the two open channels; keep both long coasts.
The color channels are the original linear RGBs from the albedo sources.
"""
import bpy
import numpy as np
from pathlib import Path
root=Path(__file__).resolve().parent
B=bpy.data
cuts={1:(414,829),2:(413,830),3:(414,835),4:(415,833),5:(418,838),6:(413,832),7:(422,840),8:(415,835),9:(418,834),10:(412,828),11:(412,833),12:(414,835),14:(419,830),15:(412,815),16:(420,835)}
# Trace a low-cost path in overlapping terrain surfaces. High penalty on a land/sea cut.
# Preserve roads/buildings to either side. Each blend joins a closed loop (2->0,0->1,1->2).
def merge(a,b):
    def water(m):
        r,g,b=m[:,:,:3].transpose(2,0,1)
        return (b>r*2.7)&(g>r*1.6)&(r<.014)&(b>.012)
    wa,wb=water(a),water(b)
    cost=np.sqrt(np.abs(a[:,:,:3]-b[:,:,:3])).mean(axis=-1)+1.4*(wa!=wb)
    h,w=cost.shape
    cost+=.08*((np.arange(w)[None,:]-w/2)/(w/2))**2
    cost[:,:6]=cost[:,-6:]=1e4
    ids=np.arange(w);trace=np.zeros(cost.shape,'i')
    for j in range(1,h):
        v=np.pad(cost[j-1],1,constant_values=np.inf)
        m=np.stack([v[:-2]+.007,v[1:-1],v[2:]+.007])
        t=m.argmin(axis=0)
        cost[j]+=m[t,ids];trace[j]=ids+t-1
    k=int(cost[-1].argmin());seam=np.empty(h)
    for j in range(h-1,-1,-1):
        seam[j]=k;k=trace[j,k]
    w=np.clip(.5+(ids[None,:]-seam[:,None])/11,0,1)[...,None]
    w=w*w*(3-2*w)
    return (1-w)*a+w*b
def plantings(a):
    # The third 07 sector shares its shores and both joins with the approved atlas.
    # Place the generated woodland plate only in the interior of that UV island.
    src=B.images.load(str(root/'sources/discs'/'d07-groves.png'))
    src.scale(1254,410)
    mapped=np.empty((410,1254,4),'f')
    src.pixels.foreach_get(mapped.ravel())
    B.images.remove(src)
    land=a[:,2*1174:]
    x,y=np.meshgrid(np.arange(40,1214),np.arange(410))
    def border(points):return np.interp(x,*zip(*points))
    north=border([(40,22),(77,16),(112,24),(145,14),(215,15),(245,6),(367,21),(436,30),
                  (471,13),(497,19),(514,10),(576,13),(655,9),(699,11),(751,18),(802,8),(960,17),(1030,28),(1180,12)])
    south=border([(40,282),(96,267),(165,267),(203,306),(278,320),(328,311),(354,278),(409,291),
                  (455,311),(501,298),(554,310),(600,329),(658,331),(709,344),(802,289),
                  (864,259),(915,271),(959,296),(1020,297),(1067,305),(1104,266),(1165,257),(1213,296)])
    # Retain irregular coves and pale foam from the original below the forest belt.
    north+=np.interp(x,[40,367,426,957,1008,1214],[0,0,19,19,5,5])
    south-=np.interp(x,[40,200,356,435,500,558,706,797,870,1040,1110,1214],
                       [24,26,22,10,3,6,25,48,38,26,26,26])
    margin=np.minimum.reduce((x-47.,1205.-x,y-north,south-y))
    f=np.clip(margin/19,0,1)[...,None]
    f=f*f*(3-2*f)
    land[:]=land*(1-f)+mapped[::-1,40:-40]*f

def pack(i):
    dest=outdir/f'd{i:02}.png'
    src=B.images.load(str(root/'sources/discs'/f'd{i:02}.png'))
    assert tuple(src.size)==(1254,1254)
    data=np.empty(1254**2*4,'f');src.pixels.foreach_get(data)
    rgba=data.reshape(1254,1254,4)[::-1];B.images.remove(src)
    tiles=[]
    for row in np.split(rgba,cuts[i]):
        y=np.linspace(0,len(row)-1,410);k=y.astype('i');f=(y-k)[:,None,None]
        tiles.append(row[k]*(1-f)+row[np.minimum(k+1,len(row)-1)]*f)
    a=np.concatenate([q[:,40:-40] for q in tiles],axis=1)
    for j in range(3):
        a[:,np.arange(-40,40)+j*1174]=merge(tiles[j-1][:,-80:],tiles[j][:,:80])
    if i==7:plantings(a)
    # Identical six-texel guard and sea material as on 13.
    for j in range(6):
        w=j/6.
        for k in (j,-1-j):
            a[k,:,:3]=a[k,:,:3]*w+np.asarray([5,30,73])/255.*(1-w)
    wrapError=np.abs(a[:,0,:3]-a[:,-1,:3]).mean()
    inner=np.abs(a[:,1:,:3]-a[:,:-1,:3]).mean()
    print(i,'loop',round(float(wrapError),4),'reference',round(float(inner),4),flush=True)
    assert wrapError<inner*2 and np.allclose(a[0,:,:3],a[-1,:,:3])
    dest_image=B.images.new(f'Атлас {i:02}',width=3522,height=410,alpha=False,float_buffer=False)
    dest_image.pixels.foreach_set(np.ascontiguousarray(a[::-1],dtype='f').ravel())
    dest_image.filepath_raw=str(dest)
    dest_image.file_format='PNG';dest_image.save();B.images.remove(dest_image)

def atlas():
    im=B.images.load(str(root/'sources/discs/d13.png'))
    w,h=im.size[:]
    pix=np.empty(w*h*4,dtype='f')
    im.pixels.foreach_get(pix)
    assert w==h==1254
    src=pix.reshape(h,w,4)[::-1]
    # Cut the atlas in the channel between panels. Blend the short overlaps
    # through the hills at each end, never across the inhabited centre.
    width=1174
    rows=[]
    for lo,hi in [(0,405),(405,834),(834,1254)]:
        row=src[lo:hi]
        if len(row)>410:
            # Preserve the entire coast by mapping rows into the target texel grid.
            q=np.linspace(0,len(row)-1,410)
            ip=np.floor(q).astype(int)
            rem=(q-ip)[:,None,None]
            row=row[ip]*(1-rem)+row[np.minimum(ip+1,len(row)-1)]*rem
        if len(row)<410:row=np.pad(row,((410-len(row),0),(0,0),(0,0)),mode='edge')
        rows.append(row.astype('f'))
    a=np.concatenate([l[:,40:-40] for l in rows],axis=1)
    y,x=np.mgrid[0:410,-40:40]
    for j in range(3):
        q=y+42*j
        edge=14*np.sin(q*.043)+6*np.sin(q*.13)+3*np.sin(q*.273)+1.2*np.sin(q*.77)
        t=np.clip(.5+(x-edge)/25.,0,1)[...,None]
        t=t*t*(3-2*t)
        a[:,np.arange(-40,40)+j*width]=rows[j-1][:,-80:]*(1-t)+rows[j][:,:80]*t
    # A thin sea-only guard fixes bilinear filtering on both rims. All
    # visible coastlines remain from the orthographic map.
    for i in range(6):
        w=i/6.
        for k in (i,-1-i):
            a[k,:,:3]=a[k,:,:3]*w+np.asarray([5,30,73])/255.*(1-w)
    rgb=a[:,:,:3]
    # The first and last pixel columns are neighbours, separated by one texel.
    assert np.mean(abs(a[:,0]-a[:,-1]))<.085
    print('ATLAS',a.shape,'coasts',rgb[0].mean(0),rgb[-1].mean(0))
    out=B.images.new('Тир • две береговые линии',width=a.shape[1],height=a.shape[0],alpha=False,float_buffer=False)
    out.pixels.foreach_set(np.ascontiguousarray(a[::-1]).ravel())
    out.file_format='PNG'
    out.filepath_raw=str(outdir/'violet.png')
    out.save()
    B.images.remove(im)
    B.images.remove(out)

if __name__=='__main__':
    outdir = root.parents[1] / 'build/cosmos/discs'
    outdir.mkdir(parents=True, exist_ok=True)
    atlas()
    for i in cuts:
        pack(i)
