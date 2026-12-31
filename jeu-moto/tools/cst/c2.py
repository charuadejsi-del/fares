# Constantine 2 : profil en long des rues (terrain lisse, tabliers des ponts, passages superieurs), puis relief aplani sous les chaussees.
from base import *
import pickle, collections, json
from scipy.sparse import coo_matrix; from scipy.sparse.linalg import spsolve
from scipy.spatial import cKDTree; from shapely.geometry import LineString; from shapely.strtree import STRtree
g = pickle.load(open(W + 'g0.pkl', 'rb')); N, E = g['N'], g['E']; TBZ = np.load(W + 'tabliers.npz'); GR = ('el_kantara', 'sidi_mcid', 'sidi_rached', 'salah_bey', 'pont_des_chutes', 'pont_du_diable', 'ponts_secondaires')
# --- inconnues : une hauteur par noeud, puis par point interieur de rue ---
nn = len(N); o = nn
for e in E: m = len(e['P']); e['ix'] = np.r_[e['a'], np.arange(o, o + m - 2), e['b']]; o += m - 2
nu = o; XY = np.zeros((nu, 2)); deck = np.zeros(nu, bool); half = np.zeros(nu)
for e in E: XY[e['ix']] = e['P']; half[e['ix']] = np.maximum(half[e['ix']], e['half'] + e['sw'])
hn = alt(XY[:, 0], XY[:, 1])
# terrain accidente (bord de falaise) : on s'y fie peu
rough = np.zeros(nu)
for dx, dz in ((7, 0), (-7, 0), (0, 7), (0, -7), (5, 5), (-5, -5), (5, -5), (-5, 5)): rough = np.maximum(rough, np.abs(alt(XY[:, 0] + dx, XY[:, 1] + dz) - hn))
wd = np.where(rough > 3.0, 0.12, 1.0)
def _runs(m):
    out = []; k = 0; n = len(m)
    while k < n:
        if not m[k]: k += 1; continue
        j = k
        while j + 1 < n and m[j + 1]: j += 1
        out.append((k, j)); k = j + 1
    return out
# un pont se prolonge tant que la rue survole encore le ravin (le relief des sources creuse plus large que le pont du plan)
ext_ = 0
for e in E:
    ix = e['ix']; m = e['deck'].copy(); n = len(m); h_ = hn[ix]
    for (k, j) in _runs(e['deck']):
        i = j + 1; c = 0
        while i < n and c < 15 and h_[i] < h_[i:min(i + 11, n)].max() - 5 and (rough[ix[i:min(i + 11, n)]] > 3).any(): m[i] = True; i += 1; c += 1; ext_ += 1
        i = k - 1; c = 0
        while i >= 0 and c < 15 and h_[i] < h_[max(i - 10, 0):i + 1].max() - 5 and (rough[ix[max(i - 10, 0):i + 1]] > 3).any(): m[i] = True; i -= 1; c += 1; ext_ += 1
    e['deck'] = m
    jump = np.nonzero(np.abs(np.diff(h_)) > 4.0)[0]      # falaise franchie sans pont : la rue fait sa rampe sans suivre le terrain
    for q in jump: wd[ix[max(q - 8, 0):q + 10]] = np.minimum(wd[ix[max(q - 8, 0):q + 10]], 0.02)
print('ponts prolonges de', ext_ * 4, 'm')
for e in E: deck[e['ix'][1:-1]] = e['deck'][1:-1]
dn = collections.defaultdict(list)
for e in E: dn[e['a']].append(bool(e['deck'][0])); dn[e['b']].append(bool(e['deck'][-1]))
for k, v in dn.items(): deck[k] = all(v)
# tabliers du modele : hauteur mediane autour de l'axe
def tabg(p, br):      # hauteur du tablier d'un ouvrage du modele a cet endroit
    H = TBZ[br + '_h'] if br not in _H else _H[br]; _H[br] = H; o = TBZ[br + '_o'] if br not in _O else _O[br]; _O[br] = o; i, j = int(p[1] - Z0) - o[0], int(p[0] - X0) - o[1]
    if i < 1 or j < 1 or i >= H.shape[0] - 1 or j >= H.shape[1] - 1: return None
    a = H[i - 1:i + 2, j - 1:j + 2]; a = a[a > -1e8]
    return float(np.median(a)) if len(a) >= 3 else None
