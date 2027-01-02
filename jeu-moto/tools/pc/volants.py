# Dzair Moto : volants modernes de la Symbol, Clio 5, 208 et Golf 2 (python3 volants.py). Surface implicite -> models/hv_<voiture>.glb
# Repere en mm : x a droite, y vers le haut, z vers le conducteur ; puis tourne dans le repere de la voiture (axe du volant)
import numpy as np, json, struct, sys, os
from skimage import measure
sys.path.insert(0, '/home/claude/pc/tools/pc'); from mains import smin, cone, reduit
PC = '/home/claude/pc/'
CUIR, PLAST, NOIR, SATIN, CHROME, FIL, BLANC = range(7)
#        couleur sRGB, rugosite, metal, code (UV2.y)
MAT = {CUIR: ((.125, .122, .122), .55, 0, 1), PLAST: ((.155, .155, .16), .62, 0, 3), NOIR: ((.045, .045, .05), .10, 0, 0), SATIN: ((.62, .63, .65), .32, .85, 0), CHROME: ((.86, .86, .87), .08, 1, 0), FIL: ((.55, .55, .56), .75, 0, 0), BLANC: ((.85, .86, .88), .5, 0, 0)}
def boite(P, c, h, r, rot=0.):
    q = P-np.array(c, float); ca, sa = np.cos(rot), np.sin(rot); x = q[..., 0]*ca+q[..., 1]*sa; y = -q[..., 0]*sa+q[..., 1]*ca; d = np.stack([np.abs(x)-h[0]+r, np.abs(y)-h[1]+r, np.abs(q[..., 2])-h[2]+r], -1); return np.linalg.norm(np.maximum(d, 0), axis=-1)+np.minimum(d.max(-1), 0)-r
def seg2(X, Y, a, b): p = np.stack([X-a[0], Y-a[1]], -1); d = np.array([b[0]-a[0], b[1]-a[1]], float); h = np.clip((p@d)/(d@d), 0, 1); return np.hypot(p[..., 0]-d[0]*h, p[..., 1]-d[1]*h)
def relief(d2, z, z0, h): return np.maximum(d2, np.abs(z-z0)-h)
def losange(X, Y, w, h):      # losange creux Renault, 2D
    e = (np.abs(X)/w+np.abs(Y)/h-1)*w*h/np.hypot(w, h); return np.maximum(e, -(e+w*.30))
def vw(X, Y, R):
    r = np.abs(np.hypot(X, Y)-R*.93)-R*.07; s = R*.085; L = [((-.46, .80), (-.14, -.02)), ((.46, .80), (.14, -.02)), ((-.14, .02), (0, .30)), ((.14, .02), (0, .30)), ((-.80, .42), (-.40, -.66)), ((.80, .42), (.40, -.66)), ((-.40, -.66), (0, .02)), ((.40, -.66), (0, .02))]; L = [((-.42, .82), (0, .06)), ((.42, .82), (0, .06)), ((-.84, .38), (-.44, -.80)), ((.84, .38), (.44, -.80)), ((-.44, -.80), (0, -.10)), ((.44, -.80), (0, -.10))]
    for a, b in L: r = np.minimum(r, seg2(X, Y, np.array(a)*R, np.array(b)*R)-s)
    return np.maximum(r, np.hypot(X, Y)-R)
def ecu(X, Y, h):      # ecusson : contour de blason
    w = h*.80; y = Y/h; l = w*np.where(y > -.1, 1, np.sqrt(np.clip(1-((y+.1)/.9)**2, 0, 1))); e = np.maximum(np.abs(X)-l, np.abs(Y)-h); return np.maximum(e, -(e+h*.11))
S = {'clio5': dict(R=173, plat=(-158, None), a=(15.5, 14.5), type='moderne', logo='renault', fil=(.75, .08, .06)), 'symbol': dict(R=178, plat=(None, None), a=(14.5, 14.5), type='simple', logo='renault', fil=None),
     'p208': dict(R=163, plat=(-140, 146), a=(16, 15), type='peugeot', logo='peugeot', fil=(.50, .50, .52)), 'golf2': dict(R=178, plat=(None, None), a=(13.5, 13.5), type='gti', logo='vw', fil=(.70, .06, .05))}
