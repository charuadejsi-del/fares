"""Reporte les corrections de retouches.py dans les fichiers du jeu : ville.bin (marquages, trottoirs, arbres, garde-corps, places), reseau.bin (rues, sens, relief),
voies.bin, feux.bin, sol.png et plan.png. Part toujours des fichiers d'origine (commit 183dbb3), jamais du resultat precedent."""
import json, os, pickle, random, struct, sys, time, numpy as np, cv2, shapely, zstandard, mapbox_earcut as ec
from shapely.geometry import Polygon, Point, LineString, MultiLineString, box
from shapely.strtree import STRtree
from shapely.ops import unary_union
from shapely.prepared import prep
t0 = time.time(); ICI = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(ICI, '..', '..', 'carte'); ORG = os.environ.get('CARTE_ORIGINE', '/home/claude/carte_origine')
X0, Z0, NX, NZ, G, T, CURB = -4480.0, -3200.0, 1221, 801, 8.0, 160.0, .16; TX, TZ = 61, 40; lit = lambda f: open(os.path.join(ORG, f), 'rb').read()
CATS = ['bat', 'trot', 'mark', 'rue', 'grand', 'pin', 'palm', 'shrub', 'lamp', 'park', 'sign', 'mur', 'rond', 'banc', 'ilot', 'cap', 'cont', 'bal', 'born']; PAS = dict(bat=20, trot=16, mark=16, rue=12, grand=12, pin=12, palm=12, shrub=12, lamp=12, park=8, sign=16, mur=6, rond=3, banc=16, cont=16, bal=12, born=12)
R = pickle.load(open('/tmp/retouches.pkl', 'rb')); D = json.load(open('/tmp/carte.json')); N, E, ronds, UU, RUE, TERRE = R['N'], R['E'], R['ronds'], R['UU'], R['RUE'], R['TERRE']; NE0 = len(D['E']); rng = random.Random(26); U = rng.uniform
O0 = [np.array(e['p']).reshape(-1, 2) for e in D['E']]; E0L = [LineString(q) for q in O0]; ET0 = STRtree(E0L); q_ = lambda e: np.array(e['q'], float).reshape(-1, 2)
ouverte = lambda e: e['lib'] and e['a'] != e['b']
CH = {i for i in range(len(E)) if i >= NE0 or len(q_(E[i])) != len(O0[i]) or np.abs(q_(E[i])-O0[i]).max() > .02 or not ouverte(E[i]) and O0[i][0][0] != O0[i][-1][0]} | set(R['FERME'])
# ---- relief
raw = zstandard.ZstdDecompressor().decompress(lit('reseau.bin')[8:], max_output_size=1 << 28); nj = struct.unpack('<I', raw[:4])[0]; J = json.loads(raw[4:4+nj]); o = 4+nj; P_ = []
for n in J['parts']: P_.append(raw[o:o+n]); o += n
Hp = np.frombuffer(P_[7], '<f4').reshape(NZ, NX); Hv = np.frombuffer(P_[8], '<f4').copy()
for k, v in R['rel'].items(): Hv[k] = v
def hs(x, z, A=Hp):
    a = min(max((x-X0)/G, 0), NX-1.001); b = min(max((z-Z0)/G, 0), NZ-1.001); i = int(a); j = int(b); u = a-i; v = b-j; h00 = A[j, i]; h11 = A[j+1, i+1]; h = A[j, i+1] if u >= v else A[j+1, i]
    return float(h00+(h-h00)*u+(h11-h)*v if u >= v else h00+(h11-h)*u+(h-h00)*v)
# ---- tuiles
vb = lit('ville.bin'); idx = np.frombuffer(vb[16:16+TX*TZ*12], '<u4').reshape(-1, 3); zd = zstandard.ZstdDecompressor(); TL = {}
for k in range(TX*TZ):
    a, n, m = map(int, idx[k])
    if a == 0: continue
    b = zd.decompress(vb[a:a+n], max_output_size=m); c = np.frombuffer(b[:len(CATS)*4], '<u4'); p = len(CATS)*4; t = {}
    for cat, q in zip(CATS, c): t[cat] = np.frombuffer(b[p:p+4*int(q)], '<f4').astype('<f4'); p += 4*int(q)
    TL[k] = t
