# Dzair Moto : planche de bord, console et garniture de porte des voitures dont l'interieur d'origine est nu (python3 planches.py symbol clio5 p208 golf2)
# Surface implicite, en mm dans le repere de la voiture (x a droite, y vers le haut, z vers le conducteur). Ecrit models/hi_<voiture>.glb (planche) et models/hj_<voiture>.glb (porte)
import numpy as np, sys
from skimage import measure
sys.path.insert(0, '/home/claude/pc/tools/pc'); from mains import smin, cone, reduit; from volants import boite, seg2, ecrit, MAT as MV, CUIR, PLAST, NOIR, SATIN, CHROME, FIL, BLANC
PC = '/home/claude/pc/'; CUIR2, PLAST2, DECO, ROUGE, CREUX = 10, 11, 12, 13, 14
def v(*a): return np.array(a, float)
#  profil (z, y) de la planche et de la console ; cad : cadrans (centre, l, h, inclinaison) ; ecr : ecran
S = {
 'clio5': dict(prof=[(-900, 1014), (-620, 1020), (-540, 1014), (-508, 988), (-500, 900), (-503, 805), (-535, 762), (-900, 762)], cons=[(-505, 835), (-462, 822), (-438, 738), (-395, 727), (230, 727), (230, 540), (-505, 540)], cx=(-48, 214), cad=((-375, 950, -526.4), 292, 120, 7.5), ecr=((-30, 962, -470), 140, 185), bande=(868, 21), deco=((.52, .53, .55), .28, .85, 0), fil=(.85, .30, .05), haut=((.105, .102, .102), .60, 0, 1), bas=((.20, .20, .205), .66, 0, 3), aer=[(-608, 928, 88, 50), (118, 905, 74, 50), (206, 905, 74, 50), (606, 928, 88, 50)], clim=((92, 786, -450), -15, 'num'), lev=(84, 727, -232, 'manuel'), frein=(150, 727, -60), porte=-706),
 'p208': dict(prof=[(-1000, 1000), (-680, 1000), (-585, 975), (-535, 925), (-516, 880), (-514, 800), (-545, 752), (-1000, 752)], cons=[(-520, 835), (-468, 820), (-418, 722), (-340, 668), (-160, 650), (230, 648), (230, 470), (-520, 470)], cx=(-48, 216), cad=((-396.5, 964, -541.2), 288, 124, 7.5), ecr=((10, 1008, -520), 220, 120), bande=(884, 17), deco=((.34, .35, .37), .25, .85, 0), fil=(.35, .80, .10), haut=((.100, .100, .104), .60, 0, 1), bas=((.185, .185, .19), .66, 0, 3), aer=[(-612, 905, 80, 52), (-62, 862, 84, 44), (60, 862, 84, 44), (606, 905, 84, 52)], clim=((84, 790, -452), -26, 'piano'), lev=(88, 655, -205, 'manuel'), frein=(154, 650, -40), porte=-700),
 'symbol': dict(prof=[(-1300, 1036), (-1010, 1008), (-880, 964), (-770, 950), (-722, 926), (-708, 890), (-712, 825), (-760, 776), (-1300, 776)], cons=[(-725, 860), (-694, 845), (-672, 720), (-640, 585), (-560, 556), (160, 548), (160, 380), (-725, 380)], cx=(-100, 172), cad=((-415, 1015, -835), 300, 102, 14.5), ecr=((30, 1018, -800), 190, 108), bande=(892, 15), deco=((.50, .50, .52), .35, .80, 0), fil=None, haut=((.115, .115, .118), .72, 0, 3), bas=((.40, .385, .355), .70, 0, 3), aer=[(-610, 905, 92, 50), (-46, 880, 92, 50), (62, 880, 92, 50), (608, 905, 92, 50)], clim=((36, 770, -681), -9, 'ronds'), lev=(40, 556, -400, 'manuel'), frein=(110, 548, -150), porte=-722),
 'golf2': dict(prof=[(-900, 984), (-620, 982), (-500, 968), (-468, 942), (-452, 860), (-462, 796), (-530, 770), (-900, 770)], cons=[(-480, 800), (-444, 792), (-440, 600), (-415, 540), (-330, 430), (100, 400), (100, 300), (-480, 300)], cx=(-132, 186), cad=((-324.6, 906, -531), 267.4, 110, 8.5), ecr=None, bande=(842, 5), deco=((.62, .02, .02), .35, 0, 0), fil=None, haut=((.085, .085, .088), .74, 0, 3), bas=((.10, .10, .104), .74, 0, 3), aer=[(-600, 905, 78, 60), (-20, 905, 74, 64), (66, 905, 74, 64), (596, 905, 78, 60)], clim=((28, 742, -438), 0, 'glissieres'), lev=(28, 425, -250, 'golf'), frein=(96, 405, -40), porte=-650)}