_H = {}; _O = {}; COR = {}
def tab(p):
    for br in GR:
        v = tabg(p, br)
        if v is not None: return v + cor(p, br)
    return None
def cor(p, br):
    if br not in COR: return 0.0
    c = COR[br]; return c[4] + c[5] * ((p[0] - c[0]) * c[2] + (p[1] - c[1]) * c[3])
yd = np.full(nu, np.nan)
for e in E:      # un tablier du modele n'est retenu que s'il rejoint le terrain a ses deux bouts
    m = e['deck']; k = 0; n = len(m)
    while k < n:
        if not m[k]: k += 1; continue
        j = k
        while j + 1 < n and m[j + 1]: j += 1
        v = [tab(q) for q in e['P'][k:j + 1]]; f = [i for i, q in enumerate(v) if q is not None]
        if len(f) >= max(2, 0.6 * len(v)):
            ia, ib = e['ix'][k + f[0]], e['ix'][k + f[-1]]
            cul0 = k > 0 or not all(dn[e['a']]); cul1 = j < n - 1 or not all(dn[e['b']])      # vraie culee : le pont s'y pose sur le terrain
            if (not cul0 or abs(v[f[0]] - hn[ia]) < 12) and (not cul1 or abs(v[f[-1]] - hn[ib]) < 12) and f[0] <= 3 and f[-1] >= len(v) - 4:
                vv = np.interp(np.arange(len(v)), f, [v[i] for i in f]); vv = np.array([np.median(vv[max(0, i - 3):i + 4]) for i in range(len(vv))])
                if len(vv) >= 6:      # un tablier est regulier : on ecarte les releves pris sur une autre partie de l'ouvrage (arche, pylone, garde-corps)
                    t_ = np.linspace(-1, 1, len(vv)); ok_ = np.ones(len(vv), bool); dg = 3 if len(vv) > 70 else 2
                    for _ in range(4):
                        co = np.polyfit(t_[ok_], vv[ok_], dg); res = np.abs(np.polyval(co, t_) - vv); ok_ = res < max(1.2, 2.5 * np.median(res))
                        if ok_.sum() < dg + 3: break
                    if ok_.mean() > 0.6: fit = np.polyval(np.polyfit(t_[ok_], vv[ok_], dg), t_); vv = np.where(ok_, vv, fit)
                for i in range(len(v)): yd[e['ix'][k + i]] = vv[i]
        k = j + 1
# --- croisements sans carrefour : la rue du dessus doit passer 6 m plus haut ---
LS = [LineString(e['P']) for e in E]; tr = STRtree(LS); X = []
for i, l in enumerate(LS):
    for j in tr.query(l):
        if j <= i or not l.crosses(LS[j]): continue
        I = l.intersection(LS[j])
        for q in getattr(I, 'geoms', [I]):
            if q.geom_type != 'Point': continue
            p = np.array(q.coords[0]); ends = [N[E[i]['a']], N[E[i]['b']], N[E[j]['a']], N[E[j]['b']]]
            if min(np.hypot(*(p - c)) for c in ends) < 2.5 and len({E[i]['a'], E[i]['b']} & {E[j]['a'], E[j]['b']}): continue
            ki = int(np.argmin(np.hypot(*(E[i]['P'] - p).T))); kj = int(np.argmin(np.hypot(*(E[j]['P'] - p).T))); X.append((i, ki, int(j), kj))
print('croisements denivelees', len(X))
def solve(extra):
    R, C, V, B = [], [], [], []; r = 0
    def eq(cols, vals, b, w):
        nonlocal r
        for c, v in zip(cols, vals): R.append(r); C.append(c); V.append(v * w)
        B.append(b * w); r += 1
    for k in range(nu):
        if deck[k]:
            if not np.isnan(yd[k]): eq([k], [1.0], yd[k], 9.0)
        else: eq([k], [1.0], hn[k], wd[k])
    for e in E:
        ix = e['ix']; s = np.hypot(*np.diff(e['P'], axis=0).T)
        for a in range(len(ix) - 1): eq([ix[a], ix[a + 1]], [1.0, -1.0], 0.0, 1.6)
        for a in range(1, len(ix) - 1): eq([ix[a - 1], ix[a], ix[a + 1]], [1.0, -2.0, 1.0], 0.0, 7.0)
    for (cols, vals, b, w) in extra: eq(cols, vals, b, w)
    A = coo_matrix((V, (R, C)), shape=(r, nu)).tocsr(); return spsolve((A.T @ A).tocsc(), A.T @ np.array(B))
