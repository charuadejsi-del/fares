"""Corrige la carte d'Alger sans refaire la ville : voies hors des trottoirs, carrefours peints en herbe, vrais giratoires,
mer visible sous les quais, garde-corps du front de mer et places vides. Lit /tmp/carte.json et /tmp/hp.bin (export.gd), les fichiers d'origine (commit 183dbb3) ;
ecrit carte/sol.png et /tmp/retouches.pkl, que ecrire.py reporte dans ville.bin, reseau.bin, voies.bin et plan.png."""
import json, os, sys, numpy as np, cv2, shapely
from shapely.geometry import Polygon, MultiPolygon, Point, LineString, MultiLineString, box
from shapely.strtree import STRtree
from shapely.ops import unary_union
ICI = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(ICI, '..', '..', 'carte')
X0, Z0, NX, NZ, G = -4480.0, -3200.0, 1221, 801, 8.0
D = json.load(open('/tmp/carte.json')); E = D['E']; N = [tuple(n) for n in D['N']]; hp = np.fromfile('/tmp/hp.bin', '<f4'); hv = hp[NX*NZ:].reshape(NZ, NX); hp = hp[:NX*NZ].reshape(NZ, NX)
ORG = os.environ.get('CARTE_ORIGINE', '/home/claude/carte_origine')      # donnees avant retouches (commit 183dbb3)
sol = cv2.imread(os.path.join(ORG, 'sol.png'))[:, :, ::-1].copy(); SH, SW = sol.shape[:2]; kx = SW/9760.0; kz = SH/6400.0
def poly(p): return Polygon(np.array(p).reshape(-1, 2)).buffer(0)
U = [poly(p) for k, p in D['P'] if len(p) >= 6]; T = STRtree(U); print('union des trottoirs...'); UU = unary_union(U)
for e in E: e['q'] = np.array(e['p']).reshape(-1, 2); e['lib'] = True; e['f'] = [int(e['v'][6]), int(e['v'][7])]
Pg = 2.0; W2, H2 = int((NX-1)*G/Pg), int((NZ-1)*G/Pg); big = cv2.resize(hp, None, fx=G/Pg, fy=G/Pg, interpolation=cv2.INTER_LINEAR)[:H2, :W2]; terre = (big > -.55).astype(np.uint8)
def contours(im, kx_, kz_):
    cs, hi = cv2.findContours(im, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_SIMPLE); L = []; f = lambda c: (c[:, 0, :].astype(float)+.5)/[kx_, kz_]+[X0, Z0]
    for i, c in enumerate(cs):
        if len(c) < 4 or hi[0][i][3] >= 0: continue
        g = Polygon(f(c)).buffer(0); j = hi[0][i][2]; H_ = []
        while j >= 0:
            if len(cs[j]) >= 4: H_.append(Polygon(f(cs[j])).buffer(0))
            j = hi[0][j][0]
        L.append(g.difference(unary_union(H_)) if H_ else g)
    return unary_union(L)
TERRE = contours(terre, 1/Pg, 1/Pg).buffer(-7).buffer(15).buffer(-8).simplify(1.2); print('terre', int(TERRE.area/1e6), 'km2')
touche = set()                      # rues modifiees
feux_off = []

## 1. rues fermees aux voitures : l'esplanade de la Grande Poste est pietonne
FERME = [12539]
for i in FERME: E[i]['lib'] = False; E[i]['f'] = [9, 9]; touche.add(i)

## 2. recentrage : la voie glisse vers la chaussee quand elle mord un trottoir
def champ(bb, R=0.5):
    w = int((bb[2]-bb[0])/R); h = int((bb[3]-bb[1])/R); im = np.zeros((h, w), np.uint8)
    for i in T.query(box(*bb)):
        for q in getattr(U[i], 'geoms', [U[i]]): cv2.fillPoly(im, [np.int32((np.array(q.exterior.coords)-[bb[0], bb[1]])/R*16)], 1, shift=4)
    return cv2.distanceTransform((1-im).astype(np.uint8), cv2.DIST_L2, 5)*R
def lit(F, bb, q, R=0.5):
    i = np.clip(((q[..., 1]-bb[1])/R).astype(int), 0, F.shape[0]-1); j = np.clip(((q[..., 0]-bb[0])/R).astype(int), 0, F.shape[1]-1); return F[i, j]