def poly(Z, Y, L):      # distance signee a un polygone (z, y)
    d = np.full(Z.shape, 1e9); s = np.ones(Z.shape); n = len(L)
    for i in range(n):
        a = L[i]; b = L[i-1]; ex, ey = b[0]-a[0], b[1]-a[1]; wx, wy = Z-a[0], Y-a[1]; h = np.clip((wx*ex+wy*ey)/(ex*ex+ey*ey), 0, 1); d = np.minimum(d, (wx-ex*h)**2+(wy-ey*h)**2); c1, c2, c3 = Y >= a[1], Y < b[1], ex*wy > ey*wx; s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
    return s*np.sqrt(d)
def zface(L, y):      # z de la face du conducteur a cette hauteur
    o = -1e9
    for i in range(len(L)):
        a, b = L[i], L[i-1]
        if min(a[1], b[1]) <= y <= max(a[1], b[1]) and a[1] != b[1]: o = max(o, a[0]+(b[0]-a[0])*(y-a[1])/(b[1]-a[1]))
    return o
def repere(P, c, tx=0., ty=0.):      # repere local : origine c, bascule tx (deg, + : regarde vers le haut), lacet ty (+ : vers la gauche)
    a, b = np.radians(tx), np.radians(ty); n = v(-np.sin(b)*np.cos(a), np.sin(a), np.cos(b)*np.cos(a)); x = np.cross([0, 1, 0], n); x /= np.linalg.norm(x); y = np.cross(n, x); M = np.stack([x, y, n]); return (P-v(*c))@M.T, M
def maille(f, lo, hi, pas, tri=None):      # f(P) -> [(distance, matiere)]
    lo = np.array(lo, float); n = ((np.array(hi)-lo)/pas).astype(int)+1; g = [lo[i]+pas*np.arange(n[i]) for i in range(3)]; F = np.empty(n, np.float32); pq = max(1, int(1.2e6/(n[1]*n[2])))
    for i in range(0, n[0], pq): F[i:i+pq] = np.min([d for d, _ in f(np.stack(np.meshgrid(g[0][i:i+pq], g[1], g[2], indexing='ij'), -1))], 0)
    if F.min() > 0 or F.max() < 0: return None
    V, I, _, _ = measure.marching_cubes(F, 0., spacing=(pas,)*3); V = V+lo
    if tri and len(I) > tri: V, I = reduit(V, I, tri)
    h = lambda P: np.min([d for d, _ in f(P)], 0); e = pas*.45; N = np.stack([h(V+np.eye(3)[a]*e)-h(V-np.eye(3)[a]*e) for a in range(3)], -1); N /= np.maximum(1e-9, np.linalg.norm(N, axis=1))[:, None]
    for _ in range(2): V = V-N*h(V)[:, None]*.9
    t = V[I]; nn = np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0]); I = I[:, ::-1] if (nn*N[I[:, 0]]).sum() < 0 else I; c = V[I].mean(1); L = f(c-N[I].mean(1)*.2); m = np.array([x[1] for x in L])[np.argmin([x[0] for x in L], 0)]; oc = np.zeros(len(V))
    for d_, w in ((4, .4), (12, .35), (28, .25)): oc += w*np.clip(h(V+N*d_)/d_, 0, 1)
    return V, N, np.clip(.12+.88*oc, 0, 1), I, m
def aerateur(l, h):      # lamelles orientables, molette au milieu, jonc satine
    def f(Q):
        X, Y, Z = Q[..., 0], Q[..., 1], Q[..., 2]; cad = boite(Q, (0, 0, 0), (l/2+4, h/2+4, 7), 7); tr = boite(Q, (0, 0, 6), (l/2, h/2, 26), 5); d = np.maximum(cad, -tr); fond = boite(Q, (0, 0, -19), (l/2+2, h/2+2, 3), 2); O = [(d, SATIN), (fond, CREUX)]; n = 5; p = h/n
        for i in range(n): y = -h/2+p*(i+.5); O.append((boite(np.stack([X, (Y-y)*.94-(Z+5)*.30, (Z+5)*.95+(Y-y)*.30], -1), (0, 0, 0), (l/2-1, 1.25, 10), 1.), PLAST))
        for i in range(-2, 3): O.append((boite(Q, (i*l/5.2, 0, -12), (.9, h/2, 6), .8), CREUX))
        O.append((boite(Q, (0, 0, 5), (5.5, 4.2, 4.2), 1.8), SATIN)); return O
    return f, (l/2+6, h/2+6, 24)