def jante(P, q):      # cercle, aplati en bas (et en haut), pouces marques a dix heures dix
    X, Y, Z = P[..., 0], P[..., 1], P[..., 2]; r = np.hypot(X, Y); d = r-q['R']
    if q['plat'][0]: d = smin(-(-d), d, .01); k = -(Y-q['plat'][0]); d = -smin(-d, -k, 26.)
    if q['plat'][1]: k = Y-q['plat'][1]; d = -smin(-d, -k, 26.)
    an = np.degrees(np.arctan2(Y, np.abs(X))); g = 2.2*np.exp(-((an-32)/9)**2) if q['type'] != 'simple' and q['type'] != 'gti' else 0.; return (np.sqrt((d/(q['a'][0]+g))**2+(Z/(q['a'][1]+g*.5))**2)-1)*(q['a'][1]), d
def pieces(P, q):      # liste (distance, matiere)
    X, Y, Z = P[..., 0], P[..., 1], P[..., 2]; J, dj = jante(P, q); O = []; t = q['type']; ax = np.abs(X); S3 = np.stack([ax, Y, Z], -1); R = q['R']
    bombe = -((X/150)**2+(Y/150)**2)*16
    if t == 'moderne':
        b = boite(np.stack([X, Y*(1+.0016*ax), Z-bombe], -1), (0, 2, -20), (66, 52, 24), 26); bas = boite(P, (0, -66, -24), (26, 34, 15), 12); hub = smin(b, bas, 10.)
        br, h = cone(S3, np.array([58., 2, -20]), np.array([163., 8, -3]), 20., 12.5); br = np.maximum(br, np.abs(Z-(-20+17*np.clip((ax-58)/105, 0, 1)))-8.5); b1, _ = cone(S3, np.array([14., -92, -24]), np.array([30., -156, -5]), 10.5, 9.5); b1 = np.maximum(b1, np.abs(Z-(-24+19*np.clip((-92-Y)/64, 0, 1)))-6.5)
        pan = boite(S3, (101, 5, -5.5+5), (27, 14.5, 7.5), 8, .05); O = [(J, CUIR), (smin(hub, br, 7.), PLAST), (b1, SATIN), (pan, NOIR)]
        for i, (x, y) in enumerate(((84, 11), (101, 12), (118, 12), (84, -2), (101, -2), (118, -1))): O.append((boite(S3, (x, y, 7.2), (6.4, 4.6, 1.6), 1.5), PLAST)); O.append((relief(np.minimum(np.abs(np.hypot(ax-x, Y-y)-1.9)-.35, seg2(ax, Y, (x-1.7, y), (x+1.7, y))-.3) if i % 2 else seg2(ax, Y, (x, y-1.8), (x, y+1.8))-.4, Z, 8.9, .35), BLANC))
        O.append((np.maximum(np.abs(pan)-1.0, np.abs(Z-3.5)-2.2), SATIN))
    elif t == 'simple':
        b = boite(np.stack([X, Y+.0011*X*X, Z-bombe], -1), (0, -4, -19), (82, 44, 25), 28); br, h = cone(S3, np.array([70., -16, -19]), np.array([168., -14, -3]), 22., 15.); br = np.maximum(br, np.abs(Z-(-19+16*np.clip((ax-70)/98, 0, 1)))-9); b2, _ = cone(S3, np.array([26., -44, -22]), np.array([70., -160, -4]), 14., 11.); b2 = np.maximum(b2, np.abs(Z-(-22+18*np.clip((-44-Y)/116, 0, 1)))-8); O = [(J, CUIR), (smin(smin(b, br, 9.), b2, 8.), PLAST)]
        for x, y in ((104, -10), (122, -10)): O.append((boite(S3, (x, y, 3.0), (7.2, 7.8, 3.2), 2.2), NOIR)); O.append((relief(seg2(ax, Y, (x-2, y), (x+2, y))-.4, Z, 6.4, .35), BLANC))
    elif t == 'peugeot':
        b = boite(np.stack([X, Y*(1+.0012*ax), Z-bombe], -1), (0, 0, -18), (62, 43, 22), 30); br, h = cone(S3, np.array([52., 4, -18]), np.array([152., 10, -3]), 21., 14.); br = np.maximum(br, np.abs(Z-(-18+15*np.clip((ax-52)/100, 0, 1)))-8.5); bb = boite(P, (0, -88, -14), (17, 54, 8), 7); O = [(J, CUIR), (smin(b, br, 8.), PLAST), (bb, SATIN), (boite(P, (0, -88, -9), (11, 46, 6), 5), NOIR)]
        pan = boite(S3, (98, 9, 1.0), (25, 15, 7.), 9, .06); O += [(pan, NOIR), (np.maximum(np.abs(pan)-.9, np.abs(Z-5)-2.), SATIN)]
        for i, (x, y) in enumerate(((84, 15), (101, 16), (115, 15), (84, 3), (101, 3), (115, 4))): O.append((boite(S3, (x, y, 7.8), (5.8, 4.6, 1.5), 1.4), PLAST)); O.append((relief(seg2(ax, Y, (x-1.8, y), (x+1.8, y))-.38 if i % 2 else np.abs(np.hypot(ax-x, Y-y)-1.8)-.35, Z, 9.4, .35), BLANC))
    else:      # gti : quatre branches, boutons de klaxon
        b = boite(np.stack([X, Y, Z-bombe*.6], -1), (0, -6, -17), (70, 34, 20), 16); hh = None
        for p0, p1 in (((56, 12), (168, 44)), ((56, -22), (150, -84))): br, h = cone(S3, np.array([p0[0], p0[1], -18.]), np.array([p1[0], p1[1], -3.]), 15., 11.); br = np.maximum(br, np.abs(Z-(-18+15*np.clip((ax-56)/105, 0, 1)))-7.5); hh = br if hh is None else np.minimum(hh, br)
        O = [(J, CUIR), (smin(b, hh, 9.), PLAST)]
        for x, y in ((86, 21), (108, 27), (84, -36), (104, -47)): O.append((boite(S3, (x, y, 1.5), (7, 7, 5), 3.), NOIR))
        O.append((relief(np.minimum(np.abs(np.abs(Y+6)-31)-.7, 99), Z, 0, 1) if False else np.maximum(np.abs(boite(np.stack([X, Y, Z-bombe*.6], -1), (0, -6, -17), (60, 26, 21), 12))-.8, np.abs(Z-2.5-bombe*.6)-2.), PLAST))
    z0 = {'moderne': 4.2, 'simple': 6.2, 'peugeot': 4.2, 'gti': 3.2}[t]; l = {'renault': lambda: losange(X, Y-3, 13.5, 17.5), 'vw': lambda: vw(X, Y+6, 19.), 'peugeot': lambda: np.minimum(ecu(X, Y-1, 15.5), np.minimum(np.minimum(seg2(X, Y-1, (-5, 6), (3, 8)), seg2(X, Y-1, (3, 8), (6, 1))), np.minimum(seg2(X, Y-1, (6, 1), (-2, -3)), seg2(X, Y-1, (-2, -3), (2, -10))))-1.3)}[q['logo']]()
    if EMB.get(q['k']) is None: O.append((relief(l, Z, z0, 1.9), CHROME))
    if q['fil']:      # couture a l'interieur de la jante
        an = np.arctan2(Y, X); n = 150; f = (an*n/(2*np.pi)) % 1-.5; lg = R*2*np.pi/n; dx = f*lg; O.append((np.sqrt(np.maximum(np.abs(dx)-2.3, 0)**2+(dj+q['a'][0]*.80)**2+(Z-q['a'][1]*.60)**2)-.75, FIL))
    return O