def voies(e): return ([e['v'][0]] if e['f'][0] & 9 == 0 else []) + ([-e['v'][2]] if e['f'][1] & 9 == 0 else [])
def normale(r): t = np.gradient(r, axis=0); t /= np.hypot(*t.T)[:, None]+1e-9; return np.c_[-t[:, 1], t[:, 0]]
def mord(e):      # part des voies posee sur un trottoir
    b = c = 0
    for l in voies(e):
        L = LineString(e['q']).length
        if L < 2: continue
        s = np.arange(1, L, 1.5); P = np.array([LineString(e['q']).interpolate(x).coords[0] for x in s]); 
        if len(P) < 2: continue
        q = P+normale(P)*l; pt = shapely.points(q); I = T.query(pt, predicate='within'); m = np.zeros(len(q), bool); m[I[0]] = True; b += m.sum(); c += len(q)
    return b, c
nb = 0
for i, e in enumerate(E):
    if e['t'] in (1, 4, 5) or not e['lib'] or e['a'] == e['b'] or i in (12663, 12664): continue
    b, c = mord(e)
    if b <= 2: continue
    Lt = LineString(e['q']); n = max(5, int(Lt.length/3)+1); q = np.array([Lt.interpolate(x).coords[0] for x in np.linspace(0, Lt.length, n)]); nn = normale(q); bb = (q[:, 0].min()-25, q[:, 1].min()-25, q[:, 0].max()+25, q[:, 1].max()+25); F = champ(bb)
    C = np.arange(-14, 14.01, .5); cost = np.zeros((n, len(C)))
    for l in voies(e): d = lit(F, bb, q[:, None, :]+nn[:, None, :]*(C[None, :, None]+l)); cost += 12*np.maximum(0, 1.25-d)**2+(d < .05)*25
    cost += .012*C**2; cost[0] += (C != 0)*1e6; cost[-1] += (C != 0)*1e6; V = cost[0].copy(); B = np.zeros((n, len(C)), int); tr = 3*(C[:, None]-C[None, :])**2
    for k in range(1, n): M = V[None, :]+tr; B[k] = M.argmin(1); V = M.min(1)+cost[k]
    k = V.argmin(); way = [k]
    for j in range(n-1, 0, -1): way.append(B[j][way[-1]])
    c_ = C[np.array(way[::-1])]; c_ = np.convolve(np.pad(c_, 1, mode='edge'), [.25, .5, .25], 'valid'); c_[0] = c_[-1] = 0; av = e['q']; e['q'] = q+nn*c_[:, None]; b2, _ = mord(e)
    if b2 < b: touche.add(i); nb += 1
    else: e['q'] = av
    if b2 > 4: print('  reste', i, 'type', e['t'], b, '->', b2, 'sur', c, q.mean(0).round())
print('rues recentrees', nb)

## 3. giratoires : anneau a sens unique, les rues s'arretent sur l'anneau
ronds = []; cercles = []
def sens_anneau(L, c):      # anneau deja trace dans la carte : sens giratoire (tourner a droite, ilot a gauche)
    for i in L:
        q = E[i]['q']; a = np.unwrap(np.arctan2(-(q[:, 1]-c[1]), q[:, 0]-c[0])); E[i]['f'] = [4 | 2, 8 | 1] if a[-1] > a[0] else [8 | 1, 4 | 2]; E[i]['v'][0] = E[i]['v'][1] = E[i]['v'][2] = E[i]['v'][3] = 0.5; E[i]['v'][5] = 1.0; E[i]['v'][4] = max(E[i]['v'][4], 6.5); touche.add(i)
    cercles.append(list(L))
def neutre(i):      # avalee par l'ilot : rangee dans un coin de la carte, fermee
    E[i]['lib'] = False; E[i]['f'] = [9, 9]; E[i]['a'] = E[i]['b'] = PUITS; E[i]['q'] = np.array([[X0+2, Z0+2], [X0+2.5, Z0+2]]); touche.add(i)
