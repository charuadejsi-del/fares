# Constantine 5 : circulation. Voies, sens autorises, giratoires, feux, vitesses, radars, barrages. A lancer apres c2.py, avant c3.py.
from base import *
import pickle, math, collections, networkx as nx
g = pickle.load(open(W + 'g1.pkl', 'rb')); N, E = g['N'], g['E']; ne = len(E)
ln = lambda e: float(np.hypot(*np.diff(e['P'], axis=0).T).sum()); L = np.array([ln(e) for e in E]); adj = collections.defaultdict(list)
for i, e in enumerate(E): adj[e['a']].append(i); adj[e['b']].append(i)
ok = lambda i, r: E[i]['ow'] == 0 or (E[i]['ow'] == 1 and r == 0) or (E[i]['ow'] == -1 and r == 1)
def dirs(i, r):
    P = E[i]['P'] if r == 0 else E[i]['P'][::-1]; a = P[1] - P[0]; b = P[-1] - P[-2]; return a / max(np.hypot(*a), 1e-6), b / max(np.hypot(*b), 1e-6)
start = lambda i, r: E[i]['b'] if r else E[i]['a']; end = lambda i, r: E[i]['a'] if r else E[i]['b']
D = {(i, r): dirs(i, r) for i in range(ne) for r in (0, 1) if ok(i, r)}
SU = {}
for (i, r), (a, b) in D.items():
    n = end(i, r); SU[(i, r)] = [(x, q) for x in adj[n] if x != i and E[x]['a'] != E[x]['b'] for q in (0, 1) if (x, q) in D and start(x, q) == n and np.dot(b, D[(x, q)][0]) >= -.75]
    if not SU[(i, r)] and E[i]['ow'] == 0: SU[(i, r)] = [(i, 1 - r)]      # impasse : demi-tour
dead = set()
while True:      # sens unique qui ne mene qu'au bord de la carte : aucune voiture ne s'y engage (elle devrait disparaitre a vue)
    new = {k for k in D if k not in dead and E[k[0]]['ow'] != 0 and all(q in dead for q in SU[k])}
    if not new: break
    dead |= new
ring = {k: 1 for k in D if E[k[0]].get('ring')}
print('sens de giratoire', len(ring), 'sens sans issue', len(dead), 'sur', len(D))
# vitesse permise : celle des donnees, sinon selon la classe
DEF = dict(trunk=80, primary=60, secondary=50, tertiary=50, residential=40, unclassified=40, service=20)
VIT = np.array([min(80, max(20, e['sp'])) if e['sp'] else (50 if e['lk'] else DEF[e['cls']]) for e in E], '<i4')
# voies : ecart a l'axe (positif = a droite du sens de marche) ; file 0 = gauche, derniere file = droite
V = np.zeros((ne, 8), '<f4')
for i, e in enumerate(E):
    h = e['half']; two = e['ow'] != 0 and h >= 3.6
    if two: q = [-h * .5, h * .5]
    elif e['ow'] != 0: q = [min(0.45, h - 1.4)] * 2      # sens unique etroit : presque au milieu, un peu a droite
    else: q = [max(h * .5, 1.2)] * 2
    V[i, :6] = [*q, *q, 2 * h, 2 if two else 1]
gros = {k for k in D if k not in dead and E[k[0]]['half'] >= 3.2 and k not in ring}
while True:
    new = {k for k in gros if not any(q in gros or q in ring for q in SU[k])}
    if not new: break
    gros -= new
for (i, r) in D: V[i, 6 + r] = (1 if (i, r) in dead else 0) + (2 if (i, r) in gros else 0) + (4 if (i, r) in ring else 0)
for i in range(ne):
    for r in (0, 1):
        if (i, r) not in D: V[i, 6 + r] = 8      # sens interdit
open(OUT + 'voies.bin', 'wb').write(V.tobytes())
# feux : ceux des donnees, plus les grands croisements d'axes a double sens hors giratoires
sigp = [xz(*f['geometry']['coordinates'])[0] for f in load('infrastructure') if f['properties'].get('class') == 'traffic_signals' and f['geometry']['type'] == 'Point']
rn = {n for k in ring for n in (start(*k), end(*k))}; FX = []
def libre(n, d): return all(np.hypot(*(N[n] - N[m])) > d for m in FX)
for p in sigp:
    n = min((n for n in range(len(N)) if len(adj[n]) >= 3), key=lambda n: np.hypot(*(N[n] - p)))
    if np.hypot(*(N[n] - p)) < 40 and n not in rn and libre(n, 50): FX.append(n)
