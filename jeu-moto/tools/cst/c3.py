# Constantine 3 : carte des sols, plan, immeubles, murs, arbres, lampadaires, marquages, tabliers, puis fichiers du jeu (carte/cst/).
from base import *
import pickle, struct, zstandard, random, cv2, hashlib, collections, time
from shapely.geometry import Polygon, LineString, Point, MultiPoint, shape, box
from shapely.ops import unary_union, triangulate, transform as stf
from shapely.strtree import STRtree; from shapely.prepared import prep
from glbr import Glb
t0 = time.time(); os.makedirs(OUT, exist_ok=True)
g = pickle.load(open(W + 'g1.pkl', 'rb')); N, E, D = g['N'], g['E'], g['D']; gz = np.load(W + 'grid.npz'); Hp = gz['Hp'].astype('f8'); CURB = 0.16
CATS = ['bat', 'trot', 'mark', 'rue', 'grand', 'pin', 'palm', 'shrub', 'lamp', 'park', 'sign', 'mur', 'rond', 'banc', 'ilot', 'cap', 'cont', 'bal', 'born']; NT = (int((X1 - X0) / T), int((Z1 - Z0) / T)); TL = {}
def hs(x, z):      # meme interpolation que le jeu (deux triangles par case)
    a = min(max((x - X0) / G, 0), NX - 1.001); b = min(max((z - Z0) / G, 0), NZ - 1.001); i = int(a); j = int(b); u = a - i; v = b - j; h00 = Hp[j, i]; h11 = Hp[j + 1, i + 1]; h = Hp[j, i + 1] if u >= v else Hp[j + 1, i]
    return float(h00 + (h - h00) * u + (h11 - h) * v if u >= v else h00 + (h11 - h) * u + (h - h00) * v)