# embleme : celui du modele d'origine (calandre ou hayon), remis a plat et pose au centre du volant : (modele, cote, nombre de triangles), hauteur en mm, decalage, avancee
EMB = {'p208': (('p208', 'av', (538,)), 30., 1., 5.2), 'clio5': (('clio5', 'ar', (301, 387)), 37., 3., 5.2), 'symbol': (('symbol', 'ar', (191,)), 37., 3., 7.2), 'golf2': (('golfr', 'ar', (367,)), 39., -6., 4.2)}
def embleme(k):
    from vitres import charge, composantes
    (v, cote, L), h, dy, z0 = EMB[k]; j, acc = charge(PC+f'models/h_{v}.glb'); R = []
    for p in j['meshes'][0]['primitives']:
        if j['materials'][p['material']]['name'] != 'op': continue
        P = acc(p['attributes']['POSITION']).astype(float); N = acc(p['attributes']['NORMAL']).astype(float); I = acc(p['indices']).reshape(-1, 3).astype(int); c = P[I].mean(1); s = -1 if cote == 'av' else 1; I = I[(np.abs(c[:, 0]) < .11) & (c[:, 2]*s > 1.3) & (c[:, 1] > .45) & (c[:, 1] < 1.15)]; u, inv = np.unique(np.round(P, 5), axis=0, return_inverse=True); g = composantes(inv.reshape(-1)[I], len(u))
        for a in np.unique(g):
            F = I[g == a]; q = P[F].reshape(-1, 3)
            if len(F) in L and abs(q[:, 0].min()+q[:, 0].max()) < .012: R.append((P[F], N[F]))
    T = np.concatenate([r[0] for r in R]); N = np.concatenate([r[1] for r in R])
    if cote == 'av': T = T*[-1, 1, -1]; N = N*[-1, 1, -1]
    q = T.reshape(-1, 3); m = q.mean(0); w, E = np.linalg.eigh(np.cov((q-m).T)); n = E[:, 0]; n = n*np.sign(n[2]); x = np.array([1., 0, 0]); x -= n*(x@n); x /= np.linalg.norm(x); y = np.cross(n, x); M = np.stack([x, y, n]); q = (q-m)@M.T; lo, hi = q.min(0), q.max(0); e = h/(hi[1]-lo[1]); q = (q-(lo+hi)/2)*e; ez = min(1., 3.2/max(1e-6, (hi[2]-lo[2])*e)); q[:, 2] *= ez; N = N.reshape(-1, 3)@M.T; N[:, 2] /= ez; N /= np.maximum(1e-9, np.linalg.norm(N, axis=1))[:, None]; q += [0, dy, z0]
    print(k, 'embleme', len(T), 'triangles'); return q, N, np.arange(len(q)).reshape(-1, 3)
