"""Remplit les vides de la ville : a lancer une seule fois sur les fichiers de la 0.28 (commit 9ed3615), jamais sur son propre resultat.
Entrees : /tmp/audit.npz et /tmp/audit.pkl (releve du sol a 1 m), /tmp/evite.txt (lieux du jeu a laisser libres). Modifie carte/ville.bin et carte/sol.png."""
import numpy as np, cv2, zstandard, pickle, os, sys
from scipy import ndimage as nd
from PIL import Image; Image.MAX_IMAGE_PIXELS = None
SRC, OUT = sys.argv[1], sys.argv[2]; X0, Z0, W, H = -4480., -3200., 9760, 6400; TX, TZ, CURB = 61, 40, .16; rg = np.random.default_rng(28); U = rg.uniform
CATS = ['bat', 'trot', 'mark', 'rue', 'grand', 'pin', 'palm', 'shrub', 'lamp', 'park', 'sign', 'mur', 'rond', 'banc', 'ilot', 'cap', 'cont', 'bal', 'born']
z = np.load('/tmp/audit.npz'); terre = z['terre'] > 0; ilot = z['ilot']; route = z['route'] > 0; cap = z['cap']; bat = z['bat'] > 0; mur_ = z['mur'] > 0; chose = z['chose'] > 0; dal = z['dal']; her = z['her']; POL, E, obj = pickle.load(open('/tmp/audit.pkl', 'rb'))
Hh = np.fromfile('/tmp/sol_h.bin', np.float32).reshape(1600, 2440)
def dist(m): return cv2.distanceTransform(m.astype(np.uint8), cv2.DIST_L2, 5)      # leger en memoire
def hs(x, y): return float(nd.map_coordinates(Hh, [[(y-Z0-2)/4], [(x-X0-2)/4]], order=1, mode='nearest')[0])
AJ = {}
def tl(x, y):
    i, j = int((x-X0)//160), int((y-Z0)//160); return (j*TX+i, X0+i*160, Z0+j*160) if 0 <= i < TX and 0 <= j < TZ else (None, 0, 0)
def plus(k, c, v): AJ.setdefault(k, {}).setdefault(c, []).extend(v)
def put(c, x, y, bx, by, bz, o, extra=()):
    k, ox, oz = tl(x, y)
    if k is not None: plus(k, c, [bx[0], by[0], bz[0], o[0]-ox, bx[1], by[1], bz[1], o[1], bx[2], by[2], bz[2], o[2]-oz, *extra])
def yaw(c, x, h, y, a, s=1.0, extra=()): p, q = np.cos(a)*s, np.sin(a)*s; put(c, x, y, (p, 0, -q), (0, s, 0), (q, 0, p), (x, h, y), extra)
def rond(x, y, r):
    k, _, _ = tl(x, y)
    if k is not None: plus(k, 'rond', (x, y, r))
def mur(a, b, kd=2):
    k, _, _ = tl((a[0]+b[0])/2, (a[1]+b[1])/2)
    if k is not None: plus(k, 'mur', (a[0], a[1], b[0], b[1], 0, kd))
def disque(cx, cy, r, dy, mat=3, n=18):
    k, ox, oz = tl(cx, cy)
    if k is None: return
    t = np.linspace(0, 2*np.pi, n+1); P = [(cx+r*np.cos(a), cy+r*np.sin(a)) for a in t]; hc = hs(cx, cy)
    for i in range(n): q, p = P[i], P[i+1]; plus(k, 'cap', [cx-ox, hc+dy, cy-oz, mat, q[0]-ox, hs(*q)+dy, q[1]-oz, mat, p[0]-ox, hs(*p)+dy, p[1]-oz, mat])
loin_r = dist(~route); evite = np.zeros((H, W), np.uint8)
for l in open('/tmp/evite.txt'): x, y, r = map(float, l.split()); cv2.circle(evite, (int(x-X0), int(y-Z0)), int(r), 1, -1)
g_ = lambda a, x, y: a[min(max(int(y-Z0), 0), H-1), min(max(int(x-X0), 0), W-1)]
pris = np.zeros((H, W), np.uint8); N = {}
def note(k): N[k] = N.get(k, 0)+1
# ---- 1. enrobe sans rue : jardins, et esplanade plantee au sud de la mosquee
B = terre & (loin_r > 2.5) & (ilot == 0) & (cap == 0) & ~her & ~dal & ~bat; B = cv2.morphologyEx(B.astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8)) > 0
L, n = nd.label(B, np.ones((3, 3))); s = np.bincount(L.ravel()); ob = nd.find_objects(L); sol = cv2.imread(os.path.join(SRC, 'sol.png')); K = sol.shape[1]/W; vert = np.zeros((H, W), bool); pave = np.zeros((H, W), bool)
libre = dist(~(route | (ilot > 0) | bat | mur_)); M2 = 0
for i in range(1, n+1):
    if s[i] < 60: continue
    b = ob[i-1]; m = L[b] == i; x0, y0 = b[1].start+X0, b[0].start+Z0; cx, cy = (b[1].start+b[1].stop)/2+X0, (b[0].start+b[0].stop)/2+Z0; mosq = 3840 < cx < 4540 and 2160 < cy < 2450; M2 += s[i]; note('zones')
    (pave if mosq else vert)[b] |= m; ys, xs = np.nonzero(m & (libre[b] > (2.0 if not mosq else 3.0))); bord = cx < X0+70 or cx > X0+W-70 or cy > Z0+H-70 or cy < Z0+70
    if mosq:
        for y in np.arange(np.ceil(y0/11)*11, y0+m.shape[0], 11.0):      # alignements de palmiers, parterres, bancs et lampadaires
            for x in np.arange(np.ceil(x0/11)*11, x0+m.shape[1], 11.0):
                j, k = int(y-y0), int(x-x0)
                if not (0 <= j < m.shape[0] and 0 <= k < m.shape[1] and m[j, k]) or g_(libre, x, y) < 4.5 or g_(evite, x, y): continue
                c = (int(round(x/11))+2*int(round(y/11))) % 6
                if c in (0, 3): disque(x, y, 3.2, .02); yaw('palm', x, hs(x, y)-.04, y, U(0, 6.28), U(.95, 1.15)); rond(x, y, .34); note('palmiers'); [yaw('shrub', x+2.5*np.cos(a), hs(x, y), y+2.5*np.sin(a), U(0, 6.28), U(.55, .85)) for a in np.arange(0, 6.28, .785)]
                elif c == 1: yaw('lamp', x, hs(x, y), y, U(0, 6.28)); rond(x, y, .14); note('lampadaires')
                elif c == 4: a = [0, np.pi/2][int(round(x/11)) % 2]; yaw('banc', x, hs(x, y), y, a, 1.0, (0, 0, 0, 0)); rond(x, y, .6); note('bancs')
        continue
    pas = 7.0 if not bord else 5.5; o = rg.permutation(len(xs)); nb = 0
    for q in o[:6000]:
        x, y = xs[q]+x0+.5, ys[q]+y0+.5; j, k = int(y-Z0), int(x-X0)
        if g_(evite, x, y) or pris[j, k]: continue
        cv2.circle(pris, (k, j), int(pas), 1, -1); nb += 1; t = rg.random(); hh = hs(x, y)
        if hh < -.9: continue
        e = ('palm' if t < .30 else 'pin' if t < .55 else 'rue' if t < .85 else 'grand') if g_(libre, x, y) > 3.0 else 'rue'; yaw(e, x, hh-.05, y, U(0, 6.28), U(.85, 1.15)); rond(x, y, .34); note('arbres')
        for _ in range(2): a, r = U(0, 6.28), U(1.6, 3.2); u, v = x+r*np.cos(a), y+r*np.sin(a); g_(libre, u, v) > 1.2 and (yaw('shrub', u, hs(u, v)-.02, v, U(0, 6.28), U(.6, 1.1)), note('buissons'))
