# Dzair Moto : musique du film d'entree, entierement calculee ici (bendir, karkabou, mandole pincee, nappe grave). python3 musique.py sortie.wav
import numpy as np, sys
from scipy.signal import butter, sosfilt, fftconvolve
SR = 44100; D = 34.0; N = int(SR*D); rg = np.random.default_rng(16); L = np.zeros(N); R = np.zeros(N); SL = np.zeros(N); SR_ = np.zeros(N)      # S : envoi vers la reverberation
def bp(x, a, b): return sosfilt(butter(2, [a, b], 'band', fs=SR, output='sos'), x)
def lp(x, a): return sosfilt(butter(2, a, 'low', fs=SR, output='sos'), x)
def pose(x, t, g=1., p=0., rev=.25):
    i = int(t*SR); n = min(len(x), N-i)
    if n <= 0: return
    a, b = np.cos((p+1)*np.pi/4)*1.25, np.sin((p+1)*np.pi/4)*1.25; L[i:i+n] += x[:n]*g*a; R[i:i+n] += x[:n]*g*b; SL[i:i+n] += x[:n]*g*rev*a; SR_[i:i+n] += x[:n]*g*rev*b
def T(d): return np.arange(int(SR*d))/SR
def dum(f=62, d=.55): t = T(d); ph = 2*np.pi*(f*t+ (f*.75)*.030*(1-np.exp(-t/.030))); return np.sin(ph)*np.exp(-t/.17)*1.0+bp(rg.normal(size=len(t)), 180, 1500)*np.exp(-t/.07)*.55+bp(rg.normal(size=len(t)), 900, 3800)*np.exp(-t/.12)*.10      # la peau, puis le timbre qui frise
def tak(d=.20): t = T(d); return bp(rg.normal(size=len(t)), 900, 4200)*np.exp(-t/.030)*.9+np.sin(2*np.pi*235*t)*np.exp(-t/.035)*.5
def kark(d=.12): t = T(d); return sum(np.sin(2*np.pi*f*t+rg.uniform(0, 6))*np.exp(-t/k) for f, k in ((1870, .022), (2960, .018), (4130, .015), (5870, .010)))*.28+rg.normal(size=len(t))*np.exp(-t/.004)*.25
def corde(f, d=1.8, br=.5, v=1.):      # mandole : deux cordes pincees legerement desaccordees
    o = np.zeros(int(SR*d))
    for df in (-.0016, .0019):
        p = SR/(f*(1+df)); n = int(p); b = lp(rg.uniform(-1, 1, n), 2600+3000*br); y = np.zeros(len(o)); y[:n] = b; fr = p-n
        for s in range(n, len(o), n-1 if n > 1 else 1):
            e = min(s+n-1, len(o)); k = np.arange(s, e); a1 = y[k-n]; a2 = y[np.maximum(k-n-1, 0)]; y[k] = .9965*((1-.5*fr)*.5*a1+(.5+.25*fr)*a2)*1.0
        o += y
    t = T(d); return bp(o, 90, 6500)*np.minimum(1, t/.002)*v
def boum(d=3.2): t = T(d); return np.tanh(1.6*np.sin(2*np.pi*(38*t+52*.06*(1-np.exp(-t/.06))))*np.exp(-t/.75))+lp(rg.normal(size=len(t)), 420)*np.exp(-t/.35)*.9+bp(rg.normal(size=len(t)), 2000, 9000)*np.exp(-t/.05)*.25
def souffle(d):
    t = T(d); u = t/d; x = rg.normal(size=len(t)); o = np.zeros(len(t))
    for i in range(12): f = 260*2**(i*.42); w = np.exp(-((u*12-i)/2.2)**2); o += bp(x, f*.8, f*1.3)*w
    return o*u**2.2
def nappe(fs, d, g): t = T(d); o = np.zeros(len(t)); [o.__iadd__(sum(((2*((f*(1+e)*t+rg.random()) % 1)-1) for e in (-.003, .0, .0032)))) for f in fs]; e = np.minimum(1, t/1.2)*np.minimum(1, (d-t)/1.4); return lp(lp(o, 520), 900)*e*g*.55/len(fs)
d0 = 146.83; H = dict(D=1, Eb=16/15, Fs=5/4, G=4/3, A=3/2, Bb=8/5, C=16/9, d=2, eb=32/15, fs=5/2, g=8/3)      # re hijaz
def motif(t0, notes, pas, g=.5, p=-.2):
    for k, (n, l) in enumerate(notes):
        if n: pose(corde(d0*H[n], 1.5, .5+.3*(k % 3 == 0)), t0, g*(1.0 if k % 3 == 0 else .78), p, .35)
        t0 += l*pas