def climat(t):
    def f(Q):
        X, Y, Z = Q[..., 0], Q[..., 1], Q[..., 2]; O = []; sg = lambda a, b: seg2(X, Y, a, b)
        if t == 'ronds':
            O.append((boite(Q, (0, 0, 0), (112, 38, 8), 9), NOIR))
            for x in (-70, 0, 70):
                r = np.hypot(X-x, Y); O.append((np.maximum(np.abs(r-27)-1.6, np.abs(Z-8.5)-2.2), SATIN)); cr = .55*(np.cos(np.arctan2(Y, X-x)*28) > 0); O.append((np.maximum(r-21+cr, np.abs(Z-15)-10), PLAST)); O.append((np.maximum(boite(Q, (x, 11, 25.4), (1.1, 8, .8), .4), -99), BLANC))
                for k in range(-4, 5): a = np.radians(90+k*28); O.append((np.maximum(np.hypot(X-x-32*np.cos(a), Y-32*np.sin(a))-1.05, np.abs(Z-8.2)-.5), BLANC if k else ROUGE))
        elif t == 'num':
            O.append((boite(Q, (0, 0, 0), (104, 30, 7), 9), NOIR))
            for x in (-64, 0, 64): r = np.hypot(X-x, Y+2); cr = .45*(np.cos(np.arctan2(Y+2, X-x)*36) > 0); O.append((np.maximum(r-18.5+cr, np.abs(Z-13)-9), PLAST)); O.append((np.maximum(np.abs(r-19.2)-1.3, np.abs(Z-9)-3), SATIN)); O.append((np.maximum(np.abs(boite(np.stack([X, Y, Z*0], -1), (x, -2, 0), (8.5, 4.2, 1), 1.5)+.55)-.35, np.abs(Z-22.1)-.35), BLANC))
            for x in (-32, 32):
                for y in (-12, 9): O.append((boite(Q, (x, y, 7.2), (10, 7.5, 1.8), 2), PLAST)); O.append((np.maximum(sg((x-3, y), (x+3, y))-.5, np.abs(Z-9.2)-.3), BLANC))
        elif t == 'piano':      # touches « piano » de la 208
            O.append((boite(Q, (0, 2, 0), (106, 22, 6), 6), NOIR))
            for i in range(7): x = -87+i*29; O.append((boite(np.stack([X, (Y-4)*.9+(Z-8)*.43, (Z-8)*.9-(Y-4)*.43], -1), (x, 0, 0), (12.6, 13, 3.2), 2), SATIN)); O.append((np.maximum(np.abs(np.hypot(X-x, Y-6)-3.4)-.5 if i % 2 else sg((x-3, 5), (x+3, 8))-.55, np.abs(Z-11.0)-1.0), CREUX))
            O.append((boite(Q, (0, -40, -1), (98, 9, 5), 4), PLAST))
        else:      # glissieres de la Golf 2
            O.append((boite(Q, (0, 0, 0), (100, 40, 6), 4), PLAST))
            for y in (20, 0, -20): O.append((np.maximum(boite(Q, (0, y, 6), (74, 1.6, 3), 1), -99), CREUX)); x = {20: -36, 0: 12, -20: 44}[y]; O.append((boite(Q, (x, y, 11), (6.5, 7.5, 7), 2.5), NOIR)); O.append((boite(Q, (x, y, 18), (.7, 6, .6), .3), BLANC))
            for i in range(9): O.append((np.maximum(np.hypot(X+72-i*18, Y-31)-1.1, np.abs(Z-6.2)-.5), ROUGE if i > 4 else BLANC))
        return O
    return f, (122, 56, 30)
def boutons(n):      # rangee : verrouillage, warning au milieu
    def f(Q):
        X, Y, Z = Q[..., 0], Q[..., 1], Q[..., 2]; O = [(boite(Q, (0, 0, 0), (n*13+3, 11, 4), 4), NOIR)]
        for i in range(n):
            x = (i-(n-1)/2)*26; O.append((boite(Q, (x, 0, 4.6), (11.6, 8.4, 1.8), 1.6), PLAST)); w = i == n//2; tri = np.maximum(np.maximum(-(Y+3.4), .866*(X-x)+.5*Y-2.2), -.866*(X-x)+.5*Y-2.2); O.append((np.maximum(np.abs(tri)-.45 if w else seg2(X, Y, (x-3, 0), (x+3, 0))-.5, np.abs(Z-6.6)-.3), ROUGE if w else BLANC))
        return O
    return f, (n*13+8, 15, 10)