N.append((X0+2.0, Z0+2.0)); PUITS = len(N)-1
def giratoire(c, R, nom, demi=4.6, avale=None, ilot=True):
    if not TERRE.contains(Point(c).buffer(R+demi+2.5)): return 'deborde sur l eau'
    c = np.array(c, float); ins = [i for i, e in enumerate(E) if e['lib'] and (i < 12688 or e['h'] == 6.6) and e['a'] != e['b']]; arms = []; dedans = []
    for i in ins:
        q = E[i]['q']; d = np.hypot(*(q-c).T)
        if d.min() > R+34: continue
        a, b = (E[i]['a'] in avale, E[i]['b'] in avale) if avale is not None else (d[0] < R+8, d[-1] < R+8)
        if a and b: dedans.append(i)
        elif a != b: arms.append((i, a))
        elif LineString(q).distance(Point(c)) < R+demi+3: return f'traversee par {i}'
    if avale is None and nom != 'place du front de mer':      # deux rues qui arrivent cote a cote : leurs files se melangeraient avant l'anneau
        Z = [LineString(E[i]['q']).intersection(Point(c).buffer(R+20)).difference(Point(c).buffer(R+2.5)) for i, _ in arms]; H = [max(abs(E[i]['v'][0]), abs(E[i]['v'][2])) for i, _ in arms]
        for x in range(len(Z)):
            for y in range(x):
                if not Z[x].is_empty and not Z[y].is_empty and Z[x].distance(Z[y]) < 2.1+H[x]+H[y]: return 'bras colles %.1f' % Z[x].distance(Z[y])
    if any(E[i]['t'] in (1, 4, 5) for i, _ in arms) or len(arms) < 3: return f'bras {len(arms)}'
    A = []
    for i, deb in arms:
        q = E[i]['q'] if not deb else E[i]['q'][::-1]; q = np.vstack([q[:-1] if np.hypot(*(q[-1]-c)) > R and len(q) > 2 and np.hypot(*(q[-2]-c)) > np.hypot(*(q[-1]-c)) else q, [c]])      # q finit dans le cercle
        d = np.hypot(*(q-c).T); k = np.where(d >= R)[0][-1]
        L = LineString(np.vstack([q[:k+2]])); x = L.intersection(Point(c).buffer(R, 64).exterior); x = [p for p in getattr(x, 'geoms', [x]) if not p.is_empty]
        if not x: return f'croisement {i}'
        s = min(L.project(p) for p in x); p = np.array(L.interpolate(s).coords[0]); A.append([np.arctan2(-(p[1]-c[1]), p[0]-c[0]) % (2*np.pi), i, deb, L, s])
    for _, i, deb, _, s in A:      # bras trop court avant le carrefour suivant : une voiture n'y tient pas et les deux carrefours se bloquent
        n = E[i]['b'] if deb else E[i]['a']
        if avale is None and nom != 'place du front de mer' and s < 13 and sum(e['lib'] and e['a'] != e['b'] and n in (e['a'], e['b']) for e in E) > 2: return 'bras court %.0f' % s
    A.sort(key=lambda z: z[0]); m = len(A); ec = min(9.0/R, 2*np.pi/m*.8); th = np.array([z[0] for z in A])
    for _ in range(300):
        for j in range(m):
            k = (j+1) % m; g = (th[k]-th[j]) % (2*np.pi); g = g if g < 2*np.pi-1e-6 else 0
            if m > 1 and g < ec: u = (ec-g)/2; th[j] -= u; th[k] += u
    if max(abs((th-np.array([z[0] for z in A])+np.pi) % (2*np.pi)-np.pi)) > .9: return 'bras trop serres'
    for i in dedans:
        for n in (E[i]['a'], E[i]['b']):
            if n in D['feux'] or str(n) in D['feux']: feux_off.append(int(n))
        neutre(i)
    noeuds = []
    for j, (_, i, deb, L, s) in enumerate(A):
        p = c+R*np.array([np.cos(th[j]), -np.sin(th[j])]); n = len(N); N.append((float(p[0]), float(p[1]))); noeuds.append(n); old = E[i]['a'] if deb else E[i]['b']
        if old in D['feux'] or str(old) in D['feux']: feux_off.append(int(old))
        av = min(s-1.0, 11.0); q = [np.array(L.interpolate(x).coords[0]) for x in np.linspace(0, max(.5, s-av), max(2, int((s-av)/4)+1))]; q = np.array(q+[p])
        if deb: E[i]['q'] = q[::-1]; E[i]['a'] = n
        else: E[i]['q'] = q; E[i]['b'] = n
        touche.add(i)
    L = []
    for j in range(m):
        a = th[j]; b = th[(j+1) % m]; b = a+((b-a) % (2*np.pi) or 2*np.pi); k = max(3, int((b-a)*R/2.5)+1); t = np.linspace(a, b, k); q = np.c_[c[0]+R*np.cos(t), c[1]-R*np.sin(t)]
        E.append(dict(t=2, h=demi, ea=[2*demi+6, demi, 3.0, 2.0], a=noeuds[j], b=noeuds[(j+1) % m], v=[.6, .6, .6, .6, 7.5, 1.0, 6.0, 9.0], f=[6, 9], q=q, lib=True)); L.append(len(E)-1); touche.add(len(E)-1)
    cercles.append(L); ronds.append(dict(ilot=int(ilot), c=[round(float(c[0]), 2), round(float(c[1]), 2)], r=R, h=demi, nom=nom, bras=[[round(float(t), 3), round(float(E[z[1]]['h']), 2)] for t, z in zip(th, A)])); return ''