nd = len(FX)
for n in sorted(range(len(N)), key=lambda n: -sum(VIT[i] for i in adj[n])):
    A = [i for i in adj[n] if E[i]['ty'] == 2 and E[i]['cls'] != 'trunk' and L[i] > 34]
    if len(adj[n]) >= 4 and len(A) >= 3 and n not in rn and all(np.hypot(*(N[n] - N[m])) > 34 for m in rn) and libre(n, 260) and not any(E[i]['deck'].any() for i in adj[n]) and len(FX) < 12: FX.append(n)
print('feux', len(FX), 'dont releves dans les donnees', nd)
FP = []; FN = []
for n in FX:      # un poteau par rue qui arrive, a droite de sa ligne d'arret, sur le trottoir
    k_ = 0
    for i in adj[n]:
        rev = E[i]['a'] != n; inc = (i, 0 if rev else 1)      # sens d'arrivee vers le carrefour
        if inc not in D: continue
        P = E[i]['P'][::-1] if rev else E[i]['P']; cs = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]
        for s0 in np.arange(4.0, min(16.0, cs[-1] * .6), 0.5):
            q = np.array([np.interp(s0, cs, P[:, 0]), np.interp(s0, cs, P[:, 1])]); q2 = np.array([np.interp(s0 + 1, cs, P[:, 0]), np.interp(s0 + 1, cs, P[:, 1])]); d = (q2 - q) / max(np.hypot(*(q2 - q)), 1e-6)
            p = q + np.array([d[1], -d[0]]) * (E[i]['half'] + .65)
            if all(np.min(np.hypot(*(E[j]['P'] - p).T)) > E[j]['half'] + .5 for j in adj[n]): FP.append((i * 2 + (1 if rev else 0), *p, *d)); k_ += 1; break
    if k_: FN.append(n)
np.array(FP, '<f4').reshape(-1, 5).tofile(OUT + 'feux.bin')
# radars et barrages
def pt(i, r, s0):
    P = E[i]['P']; cs = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; x = L[i] - s0 if r else s0; k = min(max(np.searchsorted(cs, x) - 1, 0), len(P) - 2); d = (P[k + 1] - P[k]) / max(cs[k + 1] - cs[k], 1e-6); q = P[k] + d * (x - cs[k]); d = -d if r else d; return q, d, np.array([-d[1], d[0]]), bool(E[i]['deck'][k])
droite = lambda i: L[i] / max(1e-6, np.hypot(*(E[i]['P'][0] - E[i]['P'][-1])))
RAD, BAR, pris = [], [], []; loin = lambda p, d: all(np.hypot(*(p - q)) > d for q in pris)
cand = [(i, r) for (i, r) in D if (i, r) not in dead and E[i]['ty'] == 2 and L[i] > 100 and droite(i) < 1.05 and E[i]['ow'] != 0 and V[i, 5] == 2 and not E[i]['deck'].any() and np.ptp(E[i]['y']) / L[i] < .06]
for c0 in ((560, -200), (100, 700), (-300, 300), (900, 1500), (-700, 1700)):
    for (i, r) in sorted(cand, key=lambda k: np.hypot(*(pt(*k, L[k[0]] * .5)[0] - c0))):
        s0 = L[i] * .5; q, u, rr, dk = pt(i, r, s0)
        if dk or not loin(q, 420): continue
        BAR.append((i, r, s0, q[0], q[1], u[0], u[1], E[i]['half'])); pris.append(q); break
for (i, r) in sorted(D, key=lambda k: (-VIT[k[0]], -L[k[0]])):
    if (i, r) in dead or (i, r) in ring or E[i]['ty'] != 2 or L[i] < 70 or VIT[i] < 50: continue
    s0 = min(L[i] - 20, L[i] * .72); q, u, rr, dk = pt(i, r, s0); q2, _, rr2, dk2 = pt(i, r, max(6, s0 - 70))
    if dk or dk2 or not loin(q, 430) or len(RAD) >= 18: continue
    b = q + rr * (E[i]['half'] + .75); s = q2 + rr2 * (E[i]['half'] + .75); RAD.append((i, r, VIT[i], *b, *s, *u)); pris.append(b)
np.array(RAD, '<f4').reshape(-1, 9).tofile(OUT + 'radars.bin'); np.array(BAR, '<f4').reshape(-1, 8).tofile(OUT + 'barrages.bin')
print('radars', len(RAD), collections.Counter(int(q[2]) for q in RAD), 'barrages', [(E[b[0]]['nm'][:18], round(b[3]), round(b[4])) for b in BAR], 'sens pour bus', len(gros))
pickle.dump(dict(FX=[int(n) for n in FN], VIT=VIT, V=V, ring=ring), open(W + 'circ.pkl', 'wb'))
