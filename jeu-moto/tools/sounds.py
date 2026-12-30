import numpy as np, wave, os
from scipy import signal
O=os.path.dirname(os.path.abspath(__file__))+'/../sounds/'; R=32000; rng=np.random.default_rng(3)
def sv(n,x):
    x=np.asarray(x); x=x/np.abs(x).max()*.85; w=wave.open(O+n+'.wav','wb'); w.setparams((1,2,R,0,'NONE','')); w.writeframes((x*32767).astype('<i2').tobytes()); w.close()
def loopnoise(n,lo,hi):
    f=np.fft.rfftfreq(n,1/R); S=np.exp(2j*np.pi*rng.random(len(f)))*((f>lo)&(f<hi)); return np.fft.irfft(S,n)
n=R*2; t=np.arange(n)/R
# bicylindre : impulsions d'echappement a 50 Hz, legerement irregulieres
f0=50; x=np.zeros(n); per=R/f0
for i in range(int(n/per)):
    p=int(i*per+(per*.12 if i%2 else 0)); L=int(.02*R); tt=np.arange(L)/R; am=(1 if i%2 else .78)*(1+.06*rng.standard_normal())
    e=np.exp(-tt*190)*(np.sin(2*np.pi*118*tt)+.55*np.sin(2*np.pi*260*tt)+.25*np.sin(2*np.pi*610*tt)); x[(p+np.arange(L))%n]+=e*am
nz=loopnoise(n,300,3500); nz/=np.abs(nz).max(); env=np.abs(x)/np.abs(x).max()
sv('engine',np.tanh(1.8*x/np.abs(x).max())+.22*nz*env+.05*nz)
w=loopnoise(R*3,120,1400); sv('wind',w)
s=loopnoise(R*6,60,2600); q=.55+.45*np.sin(2*np.pi*np.arange(R*6)/R/6*1-1)**2; sv('sea',s*q)
sv('rain',loopnoise(R*3,900,12000)+.5*loopnoise(R*3,200,900))
c=loopnoise(R*6,40,420); sv('city',c)
t=np.arange(int(.55*R))/R; sv('horn',np.sign(np.sin(2*np.pi*415*t))*.4+np.sin(2*np.pi*520*t)*.6*np.minimum(1,(t[-1]-t)*25))
t=np.arange(int(.45*R))/R; sv('coin',np.exp(-t*9)*(np.sin(2*np.pi*988*t)*(t<.08)+np.sin(2*np.pi*1319*t)*(t>=.08)))
t=np.arange(int(1.0*R))/R; b=rng.standard_normal(len(t)); m=sum(np.sin(2*np.pi*f*t+f)*np.exp(-t*k) for f,k in((310,9),(733,13),(1210,16),(2140,20))); sv('crash',b*np.exp(-t*11)+.6*m+1.4*np.sin(2*np.pi*70*t)*np.exp(-t*14))
t=np.arange(R)/R; z=loopnoise(R,700,2600); sv('skid',z+.4*np.sin(2*np.pi*1020*t+3*np.sin(2*np.pi*7*t)))
def seq(ns,d=.13):
    o=np.zeros(int((len(ns)*d+.5)*R))
    for i,f in enumerate(ns):
        t=np.arange(int(.5*R))/R; a=int(i*d*R); o[a:a+len(t)]+=np.exp(-t*6)*(np.sin(2*np.pi*f*t)+.3*np.sin(4*np.pi*f*t))
    return o
sv('win',seq([523,659,784,1047])); sv('fail',seq([392,330,262],.2)); sv('pick',seq([659,880]))
# --- sirenes (boucles) et sifflet ---
def tone(fr,h=(1,.0,.35,.0,.18)):
    ph=2*np.pi*np.cumsum(fr)/R; ph*=np.round(ph[-1]/(2*np.pi))*2*np.pi/ph[-1]; return sum(a*np.sin((i+1)*ph) for i,a in enumerate(h))
def echo(x): return x+.35*np.roll(x,int(.085*R))+.2*np.roll(x,int(.19*R))
n=int(R*4.0); t=np.arange(n)/n; k=np.where(t<.45,t/.45,1-(t-.45)/.55); sv('sirene_police',echo(tone(620+900*k**.8)))      # montee et descente
n=int(R*1.2); t=np.arange(n)/n; f=np.where(t<.5,435.,580.); f=np.convolve(np.r_[f[-400:],f,f[:400]],np.ones(301)/301,'same')[400:-400]; sv('sirene_ambulance',echo(tone(f,(1,.45,.3,.2,.1))))      # deux tons
n=int(R*.9); t=np.arange(n)/n; sv('sirene_bri',echo(tone(700+800*(1-t)**1.4)))      # rapide
t=np.arange(int(.7*R))/R; sv('sifflet',(np.sin(2*np.pi*(2350+60*np.sin(2*np.pi*38*t))*t)+.3*rng.standard_normal(len(t)))*np.minimum(1,np.minimum(t*40,(t[-1]-t)*20)))
# pneu qui perd l'adherence, choc leger contre une carrosserie, klaxon de voiture
t=np.arange(int(.35*R))/R; sv('choc',rng.standard_normal(len(t))*np.exp(-t*30)*.6+np.sin(2*np.pi*150*t)*np.exp(-t*18)+.4*np.sin(2*np.pi*420*t)*np.exp(-t*25))
t=np.arange(int(.5*R))/R; sv('klaxon2',(np.sign(np.sin(2*np.pi*350*t))*.35+np.sin(2*np.pi*440*t)*.6)*np.minimum(1,np.minimum(t*80,(t[-1]-t)*25)))
# moteur : pleine charge (plus grave et rauque), lu en fondu avec le regime
n=R*2; x=np.zeros(n); f0=50; per=R/f0
for i in range(int(n/per)):
    p=int(i*per+(per*.18 if i%2 else 0)); L=int(.03*R); tt=np.arange(L)/R; am=(1 if i%2 else .7)*(1+.09*rng.standard_normal())
    e=np.exp(-tt*120)*(np.sin(2*np.pi*92*tt)+.7*np.sin(2*np.pi*205*tt)+.45*np.sin(2*np.pi*480*tt)+.25*np.sin(2*np.pi*1150*tt)); x[(p+np.arange(L))%n]+=e*am
nz=loopnoise(n,500,5200); nz/=np.abs(nz).max(); env=np.abs(x)/np.abs(x).max(); sv('moteur_charge',np.tanh(2.6*x/np.abs(x).max())+.35*nz*env+.07*nz)
