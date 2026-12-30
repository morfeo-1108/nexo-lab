"""Banda del intro (102 s): bajo en re, pulso a 47 por minuto, campana lejana, golpes del apagón y siseo de portadora. Todo sintetizado."""
import numpy as np, soundfile as sf, subprocess, json
from scipy.signal import butter, sosfilt, fftconvolve
SR=44100; D=102; n=SR*D; t=np.arange(n)/SR; rg=np.random.default_rng(1147); mix=np.zeros((2,n))
flt=lambda x,f,k="lowpass",o=2: sosfilt(butter(o,f,k,fs=SR,output="sos"),x)
def env(a,b,fi,fo): return np.clip((t-a)/fi,0,1)*np.clip((b-t)/fo,0,1)
def add(x,at,g=1,pan=0.):
    i=int(at*SR); m=min(len(x),n-i); mix[0,i:i+m]+=x[:m]*g*np.cos((pan+1)*np.pi/4)*1.2; mix[1,i:i+m]+=x[:m]*g*np.sin((pan+1)*np.pi/4)*1.2
def drone(f,a,b,g,fi=5,fo=5,cut=420):
    for c in (0,1):
        x=sum(np.sin(2*np.pi*f*h*(1+d)*t+rg.uniform(0,6))/h**1.5 for h in (1,2,3,4,5,7) for d in (-.0021,.0,.0026)); mix[c]+=flt(x,cut)*env(a,b,fi,fo)*g*(.8+.2*np.sin(2*np.pi*.07*t+c*1.3))
def strings(f,a,b,g,fi=6,fo=4):
    for c in (0,1):
        x=np.zeros(n)
        for d in rg.uniform(-.004,.004,5): ph=2*np.pi*np.cumsum(f*(1+d+.0016*np.sin(2*np.pi*rg.uniform(4.2,5.4)*t)))/SR; x+=((ph/np.pi)%2-1)
        mix[c]+=flt(flt(x,1500),180,"highpass")*env(a,b,fi,fo)*g
def hit(f=43,l=3.2): u=np.arange(int(l*SR))/SR; return np.sin(2*np.pi*(f*u+26*(1-np.exp(-u*16))/16))*np.exp(-u*1.7)+.25*flt(rg.normal(size=len(u)),190)*np.exp(-u*7)
def bell(f,l=6): u=np.arange(int(l*SR))/SR; return sum(a*np.sin(2*np.pi*f*r*u)*np.exp(-u*k) for r,a,k in ((1,.7,.6),(2.01,.35,1.1),(2.76,.22,1.8),(5.4,.09,3.5)))
def rise(l): u=np.arange(int(l*SR))/SR; x=flt(rg.normal(size=len(u)),[500,3800],"bandpass"); return x*(u/l)**3+.35*np.sin(2*np.pi*(70*u+90*u**3/l**2/3))*(u/l)**2
drone(36.7,0,101,.075,5,5,620); drone(73.4,.5,26,.035,4,4,900); drone(55,18,52,.045,5,5,700); drone(38.9,52,72,.055,2,2,700); drone(36.7,71,100,.05,2,4,900)
strings(293.7,6,20,.008); strings(146.8,2,18,.007); strings(220,19,33,.011,5,.4); strings(233.1,26,33,.009,4,.4); strings(293.7,38,54,.008); strings(311.1,60,71.4,.0055,6,.25); strings(293.7,72,91.4,.006,8,.3); strings(440,80,91.4,.004,7,.3); strings(146.8,91.6,101,.010,.4,6); strings(220,91.6,101,.008,.4,6); strings(349.2,91.6,101,.005,.4,6)
b=60/47
for i,a in enumerate(np.arange(38.6,91,b)):
    add(hit(49,.7),a,.17+.12*min(1,(a-38)/45)); add(hit(49,.5),a+.21,.09)
for a,f,p in ((3.2,587.3,-.5),(14.2,440,.4),(18.2,587.3,-.3),(38,466.2,.5),(47.7,440,-.4),(53.6,311.1,.4),(71.6,587.3,-.3),(82,440,.3),(86.4,554.4,-.2)): add(bell(f),a,.07,p)
for a in (26,27.6,29.2,30.8): add(hit(38,3.4),a,.62); add(bell(73.4,3),a,.12)
add(rise(4.2),21.8,.10); add(rise(3.4),61.5,.10); add(rise(5.2),86.3,.17); add(hit(36,6),91.5,.95); add(bell(293.7,8),91.5,.16); add(hit(41,2.4),64.9,.4)
u=np.arange(int(1.6*SR))/SR; h=[]
for c in (0,1): k=rg.normal(size=int(2.6*SR))*np.exp(-np.arange(int(2.6*SR))/SR*2.4); k=flt(k,3200); h.append(k/np.sqrt((k**2).sum()))
wet=np.array([fftconvolve(mix[c],h[c])[:n] for c in (0,1)]); mix=mix+.42*wet
mix[:]*=np.where((t>31.9)&(t<33.0),.25,1.0) if False else 1; hush=1-.72*env(31.2,33.4,.5,.8); mix*=hush
V=json.load(open("/home/claude/nexolab/data/voz.json")); T=json.load(open("tiempos.json")); duck=np.ones(n)
for i,a in T.items(): d=V[i]["dur"]; duck=np.minimum(duck,1-.42*env(a-.3,a+d+.35,.35,.5))
mix*=duck; mix*=.80/np.abs(mix).max(); mix=np.tanh(mix*1.25)/np.tanh(1.25); mix*=env(0,D,.6,3.5); sf.write("/tmp/m.wav",mix.T,SR); subprocess.run(["ffmpeg","-y","-loglevel","error","-i","/tmp/m.wav","-c:a","libvorbis","-q:a","5","/home/claude/nexolab/audio/intro_score.ogg"],check=True)
v=np.zeros((2,n))
for i,a in T.items(): x,_=sf.read("/home/claude/nexolab/audio/voz/%s.ogg"%i); k=int(a*SR); v[:,k:k+len(x)]+=x
o=mix*.72+v*.95; o/=max(1,np.abs(o).max()/.97); sf.write("/tmp/o.wav",o.T,SR); subprocess.run(["ffmpeg","-y","-loglevel","error","-i","/tmp/o.wav","-b:a","192k","/home/claude/voz/NEXO_intro_voces_y_musica.mp3"],check=True)
r=lambda x,a,b: 20*np.log10(np.sqrt((x[:,int(a*SR):int(b*SR)]**2).mean())+1e-9)
for i,a in T.items(): print(i,a,"voz %.0f dB, música %.0f dB"%(r(v*.95,a,a+V[i]["dur"]),r(mix*.72,a,a+V[i]["dur"])))
