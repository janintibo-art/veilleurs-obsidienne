"""Prepare the three original Sound recordings, kept privately outside the repo.
Usage: python tools/prepare_audio_v14.py temple.wav waterfall.wav footstep.wav
Crossfaded loops and mono 3D emitters; encoding via FFmpeg/Vorbis."""
from pathlib import Path
import tempfile,subprocess,sys,wave
import numpy as np
OUT=Path(__file__).resolve().parents[1]/'assets/audio'
OUT.mkdir(exist_ok=True)
def load(p):
    with wave.open(p,'rb') as f:
        assert f.getsampwidth()==2
        rate=f.getframerate()
        x=np.frombuffer(f.readframes(f.getnframes()),dtype='<i2').reshape(-1,f.getnchannels()).astype(np.float32)/32768
    return rate,x
def loop(x,rate,seconds):
    n=int(rate*seconds)
    assert len(x)>n*3
    a=np.linspace(0,1,n,dtype=np.float32)[:,None]
    # Raised cosine crossfade: exact original adjacent samples across the loop boundary.
    a=.5-.5*np.cos(np.pi*a)
    return np.concatenate([x[n:-n],x[-n:]*(1-a)+x[:n]*a],axis=0)
def db(v):return 20*np.log10(max(1e-9,v))
def encode(x,rate,name,quality):
    x=x-x.mean(axis=0,keepdims=True)
    pk=np.max(np.abs(x)); rms=np.sqrt(np.mean(x*x))
    gain=min(10**(-17/20)/max(rms,1e-8),.93/max(pk,1e-8))
    x*=gain
    with tempfile.TemporaryDirectory() as td:
        w=Path(td)/'source.wav'
        with wave.open(str(w),'wb') as f:
            f.setnchannels(x.shape[1]);f.setsampwidth(2);f.setframerate(rate)
            f.writeframes(np.int16(np.clip(x,-1,1)*32767).tobytes())
        target=OUT/name
        subprocess.run(['ffmpeg','-v','error','-y','-i',str(w),'-ar','44100','-c:a','libvorbis','-q:a',str(quality),str(target)],check=True)
    print(name,round(len(x)/rate,3),'sec',x.shape[1],'channels',round(db(np.max(np.abs(x))),1),'peak dBFS',round(db(np.sqrt(np.mean(x*x))),1),'RMS',target.stat().st_size,'bytes')
rate,bed=load(sys.argv[1])
encode(loop(bed,rate,1.4),rate,'temple_v14.ogg',4)
rate,water=load(sys.argv[2])
encode(loop(water.mean(axis=1,keepdims=True),rate,.85),rate,'cascade_v14.ogg',4)
rate,step=load(sys.argv[3])
step=step.mean(axis=1,keepdims=True)
# Find actual onset with short RMS windows, preserve a tiny attack lead.
win=max(1,int(rate*.012))
env=np.array([np.sqrt(np.mean(step[j:j+win]**2)) for j in range(0,len(step),win)])
active=np.where(env>max(.002,env.max()*.08))[0]
if active.size:
    start=max(0,(int(active[0])-2)*win)
    end=min(len(step),max(start+int(.32*rate),(int(active[-1])+8)*win))
    step=step[start:end]
fade=min(int(rate*.035),len(step)//4)
step[:fade]*=np.linspace(0,1,fade)[:,None]
step[-fade:]*=np.linspace(1,0,fade)[:,None]
encode(step,rate,'pas_pierre_v14.ogg',4)