def levier(t):
    def f(Q):      # y vers le haut
        X, Y, Z = Q[..., 0], Q[..., 1], Q[..., 2]; a = np.arctan2(Z, X); r = np.hypot(X, Z); O = [(boite(np.stack([X, Z, Y], -1), (0, 0, 0), (52, 62, 4), 14), SATIN)]; h = np.clip(Y/78, 0, 1); O.append((np.maximum((r-(40-26*h**.75)-1.7*np.sin(Y*.42+1.5*np.sin(a*4))*(1-h*.5)-1.2*np.cos(a*4)*(1-h))*.72, np.maximum(-Y, Y-80)), CUIR)); O.append((np.maximum(r-5.2, np.abs(Y-95)-28), CHROME))
        if t == 'golf': b = np.linalg.norm(Q-v(0, 132, 0), axis=-1)-22.5; O.append((b, BLANC if False else NOIR)); O += [(np.maximum(np.abs(np.hypot(X, Z)-9)-.6, np.abs(b)-.5), BLANC)]
        else:
            b = smin(np.linalg.norm((Q-v(0, 128, 0))*v(1.12, .82, 1.0), axis=-1)-22, cone(Q, v(0, 104, 0), v(0, 122, 0), 11, 17)[0], 8.); O.append((b, CUIR)); O.append((np.maximum(np.hypot(X, Z)-15, np.abs(Y-154.2)-1.6), CHROME)); g = np.minimum(np.minimum(seg2(X, Z, (-5, -6), (-5, 6)), seg2(X, Z, (0, -6), (0, 6))), np.minimum(seg2(X, Z, (5, -6), (5, 6)), seg2(X, Z, (-5, 0), (5, 0)))); O.append((np.maximum(g-.6, np.abs(Y-156)-.4), CREUX))
        return O
    return f, (60, 166, 70)
def frein():
    def f(Q): a, _ = cone(Q, v(0, 8, 60), v(0, 36, -118), 15, 12); b, _ = cone(Q, v(0, 36, -118), v(0, 38, -130), 7.5, 7); g, _ = cone(Q, v(0, 2, 74), v(0, 10, 40), 24, 17); return [(a, CUIR), (b, CHROME), (g, CUIR)]
    return f, (30, 60, 140)
def porte(q):      # accoudoir, platine des vitres, poignee, grille du haut-parleur ; cote conducteur, X vers l'habitacle
    def f(Q):
        X, Y, Z = Q[..., 0], Q[..., 1], Q[..., 2]; ac, h = cone(Q, v(18, -6, -330), v(24, -16, 190), 24, 30); ac = np.maximum(ac, -(X+6)); pl = boite(np.stack([Z, X, Y], -1), (-175, 34, 20), (82, 19, 6), 7); O = [(ac, CUIR), (pl, NOIR)]
        for i, z in enumerate((-222, -190, -158, -126)): O.append((boite(np.stack([Z, X, Y], -1), (z, 34, 26.5), (12.5, 11, 3.2), 2.4), PLAST)); O.append((np.maximum(seg2(Z, X, (z-3, 34), (z+3, 34))-.5, np.abs(Y-29.9)-.35), BLANC))
        co = boite(np.stack([Z, Y, X], -1), (-210, 128, 4), (62, 20, 9), 14); cr = boite(np.stack([Z, Y, X], -1), (-210, 128, 12), (55, 14, 10), 11); O.append((np.maximum(co, -cr), SATIN)); pg, _ = cone(Q, v(12, 128, -258), v(20, 128, -172), 6.5, 5); O.append((pg*.9, CHROME)); r = np.hypot(Z+300, Y+190); O.append((np.maximum(np.abs(r-82)-3, np.abs(X-3)-4), SATIN)); tr = np.hypot((Z+300+500) % 9-4.5, (Y+190+450) % 9-4.5)-2.3; O.append((np.maximum(np.maximum(r-80, np.abs(X-2)-3), -np.maximum(tr, -(X-1.5))), PLAST)); b = boite(np.stack([Z, Y, X], -1), (-60, 118, 1), (250, 11, 4), 4); O.append((np.maximum(b, -co+3), DECO)); return O
    return f, [(-8, -285, -395), (70, 160, 225)]
