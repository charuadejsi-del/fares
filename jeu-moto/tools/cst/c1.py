# Constantine 1 : graphe des rues a partir des segments Overture/OpenStreetMap (sens uniques, ponts, tunnels, limitations).
from base import *
import pickle, collections
KEEP = {'trunk': (2, 4.0), 'primary': (2, 3.9), 'secondary': (2, 3.6), 'tertiary': (2, 3.3), 'residential': (0, 2.9), 'unclassified': (0, 2.9), 'service': (0, 2.3)}      # classe -> (type du jeu, demi-chaussee a double sens)
S = [f for f in load('segment') if f['properties'].get('subtype') == 'road' and f['properties'].get('class') in KEEP]
def flags(p, key, val=None):      # intervalles [a, b] ou une regle s'applique
    out = []
    for r in p.get(key) or []:
        v = r.get('values') or [r.get('value')]
        if val is None or val in v: out.append(tuple(r.get('between') or (0.0, 1.0)) + (r.get('value'),))
    return out
LIM = lambda p: (X0 + 44 < p[0] < X1 - 44) and (Z0 + 12 < p[1] < Z1 - 12)
raw = []      # morceaux entre connecteurs
for f in S:
    p = f['properties']
    if any(v in ('is_abandoned', 'is_under_construction') for r in p.get('road_flags') or [] for v in r['values']): continue
    P = xz(*np.array(f['geometry']['coordinates']).T); d = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; L = d[-1]
    if L < 0.5: continue
    ow = 0
    for a in p.get('access_restrictions') or []:
        w = a.get('when') or {}
        if a.get('access_type') == 'denied' and w.get('heading') and not w.get('mode') and not w.get('using') and not w.get('vehicle') and not a.get('between'): ow = 1 if w['heading'] == 'backward' else -1
    br = flags(p, 'road_flags', 'is_bridge'); tu = flags(p, 'road_flags', 'is_tunnel'); lk = bool(flags(p, 'road_flags', 'is_link')) or p.get('subclass') == 'link'; lv = flags(p, 'level_rules')
    sp = [r['max_speed']['value'] for r in p.get('speed_limits') or [] if r.get('max_speed')]
    cs = sorted(p['connectors'], key=lambda c: c['at']); cut = [c['at'] * L for c in cs]
    # points a 5 m au plus, connecteurs compris
    s = np.unique(np.r_[d, cut, np.arange(0, L, 5.0)]); s = s[np.r_[True, np.diff(s) > 0.4]]
    if L - s[-1] > 1e-6: s[-1] = L
    Q = np.c_[np.interp(s, d, P[:, 0]), np.interp(s, d, P[:, 1])]; t = s / L
    deck = np.zeros(len(s), bool); tun = np.zeros(len(s), bool); lev = np.zeros(len(s))
    for a, b, _ in br: deck |= (t >= a - 1e-6) & (t <= b + 1e-6)
    for a, b, _ in tu: tun |= (t >= a - 1e-6) & (t <= b + 1e-6)
    for a, b, v in lv: lev[(t >= a - 1e-6) & (t <= b + 1e-6)] = v or 0
    for k in range(len(cs) - 1):
        i, j = np.searchsorted(s, cut[k] - 1e-6), np.searchsorted(s, cut[k + 1] - 1e-6)
        if j - i < 1: continue
        raw.append(dict(a=cs[k]['connector_id'], b=cs[k + 1]['connector_id'], P=Q[i:j + 1], cls=p['class'], lk=lk, ow=ow, deck=deck[i:j + 1].copy(), tun=tun[i:j + 1].copy(), lev=lev[i:j + 1].copy(), nm=name(p) or '', sp=sp[0] if sp else 0))
print('morceaux', len(raw))
# decoupe a la limite de la carte : on garde les parties interieures
E = []
for e in raw:
    m = np.array([LIM(q) for q in e['P']]); i = 0; n = len(m)
    while i < n:
        if not m[i]: i += 1; continue
        j = i
        while j + 1 < n and m[j + 1]: j += 1
        if j > i:
            f = dict(e); f['P'] = e['P'][i:j + 1]
            for k in ('deck', 'tun', 'lev'): f[k] = e[k][i:j + 1]
            f['a'] = e['a'] if i == 0 else 'bord%d' % len(E); f['b'] = e['b'] if j == n - 1 else 'bord%db' % len(E); E.append(f)
        i = j + 1
# rues qui passent sous un monument du modele : retirees
from shapely.geometry import LineString; from shapely.ops import unary_union
MONU = unary_union([p for n, p in pickle.load(open(W + 'monuments.pkl', 'rb')).items() if 'esplanade' not in n]); n0 = len(E)
E = [e for e in E if LineString(e['P']).intersection(MONU).length < 3.0]; print('rues sous un monument retirees', n0 - len(E))
# composante principale
def comps(E):
    par = {}
    def find(x):
        while par.setdefault(x, x) != x: par[x] = par[par[x]]; x = par[x]
        return x
    for e in E: par[find(e['a'])] = find(e['b'])
    c = collections.Counter();
    for e in E: c[find(e['a'])] += float(np.hypot(*np.diff(e['P'], axis=0).T).sum())
    return find, c
find, c = comps(E); top = c.most_common(1)[0][0]; print('composantes', len(c), [round(v) for _, v in c.most_common(5)])
E = [e for e in E if find(e['a']) == top]
ln = lambda e: float(np.hypot(*np.diff(e['P'], axis=0).T).sum())
# impasses minuscules et allees de service sans issue : retirees
for it in range(4):
    deg = collections.Counter();
    for e in E: deg[e['a']] += 1; deg[e['b']] += 1
    E = [e for e in E if not ((deg[e['a']] == 1 or deg[e['b']] == 1) and (ln(e) < 14 or (e['cls'] == 'service' and ln(e) < 45)))]
