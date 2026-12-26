"""Original seamless multi-scale PBR surfaces (albedo, normal, packed roughness/AO).
No photograph or third-party assets. Rebuild with Python, numpy and Pillow."""
from pathlib import Path
import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / "assets/materials"
rng = np.random.default_rng(140927)

def noise(n, rx, ry=None):
    ry=ry or rx
    g=rng.random((ry,rx),dtype=np.float32)
    y=np.arange(n,dtype=np.float32)*(ry/n); x=np.arange(n,dtype=np.float32)*(rx/n)
    iy=y.astype(np.int32); ix=x.astype(np.int32)
    fy=y-iy; fx=x-ix
    fy=fy*fy*(3-2*fy); fx=fx*fx*(3-2*fx)
    a=g[iy[:,None],ix[None,:]]
    b=g[iy[:,None],(ix+1)[None,:]%rx]
    c=g[(iy+1)[:,None]%ry,ix[None,:]]
    d=g[(iy+1)[:,None]%ry,(ix+1)[None,:]%rx]
    return ((a*(1-fx)+b*fx)*(1-fy[:,None])+(c*(1-fx)+d*fx)*fy[:,None]).astype(np.float32)

def fbm(n, bands, weights):
    return sum(noise(n,f)*w for f,w in zip(bands,weights))/sum(weights)

def edge(n,res,warp):
    y,x=np.mgrid[0:n,0:n].astype(np.float32)/n*res
    x+=.95*(warp-.5); y+=.8*(noise(n,11)-.5)
    cx=np.floor(x).astype(np.int32); cy=np.floor(y).astype(np.int32)
    px=rng.random((res,res),dtype=np.float32); py=rng.random((res,res),dtype=np.float32)
    d1=np.full((n,n),100.,np.float32); d2=d1.copy()
    for oy in (-1,0,1):
        for ox in (-1,0,1):
            tx=cx+ox; ty=cy+oy
            d=(x-tx-px[ty%res,tx%res])**2+(y-ty-py[ty%res,tx%res])**2
            d2=np.minimum(d2,np.maximum(d1,d)); d1=np.minimum(d1,d)
    return np.sqrt(d2)-np.sqrt(d1)

def clamp(x): return np.clip(x,0,1)
def mix(a,b,t): return a*(1-t)+b*t
def rgb(v,t): return np.stack([v*c for c in t],-1)
def save(a,path):
    Image.fromarray(np.uint8(np.round(clamp(a)*255))).save(OUT/path,compress_level=7)
def maps(kind,h,albedo,rough,ao,strength):
    n=h.shape[0]
    # Periodic central difference: smooth relief with high-resolution pores.
    dx=(np.roll(h,-1,1)-np.roll(h,1,1))*(strength*n/1024)
    dy=(np.roll(h,-1,0)-np.roll(h,1,0))*(strength*n/1024)
    normal=np.stack([-dx,dy,np.ones_like(h)],-1)
    normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
    save(albedo,kind+'_albedo.png')
    save(normal*.5+.5,kind+'_normal.png')
    # Red = roughness, green = cavity occlusion, blue reserved (1).
    save(np.stack([rough,ao,np.ones_like(h)],-1),kind+'_roughness.png')
    print(kind,n,'x',n,flush=True)

def limestone(n=2048):
    macro=fbm(n,[3,7,17,37],[.42,.30,.18,.10])
    erosion=fbm(n,[14,37,93,211],[.25,.25,.30,.20])
    micro=fbm(n,[105,223,490],[.35,.4,.25])
    crack_edge=edge(n,13,noise(n,10))
    fractures=np.exp(-(crack_edge/.027)**2)*clamp((noise(n,16)-.38)*3)
    pores=clamp((noise(n,253)-.72)*3.9)**1.35
    micropores=clamp((noise(n,562)-.78)*4.5)
    flakes=clamp((noise(n,64)-.67)*2.8)*(.35+.65*erosion)
    stains=clamp((noise(n,7)*.6+noise(n,28)*.4-.47)*2.5)**1.45
    y,x=np.mgrid[0:n,0:n].astype(np.float32)/n
    # Subtle strata and hammer marks, not a repeating tiled masonry pattern.
    strata=(.5+.5*np.sin(2*np.pi*(y*19+x*3+noise(n,8)*1.3)))**9
    chisel=(.5+.5*np.sin(2*np.pi*(x*47+y*13+noise(n,36)*1.4)))**20 * clamp((noise(n,26)-.52)*3)
    h=.55+.23*(macro-.5)+.20*(erosion-.5)+.08*(micro-.5)-.12*pores-.055*micropores-.12*fractures-.075*flakes+.012*strata-.017*chisel
    v=.84+.26*(macro-.5)+.17*(erosion-.5)+.09*(micro-.5)-.16*pores-.12*fractures-.07*flakes-.03*chisel
    base=rgb(v,(1.02,1.00,.955))
    marbling=rgb(v*.85,(.83,.88,.85))
    color=mix(base,marbling,(stains*.54)[...,None])
    color=mix(color,rgb(v*.93,(1.07,.88,.69)),(clamp((noise(n,9)-.65)*2)*.40)[...,None])
    rough=clamp(.69+.19*erosion+.095*pores+.075*fractures)
    ao=clamp(1-.42*pores-.41*fractures-.17*flakes-.12*micropores)
    maps('limestone',h,color,rough,ao,13)