def fait(k):
    q = S[k]; M = dict(MV); M[CUIR2] = q['haut']; M[PLAST2] = q['bas']; M[DECO] = q['deco']; M[ROUGE] = ((.80, .05, .04), .5, 0, 0); M[CREUX] = ((.03, .03, .032), .8, 0, 0); M[FIL] = (q['fil'] or (.5, .5, .5), .8, 0, 0); G = []; prof, cons = q['prof'], q['cons']; x0, x1 = q['cx']; (cc, cl, ch, ci) = q['cad']; yb, hb = q['bande']
    if k == 'symbol': M[PLAST] = ((.16, .16, .165), .6, 0, 3)
    def corps(P):
        X, Y, Z = P[..., 0], P[..., 1], P[..., 2]; bo = np.maximum(0, np.abs(X)-560)/140; Zc = Z+bo*bo*26; d = np.maximum(poly(Zc, Y, prof)-5, np.abs(X)-705); co = np.maximum(poly(Z, Y, cons)-6, np.maximum(x0-X, X-x1)); co = co-np.minimum(0, 0); d = smin(d, smin(co, np.maximum(poly(Z, Y, cons)-6, np.maximum(x0-X, X-x1)), .1), 14.)
        Q, _ = repere(P, cc, ci); t = boite(Q, (0, 0, 60), (cl/2+5, ch/2+5, 62.5), 9); vis = boite(np.stack([Q[..., 0], Q[..., 1]-6, (Q[..., 2]-4)/(1+.9*np.clip(Q[..., 1]/ch+.5, 0, 1))], -1), (0, 0, 0), (cl/2+17, ch/2+15, 30), 16); d = smin(d, vis, 9.); d = np.maximum(d, -t)
        rai = np.minimum(np.abs(np.abs(Y-yb)-hb-1.3)-.9, 99); d = np.maximum(d, -np.maximum(rai, -(d+2.2)))      # joints creux de part et d'autre du bandeau
        if k != 'golf2': bg = np.abs(boite(np.stack([X, Y, Z*0], -1), (430, yb-hb-44, 0), (185, 36, 1), 10)+.9)-.9; d = np.maximum(d, -np.maximum(bg, -(d+2.0)))      # boite a gants
        return d
    def f(P):
        X, Y, Z = P[..., 0], P[..., 1], P[..., 2]; d = corps(P); Q, _ = repere(P, cc, ci); m_b = (np.abs(Y-yb) < hb+.6) & (Z > zface(prof, yb)-40) & ~((np.abs(Q[..., 0]) < cl/2+17) & (np.abs(Q[..., 1]) < ch/2+18)); hau = (Y > yb) & ~m_b; L = 1e3; return [(d+L*~m_b, DECO), (d+L*~hau, CUIR2), (d+L*(m_b | hau), PLAST2)]
    ymin = min(p[1] for p in cons)-4; zmax = max(p[0] for p in cons)+8; zmin = -600 if k not in ('symbol',) else -900; r = maille(f, (-712, 745, zmin-180), (712, 1062, max(max(p[0] for p in prof)+52, max(p[0] for p in cons if p[1] > 745)+12)), 3.2, 46000); G.append((r, None))
    def fc(P): return [(np.maximum(corps(P), 0*P[..., 0]-1e3), PLAST2)]
    r = maille(fc, (x0-10, max(ymin, 380), min(p[0] for p in cons)-4), (x1+10, 747, zmax), 4., 9000); G.append((r, None))
    def pose(fb, c, tx, ty, pas, tri):      # piece fine posee dans son repere
        g, b = fb; _, R = repere(np.zeros(3), c, tx, ty); lo, hi = (b if isinstance(b, list) else [(-b[0], -b[1], -b[2]), b]); r = maille(g, lo, hi, pas, tri)
        if r: V, N, ao, I, m = r; G.append(((V@R+v(*c), N@R, ao, I, m), None))
    for (x, y, l, h) in q['aer']: a = np.sign(x)*max(0, abs(x)-560)/140; pose(aerateur(l, h), (x, y, zface(prof, y)-abs(a)**2*26+7.5), 4, -np.degrees(np.arctan(2*a*26/140)), 1.1, 9000)
    (c, t, ty) = q['clim']; pose(climat(ty), c, -t if False else max(0, -t), 0, 1.0, 16000); pose(boutons(5), (c[0], c[1]+(58 if ty != 'piano' else 48), zface(cons, c[1]+50)+6), 8, 0, 1.0, 5000)
    x, y, z, ty = q['lev']; G.append((maille(lambda P: levier(ty)[0](P-v(x, y, z)), (x-62, y-6, z-72), (x+62, y+168, z+72), 1.5, 12000), None)); x, y, z = q['frein']; G.append((maille(lambda P: frein()[0](P-v(x, y, z)), (x-30, y-24, z-142), (x+30, y+62, z+102), 2., 4000), None))
    if q['fil']:      # double couture au bord du dessus
        y1 = prof[3][1]-4; z1 = zface(prof, y1)+5.2; X = np.arange(-690, 690, 6.4); V, N, I = [], [], []
        for dy, dz in ((0, 0), (-9, 1.0)):
            for xx in X:
                if abs(xx-cc[0]) < cl/2+20 and y1 < cc[1]+ch/2+20: continue
                bo = max(0, abs(xx)-560)/140; o = len(V); n_ = 6
                for s_ in (-1, 1):
                    for j in range(n_): a = 2*np.pi*j/n_; V.append((xx+s_*2.2, y1+dy+.8*np.cos(a), z1+dz-bo*bo*26+.8*np.sin(a))); N.append((0, np.cos(a), np.sin(a)))
                for j in range(n_): j2 = (j+1) % n_; I += [(o+j, o+n_+j, o+n_+j2), (o+j, o+n_+j2, o+j2)]
        V, N, I = np.array(V), np.array(N), np.array(I); t = V[I]; nn = np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0]); I = I[:, ::-1] if (nn*N[I[:, 0]]).sum() < 0 else I; G.append(((V, N, np.ones(len(V)), I, np.full(len(I), FIL)), None))
    sortie(k, 'hi', [g[0] for g in G if g[0] is not None], M)
    g, b = porte(q); r = maille(g, b[0], b[1], 1.6, 26000); V, N, ao, I, m = r; c = v(q['porte'], 748 if k != 'golf2' else 730, 0); sortie(k, 'hj', [(V+c, N, ao, I, m)], M)
