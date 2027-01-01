# sons de moto : combustion simulee (ordre d'allumage reel, echappement resonant, admission, distribution), klaxons, freins, papier
import numpy as np, wave, os
O=os.path.dirname(os.path.abspath(__file__))+'/../sounds/'; R=44100; rng=np.random.default_rng(11)
def sv(n,x,cr=.82):
    x=np.asarray(x,float); x=x-x.mean(); x=x/np.abs(x).max()*cr; w=wave.open(O+n+'.wav','wb'); w.setparams((1,2,R,0,'NONE','')); w.writeframes((x*32767).astype('<i2').tobytes()); w.close()
def filtre(x,g):      # filtre circulaire : la boucle reste sans raccord. g(f) : gain
    f=np.fft.rfftfreq(len(x),1/R); return np.fft.irfft(np.fft.rfft(x)*g(f),len(x))
def cloche(f,f0,q): return 1/np.sqrt(1+(q*(f/f0-f0/np.maximum(f,1)))**2)
def bruit(n,g): return filtre(rng.standard_normal(n),g)
def tuyau(x,L,r,amort):      # onde qui va et vient dans l'echappement : resonances de longueur L (m)
    d=2*L/500.0; f=np.fft.rfftfreq(len(x),1/R); H=1/(1+r*np.exp(-2j*np.pi*f*d)*np.exp(-f/amort)); return np.fft.irfft(np.fft.rfft(x)*H,len(x))
# angles d'allumage sur 720 degres, longueur d'echappement, reflexion, coupure du silencieux, caisse (Hz), regimes enregistres
M={
 'cuxi': dict(h=1.35,a=[0],L=.62,r=.62,c=2300,k=(210,1.1),mec=.10,sif=.0,rg=(1700,4200,7600)),
 'r15' : dict(h=1.55,a=[0],L=.85,r=.70,c=3000,k=(165,1.0),mec=.12,sif=.0,rg=(1600,5200,9600)),
 'r3'  : dict(h=1.75,a=[0,180],L=.80,r=.66,c=3600,k=(180,1.0),mec=.11,sif=.0,rg=(1400,5600,10800)),
 'tmax': dict(h=1.65,a=[0,360],L=.95,r=.68,c=2500,k=(120,1.0),mec=.07,sif=.0,rg=(1300,3900,7200)),
 's1000':dict(h=1.7,a=[0,180,360,540],L=.70,r=.60,c=5200,k=(240,.9),mec=.09,sif=.05,rg=(1300,6200,12200)),
 'vmax': dict(h=1.45,a=[0,110,360,470],L=1.05,r=.74,c=2700,k=(95,.9),mec=.06,sif=.02,rg=(1050,4000,8200)),
 # voitures : echappement long, silencieux ferme, caisse grave
 'a4'  : dict(h=1.05,a=[0,180,360,540],L=2.30,r=.50,c=1500,k=(88,1.1),mec=.07,sif=.0,rg=(850,3000,6000)),
 'a3'  : dict(h=1.10,a=[0,240,480],L=2.20,r=.48,c=1450,k=(96,1.0),mec=.05,sif=.02,rg=(900,3000,5800)),
 'a4t' : dict(h=1.15,a=[0,180,360,540],L=2.10,r=.60,c=2100,k=(78,1.0),mec=.04,sif=.07,rg=(850,3400,6800)),
 'v6'  : dict(h=1.15,a=[0,120,240,360,480,600],L=1.90,r=.64,c=2500,k=(72,.9),mec=.04,sif=.06,rg=(800,3400,7000))}