ydf = yd.copy(); yd[:] = np.nan; h = solve([])      # 1) tabliers libres : profil coherent avec le terrain
INC = collections.defaultdict(list)
for e in E: INC[e['a']].append(e); INC[e['b']].append(e)
for br in GR[:-1]:      # 2) chaque grand ouvrage du modele est recale en hauteur (decalage + pente) sur le terrain de ses deux acces
    ax = TBZ[br + '_axe']; obs = []      # (abscisse, terrain de l'acces - tablier du modele)
    for e in E:
        m = e['deck']; n = len(m); ix = e['ix']
        for (k, j) in [(k, j) for k, j in _runs(m)]:
            vk = [i for i in range(k, j + 1) if tabg(e['P'][i], br) is not None]
            if len(vk) < 3: continue
            for end, i_adj, nd_ in ((vk[0], k - 1, e['a'] if k == 0 else -1), (vk[-1], j + 1, e['b'] if j == n - 1 else -1)):      # terrain de la culee : premier point hors pont, ou le carrefour
                ref = hn[ix[i_adj]] if 0 <= i_adj < n and nd_ < 0 else hn[nd_] if nd_ >= 0 and not deck[nd_] else None
                if ref is not None: p = e['P'][end]; obs.append(((p[0] - ax[0]) * ax[2] + (p[1] - ax[1]) * ax[3], float(ref) - tabg(p, br)))
    if len(obs) < 2: continue
    obs = np.array(obs); mid = (obs[:, 0].min() + obs[:, 0].max()) / 2; A_, B_ = obs[obs[:, 0] <= mid], obs[obs[:, 0] > mid]
    if len(A_) == 0 or len(B_) == 0: d0 = d1 = float(np.median(obs[:, 1])); t0_, t1_ = 0.0, 1.0
    else: d0, d1 = float(np.median(A_[:, 1])), float(np.median(B_[:, 1])); t0_, t1_ = float(np.median(A_[:, 0])), float(np.median(B_[:, 0]))
    b_ = float(np.clip((d1 - d0) / max(t1_ - t0_, 1.0), -0.03, 0.03)); a_ = ((d0 - b_ * t0_) + (d1 - b_ * t1_)) / 2      # un ouvrage reste presque de niveau : pente ajoutee de 3 % au plus
    if max(abs(d0), abs(d1)) > 1.0: COR[br] = [float(ax[0]), float(ax[1]), float(ax[2]), float(ax[3]), float(a_), float(b_)]
    print('  ouvrage', br, 'ecart aux acces %.1f m et %.1f m' % (d0, d1), '(%d releves)' % len(obs), 'recale' if br in COR else '')
json.dump(COR, open(W + 'recalage.json', 'w'))
for k in np.nonzero(deck)[0]:      # 3) la chaussee suit le tablier du modele (recale)
    if not np.isnan(ydf[k]): yd[k] = tab(XY[k]) if tab(XY[k]) is not None else np.nan
h = solve([]); extra = []; up = {}
for it in range(4):
    bad = 0
    for (i, ki, j, kj) in X:
        if (i, ki, j, kj) in up: continue
        a, b = E[i]['ix'][ki], E[j]['ix'][kj]; li, lj = E[i]['lev'][ki] + 0.5 * E[i]['deck'][ki] - 0.5 * E[i]['tun'][ki], E[j]['lev'][kj] + 0.5 * E[j]['deck'][kj] - 0.5 * E[j]['tun'][kj]
        if li == lj:
            if abs(h[a] - h[b]) > 5.6: continue      # deja separees par le relief
            continue      # meme niveau, pas d'indication : croisement a plat
        u, l = (a, b) if li > lj else (b, a)
        if h[u] - h[l] < 5.7: extra.append(([u, l], [1.0, -1.0], 6.3, 6.0)); up[(i, ki, j, kj)] = (i, ki) if li > lj else (j, kj); bad += 1
    if not bad: break
    h = solve(extra); print('passe', it, 'passages superieurs', bad)