def sortie(k, pre, G, M):
    A = [[] for _ in range(6)]; o = 0
    for V, N, ao, I, m in G:
        for z in np.unique(m): J = I[m == z]; u, inv = np.unique(J, return_inverse=True); col, ro, me, co = M[z]; n = len(u); [a.append(b) for a, b in zip(A, (V[u]/1000, N[u], np.tile([ro, me], (n, 1)), np.tile([0., co], (n, 1)), np.c_[np.tile(np.array(col)*255, (n, 1)), ao[u]*255], inv.reshape(-1, 3)+o))]; o += n
    V, N, UV, U2, C, I = [np.concatenate(x) for x in A]; ecrit(PC+f'models/{pre}_{k}.glb', k, V, N, UV, U2, C, I); np.savez(f'/tmp/{pre}_{k}.npz', V=V, N=N, C=C, I=I, UV=UV); print(pre, k, len(V), 'sommets', len(I), 'triangles', flush=True)
def radio(Q):      # autoradio a cassette, 182 x 53
    X, Y, Z = Q[..., 0], Q[..., 1], Q[..., 2]; O = [(boite(Q, (0, 0, -8), (91, 26.5, 14), 3), NOIR), (np.maximum(boite(Q, (0, 0, 4), (93.5, 29, 4), 4), -boite(Q, (0, 0, 6), (90, 25.5, 9), 3)), SATIN)]
    for x in (-76, 76): r = np.hypot(X-x, Y); cr = .5*(np.cos(np.arctan2(Y, X-x)*24) > 0); O += [(np.maximum(r-11.5+cr, np.abs(Z-13)-8), PLAST), (np.maximum(np.abs(r-13)-1, np.abs(Z-7)-2.5), SATIN), (boite(Q, (x, 7, 21.2), (.8, 3.5, .5), .3), BLANC)]
    fe = boite(Q, (-8, 11, 6), (50, 6, 4), 1.5); O.append((fe, CREUX)); O.append((boite(Q, (-8, 11, 5), (47, 4.4, 2.2), 1), PLAST))
    for i in range(6): O.append((boite(Q, (-50+i*17, -9, 8), (7.2, 5, 4), 1.4), PLAST)); O.append((boite(Q, (-50+i*17, -9, 12.1), (2.2, .5, .3), .2), BLANC))
    O.append((boite(Q, (52, 11, 6.6), (9, 5.5, 1.2), 1), FIL)); return O