del libre, L
# ---- 2. places dallees sans rien au milieu : parterre central, parterres autour, bancs
aire = np.bincount(ilot.ravel(), minlength=len(POL)+1)[1:]; nbat = np.bincount(ilot.ravel(), weights=bat.ravel(), minlength=len(POL)+1)[1:]; nher = np.bincount(ilot.ravel(), weights=her.ravel(), minlength=len(POL)+1)[1:]; occ = dist(~(route | bat | mur_ | chose))
for i in np.nonzero((aire >= 300) & (aire < 9000) & (nbat < aire*.01) & (nher < aire*.10))[0]:
    P = POL[i][1]; c = np.array([(P[:, 0].min()+P[:, 0].max())/2, (P[:, 1].min()+P[:, 1].max())/2]); m = ilot == i+1 if False else None
    x1, x2, y1, y2 = int(P[:, 0].min()-X0), int(P[:, 0].max()-X0)+1, int(P[:, 1].min()-Z0), int(P[:, 1].max()-Z0)+1; d = nd.distance_transform_edt(np.pad(ilot[y1:y2, x1:x2] == i+1, 1))[1:-1, 1:-1]; d = np.minimum(d, occ[y1:y2, x1:x2]); k = 0
    while k < 9:      # le plus grand vide d'abord
        j = np.unravel_index(np.argmax(d), d.shape); r = d[j]
        if r < 6.0: break
        x, y = j[1]+x1+X0+.5, j[0]+y1+Z0+.5; R = min(r-3.0, 5.2 if k else 7.0); k += 1
        yy, xx = np.ogrid[:d.shape[0], :d.shape[1]]; d = np.minimum(d, np.maximum(0, np.hypot(xx-j[1], yy-j[0])-R-2.5))
        if g_(evite, x, y): continue
        note('parterres'); disque(x, y, R, CURB+.016, 3, 24); [yaw('shrub', x+(R-.6)*np.cos(a), hs(x, y)+CURB-.03, y+(R-.6)*np.sin(a), U(0, 6.28), U(.6, .95)) for a in np.arange(0, 6.28, 1.5/max(R-.6, 1))]
        yaw('grand' if k % 2 else 'palm', x, hs(x, y)+CURB-.05, y, U(0, 6.28), U(.95, 1.15)); rond(x, y, .45)
        for a in np.arange(4)*np.pi/2+U(0, 1.5): u, v = x+(R+1.3)*np.cos(a), y+(R+1.3)*np.sin(a); yaw('banc', u, hs(u, v)+CURB, v, np.arctan2(-np.cos(a), -np.sin(a))+np.pi, 1.0, (0, 0, 0, 0)); rond(u, v, .6); note('bancs')
