"""Une bordure peinte n'a de sens que face a la chaussee. Celles qui separent deux trottoirs colles sont marquees (CUSTOM.w + 0.25) : le shader les dessine en dalles.
python3 joints.py <ville.bin> <sortie>   (a lancer apres verdure.py)"""
import numpy as np, shapely, zstandard, sys
from shapely.strtree import STRtree
TX, TZ, X0, Z0, T = 61, 40, -4480., -3200., 160.
CATS = ['bat', 'trot', 'mark', 'rue', 'grand', 'pin', 'palm', 'shrub', 'lamp', 'park', 'sign', 'mur', 'rond', 'banc', 'ilot', 'cap', 'cont', 'bal', 'born']
vb = open(sys.argv[1], 'rb').read(); idx = np.frombuffer(vb[16:16+TX*TZ*12], '<u4').reshape(-1, 3); zd = zstandard.ZstdDecompressor(); TL = {}; POL = {}
for k in range(TX*TZ):
    a, n, m = (int(q) for q in idx[k])
    if not a: continue
    b = zd.decompress(vb[a:a+n], max_output_size=m); c = np.frombuffer(b[:len(CATS)*4], '<u4'); p = len(CATS)*4; TL[k] = {}
    for cat, q in zip(CATS, c): TL[k][cat] = np.frombuffer(b[p:p+4*int(q)], '<f4'); p += 4*int(q)
    I = TL[k]['ilot']; p = 0
    while p < len(I): n = int(I[p]); P = I[p+2:p+2+2*n].reshape(-1, 2); POL.setdefault((n, int(I[p+1]), round(float(P[0, 0]), 1), round(float(P[0, 1]), 1)), P); p += 2+2*n
tr = STRtree([shapely.Polygon(P).buffer(0) for P in POL.values()]); S = 12; tot = coupe = 0; lon = 0.0
for k, t in TL.items():
    Q = t['trot'].reshape(-1, 16)
    if not len(Q): continue
    o = Q[:, [3, 11]]+[X0+(k % TX)*T, Z0+(k//TX)*T]; d = Q[:, [0, 8]]; n = Q[:, [2, 10]]; L = np.hypot(*d.T); nn = n/np.maximum(np.hypot(*n.T), 1e-9)[:, None]; F = np.zeros((len(Q), S), bool)
    for m in range(S): F[np.unique(tr.query(shapely.points(o+d*((m+.5)/S)-nn*.45), predicate='intersects')[0]), m] = True
    R = []
    for q, f, l in zip(Q, F, L):
        if not f.any(): R.append(q); continue
        c = np.r_[0, np.nonzero(np.diff(f.astype(int)))[0]+1, S]; coupe += len(c) > 2
        for u, v in zip(c[:-1], c[1:]):
            r = q.copy(); u0, v0 = u/S, v/S; r[[3, 7, 11]] += q[[0, 4, 8]]*u0; r[[0, 4, 8]] *= v0-u0; r[12] = q[12] if u == 0 else 0; r[13] = q[13] if v == S else 0; r[14] = (q[14]+l*u0) % 600
            if f[u]: r[15] += .25; tot += 1; lon += l*(v0-u0)
            R.append(r)
    t['trot'] = np.array(R, '<f4').reshape(-1)
cx = zstandard.ZstdCompressor(level=15); nid = np.zeros((TX*TZ, 3), '<u4'); blob = []; pos = 16+TX*TZ*12
for k, t in sorted(TL.items()): w = np.array([len(t[c]) for c in CATS], '<u4').tobytes()+b''.join(t[c].astype('<f4').tobytes() for c in CATS); c = cx.compress(w); nid[k] = [pos, len(c), len(w)]; blob.append(c); pos += len(c)
open(sys.argv[2], 'wb').write(vb[:16]+nid.tobytes()+b''.join(blob)); print('bordures interieures', tot, 'longueur m', int(lon), 'troncons coupes', coupe)