def cendrier(Q): X, Y, Z = Q[..., 0], Q[..., 1], Q[..., 2]; r = np.hypot(X-70, Y); return [(boite(Q, (-20, 0, 0), (62, 20, 8), 4), PLAST), (boite(Q, (-20, 12, 8), (26, 3, 2.5), 2), CREUX), (np.maximum(r-13, np.abs(Z-3)-8), NOIR), (np.maximum(np.abs(r-14)-1.1, np.abs(Z-9)-2), SATIN)]
def porte_g2(Q):      # vinyle, panneau de tissu, tirette, manivelle de vitre, bac et grille de haut-parleur
    X, Y, Z = Q[..., 0], Q[..., 1], Q[..., 2]; B = lambda c, h, r: boite(np.stack([Z, Y, X], -1), (c[2], c[1], c[0]), (h[2], h[1], h[0]), r); tis = B((3, 60, -150), (6, 78, 300), 16); O = [(np.maximum(tis, -(np.abs(np.abs(B((3, 60, -150), (12, 78, 300), 16)+7)-1.2)-1.)), DECO)]
    a, _ = cone(Q, v(10, 8, -300), v(10, 8, -40), 9, 9); b, _ = cone(Q, v(34, 2, -270), v(34, 2, -70), 11, 11); O += [(smin(smin(b, cone(Q, v(8, 8, -292), v(34, 2, -262), 10, 11)[0], 10.), cone(Q, v(34, 2, -78), v(8, 8, -48), 11, 10)[0], 10.), CUIR)]
    m = v(12, -58, -330); r = np.hypot(Z-m[2], Y-m[1]); O.append((np.maximum(r-24, np.abs(X-8)-7), PLAST)); br, _ = cone(Q, v(18, -58, -330), v(26, -104, -255), 8.5, 6.5); O.append((br, PLAST)); O.append((np.maximum(np.hypot(Z+255, Y+104)-10, np.abs(X-42)-16), NOIR)); O.append((np.maximum(np.hypot(Z+330, Y+58)-9, np.abs(X-17)-2), SATIN))
    co = B((6, 118, -330), (7, 17, 46), 9); O.append((np.maximum(co, -B((12, 118, -330), (10, 12, 40), 7)), NOIR)); O.append((cone(Q, v(12, 118, -362), v(17, 118, -300), 5, 4)[0], SATIN))
    bac = B((20, -250, -60), (26, 62, 250), 14); O.append((np.maximum(bac, -B((30, -222, -60), (22, 70, 238), 10)), PLAST2)); r = np.hypot(Z+330, Y+200); tr = np.hypot((Z+830) % 8-4, (Y+700) % 8-4)-2.; O.append((np.maximum(np.maximum(r-66, np.abs(X-3)-4), -np.maximum(tr, -(X-2))), PLAST)); O.append((np.maximum(np.abs(r-68)-2.4, np.abs(X-3)-5.5), PLAST2)); O.append((B((2, 150, -120), (3.2, 2.2, 330), 1.5), FIL)); O.append((B((-8, -250, -90), (5, 190, 345), 4), CUIR2)); return O
def panneau(x, y0, y1, z0, z1, n=(14, 8)):      # garniture plate cote passager, tournee vers l'habitacle
    Z, Y = np.meshgrid(np.linspace(z0, z1, n[0]), np.linspace(y0, y1, n[1]), indexing='ij'); V = np.c_[np.full(Z.size, float(x)), Y.ravel(), Z.ravel()]; I = []
    for i in range(n[0]-1):
        for j in range(n[1]-1): a = i*n[1]+j; I += [(a, a+1, a+n[1]), (a+1, a+n[1]+1, a+n[1])]
    I = np.array(I); t = V[I[0]]; I = I[:, ::-1] if np.cross(t[1]-t[0], t[2]-t[0])[0] > 0 else I; return V, np.tile([-1., 0, 0], (len(V), 1)), .35+.5*np.clip((V[:, 1]-y0)/(y1-y0), 0, 1), I, np.full(len(I), CUIR2)