def libre_en(c): p = Point(c); return U[T.nearest(p)].distance(p)
def meilleur(c, d=10):
    b = (0, c)
    for x in np.arange(-d, d+.1, 2):
        for z in np.arange(-d, d+.1, 2):
            r = libre_en((c[0]+x, c[1]+z))
            if r > b[0]: b = (r, (c[0]+x, c[1]+z))
    return b
MAIN = [(-2772, -2572, 'place du front de mer', 21.0)]
def essaie(x, z, nom, rmax=20.0, d=8):
    r, c = (libre_en((x, z)), (x, z)) if nom == 'place du front de mer' else meilleur((x, z), d)
    if r < 19.0: return 'etroit %.1f' % r
    m = 'x'
    for R in np.arange(min(rmax, r-5.3), 13.4, -1.0):
        m = giratoire(c, float(round(R, 1)), nom)
        if m == '': return ''
    return m
bout = min((n for i, e in enumerate(E) if e['t'] == 1 for n in (e['a'], e['b'])), key=lambda n: np.hypot(N[n][0]+2790, N[n][1]+2514)); print('bout de la rocade', bout, np.round(N[bout]))
c0 = (-2772, -2572); p0 = np.array(N[bout]); d1 = None
for i, e in enumerate(E):      # le trafic peut de nouveau aller jusqu'au bout
    if e['t'] == 1 and bout in (e['a'], e['b']): k = 0 if e['b'] == bout else 1; e['f'][k] &= ~1; touche.add(i); q = e['q'] if k == 0 else e['q'][::-1]; d1 = (q[-1]-q[-2])/np.hypot(*(q[-1]-q[-2])); N.append(tuple(c0)); fin = len(N)-1; print('rocade', i, 'drapeaux', e['f'])
p1 = p0+d1*22; E.append(dict(t=2, h=6.6, ea=[19.2, 6.6, 3.0, 2.0], a=bout, b=fin, v=[3.3, 3.3, 3.3, 3.3, 9.0, 1.0, 2.0, 2.0], f=[2, 2], q=np.array([p0, p0+d1*11, p1, p1+(np.array(c0)-p1)*.3, c0]), lib=True)); touche.add(len(E)-1); RACC = len(E)-1
for x, z, nom, R in MAIN: print(nom, essaie(x, z, nom, R) or 'ok', ronds[-1:] and ronds[-1]['r'])
# grands carrefours : le centre d'abord, puis le reste de la ville
adj = {}
for i, e in enumerate(E):
    if e['lib'] and e['a'] != e['b']: adj.setdefault(e['a'], []).append(i); adj.setdefault(e['b'], []).append(i)
cand = []
for n, L in list(adj.items()):
    if n >= len(D['N']) or len(L) < 3 or not any(E[i]['t'] == 2 for i in L) or any(E[i]['t'] in (1, 4, 5) for i in L): continue
    r, c = meilleur(N[n], 14)
    if r >= 20: cand.append((r, c))
