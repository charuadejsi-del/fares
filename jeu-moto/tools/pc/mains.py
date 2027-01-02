# Dzair Moto : mains et avant-bras vus de la place du conducteur (python3 mains.py [apercu.png])
# Surface implicite (os, tendons, plis, ongles) -> maillage lisse. Repere, en mm : r vers l'exterieur du volant, t le long de la jante vers le haut, n vers le conducteur ; origine au centre du boudin.
import numpy as np, struct, sys
from skimage import measure
PC = '/home/claude/pc/'; A = 15.5      # rayon du boudin
def v(*a): return np.array(a, float)
def smin(a, b, k): h = np.clip(.5+.5*(b-a)/k, 0, 1); return b*(1-h)+a*h-k*h*(1-h)
def cone(P, a, b, ra, rb):      # cone arrondi
    ab = b-a; h = np.clip(((P-a)@ab)/(ab@ab), 0, 1); return np.linalg.norm(P-a-h[..., None]*ab, axis=-1)-(ra+(rb-ra)*h), h
def ell(P, c, R, ax=None):      # ellipsoide oriente
    q = P-c; q = q@ax.T if ax is not None else q; k0 = np.linalg.norm(q/R, axis=-1); k1 = np.linalg.norm(q/(R*R), axis=-1)+1e-9; return k0*(k0-1)/k1
def pol(R, th, t): return v(R*np.cos(np.radians(th)), t, -R*np.sin(np.radians(th)))
def doigt(t0, t1, L, ra, th0, R0, ser):      # os enroules autour du boudin ; renvoie les 4 articulations
    R = [R0, A+ra[1]+1.0, A+ra[2]+.6, A+ra[3]+.4]; th = th0; p = [pol(R[0], th, t0)]; R = [x+(1-ser)*y for x, y in zip(R, (0, 16, 30, 44))]
    for k in range(3):
        a, b = R[k], R[k+1]; dt = (t1-t0)/3; L2 = max(1., L[k]**2-dt*dt); c = np.clip((a*a+b*b-L2)/(2*a*b), -1, 1); th += np.degrees(np.arccos(c)); p.append(pol(b, th, t0+dt*(k+1)))
    return p
def squelette(ser=1.0):
    D = []
    #        t depart, t fin, longueurs, rayons (base, ipp, ipd, bout), angle, rayon mcp
    for q in ((31, 29, (45, 26, 20), (10.2, 8.9, 7.9, 6.9), 12, 33.0), (10, 9, (49, 30, 21), (10.4, 9.1, 8.1, 7.1), 9, 34.0), (-11.5, -11, (45, 28, 21), (9.9, 8.6, 7.7, 6.8), 10, 33.0), (-31, -29, (36, 21, 19), (8.8, 7.5, 6.8, 6.0), 14, 31.0)):
        D.append((doigt(q[0], q[1], q[2], q[3], q[4], q[5]+(1-ser)*4, ser), q[3]))
    o = (1-ser); pou = [v(23, -2, 56), v(15, 27, 36+o*8), v(3, 57, 27.5+o*16), v(-5, 82, 23.5+o*24)]; return D, pou, (13.5, 11.0, 9.6, 8.0)
