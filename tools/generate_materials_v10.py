"""Original, deterministic, tileable material maps. No source artwork."""
from pathlib import Path
import numpy as np
from PIL import Image
out=Path(__file__).resolve().parents[1]/'assets/materials'
rng=np.random.default_rng(108239)
N=1024
def lattice(rx,ry=None,n=N):
    ry=ry or rx
    g=rng.random((ry,rx),dtype=np.float32)
    y=np.arange(n)*ry/n; x=np.arange(n)*rx/n
    iy=y.astype(int); ix=x.astype(int)
    fy=y-iy; fx=x-ix; fy=fy*fy*(3-2*fy); fx=fx*fx*(3-2*fx)
    a=g[iy[:,None],ix[None,:]]
    b=g[iy[:,None],(ix+1)[None,:]%rx]
    c=g[(iy+1)[:,None]%ry,ix[None,:]]
    d=g[(iy+1)[:,None]%ry,(ix+1)[None,:]%rx]
    return (a*(1-fx)+b*fx)*(1-fy[:,None])+(c*(1-fx)+d*fx)*fy[:,None]
def save(arr,name):
    Image.fromarray(np.uint8(np.round(np.clip(arr,0,1)*255))).save(out/name,optimize=True)
def maps(name,height,value,rough,tint,normal_strength=8.0):
    color=np.stack([value*t for t in tint],axis=-1)
    dx=(np.roll(height,-1,1)-np.roll(height,1,1))*normal_strength
    dy=(np.roll(height,-1,0)-np.roll(height,1,0))*normal_strength
    normal=np.stack([-dx,dy,np.ones_like(dx)],axis=-1)
    normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
    save(color,name+'_albedo.png'); save(normal*.5+.5,name+'_normal.png'); save(rough,name+'_roughness.png')
def fracture(n=N,res=9):
    # periodic Voronoi edge distances, warped by continuous periodic noise
    Y,X=np.mgrid[0:n,0:n]/n*res
    X=X+(lattice(8,n=n)-.5)*.8; Y=Y+(lattice(9,n=n)-.5)*.8
    cx=np.floor(X).astype(int); cy=np.floor(Y).astype(int)
    px=rng.random((res,res)); py=rng.random((res,res))
    d1=np.full((n,n),100.); d2=d1.copy()
    for oy in (-1,0,1):
      for ox in (-1,0,1):
        tx=cx+ox; ty=cy+oy
        d=(X-tx-px[ty%res,tx%res])**2+(Y-ty-py[ty%res,tx%res])**2
        d2=np.minimum(d2,np.maximum(d1,d)); d1=np.minimum(d1,d)
    return np.sqrt(d2)-np.sqrt(d1)
coarse=lattice(4); mid=lattice(15); fine=lattice(61); grain=lattice(220)
edge=fracture(res=11); cracks=np.exp(-edge**2/.0018)*np.clip((lattice(5)-.28)*2.2,0,1)
pits=np.maximum(0,(lattice(122)-.64)*2.4)
h=.5+.36*(coarse-.5)+.22*(mid-.5)+.10*fine-.13*pits-.12*cracks
v=.82+.29*(coarse-.5)+.18*(mid-.5)+.08*(fine-.5)-.20*pits-.21*cracks
maps('limestone',h,v,.72+.22*fine+.07*pits,(1.02,1.0,.95),12)
# Wet cavern stone: folded mineral strata and larger fissures.
Y,X=np.mgrid[0:N,0:N]/N
warp=lattice(5); macro=lattice(7); splinter=fracture(res=7)
layer=np.sin(2*np.pi*(Y*18+warp*1.6+np.sin(X*2*np.pi)*.35))
ridges=(.5+.5*layer)**5
cr=np.exp(-splinter**2/.0035)
h=.48+.60*(macro-.5)+.17*mid+.075*ridges-.15*cr-.10*pits
v=.66+.45*(macro-.5)+.12*mid+.12*ridges-.21*cr-.10*pits
maps('cavern',h,v,.48+.41*fine-.12*ridges,(.96,1.02,1.015),17)
# Wood grain along the planks and oxidised bronze. 512² maps reduce VR/mobile cost.
N=512
Y,X=np.mgrid[0:N,0:N]/N
warp=lattice(8,3,n=N); fil=lattice(104,9,n=N); grain=lattice(180,46,n=N)
rings=(.5+.5*np.sin(2*np.pi*(X*49+warp*1.8)))**8
h=.45+.18*fil-.14*rings+.035*grain
v=.72+.27*fil-.24*rings+.10*grain
maps('wood',h,v,.72+.18*fil,(1.0,.89,.73),8)
coarse=lattice(9,n=N); fine=lattice(77,n=N); scratch=lattice(180,9,n=N)
oxid=np.maximum(0,(coarse-.47)*2.0)*(.45+.55*fine)
h=.5+.09*fine-.07*oxid+.025*scratch
v=.92-.44*oxid+.055*scratch
maps('bronze',h,v,.32+.44*oxid+.1*fine,(1.0,.97,.88),6)
print("12 original material maps generated")