# pentes : au-dela de 20 %, la rampe est etalee le long de la rue (deblai ou remblai)
for it in range(5):
    nb_ = 0; seen = set()
    for e in E:
        ix = e['ix']; ds = np.hypot(*np.diff(e['P'], axis=0).T); dh = np.diff(h[ix])
        for a_ in np.nonzero(np.abs(dh) > 0.20 * np.maximum(ds, 1.0))[0]:
            key = (int(ix[a_]), int(ix[a_ + 1]))
            if key in seen: continue
            seen.add(key); extra.append(([ix[a_], ix[a_ + 1]], [-1.0, 1.0], float(np.sign(dh[a_]) * 0.18 * ds[a_]), 6.0)); nb_ += 1
    if nb_ == 0: break
    h = solve(extra); print('pentes : passe', it, nb_, 'segments adoucis')
# le dessus d'un passage superieur devient un tablier sur 24 m de part et d'autre
for (i, ki, j, kj), (e_, k_) in up.items():
    e = E[e_]; s = np.r_[0, np.cumsum(np.hypot(*np.diff(e['P'], axis=0).T))]; m = np.abs(s - s[k_]) < 24.0; e['deck'] = e['deck'] | m
for e in E:
    e['y'] = h[e['ix']]; s = np.hypot(*np.diff(e['P'], axis=0).T); e['slope'] = float(np.abs(np.diff(e['y']) / np.maximum(s, 2.0)).max())
