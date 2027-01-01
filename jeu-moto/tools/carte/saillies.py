"""Retire les bouts de trottoir inutiles ajoutes en 0.26 : petites avancees rondes aux carrefours, ilots perdus sur la chaussee, morceaux poses au-dessus de l'eau.
python3 saillies.py <dossier source> <dossier de sortie>   (ville.bin et sol.png ; a lancer avant verdure.py et joints.py)"""
import numpy as np, shapely, zstandard, sys, os, cv2
from shapely.strtree import STRtree
SRC, OUT = sys.argv[1], sys.argv[2]; TX, TZ, X0, Z0, T = 61, 40, -4480., -3200., 160.
CATS = ['bat', 'trot', 'mark', 'rue', 'grand', 'pin', 'palm', 'shrub', 'lamp', 'park', 'sign', 'mur', 'rond', 'banc', 'ilot', 'cap', 'cont', 'bal', 'born']; PAS = dict(rue=12, grand=12, pin=12, palm=12, shrub=12, lamp=12, banc=16, born=12)
vb = open(os.path.join(SRC, 'ville.bin'), 'rb').read(); idx = np.frombuffer(vb[16:16+TX*TZ*12], '<u4').reshape(-1, 3); zd = zstandard.ZstdDecompressor(); TL = {}; POL = {}
cle = lambda n, k, P: (n, k, round(float(P[0, 0]), 1), round(float(P[0, 1]), 1))
def ilots(I):
    p = 0
    while p < len(I): n = int(I[p]); yield n, int(I[p+1]), I[p+2:p+2+2*n].reshape(-1, 2); p += 2+2*n
for k in range(TX*TZ):
    a, n, m = (int(q) for q in idx[k])
    if not a: continue
    b = zd.decompress(vb[a:a+n], max_output_size=m); c = np.frombuffer(b[:len(CATS)*4], '<u4'); p = len(CATS)*4; TL[k] = {}
    for cat, q in zip(CATS, c): TL[k][cat] = np.frombuffer(b[p:p+4*int(q)], '<f4'); p += 4*int(q)
    for n, kd, P in ilots(TL[k]['ilot']): POL.setdefault(cle(n, kd, P), P)
C = list(POL); G = np.array([shapely.Polygon(P).buffer(0) for P in POL.values()]); tr = STRtree(G); Hh = np.fromfile('/tmp/sol_h.bin', np.float32).reshape(1600, 2440); D = []; why = dict(petites=0, isolees=0, eau=0)
for i, c in enumerate(C):
    if c[1] != 134: continue
    g = G[i]; x0, z0, x1, z1 = g.bounds; xs, zs = np.meshgrid(np.arange(x0+.5, x1, 1.5), np.arange(z0+.5, z1, 1.5)); q = np.c_[xs.ravel(), zs.ravel()]; q = q[shapely.contains_xy(g, q[:, 0], q[:, 1])]
    mer = (Hh[np.clip(((q[:, 1]-Z0)/4).astype(int), 0, 1599), np.clip(((q[:, 0]-X0)/4).astype(int), 0, 2439)] < -1.0).mean() if len(q) else 0; seul = len([j for j in tr.query(g.buffer(.6), predicate='intersects') if j != i]) == 0
    w = 'eau' if mer > .08 else 'petites' if g.area < 172 else 'isolees' if seul and g.area < 260 else None
    if w: D.append(i); why[w] += 1
K = {C[i] for i in D}; DT = STRtree(G[D]); dans = lambda P: (lambda f: (f.__setitem__(np.unique(DT.query(shapely.points(P), predicate='intersects')[0]), True), f)[1])(np.zeros(len(P), bool)) if len(P) else np.zeros(0, bool); ret = {}
for k, t in TL.items():
    o = np.array([X0+(k % TX)*T, Z0+(k//TX)*T]); B = shapely.box(*(o-2), *(o+T+2))
    if not len(DT.query(B, predicate='intersects')): continue
    t['ilot'] = np.concatenate([np.r_[np.float32([n, kd]), P.reshape(-1)] for n, kd, P in ilots(t['ilot']) if cle(n, kd, P) not in K] or [np.zeros(0, '<f4')]).astype('<f4')
    Q = t['trot'].reshape(-1, 16); nn = Q[:, [2, 10]]/np.maximum(np.hypot(Q[:, 2], Q[:, 10]), 1e-9)[:, None]; f = dans(o+Q[:, [3, 11]]+Q[:, [0, 8]]*.5+nn*.4); ret['trot'] = ret.get('trot', 0)+int(f.sum()); t['trot'] = Q[~f].reshape(-1)
    Q = t['cap'].reshape(-1, 12); f = dans(o+(Q[:, [0, 2]]+Q[:, [4, 6]]+Q[:, [8, 10]])/3) & np.isin(Q[:, 3], (2, 3)) if len(Q) else np.zeros(0, bool); ret['cap'] = ret.get('cap', 0)+int(f.sum()); t['cap'] = Q[~f].reshape(-1)
    for c, s in PAS.items():
        Q = t[c].reshape(-1, s)
        if len(Q): f = dans(o+Q[:, [3, 11]]); ret[c] = ret.get(c, 0)+int(f.sum()); t[c] = Q[~f].reshape(-1)
    Q = t['rond'].reshape(-1, 3); f = dans(Q[:, :2]) & (Q[:, 2] < 1.0) if len(Q) else np.zeros(0, bool); ret['rond'] = ret.get('rond', 0)+int(f.sum()); t['rond'] = Q[~f].reshape(-1)
sol = cv2.imread(os.path.join(SRC, 'sol.png')); k2 = sol.shape[1]/9760.0
for i in D: cv2.fillPoly(sol, [np.int32((np.array(G[i].exterior.coords)-[X0, Z0])*k2*16-8)], (0, 0, 90), cv2.LINE_8, 4)
cv2.imwrite(os.path.join(OUT, 'sol.png'), sol); cx = zstandard.ZstdCompressor(level=15); nid = np.zeros((TX*TZ, 3), '<u4'); blob = []; pos = 16+TX*TZ*12
for k, t in sorted(TL.items()): w = np.array([len(t[c]) for c in CATS], '<u4').tobytes()+b''.join(t[c].astype('<f4').tobytes() for c in CATS); c = cx.compress(w); nid[k] = [pos, len(c), len(w)]; blob.append(c); pos += len(c)
open(os.path.join(OUT, 'ville.bin'), 'wb').write(vb[:16]+nid.tobytes()+b''.join(blob)); print('trottoirs retires', len(D), why, 'm2', int(shapely.area(G[D]).sum()), ret)