AJ = {}; touche_t = set()
def tl(x, z):
    i, j = int((x-X0)//T), int((z-Z0)//T)
    return (j*TX+i, X0+i*T, Z0+j*T) if 0 <= i < TX and 0 <= j < TZ else (None, 0, 0)
def plus(k, cat, v): AJ.setdefault(k, {}).setdefault(cat, []).extend(v)
def put(cat, x, z, bx, by, bz, o, extra=()):
    k, ox, oz = tl(x, z)
    if k is not None: plus(k, cat, [bx[0], by[0], bz[0], o[0]-ox, bx[1], by[1], bz[1], o[1], bx[2], by[2], bz[2], o[2]-oz, *extra])
def yaw(cat, x, y, z, a, s=1.0, sy=None, extra=()): c, q = np.cos(a)*s, np.sin(a)*s; put(cat, x, z, (c, 0, -q), (0, sy or s, 0), (q, 0, c), (x, y, z), extra)
def rond(x, z, r):
    k, _, _ = tl(x, z)
    if k is not None: plus(k, 'rond', (x, z, r))
def mur(a, b, w, kd):
    a, b = np.array(a, float), np.array(b, float); n = max(1, int(np.hypot(*(b-a))//60)+1)
    for i in range(n):
        p, q = a+(b-a)*i/n, a+(b-a)*(i+1)/n; k, _, _ = tl(*((p+q)/2))
        if k is not None: plus(k, 'mur', (p[0], p[1], q[0], q[1], w, kd))
def parts(g): return [q for q in getattr(g, 'geoms', [g]) if q.geom_type == 'Polygon' and not q.is_empty]
# ---- emprises
COUR_ = box(-2910, -1728, -2790, -1580)
DISQ = unary_union([Point(r['c']).buffer(r['r']+r['h']+.35, 48) for r in ronds]); ILOT = [Point(r['c']).buffer(r['r']-r['h'], 32) for r in ronds]
VOIE = []      # bande roulee par les rues deplacees
for i in CH:
    e = E[i]
    if not ouverte(e): continue
    L = LineString(q_(e)); off = [e['v'][0]]*(e['f'][0] & 9 == 0)+[-e['v'][2]]*(e['f'][1] & 9 == 0)
    if L.length > .5 and off: VOIE.append(L.buffer(max(abs(v) for v in off)+1.35, cap_style='flat'))
PORT = [unary_union([LineString(q_(E[i])).buffer(4.3, cap_style='flat') for i in (12663, 12664)]+[Point(q_(E[12663])[-1]).buffer(4.3)])]      # acces du port a travers la promenade
VOIE = unary_union(VOIE); COUPE = PORT[0]; AIR = unary_union([DISQ, VOIE, COUPE])
ZP = lambda g: g.representative_point().x > 2900 and g.representative_point().y > 1250
TMUR = STRtree([LineString([(w[0], w[1]), (w[2], w[3])]) for w in D['M'] if abs(w[0]-w[2])+abs(w[1]-w[3]) > .1])
places = []
for g in R['places']:
    if ZP(g) or len(TMUR.query(g.buffer(-.8), predicate='intersects')) > 1 and g.area < 5000: continue      # terre-pleins du port et bas-cotes de la rocade : deja equipes
    g = g.difference(COUPE.buffer(.4)).difference(DISQ.buffer(.3))
    for p in parts(g.buffer(-1.0).buffer(1.0, join_style='round').simplify(.25)):
        if p.area > 45: places.append(p)
print('places', len(places), 'surface', int(sum(p.area for p in places)), 'rues a geometrie modifiee', len(CH)); PL = unary_union(places)
# ---- retrait de ce qui gene
pAIR, pDISQ, pCOUPE, pPL = prep(AIR), prep(DISQ), prep(COUPE), prep(PL.buffer(.2)); APARK = prep(unary_union([DISQ.buffer(.9), VOIE.buffer(.75), COUPE.buffer(.9), PL.buffer(.5)])); ret = {}
def garde(t, cat, f, n=None):
    a = t[cat].reshape(-1, PAS[cat])
    if not len(a): return
    m = f(a); ret[cat] = ret.get(cat, 0)+int((~m).sum()); t[cat] = a[m].reshape(-1)
for k, t in TL.items():
    i, j = k % TX, k//TX; ox, oz = X0+i*T, Z0+j*T; B = box(ox-8, oz-8, ox+T+8, oz+T+8)
    if not (pAIR.intersects(B) or pPL.intersects(B) or any(E0L[z].intersects(B) for z in CH if z < NE0)): continue
    def milieu(a): return shapely.points(a[:, 3]+ox+a[:, 0]*.5+a[:, 2]*.5, a[:, 11]+oz+a[:, 8]*.5+a[:, 10]*.5)
    def fm(a):
        p = milieu(a); idn = ET0.query_nearest(p, all_matches=False)[1]; s = np.array([z in CH for z in idn]); return ~(s | shapely.contains(DISQ, p) | shapely.contains(COUPE, p) | shapely.contains(PL, p))
    garde(t, 'mark', fm); pos = lambda a: shapely.points(a[:, 3]+ox, a[:, 11]+oz)
    for c in ('rue', 'grand', 'pin', 'palm', 'shrub', 'lamp', 'banc', 'born'): garde(t, c, lambda a: ~shapely.contains(AIR, pos(a)))
    garde(t, 'bal', lambda a: ~shapely.contains(AIR, shapely.points(a[:, 3]+ox+a[:, 0]*1.5, a[:, 11]+oz+a[:, 8]*1.5)))
    garde(t, 'rond', lambda a: ~(shapely.contains(AIR.buffer(.1), shapely.points(a[:, 0], a[:, 1])) & (a[:, 2] < 1.0)))
    garde(t, 'park', lambda a: ~np.array([APARK.contains(p) for p in shapely.points(a[:, 0], a[:, 2])]))
    garde(t, 'trot', lambda a: ~shapely.contains(COUPE.buffer(.3), shapely.points(a[:, 3]+ox+a[:, 0]*.5+a[:, 2]*.25, a[:, 11]+oz+a[:, 8]*.5+a[:, 10]*.25)))
    garde(t, 'mur', lambda a: ~((a[:, 5] == 3) & shapely.intersects(COUPE, shapely.linestrings(np.stack([a[:, :2], a[:, 2:4]], 1)))))
print('retires', ret, round(time.time()-t0), 's')
# ---- trottoir : bordure vers la chaussee, dalles vers l'interieur
def bordure(a, b, nin, wd, e0=0.0, e1=0.0, lip=0.0, s0=0.0):
    d = b-a; L = float(np.hypot(*d))
    if L < .12: return
    d = d/L; n = max(1, int(np.ceil(L/7.0)))
    for j in range(n):
        p, q = a+d*L*j/n, a+d*L*(j+1)/n; hp, hq = hs(*p), hs(*q); m = (p+q)/2+nin*wd; hi = hs(*m)-(hp+hq)/2
        put('trot', *((p+q)/2), (q[0]-p[0], hq-hp, q[1]-p[1]), (0, 1, 0), (nin[0]*wd, hi, nin[1]*wd), (p[0], hp, p[1]), (e0 if j == 0 else 0.0, e1 if j == n-1 else 0.0, (s0+L*j/n) % 600, lip))
def tour(anneau, wd, garde_, lip=0.0):      # anneau oriente ; l'interieur du polygone est a gauche (sens direct)
    P = np.array(anneau.coords)[:-1]; n = len(P); nx = np.roll(P, -1, 0)-P; L = np.hypot(*nx.T); u = nx/np.maximum(L, 1e-9)[:, None]; G_ = [garde_((P[k]+P[(k+1) % n])/2) for k in range(n)]; s = 0.0
    for k in range(n):
        if not G_[k]: s += L[k]; continue
        nin = np.array([-u[k, 1], u[k, 0]]); e = [0.0, 0.0]
        for z, (v, w, ok) in enumerate(((u[k-1], u[k], G_[k-1]), (u[k], u[(k+1) % n], G_[(k+1) % n]))):
            if ok: th = np.arctan2(v[0]*w[1]-v[1]*w[0], v @ w); e[z] = float(np.clip(wd*np.tan(th/2), -wd*1.2, wd*1.2))      # coupe d'onglet
        m_ = L[k]*.49; bordure(P[k], P[(k+1) % n], nin, wd, min(e[0], m_), -min(e[1], m_), lip, s); s += L[k]
def sens(p): return shapely.geometry.polygon.orient(p, 1.0)
# ---- dalle posee sur le relief
def nappe(g, mat, dy):
    for p in parts(g):
        if p.area < .05: continue
        x0, z0, x1, z1 = p.bounds; i0, i1, j0, j1 = int((x0-X0)//G), int((x1-X0)//G)+1, int((z0-Z0)//G), int((z1-Z0)//G)+1; h = Hp[j0:j1+1, i0:i1+1]; plat = h.max()-h.min() < .015
        C = []
        if plat:
            for i in range(int((x0-X0)//T), int((x1-X0)//T)+1):
                for j in range(int((z0-Z0)//T), int((z1-Z0)//T)+1): C.append(p.intersection(box(X0+i*T, Z0+j*T, X0+i*T+T, Z0+j*T+T)))
        else:
            pp = prep(p)
            for i in range(i0, i1):
                for j in range(j0, j1):
                    a, b, c, d = (X0+i*G, Z0+j*G), (X0+i*G+G, Z0+j*G), (X0+i*G+G, Z0+j*G+G), (X0+i*G, Z0+j*G+G)
                    for t in (Polygon([a, b, c]), Polygon([a, c, d])):
                        if pp.contains(t): C.append(t)
                        elif pp.intersects(t): C.append(p.intersection(t))
        for c in C:
            for q in parts(c):
                if q.area < .02: continue
                rs = [np.array(r.coords)[:-1] for r in [q.exterior]+list(q.interiors)]; V = np.vstack(rs); tri = ec.triangulate_float64(V, np.cumsum([len(r) for r in rs]).astype('u4')).reshape(-1, 3); k, ox, oz = tl(*q.representative_point().coords[0])
                if k is None: continue
                H = [hs(*v)+dy for v in V]
                for a, b, c_ in tri:
                    A, B, C_ = V[a], V[b], V[c_]; s = (C_[1]-A[1])*(B[0]-A[0])-(C_[0]-A[0])*(B[1]-A[1])      # composante verticale de (r-p) x (q-p)
                    for z in ((a, b, c_) if s > 0 else (a, c_, b)): plus(k, 'cap', (V[z][0]-ox, H[z], V[z][1]-oz, mat))
def ilot(p, kind):
    for q in parts(p):
        if q.interiors:      # le jeu ne connait que des contours simples : on coupe par les trous
            c = q.interiors[0].centroid; x0, z0, x1, z1 = q.bounds
            for b in (box(x0-1, z0-1, c.x, z1+1), box(c.x, z0-1, x1+1, z1+1)): ilot(q.intersection(b), kind)
            continue
        Q = np.array(q.exterior.coords)[:-1][::-1]; x0, z0, x1, z1 = q.bounds
        if q.area < 2: continue
        for i in range(int((x0-X0)//T), int((x1-X0)//T)+1):
            for j in range(int((z0-Z0)//T), int((z1-Z0)//T)+1):
                if 0 <= i < TX and 0 <= j < TZ and q.intersects(box(X0+i*T, Z0+j*T, X0+i*T+T, Z0+j*T+T)): plus(j*TX+i, 'ilot', [len(Q), kind, *Q.reshape(-1).tolist()])
# ---- acces du port : la promenade et les dalles s'ouvrent devant les voitures
nc = 0
for k, t in TL.items():
    i, j = k % TX, k//TX; ox, oz = X0+i*T, Z0+j*T
    if not pCOUPE.intersects(box(ox, oz, ox+T, oz+T)): continue
    I = t['ilot']; p = 0; out = []
    while p < len(I):
        n = int(I[p]); Q = I[p+2:p+2+2*n].reshape(-1, 2); g = Polygon(Q).buffer(0)
        if g.intersects(COUPE):
            nc += 1
            for q in parts(g.difference(COUPE)):
                if q.area > 2: V = np.array(sens(q).exterior.coords)[:-1][::-1]; out.extend([len(V), I[p+1], *V.reshape(-1).tolist()])
        else: out.extend(I[p:p+2+2*n].tolist())
        p += 2+2*n
    t['ilot'] = np.array(out, '<f4'); c = t['cap'].reshape(-1, 12); ga = []
    for v in c:
        q = Polygon([(v[0]+ox, v[2]+oz), (v[4]+ox, v[6]+oz), (v[8]+ox, v[10]+oz)])
        if q.area < .01 or v[3] in (0, 1) or not q.intersects(COUPE): ga.append(v); continue
        M = np.array([[v[0]+ox, v[2]+oz, 1], [v[4]+ox, v[6]+oz, 1], [v[8]+ox, v[10]+oz, 1]], float)
        try: pl = np.linalg.solve(M, np.array([v[1], v[5], v[9]], float))
        except np.linalg.LinAlgError: ga.append(v); continue
        for r in parts(q.difference(COUPE)):
            V = np.array(r.exterior.coords)[:-1]; tri = ec.triangulate_float64(V, np.array([len(V)], 'u4')).reshape(-1, 3)
            for a, b, c_ in tri:
                s = (V[c_][1]-V[a][1])*(V[b][0]-V[a][0])-(V[c_][0]-V[a][0])*(V[b][1]-V[a][1]); w = []
                for z in ((a, b, c_) if s > 0 else (a, c_, b)): w.extend((V[z][0]-ox, pl @ (V[z][0], V[z][1], 1), V[z][1]-oz, v[3]))
                ga.append(np.array(w, '<f4'))
    t['cap'] = np.array(ga, '<f4').reshape(-1)
hau = UU.union(unary_union([Polygon([(s[1], s[2]), (s[3], s[4]), (s[5], s[6])]) for s in D['S'] if s[0] in (2, 3)]).buffer(.02))
for g in parts(COUPE):
    P = np.array(sens(g).exterior.coords)[:-1]
    for k in range(len(P)):      # bordures des deux cotes de l'ouverture, seulement le long du trottoir coupe
        a, b = P[k], P[(k+1) % len(P)]; L = np.hypot(*(b-a)); n = max(1, int(L/2.0)); u = (b-a)/max(L, 1e-9); ext = np.array([u[1], -u[0]])
        for m in range(n):
            p, q = a+(b-a)*m/n, a+(b-a)*(m+1)/n
            if hau.contains(Point((p+q)/2+ext*.6)): bordure(q, p, ext, 1.0)
nappe(COUPE, 0, .004); print('acces du port : dalles ouvertes', nc)
# ---- giratoires : ilot borde, pelouse, palmiers, fleurs
VEG = []
for r, I in zip(ronds, ILOT):
    if not r['ilot']: continue
    c = np.array(r['c']); ri = r['r']-r['h']; tour(sens(I.exterior and I).exterior, 1.5, lambda p: True); nappe(I.buffer(-1.48, 32), 3, CURB); ilot(I, 3); n = max(4, int(ri*.75))
    for k in range(n): a = 2*np.pi*k/n; p = c+ri*.66*np.array([np.cos(a), np.sin(a)]); yaw('palm' if k % 2 == 0 else 'shrub', p[0], hs(*p)+CURB-.03, p[1], U(0, 6.28), U(.85, 1.05) if k % 2 == 0 else U(1.0, 1.5)); k % 2 or rond(*p, .32)
    for k in range(int(ri*2.2)): a = 2*np.pi*k/int(ri*2.2); p = c+ri*.40*np.array([np.cos(a), np.sin(a)]); yaw('shrub', p[0], hs(*p)+CURB-.03, p[1], U(0, 6.28), U(.75, 1.1))
    for k in range(3): a = 2*np.pi*k/3+.5; p = c+(ri-.9)*np.array([np.cos(a), np.sin(a)]); yaw('lamp', p[0], hs(*p)+CURB, p[1], np.pi/2-a); rond(*p, .14)
# ---- places et trottoirs elargis
VERT = []; np_ = dict(grandes=0, moyennes=0, petites=0); lam = STRtree([Point(x, z) for x, z in [(a[3]+X0+(k % TX)*T, a[11]+Z0+(k//TX)*T) for k, t in TL.items() for a in t['lamp'].reshape(-1, 12)]])
UB = UU.buffer(.9); pUB = prep(UB); EAU = TERRE.buffer(-1.6)
for g in places:
    g = sens(g); A = g.area; wd = 1.3; libre = lambda p: not pUB.contains(Point(p)); dec = []
    for r in [g.exterior]+list(g.interiors): tour(r, wd, libre)
    bord = [LineString([a, b]) for r in [g.exterior]+list(g.interiors) for a, b in zip(r.coords[:-1], r.coords[1:]) if libre(((a[0]+b[0])/2, (a[1]+b[1])/2))]; bl = unary_union([b.buffer(wd-.02, cap_style='flat') for b in bord]+[Point(b.coords[0]).buffer(.0) for b in bord]) if bord else None
    fond = g.buffer(.14) if not bord else g.difference(bl) if bl is not None else g; vert = []
    dedans = g.buffer(-4.6)
    if A > 420 and not dedans.is_empty:      # parterres plantes separes par des allees
        q = np.array(g.minimum_rotated_rectangle.exterior.coords); a, b = q[1]-q[0], q[2]-q[1]; a, b = (a, b) if np.hypot(*a) > np.hypot(*b) else (b, a); La, Lb = np.hypot(*a), np.hypot(*b); a, b = a/La, b/Lb; c0 = q[:4].mean(0); pa, pb = 17.5, 12.0
        for i in range(-int(La/2/pa)-1, int(La/2/pa)+2):
            for j in range(-int(Lb/2/pb)-1, int(Lb/2/pb)+2):
                m = c0+a*i*pa+b*j*pb; z = Polygon([m+a*s*(pa/2-1.7)+b*t_*(pb/2-1.7) for s, t_ in ((-1, -1), (1, -1), (1, 1), (-1, 1))]).intersection(dedans).buffer(-.8).buffer(.8, 4)
                for z in parts(z):
                    if z.area < 26: continue
                    vert.append(z); cz = np.array(z.representative_point().coords[0]); yaw('grand' if (i+j) % 3 == 0 else 'palm', cz[0], hs(*cz)+CURB-.05, cz[1], U(0, 6.28), U(.85, 1.08)); rond(*cz, .38); zr = z.buffer(-.7)
                    if zr.geom_type == 'Polygon' and not zr.is_empty:
                        L = zr.exterior
                        for s in np.arange(.6, L.length, 1.9): p = L.interpolate(s+U(-.3, .3)); yaw('shrub', p.x, hs(p.x, p.y)+CURB-.03, p.y, U(0, 6.28), U(.55, .85))
                    for sg in (-1, 1):      # bancs tournes vers l'allee
                        p = m+b*sg*(pb/2-1.0)
                        if (i+j) % 2 == 0 and g.buffer(-3).contains(Point(p)): yaw('banc', p[0], hs(*p)+CURB, p[1], np.arctan2(-b[0]*sg, -b[1]*sg), 1.0, None, (0, 0, 0, 0)); rond(*p, .6)
                    p = m+a*(pa/2)+b*(pb/2)
                    if (i+j) % 2 and g.buffer(-3).contains(Point(p)): yaw('lamp', p[0], hs(*p)+CURB, p[1], np.arctan2(a[0], a[1])); rond(*p, .14)
    if vert: V_ = unary_union(vert); VERT.append(V_); nappe(V_, 3, CURB+.012); fond = fond.difference(V_)
    nappe(fond, 2, CURB-.006); ilot(g, 10*13+4); np_['grandes' if vert else 'moyennes' if A > 150 else 'petites'] += 1
    for L in bord:      # alignement le long de la chaussee
        if L.length < 6: continue
        a, b = map(np.array, L.coords); u = (b-a)/L.length; nin = np.array([-u[1], u[0]]); s = 3.0; k = 0
        while s < L.length-2.5:
            p = a+u*s+nin*.95
            if g.buffer(-.75).contains(Point(p)):
                if k % 3 == 1 and lam.query_nearest(Point(p), max_distance=16).size == 0: yaw('lamp', p[0], hs(*p)+CURB, p[1], np.arctan2(-nin[0], -nin[1])); rond(*p, .14)
                elif A > 90: sz = U(.86, 1.15); yaw('rue', p[0], hs(*p)+CURB, p[1], U(0, 6.28), sz, sz*U(.95, 1.1)); rond(*p, .25)
            s += 8.5; k += 1
print('places', np_, round(time.time()-t0), 's')
# ---- promenade du front de mer et ilot de l'Emir : parterres, palmiers, bancs
AX = np.frombuffer(P_[6], '<f4').reshape(-1, 4)
L1 = []; n1 = min((n for e in E if e['t'] == 1 for n in (e['a'], e['b'])), key=lambda n: np.hypot(N[n][0]+2790, N[n][1]+2514)); vu = set()
while len(L1) < 400:      # la rocade commence avant l'axe enregistre : on suit ses rues depuis le bout nord
    i = next((i for i, e in enumerate(E) if e['t'] == 1 and i not in vu and n1 in (e['a'], e['b'])), None)
    if i is None: break
    vu.add(i); q = q_(E[i]); q = q if E[i]['a'] == n1 else q[::-1]; L1 += [tuple(p) for p in (q if not L1 else q[1:])]; n1 = E[i]['b'] if E[i]['a'] == n1 else E[i]['a']
L1 = LineString(L1); S1 = L1.project(Point(AX[0, :2]))
def rocade(s, v):
    if s < -64 and S1+s+64 > 1: a, b = (np.array(L1.interpolate(S1+s+64+z).coords[0]) for z in (-.8, .8)); d = (b-a)/np.hypot(*(b-a)); return (a+b)/2+np.array([-d[1], d[0]])*v, d
    f = min(max((s+64)/16, 0), len(AX)-1.001); i = int(f); t = f-i; p = AX[i, :2]*(1-t)+AX[i+1, :2]*t; d = AX[i, 2:]*(1-t)+AX[i+1, 2:]*t; d = d/np.hypot(*d); return p+np.array([-d[1], d[0]])*v, d
def fleurs(z, pas, a, b):
    zr = z.buffer(-.65)
    if zr.geom_type == 'Polygon' and not zr.is_empty:
        for s in np.arange(.5, zr.exterior.length, pas): p = zr.exterior.interpolate(s); yaw('shrub', p.x, hs(p.x, p.y)+CURB-.03, p.y, U(0, 6.28), U(a, b))
PAV = unary_union([Polygon([(s[1], s[2]), (s[3], s[4]), (s[5], s[6])]).buffer(.03) for s in D['S'] if s[0] == 2]).buffer(-1.5); pPAV = prep(PAV); OBS = STRtree([Point(r[0], r[1]).buffer(r[2]) for r in D['R']]); LIEU = STRtree([Point(l[1], l[2]) for l in D['lieux']]); npr = 0
for k, s in enumerate(np.arange(-420.0, 10020.0, 21.0)):
    c, d = rocade(s, -68.5); n = np.array([-d[1], d[0]]); m = k % 4; z = Polygon([c+d*a*7.6+n*b*(5.6 if m != 2 else 4.2) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]).buffer(-1.2).buffer(1.2, 6) if m in (0, 2) else Point(c).buffer(5.2, 10) if m == 3 else Point(c).buffer(6.0)
    if not pPAV.contains(z) or AIR.intersects(z.buffer(3)) or COUR_.intersects(z.buffer(2)) or len(OBS.query(z, predicate='intersects')) or len(TMUR.query(z, predicate='intersects')) or LIEU.query_nearest(Point(c), max_distance=14).size: continue
    npr += 1
    if m == 1:      # petite place : quatre bancs autour d'un arbre
        yaw('grand', c[0], hs(*c)+CURB-.05, c[1], U(0, 6.28), .95); rond(*c, .4)
        for a in range(4): t = a*np.pi/2+.78; p = c+3.4*np.array([np.cos(t), np.sin(t)]); yaw('banc', p[0], hs(*p)+CURB, p[1], np.arctan2(-np.cos(t), -np.sin(t))+np.pi, 1.0, None, (0, 0, 0, 0)); rond(*p, .6)
        continue
    nappe(z, 3, CURB+.014); VERT.append(z); fleurs(z, 1.6, .6, .95)
    for a in ((-4.4, 4.4) if m != 3 else (0.0,)): p = c+d*a; yaw('palm', p[0], hs(*p)+CURB-.04, p[1], U(0, 6.28), U(.9, 1.1)); rond(*p, .34)
    for b in (-1, 1): p = c+n*b*(7.2 if m == 0 else 6.4); yaw('banc', p[0], hs(*p)+CURB, p[1], np.arctan2(-n[0]*b, -n[1]*b), 1.0, None, (0, 0, 0, 0)); rond(*p, .6)
for r, I in zip(ronds, ILOT):
    if r['ilot']: continue
    c = np.array(r['c']); ri = r['r']-r['h']-2.2      # place de l'Emir : huit parterres en couronne autour d'un rond central
    for k in range(8):
        t = np.linspace((k+.12)*np.pi/4, (k+.88)*np.pi/4, 9); z = Polygon(np.vstack([np.c_[c[0]+(ri-2.2)*np.cos(t), c[1]+(ri-2.2)*np.sin(t)], np.c_[c[0]+ri*.50*np.cos(t[::-1]), c[1]+ri*.50*np.sin(t[::-1])]])).buffer(-.5).buffer(.5); nappe(z, 3, CURB+.014); VERT.append(z); fleurs(z, 1.5, .6, .9); a = (k+.5)*np.pi/4; p = c+ri*.70*np.array([np.cos(a), np.sin(a)]); yaw('palm' if k % 2 else 'grand', p[0], hs(*p)+CURB-.04, p[1], U(0, 6.28), .95); rond(*p, .36)
        a = k*np.pi/4; p = c+ri*.86*np.array([np.cos(a), np.sin(a)]); yaw('lamp', p[0], hs(*p)+CURB, p[1], np.pi/2-a+np.pi); rond(*p, .14)
    for k in range(6): a = k*np.pi/3+.3; p = c+ri*.40*np.array([np.cos(a), np.sin(a)]); yaw('banc', p[0], hs(*p)+CURB, p[1], np.pi/2-a, 1.0, None, (0, 0, 0, 0)); rond(*p, .6)
print('promenade', npr, 'amenagements')
# ---- emplacement des panneaux : a droite de chaque entree, sur le trottoir
SOLIDE = prep(unary_union([UU, PL]).buffer(-.35))
for r in ronds:
    c = np.array(r['c']); r['pan'] = []
    for t, h in r['bras']:
        d = np.array([np.cos(t), -np.sin(t)]); dr = np.array([d[1], -d[0]]); ok = None      # dr : a droite en entrant (on roule vers -d)
        for f in (r['r']+r['h']+3.5, r['r']+r['h']+6.0, r['r']+r['h']+9.0, r['r']+r['h']+13.0):
            for v in np.arange(h*.6, h+9.0, .4):
                p = c+d*f+dr*v
                if SOLIDE.contains(Point(p)): ok = p; break
            if ok is not None: break
        if ok is not None: r['pan'].append([round(float(ok[0]), 2), round(float(ok[1]), 2), round(float(d[0]), 3), round(float(d[1]), 3)]); rond(*ok, .1)
print('panneaux', sum(len(r['pan']) for r in ronds), 'bras', sum(len(r['bras']) for r in ronds))
# ---- esplanade rendue aux pietons : bornes aux deux bouts
for i in R['FERME']:
    q = O0[i]; L = LineString(q); h = E[i]['h']
    for s in (min(9.0, L.length*.25), max(L.length-9.0, L.length*.75)):
        p = np.array(L.interpolate(s).coords[0]); d = np.array(L.interpolate(s+.5).coords[0])-np.array(L.interpolate(s-.5).coords[0]); d /= np.hypot(*d); n = np.array([-d[1], d[0]])
        for v in np.arange(-h, h+.1, 1.5): z = p+n*v; yaw('born', z[0], hs(*z)+(CURB if PL.contains(Point(z)) else 0), z[1], 0.0); rond(*z, .09)
# ---- garde-corps du bord de mer
ng = 0
for r in R['rive']:
    P = np.array(r, float)
    for a, b in zip(P[:-1], P[1:]):
        if AIR.contains(Point((a+b)/2)): continue
        d = b-a; l = np.hypot(*d); y = max(hs(*a), -.3)+(CURB if PL.contains(Point(a)) or UU.contains(Point(a)) else .02); put('bal', *a, (d[0]/3.0, 0, d[1]/3.0), (0, 1, 0), (-d[1]/l, 0, d[0]/l), (a[0], y, a[1])); ng += 1
    for i in range(0, len(P)-1, 8): mur(P[i], P[min(i+8, len(P)-1)], 0, 3)
print('garde-corps', ng)
# ---- marquages des rues modifiees
deg = np.zeros(len(N), int); wn = np.zeros(len(N)); RN = {}
for e in E:
    if not ouverte(e): continue
    for n in (e['a'], e['b']): deg[n] += 1; wn[n] = max(wn[n], e['h'])
def polyat(P, cs, s): i = min(max(np.searchsorted(cs, s)-1, 0), len(P)-2); d = P[i+1]-P[i]; L = cs[i+1]-cs[i]; return P[i]+d*(s-cs[i])/max(L, 1e-6), d/max(L, 1e-6)
def mark(P, cs, a, b, v, wd, kind, step=8.0):
    n = max(1, int(np.ceil((b-a)/step)))
    for i in range(n):
        s0, s1 = a+(b-a)*i/n, a+(b-a)*(i+1)/n; p, d = polyat(P, cs, s0+1e-3); q, d2 = polyat(P, cs, s1-1e-3); p = p+np.array([-d[1], d[0]])*v; q = q+np.array([-d2[1], d2[0]])*v; hp, hq = hs(*p), hs(*q); L = np.hypot(*(q-p))
        if L < .05: continue
        dd = (q-p)/L; rt = np.array([-dd[1], dd[0]]); m = (p+q)/2; hr = hs(*(m+rt*wd*.5))-hs(*(m-rt*wd*.5)); put('mark', *m, (q[0]-p[0], hq-hp, q[1]-p[1]), (0, 1, 0), (rt[0]*wd, hr, rt[1]*wd), (p[0]-rt[0]*wd*.5, hp-hr*.5+.012, p[1]-rt[1]*wd*.5), (kind, (s0-a) % 600, 0, 0))
anneau = set()
for i, e in enumerate(E):
    if ouverte(e) and (e['f'][0] & 4 or e['f'][1] & 4): anneau |= {e['a'], e['b']}
for i in sorted(CH):
    e = E[i]
    if not ouverte(e): continue
    P = q_(e); P = P[np.r_[True, np.hypot(*np.diff(P, axis=0).T) > .01]]; cs = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; L = cs[-1]; h = e['h']; ty = e['t']; a, b = e['a'], e['b']
    if e['f'][0] & 4 or e['f'][1] & 4: mark(P, cs, 0, L, 2*h*0-h+.45, .14, 1, 3.0) if False else None; continue
    if ty not in (0, 2, 3): continue
    ea, eb = (min(wn[n]+3.5, L*.4) if deg[n] > 2 else 1.0 for n in (a, b))
    if ty == 0: ea, eb = min(ea, 6.5), min(eb, 6.5)
    if h >= 3.1 and L-ea-eb > 6:
        if h >= 8.6:
            mark(P, cs, ea, L-eb, -.12, .12, 1); mark(P, cs, ea, L-eb, .12, .12, 1)
            for sg in (1, -1): mark(P, cs, ea, L-eb, sg*3.4, .12, 0)
        else: mark(P, cs, ea, L-eb, 0, .12, 0 if ty != 3 else 1)
    for end, E0, n in ((0, ea, a), (1, eb, b)):
        if n in anneau:      # cedez le passage a l'entree de l'anneau, passage pieton en retrait
            s = 5.15 if end == 0 else L-5.15; sg = -1 if end == 0 else 1
            if L < 14: continue
            w = min(h, 7.0); p, d = polyat(P, cs, s); rt = np.array([-d[1], d[0]])*sg
            for v in np.arange(.5, w-.3, .95): z = p+rt*v; yy = hs(*z)+.012; x = np.array([rt[0], rt[1]])*.55; f = d*.34; put('mark', *z, (x[0], 0, x[1]), (0, 1, 0), (-x[1]/.55*.34, 0, x[0]/.55*.34), (z[0]-x[0]/2+x[1]/.55*.17, yy, z[1]-x[1]/2-x[0]/.55*.17), (1, 0, 0, 0))
            if L > 24 and ty == 2: s = 9.6 if end == 0 else L-9.6; mark(P, cs, s-1.6, s+1.6, 0, 2*w-1.2, 2, 10)
        elif ty == 2 and L > 34 and deg[n] > 2:
            s = E0-1.2 if end == 0 else L-E0+1.2; mark(P, cs, max(.2, s-1.6), min(L-.2, s+1.6), 0, 2*h-1.2, 2, 10); s2 = s+3.0 if end == 0 else L-E0-1.8; mark(P, cs, s2-.2, s2+.2, (h/2) if end == 1 else -(h/2), h-.4, 1, 10)
for r in ronds:      # filet blanc autour de l'ilot
    k = int(2*np.pi*(r['r']-r['h']+.4)/2.2); rr = r['r']-r['h']+.4; t = np.linspace(0, 2*np.pi, k+1); P = np.c_[r['c'][0]+rr*np.cos(t), r['c'][1]-rr*np.sin(t)]; cs = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; mark(P, cs, 0, cs[-1], 0, .14, 1, 2.2)
# ---- ecriture des tuiles
cx = zstandard.ZstdCompressor(level=15); nid = np.zeros((TX*TZ, 3), '<u4'); blob = []; base = 16+TX*TZ*12; pos = base
for k in range(TX*TZ):
    if k not in TL and k not in AJ: continue
    t = TL.get(k, {c: np.zeros(0, '<f4') for c in CATS}); a = [np.concatenate([t[c], np.array(AJ.get(k, {}).get(c, []), '<f4')]).astype('<f4') for c in CATS]; w = np.array([len(q) for q in a], '<u4').tobytes()+b''.join(q.tobytes() for q in a); z = cx.compress(w); nid[k] = [pos, len(z), len(w)]; blob.append(z); pos += len(z)
open(os.path.join(OUT, 'ville.bin'), 'wb').write(vb[:16]+nid.tobytes()+b''.join(blob)); print('ville.bin', round(pos/1e6, 1), 'Mo ajouts', {c: sum(len(v.get(c, [])) for v in AJ.values())//PAS.get(c, 12) for c in CATS if any(c in v for v in AJ.values())}, round(time.time()-t0), 's')
# ---- voies.bin : sens sans issue recalcules (1), bus conserves (2), giratoire (4), sens interdit (8)
NEe = len(E); V = np.array([list(e['v'][:6])+e['f'] for e in E], '<f4'); F = V[:, 6:8].astype(int)
for i, e in enumerate(E):
    for r in (0, 1):
        if ouverte(e) and not F[i, 1-r] & 4: F[i, r] &= ~1
adj = {}
for i, e in enumerate(E):
    if ouverte(e): adj.setdefault(e['a'], []).append(i); adj.setdefault(e['b'], []).append(i)
def dirs(e, r): p = q_(e)[::-1] if r else q_(e); a = p[1]-p[0]; b = p[-1]-p[-2]; return a/max(np.hypot(*a), 1e-6), b/max(np.hypot(*b), 1e-6)
K_ = [(i, r) for i, e in enumerate(E) if ouverte(e) for r in (0, 1) if not F[i, r] & 9]; KS = set(K_); DI = {k: dirs(E[k[0]], k[1]) for k in K_}; SU = {}
for k in K_:
    n = E[k[0]]['a' if k[1] else 'b']; SU[k] = [(x, 0 if E[x]['a'] == n else 1) for x in adj[n] if x != k[0] and (x, 0 if E[x]['a'] == n else 1) in KS and DI[k][1] @ DI[(x, 0 if E[x]['a'] == n else 1)][0] >= -.75]
libres = {k for k in K_ if E[k[0]]['t'] == 1 and len(adj[E[k[0]]['a' if k[1] else 'b']]) == 1}; cul = set(libres)
while True:
    nv = {k for k in K_ if k not in cul and SU[k] and all(q in cul for q in SU[k])}
    if not nv: break
    cul |= nv
for k in cul: F[k[0], k[1]] |= 1
bus = {k for k in K_ if k not in cul and (F[k[0], k[1]] & 2)}
while True:
    nv = {k for k in bus if not any(q in bus for q in SU[k])}
    if not nv: break
    bus -= nv
for i in range(NEe):
    for r in (0, 1): F[i, r] = F[i, r] & ~2 | (2 if (i, r) in bus else 0)
V[:, 6:8] = F; open(os.path.join(OUT, 'voies.bin'), 'wb').write(V.tobytes()); print('sens sans issue', len(cul), 'bus', len(bus), 'giratoire', int((F & 4 > 0).sum()))
# ---- reseau.bin
pts = []; off = [0]
for e in E: q = q_(e); pts.append(q); off.append(off[-1]+len(q))
pts = np.vstack(pts).astype('<f4'); en = np.array([[e['a'], e['b']] for e in E], '<i4'); ea = np.array([e['ea'] for e in E], '<f4'); se = np.array([9 if not ouverte(e) and i != 0 and e['a'] == e['b'] or i in R['FERME'] else 1 if e['f'][0] & 4 and e['f'][1] & 8 else -1 if e['f'][1] & 4 and e['f'][0] & 8 else 0 for i, e in enumerate(E)], '<i4')
J.update(nn=len(N), ne=NEe, np=len(pts), feux=[q for q in J['feux'] if q not in set(R['feux_off'])], ronds=[dict(c=r['c'], r=r['r'], h=r['h'], n=r['nom'], b=r['bras'], i=r['ilot'], p=r['pan']) for r in ronds]); pa = [np.array(N, '<f4').tobytes(), en.tobytes(), ea.tobytes(), np.array(off, '<i4').tobytes(), pts.tobytes(), P_[5], P_[6], P_[7], Hv.astype('<f4').tobytes(), b'', se.tobytes(), b'']
dep = 0
for q in J['places']:      # une adresse posee sur un carrefour devenu giratoire recule au bord d'une rue voisine
    p = Point(q['x'], q['z'])
    for r in ronds:
        d = np.array([q['x']-r['c'][0], q['z']-r['c'][1]]); l = np.hypot(*d); R1 = r['r']+r['h']+1.0
        if l < R1: d = d/max(l, .01); q['x'], q['z'] = float(r['c'][0]+d[0]*R1), float(r['c'][1]+d[1]*R1); dep += 1
J['parts'] = [len(p) for p in pa]; js = json.dumps(J, ensure_ascii=False).encode(); rw = struct.pack('<I', len(js))+js+b''.join(pa); open(os.path.join(OUT, 'reseau.bin'), 'wb').write(struct.pack('<4sI', b'DZR1', len(rw))+cx.compress(rw)); print('reseau.bin rues', NEe, 'noeuds', len(N), 'feux', len(J['feux']), 'adresses deplacees', dep, 'sens uniques', int((abs(se) == 1).sum()))
# ---- sol.png et plan.png
sol = cv2.imread('/tmp/sol_retouche.png'); K2 = sol.shape[1]/9760.0
def peint(im, g, col, k):
    for q in parts(g): cv2.fillPoly(im, [np.int32((np.array(r.coords)-[X0, Z0])*k*16-8) for r in [q.exterior]+list(q.interiors)], col, cv2.LINE_8, 4)
peint(sol, COUPE, (0, 0, 90), K2); [peint(sol, p.buffer(-1.9), (255, 0, 255), K2) for p in places]; [peint(sol, v.buffer(-1.4), (0, 255, 255), K2) for v in VERT]; [peint(sol, i.buffer(-2.1), (0, 255, 255), K2) for r, i in zip(ronds, ILOT) if r['ilot']]      # en retrait : sous les dalles, et jamais de couleur qui deborde sur la chaussee
cv2.imwrite(os.path.join(OUT, 'sol.png'), sol)
pl = cv2.imread(os.path.join(ORG, 'plan.png')); K3 = pl.shape[1]/9760.0
for i in CH:
    if i < NE0: cv2.polylines(pl, [np.int32((O0[i]-[X0, Z0])*K3*16)], False, (196, 214, 224), 5, cv2.LINE_AA, 4)
for p in places: peint(pl, p, (150, 196, 158) if p.area > 420 else (196, 214, 224), K3)
for i in sorted({int(z) for i in CH for z in ET0.query(LineString(q_(E[i])).buffer(8)) if ouverte(E[z])} | {i for i in CH if ouverte(E[i])}):
    e = E[i]; c, w = ((84, 190, 255), 7) if e['t'] == 1 else ((150, 216, 250), 4) if e['t'] in (2, 6, 3, 4, 7, 8) else ((232, 240, 244), 2); cv2.polylines(pl, [np.int32((q_(e)-[X0, Z0])*K3*16)], False, c, w, cv2.LINE_AA, 4)
for r in ronds: cv2.circle(pl, tuple(np.int32((np.array(r['c'])-[X0, Z0])*K3)), int((r['r']-r['h'])*K3), (120, 168, 128), -1, cv2.LINE_AA)
cv2.imwrite(os.path.join(OUT, 'plan.png'), pl); print('fini', round(time.time()-t0), 's')