POI = v(33, -24, 98); BRAS = v(8, -30, 42); BRAS = BRAS/np.linalg.norm(BRAS)
def champ(P, ser=1.0, detail=True):
    D, pou, rp = squelette(ser); N = []; car = [v(30, 9, 78), v(33, -3, 80), v(33, -14, 82), v(31, -27, 80)]
    # paume : metacarpiens, talon de la main, poignet
    d = None
    for (p, ra), c in zip(D, car):
        m = (p[0]+c)/2+v(3.5, 0, 0); a, _ = cone(P, p[0], m, ra[0]+2.2, 11.5); b, _ = cone(P, m, c, 11.5, 12.5); x = np.minimum(a, b); d = x if d is None else smin(d, x, 7.0)
    for c, R in ((v(23, -27, 52), v(11, 13, 27)), (v(24, 2, 40), v(9, 26, 24))): d = smin(d, ell(P, c, R), 9.0)
    w, _ = cone(P, v(31, -9, 82), POI, 20.5, 20.0); w2, _ = cone(P, POI, POI+BRAS*75, 20.0, 24.0)
    ax = np.stack([np.array([1., 0, 0]), np.array([0, 1., 0]), np.array([0, 0, 1.])]); d = smin(d, w, 11.0); d = smin(d, w2, 9.0)
    # tendons et tete des metacarpiens, sur le dos
    for (p, ra), c in zip(D, car):
        t, _ = cone(P, p[0]+v(ra[0]*.52, 0, -1.5), c+v(8, 0, 6), 5.6, 3.6); d = smin(d, t, 6.0); d = smin(d, np.linalg.norm(P-p[0]-v(ra[0]*.35, 0, -2), axis=-1)-ra[0]*.98, 5.0)
    # pouce : eminence, deux phalanges
    a, _ = cone(P, pou[0], pou[1], 15.5, 12.2); em = ell(P, v(18, 6, 46), v(13, 21, 19)); th = smin(a, em, 9.0); b, _ = cone(P, pou[1], pou[2], rp[1]+.4, rp[2]); c, hc = cone(P, pou[2], pou[3], rp[2]+.5, rp[3]+.6); q = smin(smin(th, b, 5.0), c, 2.6); web, _ = cone(P, v(21, 21, 33), v(28, 30, 8), 7.0, 7.0); d = smin(d, web, 11.0); d = smin(d, q, 8.0)
    ong = np.full(P.shape[:-1], 9.); pli = np.zeros(P.shape[:-1])
    def phal(p, q2, r, dos, base):      # ongle : ellipse sur le dos de la derniere phalange ; renvoie une distance de contour (<0 dedans)
        ax_ = (q2-p)/np.linalg.norm(q2-p); dos = dos-ax_*(dos@ax_); dos /= np.linalg.norm(dos); s = np.cross(ax_, dos); z = P-q2; x = z@ax_; y = z@s; n_ = z@dos; L_ = r*1.18; e = np.maximum(np.abs(y)/(r*.80), np.abs(x+r*.12)/(L_*.78)); rr = ((np.abs(y)/(r*.80))**3.2+(np.abs(x+r*.12)/(L_*.78))**3.2)**(1/3.2); return np.where(n_ > r*.25, rr-1, 9.), n_
    for p, ra in D:
        f = None
        for k in range(3): a, h = cone(P, p[k], p[k+1], ra[k]+(.3 if k else .8), ra[k+1]); f = a if f is None else smin(f, a, 2.2)
        for k in (1, 2): f = smin(f, np.linalg.norm(P-p[k], axis=-1)-ra[k]*1.06, 2.5)
        dos = (p[3]+p[2])/2; dos = v(dos[0], 0, dos[2]); o_, _ = phal(p[2], p[3], ra[3], dos, None); ong = np.minimum(ong, o_)
        if detail:
            for k in (1, 2):      # plis au dessus des articulations
                e = (p[k+1]-p[k-1]); e /= np.linalg.norm(e); z = P-p[k]; x = z@e; hors = np.clip((z[..., 0]*p[k][0]+z[..., 2]*p[k][2])/(np.hypot(p[k][0], p[k][2])*ra[k]), 0, 1); pli += .42*hors*np.exp(-(x/5.5)**2)*(.5+.5*np.cos(x*2*np.pi/3.1))*np.exp(-np.maximum(0, np.linalg.norm(z, axis=-1)-ra[k]*1.5)**2/9)
        d = smin(d, f, 4.5) if False else np.minimum(d, smin(d, f, 6.0)*1.0) if p is D[0][0] else smin(d, f, 4.0)
    dp = v(-.10, .05, 1.); o_, _ = phal(pou[2], pou[3], rp[3]+.8, dp, None); ong = np.minimum(ong, o_)
    if detail:
        for k, am in ((2, .55), (1, .30)):
            e = (pou[k+1]-pou[k-1]); e /= np.linalg.norm(e); z = P-pou[k]; x = z@e; hors = np.clip((z@dp)/rp[k], 0, 1); pli += am*hors*np.exp(-(x/6.5)**2)*(.5+.5*np.cos(x*2*np.pi/3.4))*np.exp(-np.maximum(0, np.linalg.norm(z, axis=-1)-rp[k]*1.5)**2/9)
        pli += .55*np.exp(-(ong/.09)**2)      # sillon autour de l'ongle
        pli -= .25*(ong < -.06)
    bou = np.hypot(P[..., 0], P[..., 2])-A      # la chair s'ecrase sur le boudin
    return np.maximum(d+pli, -(bou-.3)), ong
