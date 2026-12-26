"""Generate original tileable physically based limestone maps.
No photographs or existing textures are reused. Output is deterministic.
Run with Python + NumPy + Pillow; only generated PNGs are needed by Godot.
"""
from pathlib import Path
import numpy as np
from PIL import Image

N=1024
rng=np.random.default_rng(12873)
out=Path(__file__).resolve().parents[1]/"assets/materials"
out.mkdir(parents=True,exist_ok=True)
def noise(res):
    # Periodic continuous lattice interpolation, with smooth gradients.
    g=rng.random((res,res),dtype=np.float32)
    pos=np.arange(N,dtype=np.float32)*res/N
    k=np.floor(pos).astype(np.int32); f=pos-k; f=f*f*(3-2*f)
    k2=(k+1)%res
    a=g[k[:,None],k[None,:]]
    b=g[k[:,None],k2[None,:]]
    c=g[k2[:,None],k[None,:]]
    d=g[k2[:,None],k2[None,:]]
    return ((a*(1-f[None,:])+b*f[None,:])*(1-f[:,None])+(c*(1-f[None,:])+d*f[None,:])*f[:,None]).astype(np.float32)

low=noise(5); mid=noise(16); medium=noise(32); fine=noise(96); grain=noise(256)
base=0.35*low+0.29*mid+0.18*medium+0.12*fine+0.06*grain
# Subtle sediment, tiny pits, mineral flecks and sparse hairline fissures.
strata=np.sin((np.arange(N)[:,None]/N*10+noise(4)*1.6)*2*np.pi)*0.022
pores=np.maximum(0,(noise(144)-0.73)*2.7)*np.maximum(0.25,noise(15))
veins=np.exp(-((noise(8)-0.50)/.019)**2)*np.clip((noise(17)-.48)*3,0,1)
height=np.clip(.53+(base-.5)*.8+strata-pores*.27-veins*.050+grain*.035,0,1)
value=np.clip(.75+(base-.5)*.48+strata*.55-pores*.25-veins*.13,0,1)
# Slight warm mineral tint; Godot's material chooses the limestone/basalt hue.
albedo=np.stack((value*1.015,value*.997,value*.961),axis=-1)
albedo=np.clip(albedo,0,1)
dx=(np.roll(height,-1,axis=1)-np.roll(height,1,axis=1))*9.5
dy=(np.roll(height,-1,axis=0)-np.roll(height,1,axis=0))*9.5
norm=np.stack((-dx,dy,np.ones_like(dx)),axis=-1)
norm/=np.linalg.norm(norm,axis=-1,keepdims=True)
norm=norm*.5+.5
rough=np.clip(.70+.27*base+pores*.05,0,1)
def save(arr,name):
    Image.fromarray(np.uint8(np.round(np.clip(arr,0,1)*255))).save(out/name,optimize=True)
save(albedo,'limestone_albedo.png')
save(norm,'limestone_normal.png')
save(rough,'limestone_roughness.png')
print("Generated 3 tileable 1024² stone maps:",out)