def fait(k, pas=1.25, tri=42000):
    q = S[k]; q['k'] = k; b = q['R']+24; lo = np.array([-b, -b, -52.]); n = np.array([int(2*b/pas)+1, int(2*b/pas)+1, int(82/pas)+1]); g = [lo[i]+pas*np.arange(n[i]) for i in range(3)]; F = np.empty(n, np.float32)
    for i in range(0, n[0], 10): F[i:i+10] = np.min([d for d, _ in pieces(np.stack(np.meshgrid(g[0][i:i+10], g[1], g[2], indexing='ij'), -1), q)], 0)
    V, I, _, _ = measure.marching_cubes(F, 0., spacing=(pas,)*3); V, I = reduit(V+lo, I, tri); f = lambda P: np.min([d for d, _ in pieces(P, q)], 0); e = .5; N = np.stack([f(V+np.eye(3)[a]*e)-f(V-np.eye(3)[a]*e) for a in range(3)], -1); N /= np.maximum(1e-9, np.linalg.norm(N, axis=1))[:, None]
    for _ in range(2): V = V-N*f(V)[:, None]
    t = V[I]; nn = np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0])
    if (nn*N[I[:, 0]]).sum() < 0: I = I[:, ::-1]
    oc = np.zeros(len(V))
    for d_, w in ((3, .45), (8, .33), (18, .22)): oc += w*np.clip(f(V+N*d_)/d_, 0, 1)
    ao = np.clip(.15+.85*oc, 0, 1); c = V[I].mean(1); L = pieces(c-N[I].mean(1)*.15, q); m = np.array([x[1] for x in L])[np.argmin([x[0] for x in L], 0)]; VV, NN, UV, U2, CC, II = [], [], [], [], [], []; o = 0
    for z in np.unique(m):      # sommets separes par matiere : bords nets
        J = I[m == z]; u, inv = np.unique(J, return_inverse=True); col, ro, me, co = MAT[z]; col = q['fil'] if z == FIL else col; VV.append(V[u]); NN.append(N[u]); UV.append(np.tile([ro, me], (len(u), 1))); U2.append(np.tile([0., co], (len(u), 1))); CC.append(np.c_[np.tile(np.array(col)*255, (len(u), 1)), ao[u]*255]); II.append(inv.reshape(-1, 3)+o); o += len(u)
    if EMB.get(k) is not None: v_, n_, i_ = embleme(k); col, ro, me, co = MAT[CHROME]; VV.append(v_); NN.append(n_); UV.append(np.tile([ro, me], (len(v_), 1))); U2.append(np.tile([0., co], (len(v_), 1))); CC.append(np.tile([*(np.array(col)*255), 235], (len(v_), 1))); II.append(i_+o)
    V, N, UV, U2, C, I = [np.concatenate(x) for x in (VV, NN, UV, U2, CC, II)]; J = json.load(open(PC+'carte/heros.json'))[k]; J.update({a: b for a, b in json.load(open(PC+'carte/habitacles.json')).get(k, {}).items() if a == 'axe'}); z = np.array(J['axe'], float); z[0] = 0; z /= np.linalg.norm(z); x = np.array([1., 0, 0]); y = np.cross(z, x); M = np.stack([x, y, z], 1); ecrit(PC+f'models/hv_{k}.glb', k, V@M.T/1000, N@M.T, UV, U2, C, I); print(k, len(V), 'sommets', len(I), 'triangles'); return V, N, C, I