del occ
# ---- 3. quais en beton vides : piles de conteneurs alignees sur la route la plus proche, mats d'eclairage
vb = open(os.path.join(SRC, 'ville.bin'), 'rb').read(); idx = np.frombuffer(vb[16:16+TX*TZ*12], '<u4').reshape(-1, 3); zd = zstandard.ZstdDecompressor(); TL = {}
for k in range(TX*TZ):
    a, n_, m_ = (int(q) for q in idx[k])
    if not a: continue
    b = zd.decompress(vb[a:a+n_], max_output_size=m_); c = np.frombuffer(b[:len(CATS)*4], '<u4'); p = len(CATS)*4; TL[k] = {}
    for cat, q in zip(CATS, c): TL[k][cat] = np.frombuffer(b[p:p+4*int(q)], '<f4'); p += 4*int(q)
plein = np.zeros((H, W), np.uint8)
for k, t in TL.items():
    for q in t['cont'].reshape(-1, 16): x, y = q[3]+X0+(k % TX)*160, q[11]+Z0+(k//TX)*160; cv2.fillPoly(plein, [np.int32([[x-X0, y-Z0], [x+q[0]-X0, y+q[8]-Z0], [x+q[0]+q[2]-X0, y+q[8]+q[10]-Z0], [x+q[2]-X0, y+q[10]-Z0]])], 1)
quai = (cap == 6) & (ilot == 0) | (cap == 5); d1 = dist(quai & ~(plein > 0) & ~mur_ & ~chose & ~bat & (evite == 0)); np.minimum(d1, loin_r-4.0, out=d1); seg = []
for e in E:
    P = e[5]; [seg.append((*(P[i]+P[i+1])/2, *(P[i+1]-P[i]))) for i in range(len(P)-1)]
seg = np.array(seg); from scipy.spatial import cKDTree; T = cKDTree(seg[:, :2]); d1[d1 < 0] = 0; pose = 0
for essai in range(1400):
    j = np.unravel_index(np.argmax(d1), d1.shape); r = d1[j]
    if r < 11.5: break
    x, y = j[1]+X0+.5, j[0]+Z0+.5; yy0, yy1, xx0, xx1 = max(0, j[0]-60), j[0]+60, max(0, j[1]-60), j[1]+60; yy, xx = np.ogrid[yy0:min(yy1, H), xx0:min(xx1, W)]; z_ = d1[yy0:yy1, xx0:xx1]; np.minimum(z_, np.maximum(0, np.hypot(xx-j[1], yy-j[0])-11.0), out=z_)
    q = seg[T.query((x, y))[1]]; u = np.array(q[2:])/max(np.hypot(*q[2:]), 1e-6); v = np.array([-u[1], u[0]]); hh = hs(x, y)
    if hh < -.9: continue
    if essai % 9 == 4: yaw('lamp', x, hh, y, np.arctan2(v[0], v[1]), 1.5); rond(x, y, .25); note('mats'); continue
    rangs = int(rg.integers(2, 4)); larg = 2.44; deb = -rangs*(larg+.12)/2
    for a in range(rangs):
        o = np.array([x, y])-u*6.1+v*(deb+a*(larg+.12)); ht = int(rg.choice([1, 2, 2, 3])); nbx = 1
        for h_ in range(ht): put('cont', x, y, (u[0]*12.19, 0, u[1]*12.19), (0, 2.59, 0), (v[0]*larg, 0, v[1]*larg), (o[0], hh+.02+h_*2.6, o[1]), (float(rg.integers(0, 7)), float(rg.random()), 0., 0.)); note('conteneurs')
        q0, q1, q2, q3 = o, o+u*12.19, o+u*12.19+v*larg, o+v*larg; mur(q0, q1); mur(q1, q2); mur(q2, q3); mur(q3, q0)
# ---- ecriture
def reduit(m): return cv2.resize(m.astype(np.uint8)*255, (sol.shape[1], sol.shape[0]), interpolation=cv2.INTER_AREA) > 140
v_, p_ = reduit(cv2.erode(vert.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0), reduit(pave); sol[v_] = (0, 255, 255); sol[p_] = (255, 0, 255); cv2.imwrite(os.path.join(OUT, 'sol.png'), sol)
cx = zstandard.ZstdCompressor(level=15); nid = np.zeros((TX*TZ, 3), '<u4'); blob = []; pos = 16+TX*TZ*12
for k in range(TX*TZ):
    if k not in TL and k not in AJ: continue
    t = TL.get(k, {c: np.zeros(0, '<f4') for c in CATS}); a = [np.concatenate([t[c], np.array(AJ.get(k, {}).get(c, []), '<f4')]).astype('<f4') for c in CATS]; w = np.array([len(q) for q in a], '<u4').tobytes()+b''.join(q.tobytes() for q in a); c = cx.compress(w); nid[k] = [pos, len(c), len(w)]; blob.append(c); pos += len(c)
open(os.path.join(OUT, 'ville.bin'), 'wb').write(vb[:16]+nid.tobytes()+b''.join(blob)); print('vides combles m2', int(M2), N, 'ville.bin', round(pos/1e6, 2), 'Mo')