sl = np.array([e['slope'] for e in E]); print('pente max par rue : mediane %.3f, 95%% %.3f, max %.3f ; rues > 25%% : %d' % (np.median(sl), np.percentile(sl, 95), sl.max(), (sl > 0.25).sum()))
for e in sorted(E, key=lambda e: -e['slope'])[:6]: print('  raide', e['cls'], e['nm'][:30], round(e['slope'], 2), [round(float(v)) for v in e['P'][len(e['P']) // 2]], 'pont' if e['deck'].any() else '')
print('ecart au terrain hors ponts : moyenne %.2f m, max %.1f m' % (np.abs(h - hn)[~deck].mean(), np.abs(h - hn)[~deck].max()), '; tabliers cales sur le modele :', int((~np.isnan(yd)).sum()), 'sur', int(deck.sum()))
# --- tabliers : morceaux continus de points « pont » ---
# --- galeries : la ou une rue en tunnel a vraiment du rocher au-dessus d'elle, le relief reste entier et la chaussee passe dessous ---
GAL = []
for ei, e in enumerate(E):
    P = e['P']; cov = alt(P[:, 0], P[:, 1]) - e['y']; m = np.array(e['tun'], bool) & (cov > 8.0); e['gal'] = np.zeros(len(P), bool)
    for k, j in _runs(m):
        if j - k >= 5: e['gal'][k:j + 1] = True; e['deck'][k:j + 1] = False; GAL.append((ei, k, j))
print('galeries', [(E[i]['cls'], round(float(np.hypot(*np.diff(E[i]['P'][k:j + 1], axis=0).T).sum()))) for i, k, j in GAL])
D = []
for ei, k, j in GAL: e = E[ei]; a, b = max(k - 1, 0), min(j + 1, len(e['P']) - 1); D.append(dict(e=ei, a=a, b=b, P=np.c_[e['P'][a:b + 1], e['y'][a:b + 1]], half=e['half'] + e['sw'] + 0.5, model=True, gal=True))
for ei, e in enumerate(E):
    m = e['deck']; k = 0; n = len(m)
    while k < n:
        if not m[k]: k += 1; continue
        j = k
        while j + 1 < n and m[j + 1]: j += 1
        a, b = max(k - 1, 0), min(j + 1, n - 1)
        if b - a >= 1: D.append(dict(e=ei, a=a, b=b, P=np.c_[e['P'][a:b + 1], e['y'][a:b + 1]], half=e['half'] + e['sw'] + 0.5, model=bool(np.mean([tab(q) is not None for q in e['P'][a:b + 1]]) > 0.5)))
        k = j + 1
print('tabliers', len(D), 'dont modele', sum(d['model'] for d in D), 'longueur', round(sum(np.hypot(*np.diff(d['P'][:, :2], axis=0).T).sum() for d in D)))
# --- relief : plat en travers sous la chaussee, talus au-dela ; rien sous les tabliers ---
S = [];
for e in E:
    P, y = e['P'], e['y']; s = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; t = np.arange(0, s[-1] + 0.5, 1.0); dk = np.interp(t, s, (e['deck'] | e['gal']).astype(float)) > 0.5
    q = np.c_[np.interp(t, s, P[:, 0]), np.interp(t, s, P[:, 1]), np.interp(t, s, y), np.full(len(t), e['half'] + e['sw'])]; S.append(q[~dk])
S = np.vstack(S); kd = cKDTree(S[:, :2]); xs = X0 + np.arange(NX) * G; zs = Z0 + np.arange(NZ) * G; GX, GZ = np.meshgrid(xs, zs); nat = alt(GX, GZ)
d, k = kd.query(np.c_[GX.ravel(), GZ.ravel()], k=4, distance_upper_bound=60.0); d = d.reshape(NZ, NX, 4); k = k.reshape(NZ, NX, 4)
ok = np.isfinite(d[..., 0]); k0 = np.where(ok, k[..., 0], 0); hr = S[k0, 2]; de = d[..., 0] - S[k0, 3] - 1.2
# moyenne ponderee des points proches : evite les marches entre deux echantillons
kk = np.where(np.isfinite(d), k, 0); w = np.where(np.isfinite(d), 1.0 / np.maximum(d, 0.5) ** 2, 0.0); w = np.where(np.abs(S[kk, 2] - hr[..., None]) < 1.5, w, 0.0); hr = (S[kk, 2] * w).sum(-1) / np.maximum(w.sum(-1), 1e-9)
B = np.clip(np.abs(hr - nat) * 1.6, 6.0, 40.0); t = np.clip(de / B, 0, 1); t = t * t * (3 - 2 * t)
Hp = np.where(ok, hr * (1 - t) + nat * t, nat); Hp[de < 0] = hr[de < 0]
TROU = []
for ei, k_, j_ in GAL:      # le rocher reste au-dessus de la galerie ; les mailles qui couperaient les entrees sont retirees
    e = E[ei]; P = e['P'][k_:j_ + 1]; y = e['y'][k_:j_ + 1]; L_ = LineString(P); w_ = e['half'] + e['sw']; bb = L_.buffer(18).bounds; ins = {}
    for i in range(int((bb[0] - X0) / G), int((bb[2] - X0) / G) + 2):
        for j in range(int((bb[1] - Z0) / G), int((bb[3] - Z0) / G) + 2):
            from shapely.geometry import Point
            p = np.array([X0 + i * G, Z0 + j * G]); s_ = L_.project(Point(p)); d_ = L_.distance(Point(p)); dedans = 0.6 < s_ < L_.length - 0.6 and d_ < 15.0
            if dedans: Hp[j, i] = max(nat[j, i], np.interp(s_, np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))], y) + 7.6)
            ins[(i, j)] = (dedans, d_)
    for (i, j), (a_, d_) in ins.items():
        c = [ins.get(q) for q in ((i, j), (i + 1, j), (i, j + 1), (i + 1, j + 1))]
        if None in c: continue
        if min(q[1] for q in c) < w_ + 1.2 and len({q[0] for q in c}) == 2: TROU.append((i, j))
json.dump(TROU, open(W + 'trous.json', 'w')); print('mailles retirees aux entrees', len(TROU))
np.savez_compressed(W + 'grid.npz', Hp=Hp.astype('f4'), nat=nat.astype('f4'), road=(ok & (de < -1.2)))
pickle.dump(dict(N=N, E=E, D=D), open(W + 'g1.pkl', 'wb')); print('relief', Hp.shape, 'deblais/remblais max', round(float(np.abs(Hp - nat).max()), 1))