centre = lambda c: c[0] < -2600 and c[1] < -700
cand.sort(key=lambda q: (not centre(q[1]), -q[0])); nc = nh = 0
for r, c in cand:
    if r > 60 or any(np.hypot(c[0]-q['c'][0], c[1]-q['c'][1]) < 130 for q in ronds): continue
    if np.hypot(c[0]+3022, c[1]+2420) < 90: continue      # place de l'Emir : anneau deja trace
    if centre(c) and nc >= 9 or not centre(c) and nh >= 14: continue
    lieu = min(D['lieux'], key=lambda w: (w[1]-c[0])**2+(w[2]-c[1])**2)[0]; m = essaie(c[0], c[1], lieu, 20.0, 0)
    if m == '': nc += centre(c); nh += not centre(c); print('giratoire', lieu, [round(float(v)) for v in c], 'rayon', ronds[-1]['r'], 'bras', len(ronds[-1]['bras']))
print('giratoires crees', len(ronds), 'centre', nc+1)
# anneaux deja traces : Maqam et place de l'Emir
sens_anneau([12682, 12683, 12684], (-2018, 945))
def boucle(c, rmin, rmax):      # tour de place deja trace : noeuds de la boucle
    L = []
    for i, e in enumerate(E):
        if not e['lib'] or e['a'] == e['b'] or e['t'] != 2: continue
        d = np.hypot(*(e['q']-np.array(c)).T)
        if d.min() > rmin and d.max() < rmax: L.append(i)
    while True:
        deg = {}
        for i in L:
            for n in (E[i]['a'], E[i]['b']): deg[n] = deg.get(n, 0)+1
        M = [i for i in L if deg[E[i]['a']] > 1 and deg[E[i]['b']] > 1]
        if len(M) == len(L): return set(deg)
        L = M
em = boucle((-3022, -2420), 20, 58); print('place de l Emir, noeuds', len(em), giratoire((-3022, -2420), 30.0, 'ساحة الأمير عبد القادر', 4.9, em, False) or 'ok')
## 4. sol : la chaussee reprend l'enrobe partout ou passe une rue, sauf sur un trottoir
print('emprise des rues...'); LARG = lambda e: min(e['h'], 9.0) if e['t'] in (2, 7) else e['h']
lignes = [LineString(e['q']).buffer(LARG(e)+.3, cap_style='round') for e in E if e['lib'] and e['a'] != e['b'] and e['t'] != 4]; RUE = unary_union(lignes); RUE = RUE.buffer(5.0).buffer(-5.0)
m = np.zeros((SH, SW), np.uint8)
def rem(im, g, v, k=(kx, kz)):
    for q in getattr(g, 'geoms', [g]):
        if q.geom_type != 'Polygon' or q.is_empty: continue
        t = np.zeros_like(im) if q.interiors and im.size < 4e6 else None
        cv2.fillPoly(im, [np.int32((np.array(r.coords)-[X0, Z0])*[k[0], k[1]]*16) for r in [q.exterior]+list(q.interiors)], v, shift=4)
rem(m, RUE.difference(UU.buffer(.2)), 1); herbe = ((sol[:, :, 1] > 90) | (sol[:, :, 2] > 90)) & (m > 0); print('sol repeint m2', int(herbe.sum()/kx/kz))
dd = np.clip(cv2.distanceTransform(m, cv2.DIST_L2, 5)/kx*20+30, 0, 255).astype(np.uint8); sol[herbe] = 0; sol[:, :, 0] = np.where(herbe, dd, sol[:, :, 0]); cv2.imwrite('/tmp/sol_retouche.png', sol[:, :, ::-1])

## 5. mer visible sous une chaussee roulable : on remonte le relief dessine
S = [Polygon([(t[1], t[2]), (t[3], t[4]), (t[5], t[6])]) for t in D['S']]; P = 4.0; W, H = int((NX-1)*G/P), int((NZ-1)*G/P); couv = np.zeros((H, W), np.uint8)
cv2.setNumThreads(2)
for s in S:
    if s.area > .01: cv2.fillPoly(couv, [np.int32((np.array(s.exterior.coords)-[X0, Z0])/P*16)], 1, shift=4)