# fusion des chaines : un noeud a deux rues de meme nature n'est pas un carrefour
def rev(e):
    e['P'] = e['P'][::-1]; e['a'], e['b'] = e['b'], e['a']; e['ow'] = -e['ow']
    for k in ('deck', 'tun', 'lev'): e[k] = e[k][::-1]
ch = True
while ch:
    ch = False; inc = collections.defaultdict(list)
    for i, e in enumerate(E): inc[e['a']].append(i); inc[e['b']].append(i)
    dead = set()
    for nd, L in inc.items():
        if len(L) != 2 or L[0] == L[1] or L[0] in dead or L[1] in dead: continue
        e, f = E[L[0]], E[L[1]]
        if e['cls'] != f['cls'] or e['lk'] != f['lk'] or e['a'] == e['b'] or f['a'] == f['b']: continue
        if e['b'] != nd: rev(e)
        if f['a'] != nd: rev(f)
        if e['ow'] != f['ow'] or f['b'] == e['a']: continue
        e['P'] = np.vstack([e['P'], f['P'][1:]]); e['b'] = f['b']
        for k in ('deck', 'tun', 'lev'): e[k] = np.r_[e[k], f[k][1:]]
        e['nm'] = e['nm'] or f['nm']; e['sp'] = e['sp'] or f['sp']; dead.add(L[1]); ch = True
    E = [e for i, e in enumerate(E) if i not in dead]
# points reguliers tous les 4 m environ (profil en long sans a-coups)
for e in E:
    P = e['P']; d = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; n = max(1, int(round(d[-1] / 4.0))); t = np.linspace(0, d[-1], n + 1); k = np.clip(np.searchsorted(d, t - 1e-6), 0, len(d) - 1); k = np.where((k > 0) & (np.abs(d[np.maximum(k - 1, 0)] - t) < np.abs(d[k] - t)), k - 1, k)
    e['P'] = np.c_[np.interp(t, d, P[:, 0]), np.interp(t, d, P[:, 1])]
    for q in ('deck', 'tun', 'lev'): e[q] = e[q][k]
ids = {}; N = []
for e in E:
    for k, q in (('a', e['P'][0]), ('b', e['P'][-1])):
        if e[k] not in ids: ids[e[k]] = len(N); N.append(q)
        e[k] = ids[e[k]]
    ty, h = KEEP[e['cls']]; e['ty'] = 6 if e['lk'] else ty
    if e['ow']: h = {'trunk': 4.1, 'primary': 3.9, 'secondary': 3.6}.get(e['cls'], 2.5 if e['cls'] != 'service' else 2.0)      # sens unique : chaussee de deux voies sur les grands axes, une voie large ailleurs
    if e['lk']: h = 2.6
    e['half'] = h; e['sw'] = 0.0 if e['cls'] in ('trunk', 'service') or e['lk'] else 1.6
# giratoires : les donnees n'y notent pas le sens unique (implicite) ; on le retablit, dans le sens inverse des aiguilles d'une montre
import networkx as nx
GU = nx.Graph()
for i, e in enumerate(E):
    if e['a'] != e['b'] and ln(e) < 70 and e['cls'] not in ('residential', 'service') and not e['lk']: GU.add_edge(e['a'], e['b'], i=i)
RG = []
for cy in nx.simple_cycles(GU, length_bound=12):
    ks = [(GU[cy[k]][cy[(k + 1) % len(cy)]]['i'], cy[k]) for k in range(len(cy))]; Pq = [E[i]['P'] if E[i]['a'] == n else E[i]['P'][::-1] for i, n in ks]; per = sum(ln(E[i]) for i, _ in ks)
    if not 45 < per < 200: continue
    Q = np.vstack(Pq); ce = (Q.max(0) + Q.min(0)) / 2; r = np.hypot(*(Q - ce).T)
    if r.std() / r.mean() > 0.13: continue
    ar = np.sum(Q[:, 0] * np.roll(Q[:, 1], -1) - Q[:, 1] * np.roll(Q[:, 0], -1)); pos = ar < 0      # z vers le sud : aire negative = sens inverse des aiguilles
    for i, n in ks: e = E[i]; e['ow'] = 1 if (e['a'] == n) == pos else -1; e['ring'] = True; e['half'] = 3.9 if e['cls'] != 'tertiary' else 3.3
    RG.append((round(float(ce[0])), round(float(ce[1])), round(float(r.mean()))))
print('giratoires', RG)
N = np.array(N); print('noeuds', len(N), 'rues', len(E), 'km', round(sum(ln(e) for e in E) / 1000, 1), 'ponts', sum(e['deck'].any() for e in E), 'tunnels', sum(e['tun'].any() for e in E), 'sens uniques', sum(e['ow'] != 0 for e in E))
print(collections.Counter(e['cls'] for e in E))
pickle.dump(dict(N=N, E=E), open(W + 'g0.pkl', 'wb'))
# controle : plan des rues
import cv2
im = np.full((int((Z1 - Z0) / 2), int((X1 - X0) / 2), 3), 30, 'u1'); f = lambda Q: np.int32(np.round((np.asarray(Q) - [X0, Z0]) * 8))
for e in E:
    col = (60, 60, 255) if e['deck'].any() else (255, 160, 60) if e['tun'].any() else (90, 220, 255) if e['ty'] == 2 else (120, 255, 120) if e['ty'] == 6 else (230, 230, 230)
    cv2.polylines(im, [f(e['P'])], False, col, 2 if e['ty'] == 2 else 1, cv2.LINE_AA, 4)
cv2.imwrite(W + 'g0.jpg', im)