def ecrit(f, nom, V, N, UV, U2, C, I):
    A = [(V, 'f4', 'VEC3', 5126), (N, 'f4', 'VEC3', 5126), (UV, 'f4', 'VEC2', 5126), (U2, 'f4', 'VEC2', 5126), (np.clip(C, 0, 255), 'u1', 'VEC4', 5121), (I.reshape(-1), 'u4', 'SCALAR', 5125)]; B = b''; bv, ac = [], []
    for i, (a, t, ty, ct) in enumerate(A):
        d = np.ascontiguousarray(a).astype('<'+t).tobytes(); bv.append(dict(buffer=0, byteOffset=len(B), byteLength=len(d), target=34963 if i == 5 else 34962)); q = dict(bufferView=i, componentType=ct, count=len(a), type=ty)
        if i == 0: q.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        if i == 4: q['normalized'] = True
        ac.append(q); B += d+b'\0'*(-len(d) % 4)
    j = dict(asset=dict(version='2.0', generator='dzair-moto'), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name=nom)], meshes=[dict(name=nom, primitives=[dict(attributes=dict(POSITION=0, NORMAL=1, TEXCOORD_0=2, TEXCOORD_1=3, COLOR_0=4), indices=5, material=0)])], materials=[dict(name='op')], accessors=ac, bufferViews=bv, buffers=[dict(byteLength=len(B))])
    s = json.dumps(j).encode(); s += b' '*(-len(s) % 4); open(f, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28+len(s)+len(B))+struct.pack('<I4s', len(s), b'JSON')+s+struct.pack('<I4s', len(B), b'BIN\0')+B)
if __name__ == '__main__':
    o = {}
    for k in (sys.argv[1:] or list(S)): V, N, C, I = fait(k); o.update({k+'V': V, k+'C': C, k+'I': I})
    np.savez('/tmp/volants.npz', **o)