def moteur(m,rpm,charge):
    cyc=120.0/rpm; nc=max(8,int(round(1.55/cyc))); n=int(round(nc*cyc*R)); per=n/nc; x=np.zeros(n); y=np.zeros(n); tt=np.arange(int(R*.030))/R
    haut=rpm/m['rg'][2]
    for i in range(nc):
        for j,an in enumerate(m['a']):
            p=(i+an/720.0)*per+rng.normal(0,.0035)*per*(1.6-haut); am=(1+rng.normal(0,.10 if rpm<2200 else .045))*(1-.10*(j%2))
            du=.0017*(1.25-.5*haut); e=(tt/du)*np.exp(1-tt/du)-.42*(tt/(du*2.4))*np.exp(1-tt/(du*2.4)); k=(int(p)+np.arange(len(tt)))%n; x[k]+=e*am      # bouffee d'echappement
            y[k]+=np.exp(-tt*(420+500*haut))*am
    g=.55+.75*charge; echap=tuyau(np.tanh(1.4*g*x),m['L'],m['r']*.62,1500+1500*charge)
    fc=m['c']*(.55+.75*charge)*(.6+.6*haut); f0,q=m['k']
    echap=filtre(echap,lambda f:(1/np.sqrt(1+(f/fc)**4))*(1+.55*cloche(f,f0,q)+.5*cloche(f,f0*3.1,2.2))*(np.clip(f,40,2600)/300)**m['h']*(f>30))
    echap/=np.abs(echap).max()
    adm=bruit(n,lambda f:cloche(f,900+900*haut,.9)*(f<7000)); adm*=(.35+y/np.abs(y).max()); adm/=np.abs(adm).max()      # souffle module par les bouffees
    ticks=np.zeros(n); q=4*len(m['a'])
    for i in range(nc*q): p=int((i+rng.normal(0,.03))*per/q); l=int(R*.004); t2=np.arange(l)/R; ticks[(p+np.arange(l))%n]+=np.exp(-t2*1500)*np.sin(2*np.pi*(3100+500*(i%3))*t2)*rng.uniform(.5,1)
    ticks/=np.abs(ticks).max()+1e-9
    o=echap+adm*(.10+.26*charge)*(.5+.6*haut)+ticks*m['mec']*(1.2-.7*charge)
    if m['sif']>0: t=np.arange(n)/R; fs=round(rpm/60*17*n/R)*R/n; o+=m['sif']*haut*np.sin(2*np.pi*fs*t)
    rm=np.sqrt(np.mean(o**2)); return np.tanh(o/(2.4*rm))      # cretes adoucies : meme niveau pour tous les regimes
import sys
for k,m in M.items():
    if len(sys.argv)>1 and k not in sys.argv[1:]: continue      # python3 moteurs.py a4 v6 : seulement ces voix
    for i,r in enumerate(m['rg']):
        for c in (0,1): sv('mot_%s_%d%s'%(k,i,'c' if c else 'r'),moteur(m,r,c),.80)
if len(sys.argv)>1: sys.exit()
# klaxon : membrane vibrante riche en harmoniques, pavillon resonant ; boucle courte sans raccord
def cornet(fs,cl,d=1.0,sale=.0):
    n=int(R*d); t=np.arange(n)/R; o=np.zeros(n)
    for f,a in fs:
        f=round(f*d)/d; ph=2*np.pi*f*t; s=np.sin(ph)+.18*np.sin(2*ph+.4); s=np.tanh(3.2*s+.55); o+=a*s
    o=filtre(o,lambda f:(1.6*cloche(f,cl,1.5)+.8*cloche(f,cl*1.9,2.4)+.30*cloche(f,480,1.0))*(f>180)*(1/np.sqrt(1+(f/6500)**4)))
    if sale: o=o*(1+sale*filtre(rng.standard_normal(n),lambda f:(f<40)*1.0)*3)
    return o
sv('horn',cornet([(428,1.0)],2350,1.0,.02),.62)                       # avertisseur de deux-roues, simple
sv('horn2',cornet([(405,1.0),(502,.85)],2050,1.0,.015),.62)           # deux tons, grosses motos
def coup(x,a=.012,r=.05): n=len(x); t=np.arange(n)/R; return x*np.minimum(1,t/a)*np.minimum(1,(t[-1]-t)/r)
for i,(f,cl) in enumerate([([(350,1),(438,.9)],1700),([(400,1),(500,.8)],2000),([(310,1),(390,.9)],1500)]): sv('klaxon%d'%(i+2),coup(cornet(f,cl,[.42,.30,.75][i],.02)),.72)
# freins : frottement des plaquettes, doux, sans sifflement ; pneu qui glisse : bruit de gomme, pas de sirene
n=int(R*1.8); sv('frein',bruit(n,lambda f:(cloche(f,620,.7)+.35*cloche(f,2300,1.1))*(f>120)*(f<5200))*(1+.16*np.sin(2*np.pi*9*np.arange(n)/n*1.0*1)),.55)
z=bruit(n,lambda f:(cloche(f,840,2.4)+.55*cloche(f,1480,3.0)+.25*cloche(f,430,1.2))*(f>150)*(f<4200)); e=1+.28*filtre(rng.standard_normal(n),lambda f:(f<22)*1.0)/.03*.03; sv('skid',np.tanh(1.3*z/np.abs(z).max()*2)*e,.60)
# papier que l'on sort et que l'on deplie
n=int(R*.42); t=np.arange(n)/R; p=np.zeros(n)
for i in range(46): a=int(rng.uniform(0,.36)*R); l=int(R*rng.uniform(.003,.012)); l=min(l,n-a); p[a:a+l]+=rng.standard_normal(l)*np.exp(-np.arange(l)/(l*.35))*rng.uniform(.2,1)
sv('papier',filtre(p,lambda f:(f>900)*(1/np.sqrt(1+(f/6500)**4))),.45)