def cavern(n=2048):
    macro=fbm(n,[4,9,23],[.5,.3,.2])
    weather=fbm(n,[27,65,161,320],[.28,.32,.25,.15])
    wet=clamp((noise(n,9)*.55+noise(n,21)*.45-.29)*1.75)
    y,x=np.mgrid[0:n,0:n].astype(np.float32)/n
    warp=noise(n,6)
    strata=(.5+.5*np.sin(2*np.pi*(y*24+x*2+warp*2.7)))**5
    split=edge(n,10,warp)
    fissure=np.exp(-(split/.041)**2)*(.48+.52*noise(n,39))
    pits=clamp((noise(n,215)-.68)*3.6)
    calcite=clamp((noise(n,17)*.72+noise(n,58)*.28-.62)*2.8)*strata
    h=.5+.4*(macro-.5)+.19*(weather-.5)+.08*strata-.18*fissure-.11*pits+.05*calcite
    v=.79+.35*(macro-.5)+.15*(weather-.5)+.08*strata-.24*fissure-.14*pits-.12*wet+.09*calcite
    color=mix(rgb(v,(.96,1.01,1.02)),rgb(v*.87,(.66,.86,.81)),(wet*.60)[...,None])
    color=mix(color,rgb(v*1.10,(1.02,.99,.86)),(calcite*.55)[...,None])
    rough=clamp(.88-.57*wet+.14*weather+.08*pits)
    ao=clamp(1-.48*fissure-.30*pits-.075*strata)
    maps('cavern',h,color,rough,ao,17)

def wood(n=1024):
    y,x=np.mgrid[0:n,0:n].astype(np.float32)/n
    warp=noise(n,8,4)
    fil=noise(n,120,7); grain=noise(n,280,30)
    knots=(.5+.5*np.sin(2*np.pi*(x*42+warp*1.9+.3*np.sin(y*2*np.pi))))**10
    split=clamp((noise(n,145,5)-.78)*4)*clamp((noise(n,11,7)-.35)*2)
    weather=fbm(n,[7,25,61],[.5,.3,.2])
    h=.52+.17*fil-.12*knots-.15*split+.035*grain
    v=.83+.25*(fil-.5)-.25*knots-.25*split-.12*weather+.1*grain
    maps('wood',h,rgb(v,(1,.91,.77)),clamp(.68+.25*weather+.1*split),clamp(1-.48*split-.15*knots),10)

def bronze(n=1024):
    patina=clamp((fbm(n,[8,23,76],[.5,.32,.18])-.43)*2.65)
    fine=fbm(n,[45,127,263],[.35,.4,.25])
    pit=clamp((noise(n,240)-.75)*4)
    cross=noise(n,180,18)
    scratches=clamp((cross-.82)*4)*clamp((noise(n,14)-.36)*2)
    v=.89+.10*(fine-.5)-.14*pit-.16*patina
    base=rgb(v,(1.04,.91,.72))
    oxid=rgb(v*.75,(.42,.79,.70))
    color=mix(base,oxid,(patina*.66)[...,None])
    h=.5+.10*(fine-.5)-.10*pit+.045*patina-.035*scratches
    maps('bronze',h,color,clamp(.26+.53*patina+.15*fine+.10*pit),clamp(1-.42*pit-.12*patina-.10*scratches),9)

if __name__=='__main__':
    limestone(); cavern(); bronze(); wood()
    print('12 original V14 PBR maps, roughness/AO packed in RG.')