b = 60/104.
def rythme(t0, t1, plein=True):
    t = t0; i = 0
    while t < t1-.02:
        q = i % 8; 
        if q in (0, 3): pose(dum(), t, 1.45 if q == 0 else 1.1, 0, .22)
        if q in (2, 4, 6): pose(tak(), t, .70 if q == 4 else .45, .22, .25)
        if plein and q != 7: pose(kark(), t, .36 if q % 2 == 0 else .22, .55 if i % 2 else -.55, .22)
        if plein and q in (5, 7): pose(tak(.1), t+b*.125, .20, -.3, .2)
        t += b*.5; i += 1
# deroule du film : 0,5 ville au couchant ; 4,7 moto ; 7,6 au ras de la rue ; 10,4 texte ; 18,4 nuit, voiture ; 21,2 au volant ; 23,4 elle s'eloigne ; 25,6 titre
pose(nappe([36.71, 73.42, 110.], 10.8, .55), 0., 1., 0, .2); pose(boum(), .5, .55, 0, .5); motif(1.3, [('D', 2), ('Eb', 1), ('Fs', 3), ('G', 1), ('Fs', 1), ('Eb', 2), ('D', 2)], b*.5, .55)
pose(souffle(1.4), 3.3, .35, 0, .4); pose(boum(), 4.7, .85, 0, .4); rythme(4.7, 10.35); motif(4.7+b, [('D', 1), ('D', 1), ('Eb', 1), ('Fs', 1), ('G', 1), ('A', 2), ('G', 1), ('Fs', 1), ('G', 1), ('Fs', 1), ('Eb', 1), ('D', 2), ('D', 1), ('Fs', 1), ('A', 1), ('Bb', 1), ('A', 2), ('G', 1)], b*.5, .5); pose(boum(1.6), 7.6, .5, 0, .3)
pose(souffle(1.), 9.4, .3, 0, .4); pose(boum(4.), 10.4, .8, 0, .7); pose(nappe([73.42, 110., 146.83, 183.5], 8.6, .50), 10.2, 1., 0, .5)
for k, (n, p) in enumerate((('d', -.3), ('A', .3), ('Fs', 0.))): pose(corde(d0*H[n], 2.6, .4), 10.75+2.6*k, .60, p, .8); pose(corde(d0*H['D']*.5, 2.6, .3), 10.75+2.6*k, .55, 0, .5); pose(dum(54, .9), 10.75+2.6*k, .5, 0, .6)
pose(souffle(1.5), 16.9, .5, 0, .4); pose(boum(), 18.4, 1., 0, .4); rythme(18.4, 25.0); pose(nappe([36.71, 73.42], 7.2, .7), 18.4, 1., 0, .2); motif(18.4+b*.5, [('d', 1), ('C', 1), ('Bb', 1), ('A', 2), ('G', 1), ('A', 1), ('Bb', 1), ('A', 1), ('G', 1), ('Fs', 2), ('G', 1), ('A', 1), ('Fs', 1), ('Eb', 1), ('D', 2), ('Fs', 1), ('G', 1), ('A', 1)], b*.5, .5)
for k in range(8): pose(dum(70-k, .4), 24.4+.15*k, .30+.07*k, 0, .2)
pose(souffle(2.2), 23.4, .8, 0, .4); pose(boum(5.), 25.6, 1.25, 0, .8); pose(nappe([73.42, 110., 146.83, 183.5, 220.], 7.6, .62), 25.5, 1., 0, .6)
for k, n in enumerate(('D', 'Fs', 'A', 'd', 'fs')): pose(corde(d0*H[n], 3.5, .7), 25.66+.07*k, .5, -.4+.2*k, .9)
for k in range(26): pose(np.sin(2*np.pi*rg.choice([2349, 2937, 3520, 4699])*T(.9))*np.exp(-T(.9)/.22), 25.9+rg.uniform(0, 2.6), .022, rg.uniform(-.8, .8), 1.)      # eclats de l'or
t = T(2.6); ir = lambda: lp(rg.normal(size=len(t)), 5200)*np.exp(-t/.62)*np.minimum(1, t/.012); L += fftconvolve(SL, ir())[:N]*.055; R += fftconvolve(SR_, ir())[:N]*.055
x = np.stack([L, R], 1); x /= np.abs(x).max()*.52; x = np.tanh(x)*.92; f = np.minimum(1, (D-np.arange(N)/SR)/2.2)[:, None]; x *= f
from scipy.io import wavfile; wavfile.write(sys.argv[1], SR, (x*32000).astype(np.int16)); print('crete', np.abs(x).max().round(2), 'RMS', [round(float(np.sqrt((x[int(a*SR):int(z*SR)]**2).mean())), 3) for a, z in ((0, 4.7), (4.7, 10.4), (10.4, 18.4), (18.4, 25.6), (25.6, 33))])