def golf2():      # planche d'origine : casquette large au-dessus des cadrans et de la platine centrale, tablette du passager, boite a gants
    k = 'golf2'; q = S[k]; M = dict(MV); N_ = ((.082, .082, .086), .66, 0, 3); M[PLAST2] = N_; M[PLAST] = ((.075, .075, .078), .58, 0, 3); M[CUIR2] = N_; M[DECO] = ((.13, .13, .14), .92, 0, 2); M[ROUGE] = ((.80, .05, .04), .5, 0, 0); M[CREUX] = ((.022, .022, .024), .8, 0, 0); M[FIL] = ((.62, .03, .03), .5, 0, 0); M[SATIN] = ((.15, .15, .155), .38, 0, 0); G = []; (cc, cl, ch, ci) = q['cad']
    def corps(P):
        X, Y, Z = P[..., 0], P[..., 1], P[..., 2]; B = lambda a, b, r: boite(P, [(a[i]+b[i])/2 for i in range(3)], [(b[i]-a[i])/2 for i in range(3)], r); bo = np.maximum(0, np.abs(X)-600)/110; Pz = np.stack([X, Y+(Z+520)*.06*(Z < -520), Z+bo*bo*22], -1); BZ = lambda a, b, r: boite(Pz, [(a[i]+b[i])/2 for i in range(3)], [(b[i]-a[i])/2 for i in range(3)], r)
        d = BZ((-708, 900, -900), (708, 966, -462), 20); bas = BZ((-708, 700, -900), (708, 905, -478), 16); d = smin(d, bas, 6.); d = np.maximum(d, -BZ((196, 846, -640), (660, 896, -380), 12))      # tablette du passager
        casq = B((-506, 786, -760), (176, 1000, -430), 20); d = smin(d, casq, 10.); inc = boite(P, (-168, 1006, -425), (330, 5, 26), 4.5); d = smin(d, inc, 7.)      # levre de la casquette
        Q, _ = repere(P, cc, ci); d = np.maximum(d, -boite(Q, (0, 0, 70), (cl/2+6, ch/2+6, 74), 8)); d = np.maximum(d, -boite(Q, (0, 0, 92), (cl/2+14, ch/2+18, 60), 12))
        d = np.maximum(d, -B((-152, 802, -444), (158, 984, -380), 8)); bg = np.abs(BZ((208, 716, -700), (672, 836, -440), 12)); d = np.maximum(d, -np.maximum(bg-1.2, -(d+4)))      # platine centrale, joint de la boite a gants
        d = np.maximum(d, -BZ((400, 806, -492), (480, 832, -440), 8)); d = smin(d, B((-500, 640, -760), (-150, 800, -500), 30), 14.)
        co = smin(np.maximum(poly(Z, Y, q['cons'])-8, np.maximum(q['cx'][0]-X, X-q['cx'][1])), B((-118, 560, -700), (172, 800, -452), 14), 16.); return d, co
    def f(P): d, co = corps(P); return [(smin(d, co, 10.), PLAST2)]
    G.append(maille(f, (-716, 620, -770), (716, 1022, -392), 2.8, 80000)); G.append(maille(lambda P: [(corps(P)[1], PLAST2)], (-142, 380, -490), (196, 622, 110), 4., 9000))
    def pose(fb, c, tx, ty, pas, tri, b):
        _, R = repere(np.zeros(3), c, tx, ty); r = maille(fb, [-x for x in b], b, pas, tri)
        if r: V, N, ao, I, m = r; G.append((V@R+v(*c), N@R, ao, I, m))
    for x, y, l, h, z, ty in ((-604, 916, 92, 60, -455, 0), (-72, 952, 126, 44, -436, 0), (74, 952, 126, 44, -436, 0), (604, 916, 92, 60, -455, 0)): g, b = aerateur(l, h); pose(g, (x, y, z), 3, ty, 1.0, 10000, b)
    g, b = boutons(8); pose(g, (2, 914, -440), 3, 0, .9, 9000, b); pose(radio, (2, 868, -440), 3, 0, .8, 16000, (98, 32, 26)); g, b = climat('glissieres'); pose(lambda Q: g(Q*v(1, 1.35, 1)), (2, 821, -440), 3, 0, .9, 9000, (106, 36, 24)); pose(cendrier, (10, 752, -436), 4, 0, 1., 6000, (92, 26, 16))
    x, y, z, ty = q['lev']; G.append(maille(lambda P: levier(ty)[0](P-v(x, y, z)), (x-62, y-6, z-72), (x+62, y+168, z+72), 1.4, 13000)); xf, yf, zf = q['frein']; G.append(maille(lambda P: frein()[0](P-v(xf, yf, zf)), (xf-30, yf-24, zf-142), (xf+30, yf+62, zf+102), 2., 4000)); pose(lambda Q: [(boite(Q, (0, 0, 0), (232, 1.6, 2), 1.2), FIL)], (440, 842, -474), 0, 0, 1.2, 1500, (236, 5, 5))
    G.append(panneau(711, 262, 806, -760, 400)); sortie(k, 'hi', [g for g in G if g is not None], M); r = maille(porte_g2, (-16, -444, -480), (64, 160, 262), 1.6, 36000); V, N, ao, I, m = r; c = v(q['porte']-4, 735, 0); sortie(k, 'hj', [(V+c, N, ao, I, m)], M)
if __name__ == '__main__':
    for k in (sys.argv[1:] or ['golf2']): golf2() if k == 'golf2' else fait(k)