def maille(ser=1.0, pas=1.0):
    lo = v(-88 if ser < .9 else -38, -62, -78 if ser < .9 else -48); hi = v(66, 104, 168); n = ((hi-lo)/pas).astype(int)+1; g = [np.linspace(lo[k], lo[k]+pas*(n[k]-1), n[k]) for k in range(3)]; F = np.empty(n, np.float32)
    for i in range(0, n[0], 8):
        X = np.stack(np.meshgrid(g[0][i:i+8], g[1], g[2], indexing='ij'), -1); F[i:i+8] = champ(X, ser)[0]
    V, I, _, _ = measure.marching_cubes(F, 0.0, spacing=(pas,)*3); V = V+lo; return V, I
def habille(V, I, ser):      # normale, couleur de peau, occlusion ; ongles dans UV.x
    e = .6; G = np.stack([champ(V+np.eye(3)[k]*e, ser)[0]-champ(V-np.eye(3)[k]*e, ser)[0] for k in range(3)], -1); N = G/np.maximum(1e-9, np.linalg.norm(G, axis=1))[:, None]; _, ong = champ(V, ser)
    oc = np.zeros(len(V))
    for d_, w in ((4, .5), (9, .3), (18, .2)): q = champ(V+N*d_, ser, False)[0]; b = np.minimum(q, np.hypot(V[:, 0]+N[:, 0]*d_, V[:, 2]+N[:, 2]*d_)-A+.5); oc += w*np.clip(b/d_, 0, 1)
    ao = np.clip(.18+.82*oc, 0, 1); D, pou, rp = squelette(ser); r = np.zeros(len(V))
    for p, ra in D:
        for k, a in ((0, .55), (1, .75), (2, .55), (3, .85)): r = np.maximum(r, a*np.exp(-(np.linalg.norm(V-p[k], axis=1)/(ra[k]*1.5))**4))
    for k, a in ((2, .7), (3, .85)): r = np.maximum(r, a*np.exp(-(np.linalg.norm(V-pou[k], axis=1)/(rp[k]*1.5))**4))
    rg = np.random.default_rng(3); ph = rg.uniform(0, 6.28, (7, 3)); fr = rg.uniform(.02, .11, (7, 3)); ta = sum(np.sin(V@f_+p_[0])*np.cos(V[:, 1]*f_[1]*1.7+p_[1]) for f_, p_ in zip(fr, ph))/7
    base = np.array([.50, .285, .190]); rouge = np.array([.60, .255, .175]); pale = np.array([.56, .345, .240]); c = base+(rouge-base)*r[:, None]+(pale-base)*np.clip(.5-.5*N[:, 0:1]*-1, 0, 1)*.0+.035*ta[:, None]*np.array([1., .8, .6])
    m = np.clip((-ong)/.10, 0, 1)[:, None]; lun = np.clip(1-np.abs(ong+.95)/.10, 0, 1)[:, None]*0; c = c*(1-m)+np.array([.62, .37, .295])*m; c *= (1-.16*np.exp(-(ong/.07)**2))[:, None]      # ongles, et l'ombre de leur contour
    return N, np.clip(c, 0, 1), ao, m[:, 0]
def reduit(V, I, n):
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True); me = bpy.data.meshes.new('m'); me.from_pydata(V.tolist(), [], I.tolist()); ob = bpy.data.objects.new('m', me); bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob; ob.select_set(True)
    md = ob.modifiers.new('d', 'DECIMATE'); md.ratio = n/len(I); dg = bpy.context.evaluated_depsgraph_get(); e = ob.evaluated_get(dg).to_mesh(); e.calc_loop_triangles(); W = np.array([tuple(x.co) for x in e.vertices]); J = np.array([tuple(t.vertices) for t in e.loop_triangles]); return W, J