def tl(x, z):
    k = (int((x - X0) // T), int((z - Z0) // T))
    if not (0 <= k[0] < NT[0] and 0 <= k[1] < NT[1]): return None, 0, 0
    if k not in TL: TL[k] = {c: [] for c in CATS}
    return TL[k], X0 + k[0] * T, Z0 + k[1] * T
def put(cat, x, z, bx, by, bz, o, extra=()):
    t, ox, oz = tl(x, z)
    if t is not None: t[cat].extend([bx[0], by[0], bz[0], o[0] - ox, bx[1], by[1], bz[1], o[1], bx[2], by[2], bz[2], o[2] - oz]); t[cat].extend(extra)
def yaw(cat, x, y, z, a, s=1.0, sy=None, extra=()):
    c, q = np.cos(a) * s, np.sin(a) * s; put(cat, x, z, (c, 0, -q), (0, sy or s, 0), (q, 0, c), (x, y, z), extra)
def rond(x, z, r):
    t, _, _ = tl(x, z)
    if t is not None: t['rond'].extend((x, z, r))
def mur(a, b, w, k):
    n = max(1, int(np.hypot(*(b - a)) // 60) + 1)
    for i in range(n):
        p, q = a + (b - a) * i / n, a + (b - a) * (i + 1) / n; m = (p + q) / 2; t, _, _ = tl(m[0], m[1])
        if t is not None: t['mur'].extend((p[0], p[1], q[0], q[1], w, k))
def cap(A, B, C, mat):      # triangle vu de dessus
    A, B, C = np.array(A, float), np.array(B, float), np.array(C, float)
    if np.cross(C - A, B - A)[1] < 0: B, C = C, B
    m = (A + B + C) / 3; t, ox, oz = tl(m[0], m[2])
    if t is not None:
        for p in (A, B, C): t['cap'].extend((p[0] - ox, p[1], p[2] - oz, mat))
for i_ in range(NT[0]):
    for j_ in range(NT[1]): TL[(i_, j_)] = {c: [] for c in CATS}      # toutes les tuiles existent : le sol est dessine partout
rng = random.Random(7); U = rng.uniform
# ---------------- masques a 0,5 m
S = 2; MW, MH = int((X1 - X0) * S), int((Z1 - Z0) * S); px = lambda Q: np.int32(np.round((np.asarray(Q, float) - [X0, Z0]) * S * 16))
road = np.zeros((MH, MW), 'u1'); side = np.zeros((MH, MW), 'u1'); big = np.zeros((MH, MW), 'u1')
def runs(m):
    out = []; k = 0; n = len(m)
    while k < n:
        if not m[k]: k += 1; continue
        j = k
        while j + 1 < n and m[j + 1]: j += 1
        out.append((k, j)); k = j + 1
    return out
for e in E:
    for a, b in runs(~(e['deck'] | e['gal'])):
        a, b = max(a - 1, 0), min(b + 1, len(e['P']) - 1)
        if b <= a: continue
        cv2.polylines(road, [px(e['P'][a:b + 1])], False, 255, int(round(2 * e['half'] * S)), cv2.LINE_AA, 4)
        if e['sw'] > 0: cv2.polylines(side, [px(e['P'][a:b + 1])], False, 255, int(round(2 * (e['half'] + e['sw']) * S)), cv2.LINE_AA, 4)
        if e['ty'] == 2: cv2.polylines(big, [px(e['P'][a:b + 1])], False, 255, int(round(2 * e['half'] * S)), cv2.LINE_AA, 4)
roadb = road > 127
# ---------------- emprises des batiments
EL = [LineString(e['P']).buffer(e['half'] + 0.4, cap_style=1) for e in E]; et = STRtree(EL)
gl = Glb(os.environ.get('CST_GLB', '/home/claude/cst/src/constantine.glb')); MON = ('theatre_regional', 'grande_poste', 'grand_hotel_cirta', 'hotel_de_ville', 'palais_culture_al_khalifa', 'gare_de_constantine', 'mosquee_emir_abdelkader', 'universite_emir_abdelkader', 'monument_aux_morts', 'telecabine_stations')
MF = pickle.load(open(W + 'monuments.pkl', 'rb')); mon_u = unary_union([p for n, p in MF.items() if 'esplanade' not in n]).buffer(0.8); mon_p = prep(mon_u)
B = []; ext = box(X0 + 6, Z0 + 6, X1 - 6, Z1 - 6); nmon = 0
for f in load('building'):
    c = np.array(f['geometry']['coordinates'][0]); P = Polygon(xz(c[:, 0], c[:, 1])).buffer(0)
    if P.is_empty or not ext.contains(P) or P.area < 14: continue
    for i in et.query(P):
        if EL[i].intersects(P): P = P.difference(EL[i])
    if P.geom_type != 'Polygon': P = max(getattr(P, 'geoms', [P]), key=lambda q: q.area) if not P.is_empty else P
    if P.is_empty or P.geom_type != 'Polygon' or P.area < 14: continue
    P = Polygon(P.exterior).simplify(0.5)
    if P.geom_type != 'Polygon' or P.area < 14 or len(P.exterior.coords) < 4: continue
    m = mon_p.intersects(P) and P.intersection(mon_u).area > 0.3 * P.area; nmon += m
    B.append((P, f['properties'], f['id'], m))
print('batiments', len(B), 'dont monuments', nmon, round(time.time() - t0))
bld = np.zeros((MH, MW), 'u1')
for P, _, _, _ in B: cv2.fillPoly(bld, [px(np.array(P.exterior.coords))], 255, cv2.LINE_8, 4)
# ---------------- carte des sols : R distance a la bordure x 20, V herbe, B dallage
sd = cv2.distanceTransform(road, cv2.DIST_L2, 5) / S
near = cv2.distanceTransform(255 - bld, cv2.DIST_L2, 5) / S < 4.5      # sol mineral autour du bati
pav = ((side > 127) | near) & ~roadb; gra = ~roadb & ~pav
half = lambda a: cv2.resize(a, (MW // 2, MH // 2), interpolation=cv2.INTER_AREA)
sol = np.dstack([half(np.clip(sd * 20, 0, 255).astype('u1')), half((gra * 255).astype('u1')), half((pav * 255).astype('u1'))]); cv2.imwrite(OUT + 'sol.png', sol[:, :, ::-1]); print('sol', sol.shape)
free = lambda x, z, r=0.0: (lambda i, j: 0 <= i < MH and 0 <= j < MW and not roadb[i, j] and not bld[i, j])(int((z - Z0) * S), int((x - X0) * S))
# ---------------- immeubles : une facade par cote d'emprise
FL, GR, CO, LW = 3.25, 4.35, 1.0, 8.6; nb = 0
P_C = [.17, .10, .13, .22, .20, .18]; P_M = [.22, .30, .10, .14, .13, .11]; P_O = [.20, .46, .09, .08, .09, .08]; GMIX = {0: [0, 0, 4, 1], 1: [1, 1, 1, 0], 2: [2, 2, 2, 3], 3: [3, 3, 5, 4], 4: [4, 4, 3, 5], 5: [5, 5, 4, 3]}
def pick(p, q):
    s = 0
    for i, a in enumerate(p):
        s += a
        if q < s: return i
    return len(p) - 1
ROOF = []
for P, pr, bid, ismon in B:
    I = np.array(P.exterior.coords)[:-1]
    if np.sum(I[:, 0] * np.roll(I[:, 1], -1) - I[:, 1] * np.roll(I[:, 0], -1)) > 0: I = I[::-1]      # sens tel que (-rz, rx) sorte du batiment
    m = len(I); c = np.array(P.centroid.coords[0]); r_ = random.Random(int(hashlib.md5(bid.encode()).hexdigest()[:8], 16))
    for k in range(m): mur(I[k], I[(k + 1) % m], 0, 0)
    if ismon: continue
    ar = P.area; ctr = float(np.clip(1.3 - np.hypot(c[0] - 200, c[1] + 580) / 520, 0, 1)); far = float(np.clip((np.hypot(c[0] - 100, c[1] - 200) - 900) / 900, 0, 1)); mix = [P_C[i] * ctr + (1 - ctr) * (P_M[i] * (1 - far) + P_O[i] * far) for i in range(6)]
    st = pick(mix, r_.random()); gs = GMIX[st][r_.randrange(4)]
    nf = r_.choice([1, 2, 2]) if ar < 70 else r_.choice([2, 2, 3, 3, 4]) if ar < 220 else r_.choice([3, 4, 4, 5, 5, 6]) if ar < 700 else r_.choice([4, 5, 5, 6, 7])
    if pr.get('num_floors'): nf = int(np.clip(pr['num_floors'], 1, 7))
    if pr.get('class') in ('industrial', 'warehouse', 'garage', 'garages', 'shed', 'retail'): nf = min(nf, 2)
    if ctr > 0.6: nf = min(nf, r_.choice([2, 3, 3, 4]))      # vieille ville : maisons basses
    ys = [hs(*q) for q in I]; lo, hi = min(ys), max(ys); y0 = hi + 0.02 if hi - lo <= 2.6 else lo + 0.72 * (hi - lo); pl = max(0.25, y0 - lo + 0.35)
    wh = r_.random(); tint = (1, 1, 1) if wh < .45 else r_.choice([(1.0, .965, .90), (.95, .97, 1.0), (1.0, .93, .84), (.93, .92, .90), (1.02, .95, .92)]); kk = r_.uniform(.90, 1.04); tint = tuple(v * kk for v in tint)
    sc = r_.uniform(.96, 1.05); seed = r_.randrange(1, 900); H = (GR + nf * FL + CO) * sc; Pp = prep(P); wmin = 1e9
    for k in range(m):
        p, q = I[k], I[(k + 1) % m]; l = float(np.hypot(*(q - p)))
        if l < 1.0: continue
        r = (q - p) / l; n = np.array([-r[1], r[0]]); mid = (p + q) / 2; w = 0.0
        w = 1e9      # profondeur : la plus petite largeur le long de la facade (jamais au-dela du mur d'en face)
        for u_ in ((0.5,) if l < 4 else (0.12, 0.5, 0.88)):
            o_ = p + r * l * u_; ray = LineString([o_ - n * 0.3, o_ - n * 60]).intersection(P); wk = 0.0
            if not ray.is_empty: wk = max((g_.length for g_ in getattr(ray, 'geoms', [ray]) if g_.geom_type == 'LineString' and g_.distance(Point(o_)) < 0.6), default=0.0)
            w = min(w, wk)
        Dp = float(np.clip(w * 0.5 + 0.25, 0.6, 14.0)); wmin = min(wmin, w if w > 0 else 1e9)
        cols = float(max(1, round(l / LW))) if l > 5.6 else l / LW
        put('bat', *mid, (r[0] * l, 0, r[1] * l), (0, H, 0), (n[0] * Dp, 0, n[1] * Dp), (p[0], y0, p[1]), (*tint, pl, st + 8 * gs, nf, seed + (0 if cols >= 1 else 1000), cols)); nb += 1
    if True:      # toit plein sur toute l'emprise : les boites des facades ne la couvrent pas toujours
        for tr_ in triangulate(P):
            if Pp.contains(tr_.representative_point()): a, b_, c_ = np.array(tr_.exterior.coords)[:3]; cap((a[0], y0 + H - 0.04, a[1]), (b_[0], y0 + H - 0.04, b_[1]), (c_[0], y0 + H - 0.04, c_[1]), 4)
print('facades', nb, round(time.time() - t0))
# ---------------- tabliers : dalle d'enrobe, rives et garde-corps ; liste pour le jeu
TAB = []
for d in D:
    P = d['P']; h = d['half']; n = len(P); dirs = np.gradient(P[:, :2], axis=0); dirs /= np.maximum(np.hypot(*dirs.T), 1e-6)[:, None]; R = np.c_[-dirs[:, 1], dirs[:, 0]]
    Lf = np.c_[P[:, 0] - R[:, 0] * h, P[:, 2] + 0.03, P[:, 1] - R[:, 1] * h]; Rt = np.c_[P[:, 0] + R[:, 0] * h, P[:, 2] + 0.03, P[:, 1] + R[:, 1] * h]
    for i in range(n - 1):
        cap(Lf[i], Rt[i], Rt[i + 1], 0); cap(Lf[i], Rt[i + 1], Lf[i + 1], 0)
        if not d['model']:
            for sdv, A in ((-1, Lf), (1, Rt)):      # rive et garde-corps en beton
                a, b = A[i], A[i + 1]; up = np.array([0, 1.0, 0]); dn = np.array([0, -0.9, 0]); t, ox, oz = tl((a[0] + b[0]) / 2, (a[2] + b[2]) / 2)
                if t is None: continue
                for q in ((a + dn, b + dn, b + up), (a + dn, b + up, a + up)):
                    for wnd in (q, q[::-1]):
                        for p in wnd: t['cap'].extend((p[0] - ox, p[1], p[2] - oz, 4))
            a, b, c_, d_ = Lf[i] - [0, 0.9, 0], Rt[i] - [0, 0.9, 0], Rt[i + 1] - [0, 0.9, 0], Lf[i + 1] - [0, 0.9, 0]; t, ox, oz = tl((a[0] + c_[0]) / 2, (a[2] + c_[2]) / 2)      # sous-face
            if t is not None:
                for q in ((a, c_, b), (a, d_, c_)):
                    for p in q: t['cap'].extend((p[0] - ox, p[1], p[2] - oz, 4))
    TAB.append(dict(e=int(d['e']), g=int(d.get('gal', False)), h=round(h, 2), p=[round(float(v), 2) for v in P.reshape(-1)]))
# ---------------- marquages : axe des rues a double sens, voies des grands axes
def mark(e, v, wd, kind, step=5.0):
    P, y = e['P'], e['y']; cs = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; L = cs[-1]
    if L < 24: return
    a, b = 9.0, L - 9.0; n = max(1, int(np.ceil((b - a) / step)))
    for i in range(n):
        s0, s1 = a + (b - a) * i / n, a + (b - a) * (i + 1) / n; pq = []
        for s in (s0, s1):
            k = min(max(np.searchsorted(cs, s) - 1, 0), len(P) - 2); dd = (P[k + 1] - P[k]) / max(cs[k + 1] - cs[k], 1e-6); u = (s - cs[k]) / max(cs[k + 1] - cs[k], 1e-6); pq.append((P[k] + (P[k + 1] - P[k]) * u + np.array([-dd[1], dd[0]]) * v, y[k] + (y[k + 1] - y[k]) * u))
        (p, hp_), (q, hq_) = pq; Lq = np.hypot(*(q - p))
        if Lq < .05: continue
        dd = (q - p) / Lq; rt = np.array([-dd[1], dd[0]]); m = (p + q) / 2
        put('mark', *m, (q[0] - p[0], hq_ - hp_, q[1] - p[1]), (0, 1, 0), (rt[0] * wd, 0, rt[1] * wd), (p[0] - rt[0] * wd * .5, hp_ + .02, p[1] - rt[1] * wd * .5), (kind, s0 % 600, 0, 0))
for e in E:
    if e['cls'] == 'service': continue
    if e['ow'] == 0 and (e['ty'] == 2 or e['half'] >= 2.9): mark(e, 0.0, 0.14, 1 if e['ty'] == 2 else 0)
    if e['ow'] != 0 and e['half'] >= 3.6: mark(e, 0.0, 0.14, 3)
    if e['cls'] == 'trunk': mark(e, e['half'] - 0.3, 0.14, 1); mark(e, -e['half'] + 0.3, 0.14, 1)
# ---------------- lampadaires le long des axes
nl = 0
for e in E:
    if not (e['ty'] in (2, 6) or (e['sw'] > 0 and e['cls'] != 'service')): continue
    P = e['P']; cs = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; st_ = 34.0 if e['ty'] == 2 else 46.0; s = 12.0; sg = 1
    while s < cs[-1] - 10:
        k = min(max(np.searchsorted(cs, s) - 1, 0), len(P) - 2)
        if not e['deck'][k] and not e['gal'][k]:
            dd = (P[k + 1] - P[k]) / max(cs[k + 1] - cs[k], 1e-6); nn = np.array([-dd[1], dd[0]]) * sg; p = P[k] + dd * (s - cs[k]) + nn * (e['half'] + 0.7)
            if free(*p): yaw('lamp', p[0], hs(*p), p[1], np.arctan2(-nn[0], -nn[1])); rond(p[0], p[1], .14); nl += 1
        s += st_; sg = -sg
# ---------------- vegetation : bois, landes, parcs, arbres isoles
def geoms(t, ok):
    out = []
    for f in load(t):
        p = f['properties']
        if not ok(p): continue
        gm = stf(lambda x, y, z=None: tuple(xz(np.asarray(x), np.asarray(y)).T), shape(f['geometry']))
        out.append((gm, p))
    return out
LAND = geoms('land', lambda p: True); nv = collections.Counter()
def scatter(poly, dens, cat, s0, s1, lim, slope=1.1):
    poly = poly.intersection(ext)
    if poly.is_empty: return
    n = min(int(poly.area * dens), lim); x0, z0, x1, z1 = poly.bounds; pp = prep(poly); k = 0; tries = 0
    while k < n and tries < n * 6:
        tries += 1; x, z = U(x0, x1), U(z0, z1)
        if not pp.contains(Point(x, z)) or not free(x, z): continue
        if abs(hs(x + 2, z) - hs(x - 2, z)) / 4 > slope or abs(hs(x, z + 2) - hs(x, z - 2)) / 4 > slope: continue
        s = U(s0, s1); yaw(cat, x, hs(x, z) - 0.05, z, U(0, 6.28), s, s * U(.9, 1.15))
        if cat != 'shrub': rond(x, z, .25)
        k += 1; nv[cat] += 1
for gm, p in LAND:
    if gm.geom_type in ('Polygon', 'MultiPolygon'):
        if p.get('subtype') == 'forest': scatter(gm, 1 / 85.0, 'pin', .9, 1.5, 2500)
        elif p.get('subtype') == 'shrub': scatter(gm, 1 / 70.0, 'shrub', .9, 1.6, 1500); scatter(gm, 1 / 900.0, 'pin', .8, 1.2, 200)
    elif gm.geom_type == 'Point' and p.get('class') == 'tree':
        x, z = gm.x, gm.y
        if X0 + 8 < x < X1 - 8 and Z0 + 8 < z < Z1 - 8 and free(x, z): s = U(.86, 1.2); yaw('rue', x, hs(x, z), z, U(0, 6.28), s, s * U(.95, 1.12)); rond(x, z, .25); nv['rue'] += 1
for gm, p in geoms('land_use', lambda p: p.get('class') in ('park', 'garden', 'grass', 'cemetery')):
    if gm.geom_type in ('Polygon', 'MultiPolygon'): scatter(gm, 1 / 260.0, 'grand' if p.get('class') == 'park' else 'rue', .9, 1.3, 160)
print('lampadaires', nl, 'vegetation', dict(nv), round(time.time() - t0))
# ---------------- lieux : monuments (principaux), puis adresses de quartier
ELn = [LineString(e['P']) for e in E]; etl = STRtree(ELn)
def spot(x, z, ok=(0, 2)):
    best = None
    for i in etl.query(Point(x, z).buffer(170)):
        e = E[i]
        if e['ty'] in ok and ELn[i].length > 26 and not e['deck'].any() and e['cls'] != 'trunk':
            d = ELn[i].distance(Point(x, z))
            if best is None or d < best[0]: best = (d, int(i))
    if best is None: return None
    l = ELn[best[1]]; e = E[best[1]]; s = float(np.clip(l.project(Point(x, z)), 10, l.length - 10)); a = np.array(l.interpolate(s - .5).coords[0]); b = np.array(l.interpolate(s + .5).coords[0]); d = (b - a) / np.hypot(*(b - a)); p = (a + b) / 2; r = np.array([-d[1], d[0]]); sg = 1 if np.dot(np.array([x, z]) - p, r) >= 0 else -1; q = p + r * sg * max(0.0, e['half'] - 1.1)
    return float(q[0]), float(q[1])
ctr = {}
for nd in gl.nodes(lambda n: True):
    v = np.vstack([p for _, p, _, _ in gl.tris(nd)]); ctr[nd['name']] = ((v[:, 0].min() + v[:, 0].max()) / 2, (v[:, 2].min() + v[:, 2].max()) / 2)
MAIN = [('محطة القطار', 'Gare de Constantine', 'gare_de_constantine'), ('المسرح الجهوي', 'Théâtre régional', 'theatre_regional'), ('البريد المركزي', 'Grande Poste', 'grande_poste'), ('فندق سيرتا', 'Hôtel Cirta', 'grand_hotel_cirta'), ('دار البلدية', 'Hôtel de ville', 'hotel_de_ville'), ('قصر الثقافة', 'Palais de la culture', 'palais_culture_al_khalifa'), ('مسجد الأمير عبد القادر', 'Mosquée Émir Abdelkader', 'mosquee_emir_abdelkader'), ('جامعة الأمير عبد القادر', 'Université Émir Abdelkader', 'universite_emir_abdelkader'), ('نصب الأموات', 'Monument aux morts', 'monument_aux_morts'), ('جسر سيدي مسيد', 'Pont Sidi M’Cid', 'sidi_mcid_tablier'), ('جسر القنطرة', 'Pont d’El Kantara', 'el_kantara_tablier'), ('جسر سيدي راشد', 'Pont Sidi Rached', 'sidi_rached_viaduc'), ('جسر صالح باي', 'Pont Salah Bey', 'salah_bey'), ('جسر الشلالات', 'Pont des Chutes', 'pont_des_chutes')]
PL = []
for ar_, fr_, nd in MAIN:
    if nd not in ctr: continue
    q = spot(*ctr[nd])
    if q and all(np.hypot(q[0] - o['x'], q[1] - o['z']) > 60 for o in PL): PL.append(dict(n=ar_, f=fr_, x=q[0], z=q[1], m=1, cx=float(ctr[nd][0]), cz=float(ctr[nd][1])))
kinds = ['مخبزة', 'صيدلية', 'مقهى', 'مطعم', 'مكتبة', 'عيادة', 'محل', 'عمارة', 'فندق', 'ورشة']; noms = ['الياسمين', 'البهجة', 'النور', 'السلام', 'الأمل', 'الوفاء', 'الصخر العتيق', 'القصبة', 'الرحمة', 'الزهرة', 'المنار', 'الفتح', 'النسيم', 'سيرتا', 'الجسور', 'الهضبة']
rg = random.Random(4); main = list(PL)
for k, o in enumerate(main):
    for r in range(3):
        for t_ in range(24):
            a = rg.uniform(0, 6.28); d = rg.uniform(110, 400); q = spot(o['cx'] + np.cos(a) * d, o['cz'] + np.sin(a) * d)
            if q and all(np.hypot(q[0] - u['x'], q[1] - u['z']) > 70 for u in PL): PL.append(dict(n=kinds[(k * 3 + r) % 10] + ' ' + noms[(k * 5 + r * 7) % 16], f='', d=o['n'], x=q[0], z=q[1], m=0)); break
# depart : devant la gare, dans l'axe de la rue
dq = next(o for o in PL if o['f'].startswith('Gare')); ie = min(range(len(E)), key=lambda i: ELn[i].distance(Point(dq['x'], dq['z']))); l = ELn[ie]; s = l.project(Point(dq['x'], dq['z'])); a = np.array(l.interpolate(max(s - 6, 0)).coords[0]); b = np.array(l.interpolate(min(s + 6, l.length)).coords[0]); dd = (b - a) / np.hypot(*(b - a))
pc_ = np.array(l.interpolate(max(s - 14, 2)).coords[0]); dep = [float(pc_[0] + dd[1] * -1.2), float(pc_[1] + dd[0] * 1.2), float(np.arctan2(-dd[0], -dd[1]))]
print('lieux', len(PL), 'depart', [round(v, 1) for v in dep])
# ---------------- fichiers
cx = zstandard.ZstdCompressor(level=15); idx = np.zeros((NT[0] * NT[1], 3), '<u4'); blob = b''; basep = 16 + NT[0] * NT[1] * 12
for (i, j), t in TL.items():
    a = [np.array(t[c], '<f4') for c in CATS]; raw = np.array([len(q) for q in a], '<u4').tobytes() + b''.join(q.tobytes() for q in a); z = cx.compress(raw); idx[j * NT[0] + i] = [basep + len(blob), len(z), len(raw)]; blob += z
open(OUT + 'ville.bin', 'wb').write(struct.pack('<4sIII', b'DZV1', NT[0], NT[1], len(CATS)) + idx.tobytes() + blob); print('ville.bin', round(len(blob) / 1e6, 1), 'Mo, tuiles', len(TL))
pts = []; off = [0]
for e in E: pts.append(e['P']); off.append(off[-1] + len(e['P']))
pts = np.vstack(pts).astype('<f4'); en = np.array([[e['a'], e['b']] for e in E], '<i4'); ea = np.array([[2 * (e['half'] + e['sw']) + 1.0, e['half'], max(e['sw'], 0.0), e['ty']] for e in E], '<f4')
ys = np.concatenate([e['y'] for e in E]).astype('<f4'); sens = np.array([e['ow'] for e in E], '<i4'); CI = pickle.load(open(W + 'circ.pkl', 'rb')); lim = CI['VIT'].astype('<i4')
J = dict(ville='constantine', x0=X0, z0=Z0, x1=X1, z1=Z1, T=T, G=G, sea=-50.0, nx=NX, nz=NZ, nn=len(N), ne=len(E), np=len(pts), places=PL, feux=CI['FX'], depart=dep, tabliers=TAB, trous=json.load(open(W + 'trous.json')), ponts=[], mosq=[0, 0])
Hq = (np.round(Hp * 128) / 128).astype('<f4'); e0 = np.zeros(0, '<f4')
parts = [N.astype('<f4').tobytes(), en.tobytes(), ea.tobytes(), np.array(off, '<i4').tobytes(), pts.tobytes(), e0.tobytes(), e0.tobytes(), Hq.tobytes(), Hq.tobytes(), ys.tobytes(), sens.tobytes(), lim.tobytes()]
J['parts'] = [len(p) for p in parts]; js = json.dumps(J, ensure_ascii=False).encode(); raw = struct.pack('<I', len(js)) + js + b''.join(parts); z = cx.compress(raw); open(OUT + 'reseau.bin', 'wb').write(struct.pack('<4sI', b'DZR1', len(raw)) + z); print('reseau.bin', round(len(z) / 1e6, 2), 'Mo')
# ce qui couvre le sol : dessous des ponts et voutes des galeries (abri de la pluie), une case = 2 m, altitude codee sur 8 bits
cv = np.zeros((int((Z1 - Z0) / 2), int((X1 - X0) / 2)), 'u1')
for d in D:
    P = d['P']; dr = np.gradient(P[:, :2], axis=0); dr /= np.maximum(np.hypot(*dr.T), 1e-6)[:, None]; R_ = np.c_[-dr[:, 1], dr[:, 0]] * d['half']; h_ = P[:, 2] + (6.0 if d.get('gal') else -0.9); a_, b_ = (1, len(P) - 2) if d.get('gal') else (0, len(P) - 1)
    for i in range(a_, b_):
        q = np.array([P[i, :2] - R_[i], P[i, :2] + R_[i], P[i + 1, :2] + R_[i + 1], P[i + 1, :2] - R_[i + 1]]); m_ = np.zeros_like(cv); q = (q - [X0, Z0]) / 2 - 0.5
        x0_, y0_ = np.floor(q.min(0)).astype(int) - 1; x1_, y1_ = np.ceil(q.max(0)).astype(int) + 2; x0_, y0_ = max(x0_, 0), max(y0_, 0); sub = np.zeros((y1_ - y0_, x1_ - x0_), 'u1'); cv2.fillConvexPoly(sub, np.int32(np.round((q - [x0_, y0_]) * 16)), 1, cv2.LINE_8, 4)
        c_ = int(np.clip(round((h_[i] + h_[i + 1]) / 2 / 1.35) + 1, 1, 255)); t_ = cv[y0_:y1_, x0_:x1_]; t_[:] = np.maximum(t_, sub[:t_.shape[0], :t_.shape[1]] * c_)
cv2.imwrite(OUT + 'couvert.png', cv, [cv2.IMWRITE_PNG_COMPRESSION, 9]); print('couvert.png', cv.shape, int((cv > 0).sum() * 4), 'm2 abrites')
# lointain : pas de ville lointaine ; relief prolonge au-dela de la carte (pas de 80 m)
raw = struct.pack('<I', 0); open(OUT + 'loin.bin', 'wb').write(struct.pack('<4sI', b'DZL1', len(raw)) + cx.compress(raw))
st = 80; xs = np.arange(-5200, 5201, st); zs = np.arange(-5600, 6401, st); XX, ZZ = np.meshgrid(xs, zs); cxx = np.clip(XX, X0 + 40, X1 - 40); czz = np.clip(ZZ, Z0 + 40, Z1 - 40)
from scipy.ndimage import gaussian_filter, map_coordinates
Hs = gaussian_filter(Hp, 6); hh = map_coordinates(Hs, [(czz - Z0) / G, (cxx - X0) / G], order=1); out = np.hypot(XX - cxx, ZZ - czz); rs = np.random.default_rng(3); nz_ = gaussian_filter(rs.standard_normal(XX.shape), 5) * 260
hh = hh + np.clip(out / 1500, 0, 1) * nz_ + np.clip(out - 300, 0, 4000) * 0.02; inside = (XX > X0) & (XX < X1) & (ZZ > Z0) & (ZZ < Z1); hh = np.where(inside, map_coordinates(Hp, [(ZZ - Z0) / G, (XX - X0) / G], order=1, mode='nearest') - 1.5, hh)
open(OUT + 'relief_loin.bin', 'wb').write(struct.pack('<iiiiii', len(xs), len(zs), int(xs[0]), int(zs[0]), st, 0) + hh.astype('<f4').tobytes())
# plan : 1 pixel = 2 m
K = .5; im = np.zeros((int((Z1 - Z0) * K), int((X1 - X0) * K), 3), 'u1'); im[:] = (150, 172, 186); f = lambda Q: np.int32(np.round((np.asarray(Q, float) - [X0, Z0]) * K * 16))
def fill(gm, col):
    for q in getattr(gm, 'geoms', [gm]):
        if q.geom_type == 'Polygon' and not q.is_empty: cv2.fillPoly(im, [f(np.array(q.exterior.coords))], col, cv2.LINE_AA, 4)
for gm, p in LAND:
    if gm.geom_type in ('Polygon', 'MultiPolygon') and p.get('subtype') in ('forest', 'shrub', 'grass'): fill(gm, (120, 168, 128))
for gm, p in geoms('land_use', lambda p: p.get('class') in ('park', 'garden', 'grass', 'pitch', 'cemetery')): fill(gm, (120, 168, 128))
for gm, p in geoms('water', lambda p: True):
    if gm.geom_type == 'LineString': cv2.polylines(im, [f(np.array(gm.coords))], False, (214, 190, 140), 9, cv2.LINE_AA, 4)
    else: fill(gm, (214, 190, 140))
for P, _, _, _ in B: cv2.fillPoly(im, [f(np.array(P.exterior.coords))], (196, 214, 224), cv2.LINE_AA, 4)
for e in sorted(E, key=lambda e: e['ty'] == 2):
    c, wd = ((84, 190, 255), 5) if e['cls'] in ('trunk', 'primary') else ((150, 216, 250), 4) if e['ty'] in (2, 6) else ((232, 240, 244), 2)
    cv2.polylines(im, [f(e['P'])], False, c, wd, cv2.LINE_AA, 4)
cv2.imwrite(OUT + 'plan.png', im); print('plan', im.shape, 'fin', round(time.time() - t0))