zz, xx = np.mgrid[0:H, 0:W]; fx = (xx+.5)*P/G; fz = (zz+.5)*P/G; I = np.minimum(fx.astype(int), NX-2); J = np.minimum(fz.astype(int), NZ-2); u = fx-I; v = fz-J
def inter(h): return np.where(u >= v, h[J, I]+(h[J, I+1]-h[J, I])*u+(h[J+1, I+1]-h[J, I+1])*v, h[J, I]+(h[J+1, I+1]-h[J+1, I])*u+(h[J+1, I]-h[J, I])*v)
a = inter(hp); b = inter(hv); trou = (a > -1.5) & (b < a-.35) & (couv == 0); montee = (xx*P+X0 > -1990) & (xx*P+X0 < -1380) & (zz*P+Z0 > 280) & (zz*P+Z0 < 800); trou &= ~montee; rel = {}
for z, x in zip(*np.where(trou)):
    for dz in (0, 1):
        for dx in (0, 1):
            k = (J[z, x]+dz)*NX+I[z, x]+dx; h = float(hp[J[z, x]+dz, I[z, x]+dx])
            if h > -6: rel[int(k)] = round(h-.04, 3)
print('trous du sol m2', int(trou.sum()*16), 'mailles relevees', len(rel))

## 6. rive : garde-corps la ou la ville touche l'eau
sable = unary_union([s for s, t in zip(S, D['S']) if t[0] == 6 and s.area > .01]); murs = [LineString([(w[0], w[1]), (w[2], w[3])]) for w in D['M'] if abs(w[0]-w[2])+abs(w[1]-w[3]) > .1]; TM = STRtree(murs); rive = []; rue_l = RUE.buffer(1.2)
bords = [r for g in getattr(TERRE.buffer(-1.1), 'geoms', [TERRE.buffer(-1.1)]) for r in [g.exterior]+list(g.interiors)]
for L in bords:
    if L.length < 30: continue
    n = max(2, int(L.length/2.4)); prev = None; run = []
    for i in range(n+1):
        p = L.interpolate(min(i*2.4, L.length)); ok = X0+30 < p.x < X0+9760-30 and Z0+30 < p.y < Z0+6400-30
        if ok and (sable.distance(p) < 5 or rue_l.contains(p)): ok = False
        if ok:
            k = TM.nearest(p)
            if murs[k].distance(p) < 5: ok = False
        if ok: run.append((round(p.x, 2), round(p.y, 2)))
        if (not ok or i == n) and run:
            if len(run) >= 4: rive.append(run)
            run = []
print('garde-corps', len(rive), 'troncons', int(sum(len(r)*2.4 for r in rive)), 'm')

## 7. vides : tout l'enrobe ou aucune voie ne passe devient placette, terre-plein ou trottoir elargi
enr = ((sol[:, :, 1] < 90) & (sol[:, :, 2] < 90)).astype(np.uint8); DOM = contours(enr, kx, kz).intersection(TERRE); dalles = unary_union([s.buffer(.05) for s in S if s.area > .01]); COUR = box(-2910, -1728, -2790, -1580)
for r in ronds: RUE = RUE.union(Point(r['c']).buffer(r['r']+r['h']+.3, 48))
ilots = [Point(r['c']).buffer(r['r']-r['h'], 48) for r in ronds]; vide = DOM.difference(RUE.buffer(.6)).difference(UU.buffer(.15)).difference(dalles).difference(COUR); vide = vide.buffer(-2.2).buffer(2.2, join_style='round'); places = []
for g in getattr(vide, 'geoms', [vide]):
    if g.geom_type != 'Polygon' or g.area < 45: continue
    c = g.representative_point()
    if not (X0+60 < c.x < X0+9700 and Z0+70 < c.y < Z0+6320): continue
    places.append(g.simplify(.35))
places.sort(key=lambda g: -g.area); print('vides', len(places), 'surface', int(sum(g.area for g in places)), 'plus grands', [(int(g.area), round(g.representative_point().x), round(g.representative_point().y)) for g in places[:25]])
json.dump([[list(map(list, g.exterior.coords)), [list(map(list, r.coords)) for r in g.interiors]] for g in places], open('/tmp/vides.json', 'w'))

## 8. resultats pour ecrire.py
import pickle
pickle.dump(dict(N=N, E=E, touche=sorted(touche), feux_off=sorted(set(feux_off)), ronds=ronds, rel=rel, rive=rive, places=places, FERME=FERME, RUE=RUE, UU=UU, TERRE=TERRE), open('/tmp/retouches.pkl', 'wb')); print('rues touchees', len(touche), 'noeuds', len(N))