def manche(L=300, n=150, m=72):      # poignet de tricot puis cuir fronce ; axe +x depuis le poignet vers le coude, en mm
    V, N, C, U = [], [], [], []; rg = np.random.default_rng(5); W = [(rg.uniform(.05, .13), rg.uniform(0, 6.28), rg.integers(1, 4), rg.uniform(0, 6.28), rg.uniform(.6, 1.6)) for _ in range(14)]
    def prof(x, a):
        cote = (np.cos(a*46) > 0)*1.0; cot = np.clip((62-x)/4, 0, 1); r0 = 30.5+x*.045+1.3*cote*np.clip(x/3, 0, 1); r0 -= 3.5*np.exp(-(x/2.2)**2)      # levre du poignet
        r1 = 36.5+(x-62)*.062+4.0*np.exp(-((x-82)/16)**2); pl = sum(w[4]*np.sin(x*w[0]*1.6+w[1]+.9*np.sin(a*w[2]+w[3])) for w in W)*.42*np.clip((x-62)/14, 0, 1)*(.45+.55*np.exp(-((x-95)/75)**2)); fr = 1.5*np.sin(x*.62+1.2*np.sin(a*3+1))*np.exp(-((x-76)/16)**2)
        r = r0*cot+(r1+pl+fr)*(1-cot); return r
    xs = np.r_[np.linspace(0, 62, 44), np.linspace(63.5, L, n-44)]
    for x in xs:
        for j in range(m*2):
            a = 2*np.pi*j/(m*2); r = prof(x, a); V.append((x, r*np.cos(a)*1.05, r*np.sin(a)*.94))
    V = np.array(V); k = m*2; I = []
    for i in range(len(xs)-1):
        for j in range(k): a, b = i*k+j, i*k+(j+1) % k; I += [(a, a+k, b+k), (a, b+k, b)]
    # interieur du poignet : rebord qui rentre
    o = len(V); R = V[:k].copy(); W2 = [R]; E = []
    for s_, x in ((.93, 1.5), (.91, 12), (.90, 34)): q = R.copy(); q[:, 1:] *= s_; q[:, 0] = x; E.append(q)
    V = np.vstack([V]+E); pr = 0
    for e in range(3):
        for j in range(k): a, b = pr+j, pr+(j+1) % k; c, d = o+e*k+j, o+e*k+(j+1) % k; I += [(a, b, d), (a, d, c)]
        pr = o+e*k
    I = np.array(I); n_ = np.zeros_like(V); t = V[I]; f = np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0]); [np.add.at(n_, I[:, q], f) for q in range(3)]; n_ /= np.maximum(1e-9, np.linalg.norm(n_, axis=1))[:, None]; ext = (n_[:, 1]*V[:, 1]+n_[:, 2]*V[:, 2])[:o].mean()
    if ext < 0: n_ = -n_; I = I[:, ::-1]
    x = V[:, 0]; tri = (x < 62.5).astype(float); a = np.arctan2(V[:, 2]/.94, V[:, 1]/1.05); co = .5+.5*np.cos(a*46); col = np.where(tri[:, None] > .5, np.array([.020, .020, .023])*(.45+.75*co[:, None]), np.array([.0125, .0115, .0115])[None]*1.0); ao = np.ones(len(V)); ao[o:] = .25; ao *= np.where(np.abs(x-64) < 4, .55, 1)
    return V, I, n_, np.repeat(col, 1, 0), ao, np.where(tri > .5, 2., 1.)
def ecrit(f, L):      # L : (nom, V en m, N, C, ao, uv, I) ; triangles dans le sens de Godot
    o = b'DZMN'+struct.pack('<I', len(L))
    for nom, V, N, C, ao, uv, I in L: o += nom.encode().ljust(8, b' ')+struct.pack('<II', len(V), len(I))+(V/1000).astype('<f4').tobytes()+N.astype('<f4').tobytes()+np.c_[C, ao].astype('<f4').tobytes()+np.c_[uv, np.zeros(len(V))].astype('<f4').tobytes()+I[:, [0, 2, 1]].astype('<i4').tobytes()
    open(f, 'wb').write(o); print(f, len(o)//1024, 'Ko', [(x[0], len(x[1]), len(x[-1])) for x in L])
if __name__ == '__main__':
    L = []
    for nom, ser in (('serre', 1.0), ('ouverte', .45)):
        V, I = maille(ser, 1.0); W, J = reduit(V, I, 15000); N, C, ao, ong = habille(W, J, ser); t = W[J]; f = np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0]); J = J[:, ::-1] if (f*N[J[:, 0]]).sum() < 0 else J; L.append((nom, W, N, C, ao, ong, J))
    V, I, N, C, ao, g = manche(); L.append(('manche', V, N, C, ao, g, I)); ecrit(PC+'carte/mains.bin', L); np.savez('/tmp/mains.npz', **{x[0]+k: y for x in L for k, y in zip(('V', 'N', 'C', 'A', 'U', 'I'), x[1:])})
