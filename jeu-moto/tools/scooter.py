"""Dzair Moto : scooter et pilote modelises par volumes (champs de distance), cotes relevees sur les vues orthographiques.
Sorties : sc_<matiere>.obj (scooter), pi_<piece>.obj (pilote). La couleur des sommets porte l'occlusion ambiante precalculee.
Repere : metres, avant = -Z, haut = +Y, sol = 0."""
import numpy as np, os, sys
from skimage import measure
import fast_simplification as fs
H = os.path.dirname(os.path.abspath(__file__)); OUT = H + '/../assets/'

# ------------------------------------------------------------------ champs de distance
def poly(u, v, pts):
    pts = np.asarray(pts, np.float32); d = np.full(u.shape, 1e9, np.float32); s = np.ones(u.shape, np.float32); n = len(pts); j = n - 1
    for i in range(n):
        e = pts[j] - pts[i]; wu, wv = u - pts[i, 0], v - pts[i, 1]; t = np.clip((wu * e[0] + wv * e[1]) / (e @ e), 0, 1)
        d = np.minimum(d, (wu - e[0] * t) ** 2 + (wv - e[1] * t) ** 2)
        c1 = v >= pts[i, 1]; c2 = v < pts[j, 1]; c3 = e[0] * wv > e[1] * wu
        s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s); j = i
    return s * np.sqrt(d)
def smooth_poly(pts, k=6):
    """arrondit un contour (Chaikin)"""
    p = np.asarray(pts, float)
    for _ in range(k and 2):
        q = np.roll(p, -1, 0); p = np.stack([p * .75 + q * .25, p * .25 + q * .75], 1).reshape(-1, 2)
    return p
def ext(d2, dx, r): a, b = d2 + r, dx + r; return np.hypot(np.maximum(a, 0), np.maximum(b, 0)) + np.minimum(np.maximum(a, b), 0) - r
def panel(pts, W, r, x0=0.0, rnd=True):
    """profil lateral (z, y) d'epaisseur variable W(z, y), bords arrondis r"""
    P = smooth_poly(pts) if rnd else pts
    def f(x, y, z): return ext(poly(z, y, P), np.abs(x - x0) - W(z, y), r)
    return f
def lut(zs, ws): return lambda z: np.interp(z, zs, ws)
def cap(a, b, ra, rb=None):
    a, b = np.array(a, np.float32), np.array(b, np.float32); rb = ra if rb is None else rb; e = b - a; L = e @ e
    def f(x, y, z):
        t = np.clip(((x - a[0]) * e[0] + (y - a[1]) * e[1] + (z - a[2]) * e[2]) / L, 0, 1)
        return np.sqrt((x - a[0] - e[0] * t) ** 2 + (y - a[1] - e[1] * t) ** 2 + (z - a[2] - e[2] * t) ** 2) - (ra + (rb - ra) * t)
    return f
def ell(c, r):
    def f(x, y, z):
        px, py, pz = (x - c[0]) / r[0], (y - c[1]) / r[1], (z - c[2]) / r[2]; k0 = np.sqrt(px * px + py * py + pz * pz); k1 = np.sqrt((px / r[0]) ** 2 + (py / r[1]) ** 2 + (pz / r[2]) ** 2)
        return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
    return f
def rbox(c, h, r):
    def f(x, y, z):
        q = [np.abs(x - c[0]) - h[0] + r, np.abs(y - c[1]) - h[1] + r, np.abs(z - c[2]) - h[2] + r]
        return np.sqrt(sum(np.maximum(k, 0) ** 2 for k in q)) + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0) - r
    return f
def U(*F): return lambda x, y, z: np.minimum.reduce([f(x, y, z) for f in F])
def SU(k, *F):
    def f(x, y, z):
        d = F[0](x, y, z)
        for g in F[1:]: e = g(x, y, z); h = np.maximum(k - np.abs(d - e), 0) / k; d = np.minimum(d, e) - h * h * k * .25
        return d
    return f
def S(a, b, k=0.0):
    if k <= 0: return lambda x, y, z: np.maximum(a(x, y, z), -b(x, y, z))
    def f(x, y, z): d, e = a(x, y, z), -b(x, y, z); h = np.maximum(k - np.abs(d - e), 0) / k; return np.maximum(d, e) + h * h * k * .25
    return f
def mir(f): return lambda x, y, z: f(np.abs(x), y, z)
def off(f, r): return lambda x, y, z: f(x, y, z) - r

# ------------------------------------------------------------------ maillage
def bake(name, f, box, res, target, allf=None, uv=None, ao_scale=(.02, .05, .11, .2), ground=True):
    ax = [np.arange(a - 2 * res, b + 2 * res, res, dtype=np.float32) for a, b in box]
    g = np.meshgrid(*ax, indexing='ij'); vol = f(*g)
    v, fa, _, _ = measure.marching_cubes(vol, 0.0); v = v * res + np.array([a[0] for a in ax])
    if len(fa) > target: v, fa = fs.simplify(v.astype(np.float32), fa.astype(np.int32), target_count=target)
    v = v.astype(np.float32); e = 1e-3
    def grad(F, p, e): return np.stack([F(p[:, 0] + (k == 0) * e, p[:, 1] + (k == 1) * e, p[:, 2] + (k == 2) * e) - F(p[:, 0] - (k == 0) * e, p[:, 1] - (k == 1) * e, p[:, 2] - (k == 2) * e) for k in range(3)], 1)
    for _ in range(2):      # recale les sommets sur la surface exacte
        n = grad(f, v, e); ln = np.linalg.norm(n, axis=1, keepdims=True); n = n / np.maximum(ln, 1e-9); v = v - n * np.clip(f(v[:, 0], v[:, 1], v[:, 2]), -.004, .004)[:, None]
    n = grad(f, v, .003); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    A = f if allf is None else allf; ao = np.zeros(len(v), np.float32)
    for q in ao_scale:
        p = v + n * q; d = A(p[:, 0], p[:, 1], p[:, 2])
        if ground: d = np.minimum(d, p[:, 1])
        ao += np.clip((q - d) / q, 0, 1.2) / len(ao_scale)
    ao = np.clip(1 - ao * 1.05, .12, 1)
    fn = np.cross(v[fa[:, 1]] - v[fa[:, 0]], v[fa[:, 2]] - v[fa[:, 0]])
    if (fn * n[fa].mean(1)).sum() < 0: fa = fa[:, ::-1]
    # Godot : faces avant dans le sens horaire -> l'importeur OBJ inverse deja, on garde le sens usuel
    with open(OUT + name + '.obj', 'w') as o:
        for a, c in zip(v, ao): o.write('v %.4f %.4f %.4f %.3f %.3f %.3f\n' % (*a, c, c, c))
        T = uv(v, n) if uv is not None else np.zeros((len(v), 2))
        for a in T: o.write('vt %.4f %.4f\n' % (a[0], 1 - a[1]))
        for a in n: o.write('vn %.3f %.3f %.3f\n' % tuple(a))
        for a in fa + 1: o.write('f %d/%d/%d %d/%d/%d %d/%d/%d\n' % (a[0], a[0], a[0], a[1], a[1], a[1], a[2], a[2], a[2]))
    print('%-14s %6d triangles' % (name, len(fa))); return len(fa)

# ------------------------------------------------------------------ scooter
def scooter():
    front_w = lut([-.88, -.84, -.76, -.64, -.5, -.36, -.28], [.075, .115, .165, .205, .232, .236, .225])
    def Wf(z, y): return front_w(z) * np.interp(y, [.55, .68, .82, .92, 1.0], [.80, .97, 1.0, .93, .66])
    fair = panel([(-.865, .70), (-.862, .78), (-.81, .865), (-.71, .935), (-.60, .975), (-.49, .998), (-.40, .992), (-.335, .965), (-.31, .925), (-.325, .87), (-.40, .755), (-.49, .69), (-.57, .635), (-.66, .615), (-.77, .665)], Wf, .055)
    side = panel([(-.70, .66), (-.62, .70), (-.50, .72), (-.47, .66), (-.50, .55), (-.485, .40), (-.45, .24), (-.40, .155), (-.475, .15), (-.49, .20), (-.515, .33), (-.56, .47), (-.63, .57)], lambda z, y: np.interp(y, [.15, .35, .55, .7], [.17, .205, .215, .215]), .035)
    crease = panel([(-.80, .775), (-.60, .885), (-.40, .915), (-.33, .90), (-.33, .885), (-.42, .895), (-.60, .862), (-.79, .752)], lambda z, y: Wf(z, y) + .02, .004, rnd=False)
    dash_cut = rbox((0, 1.03, -.40), (.135, .085, .10), .04)
    fairing = S(S(SU(.03, fair, side), dash_cut, .02), S(crease, off(fair, -.006)), .006)
    tail_w = lut([-.12, 0, .12, .3, .5, .7, .86, .98, 1.04], [.12, .165, .20, .228, .226, .205, .172, .135, .10])
    def Wt(z, y): return tail_w(z) * np.interp(y, [.45, .56, .70, .80, .88], [.80, .98, 1.0, .93, .80])
    tail = panel([(-.10, .47), (-.09, .57), (.05, .632), (.22, .665), (.42, .742), (.62, .797), (.80, .832), (.95, .862), (1.03, .868), (1.02, .835), (.965, .745), (.88, .705), (.78, .69), (.69, .655), (.60, .585), (.50, .553), (.36, .572), (.2, .535), (.08, .50)], Wt, .045)
    tailcut = panel([(.86, .69), (.90, .80), (1.06, .81), (1.06, .69)], lambda z, y: 0 * z + .155, .01, rnd=False)
    tail = S(tail, S(tailcut, lambda x, y, z: z - (.985 - .55 * np.abs(x))), .008)
    fend = panel([(-1.0, .487), (-.93, .565), (-.83, .605), (-.72, .60), (-.655, .55), (-.70, .53), (-.80, .565), (-.91, .53)], lambda z, y: np.interp(z, [-1.0, -.9, -.7], [.055, .078, .082]), .018)
    fork_legs = mir(cap((.092, .47, -.69), (.092, .36, -.735), .036, .03))
    paint = U(fairing, tail, fend)
    seat_w = lut([-.11, -.04, .06, .2, .36, .5, .7, .84, .9], [.05, .105, .145, .172, .180, .178, .168, .140, .10])
    seat = panel([(-.105, .655), (-.085, .725), (-.03, .79), (.05, .818), (.16, .822), (.30, .822), (.385, .84), (.44, .90), (.505, .938), (.62, .936), (.76, .932), (.85, .918), (.875, .885), (.80, .85), (.62, .805), (.45, .755), (.25, .675), (.08, .640), (-.05, .615)], lambda z, y: seat_w(z) * np.interp(y, [.62, .72, .80, .86, .94], [1.02, 1.02, 1.0, .96, .80]), .05)
    seam = S(off(seat, .012), off(seat, -.0035)); sl = lambda x, y, z: np.abs(np.abs(x) - (seat_w(z) - .045)) - .0035
    seat = S(seat, lambda x, y, z: np.maximum(np.maximum(seam(x, y, z), sl(x, y, z)), .70 - y), .003)
    # plastique mat : tablier interieur, tunnel, plancher, garde-boue arriere, passage de roue
    belly = panel([(-.49, .16), (-.47, .40), (-.45, .60), (-.36, .70), (-.315, .65), (-.27, .555), (-.22, .53), (-.11, .555), (-.02, .60), (.30, .62), (.52, .60), (.46, .43), (.30, .34), (.10, .20), (.04, .155), (-.40, .15)], lambda z, y: np.interp(y, [.15, .24, .325, .345, .42, .55, .66], [.150, .205, .215, .115, .105, .10, .13]) * np.interp(z, [-.5, -.3, .1, .3, .5], [1, 1, 1, .95, .9]), .025)
    hug = panel([(.74, .72), (.90, .725), (1.005, .635), (1.085, .455), (1.055, .455), (.97, .60), (.88, .665), (.78, .675)], lambda z, y: np.interp(y, [.45, .52, .62, .70], [.055, .085, .10, .115]), .012)
    hug2 = panel([(.62, .575), (.74, .605), (.86, .60), (.98, .55), (1.055, .47), (1.045, .455), (.97, .525), (.86, .575), (.74, .578), (.63, .55)], lambda z, y: 0 * z + .088, .010)
    dash = SU(.03, rbox((0, 1.075, -.505), (.115, .05, .035), .025), rbox((0, 1.0, -.40), (.105, .045, .07), .035), mir(cap((.05, 1.015, -.31), (.175, 1.045, -.235), .036, .030)))
    grips = mir(U(cap((.215, 1.050, -.208), (.33, 1.034, -.142), .0195), cap((.175, 1.05, -.232), (.215, 1.050, -.208), .032), rbox((.19, 1.085, -.245), (.03, .022, .025), .01)))
    mirror_p = smooth_poly([(.232, 1.165), (.285, 1.232), (.355, 1.235), (.392, 1.205), (.385, 1.165), (.335, 1.142), (.262, 1.140)])
    mirz = lambda x: -.235 + (np.abs(x) - .31) * .22
    mirh = lambda x, y, z: ext(poly(np.abs(x), y, mirror_p), np.abs(z - mirz(x) + .012) - .020, .012)
    stalk = mir(U(cap((.195, 1.075, -.25), (.21, 1.125, -.262), .011), cap((.21, 1.125, -.262), (.275, 1.165, -.255), .010)))
    grab = mir(SU(.012, cap((.196, .800, .62), (.192, .872, .77), .013, .015), cap((.192, .872, .77), (.172, .925, .90), .015), cap((.172, .925, .90), (.125, .942, 1.00), .014), cap((.125, .942, 1.00), (.07, .940, 1.015), .013)))
    airbox = panel([(.44, .43), (.52, .50), (.68, .545), (.77, .51), (.785, .43), (.70, .385), (.52, .395)], lambda z, y: 0 * z + .055, .022, x0=-.150)
    cvt = panel([(.27, .30), (.32, .365), (.46, .385), (.74, .365), (.825, .30), (.80, .205), (.70, .172), (.50, .190), (.34, .20)], lambda z, y: 0 * z + .062, .025, x0=-.150)
    cvt = S(cvt, S(panel([(.36, .31), (.48, .345), (.72, .33), (.77, .28), (.74, .22), (.52, .225), (.38, .245)], lambda z, y: 0 * z + .5, .01), lambda x, y, z: x + .208), .008)
    engine = U(rbox((.02, .33, .42), (.10, .13, .20), .03), cap((-.09, .279, .777), (.13, .279, .777), .045), rbox((.115, .31, .66), (.022, .045, .15), .02))
    plastic = U(belly, hug, hug2, dash, grips, stalk, airbox, cvt, engine, fork_legs)
    # accents gris satine
    acc1 = panel([(.03, .49), (.14, .535), (.26, .582), (.36, .585), (.53, .567), (.40, .455), (.22, .395), (.33, .50), (.30, .515), (.16, .505)], lambda z, y: Wt(z, y) + .004, .006, rnd=False)
    acc2 = panel([(-.40, .155), (-.30, .245), (-.12, .305), (.08, .335), (.02, .29), (-.08, .22), (-.24, .165)], lambda z, y: 0 * z + .213, .006, rnd=False)
    acc3 = panel([(-.71, .635), (-.665, .645), (-.51, .745), (-.60, .655), (-.655, .60), (-.625, .535), (-.69, .60)], lambda z, y: Wf(z, y) + .006, .005, rnd=False)
    accent = U(acc1, acc2, acc3, grab, mirh)
    # echappement a droite
    ex_ax = ((.165, .285, .33), (.205, .405, .90))
    def exh(x, y, z):
        t = np.clip((z - .33) / .57, 0, 1); cxx = .165 + .040 * t; cy = .285 + .120 * t; rx = np.interp(t, [0, .25, 1], [.030, .046, .052]); ry = np.interp(t, [0, .25, 1], [.035, .068, .082])
        px, py = (x - cxx) / rx, (y - cy) / ry; k = np.power(np.abs(px) ** 2.6 + np.abs(py) ** 2.6 + 1e-9, 1 / 2.6); return ext((k - 1) * np.minimum(rx, ry), np.abs(z - .615) - .285, .014)
    hole = cap((.205, .425, .87), (.21, .43, .95), .021)
    exhaust = U(S(exh, hole), cap((.10, .20, .30), (.165, .285, .37), .022))
    trim = S(S(lambda x, y, z: np.maximum(exh(x, y, z + .012) - .004, np.abs(z - .895) - .013), hole), rbox((.2, .4, .93), (.03, .03, .2), .02))
    ring = S(cap((.2045, .4245, .885), (.2055, .4255, .915), .026), hole); metal = U(ring, trim, mir(cap((.338, 1.033, -.137), (.356, 1.030, -.127), .0215)), mir(cap((.205, 1.045, -.262), (.325, 1.022, -.205), .0065)))
    # feu arriere : verre rouge et barre lumineuse
    zt = lambda x: 1.012 - .62 * np.abs(x)
    lens2 = [(0, .793), (.05, .782), (.10, .793), (.172, .775), (.15, .735), (.125, .702), (.075, .735), (.03, .738), (0, .738)]
    lens2 = lens2 + [(-a, b) for a, b in lens2[::-1]][1:-1]
    lens = lambda x, y, z: ext(poly(x, y, lens2), np.abs(z - zt(x)) - .016, .006)
    bar2 = [(0, .760), (.045, .760), (.082, .778), (.140, .776), (.138, .766), (.088, .764), (.062, .750), (.118, .722), (.110, .714), (.045, .744), (0, .746)]
    bar2 = bar2 + [(-a, b) for a, b in bar2[::-1]][1:-1]
    bar = lambda x, y, z: ext(poly(x, y, bar2), np.abs(z - zt(x) - .008) - .012, .003)
    allb = U(paint, seat, plastic, accent, exhaust, lens); B = ((-.40, .40), (.10, 1.27), (-1.03, 1.12)); s = 0
    s += bake('sc_paint', paint, ((-.26, .26), (.12, 1.02), (-1.03, 1.07)), .0065, 6800, allb); s += bake('sc_seat', seat, ((-.2, .2), (.58, .97), (-.13, .93)), .006, 2200, allb)
    s += bake('sc_plastic', plastic, ((-.35, .35), (.12, 1.18), (-.80, 1.12)), .0065, 7200, allb); s += bake('sc_accent', accent, ((-.41, .41), (.12, 1.27), (-.74, 1.06)), .0055, 3600, allb)
    s += bake('sc_exhaust', exhaust, ((.06, .27), (.15, .51), (.26, .93)), .0055, 1100, allb); s += bake('sc_metal', metal, ((-.37, .37), (.30, 1.07), (-.29, .93)), .004, 1300, allb)
    s += bake('sc_lens', lens, ((-.19, .19), (.68, .81), (.86, 1.05)), .004, 700, allb); s += bake('sc_bar', bar, ((-.16, .16), (.70, .79), (.88, 1.05)), .0028, 700, allb)
    # verre des retroviseurs (face au pilote)
    mg = lambda x, y, z: ext(poly(np.abs(x), y, mirror_p) + .010, np.abs(z - mirz(x) - .0095) - .0018, .001)
    s += bake('sc_mirror', mg, ((-.40, .40), (1.13, 1.25), (-.27, -.19)), .004, 420, None, ground=False)
    blink = mir(SU(.01, cap((.155, .662, .925), (.200, .662, .915), .016, .010)))
    s += bake('sc_blink', blink, ((-.22, .22), (.63, .69), (.89, .95)), .003, 400, allb)
    # phares
    hl = panel([(-.852, .705), (-.850, .775), (-.79, .815), (-.715, .835), (-.745, .775), (-.80, .735)], lambda z, y: Wf(z, y) + .003, .004, rnd=False)
    hl = S(hl, panel([(-.9, .6), (-.9, .9), (-.6, .9), (-.6, .6)], lambda z, y: 0 * z + .025, .002, rnd=False))
    s += bake('sc_head', hl, ((-.22, .22), (.69, .85), (-.87, -.70)), .0045, 900, allb)
    print('scooter total', s)

# ------------------------------------------------------------------ pilote : chaque piece a son origine a l'articulation, axe -Y vers l'extremite
def noise(seed, scale, amp):
    rs = np.random.default_rng(seed); w = rs.normal(0, 1, (7, 3)); w /= np.linalg.norm(w, axis=1, keepdims=True); w *= rs.uniform(.6, 1.6, (7, 1)) * 6.283 / np.array(scale)[None]; ph = rs.uniform(0, 6.28, 7)
    def f(x, y, z): return sum(np.sin(a[0] * x + a[1] * y + a[2] * z + p) for a, p in zip(w, ph)) * amp / 7 * 1.9
    return f
def cyl_uv(v, n): return np.stack([np.arctan2(v[:, 0], v[:, 2]) / 6.28318 + .5, -v[:, 1]], 1)
def sec(ys, rx, rz, cz=None, p=2.3):
    """corps de sections super-elliptiques le long de Y"""
    o = np.argsort(ys); ys = np.array(ys)[o]; rx = np.array(rx)[o]; rz = np.array(rz)[o]; cz = np.zeros(len(ys)) if cz is None else np.array(cz)[o]
    from scipy.interpolate import PchipInterpolator as P
    fx, fz, fc = P(ys, rx), P(ys, rz), P(ys, cz)
    def f(x, y, z):
        t = np.clip(y, ys[0], ys[-1]); a, b, c = fx(t).astype(np.float32), fz(t).astype(np.float32), fc(t).astype(np.float32)
        k = (np.abs(x / a) ** p + np.abs((z - c) / b) ** p + 1e-9) ** (1 / p); return ext((k - 1) * np.minimum(a, b), np.maximum(ys[0] - y, y - ys[-1]), .012)
    return f
def rider():
    s = 0
    fold = noise(3, (.30, .085, .30), .0045); fold2 = noise(5, (.16, .055, .16), .0042)
    body = sec([.035, -.02, -.10, -.20, -.32, -.42, -.50, -.545], [.085, .150, .182, .182, .162, .160, .172, .170], [.075, .096, .122, .130, .118, .120, .130, .126], [.0, .008, .014, .014, .004, -.004, -.004, -.004])
    sh = mir(SU(.03, ell((.158, -.055, .006), (.066, .062, .070))))
    collar = S(cap((0, .02, -.005), (0, .085, -.015), .066, .060), cap((0, .05, -.012), (0, .2, -.03), .052))
    jacket = SU(.05, body, sh); jacket = SU(.022, jacket, collar)
    J = lambda x, y, z: jacket(x, y, z) + fold(x, y, z) * np.interp(y, [-.55, -.46, -.36, -.22, -.1, .05], [.5, 1.1, 1.25, .55, .35, .1])
    yoke = lambda x, y, z: np.minimum(np.abs(y + .115 + .10 * np.abs(x)), np.abs(y + .485)) - .0022
    J2 = lambda x, y, z: np.maximum(J(x, y, z), -np.maximum(yoke(x, y, z), np.abs(J(x, y, z)) - .004))
    s += bake('pi_torso', J2, ((-.24, .24), (-.57, .10), (-.15, .17)), .007, 3400, J, cyl_uv, ground=False)
    nk = cap((0, -.10, .0), (0, .06, -.012), .050); s += bake('pi_neck', nk, ((-.06, .06), (-.16, .12), (-.07, .06)), .008, 260, None, cyl_uv, ground=False)
    # casque : coque, fente de visiere, arete, joint du bas
    shell = SU(.03, ell((0, .0, .010), (.128, .140, .150)), ell((0, -.085, -.030), (.105, .075, .115)))
    shell = S(shell, lambda x, y, z: y + .125, .012); shell = S(shell, ell((0, -.17, .0), (.085, .10, .10)), .01)
    port = lambda x, y, z: np.maximum(ext(poly(y, z, [(-.055, -.30), (.062, -.30), (.055, -.055), (.0, -.035), (-.05, -.06)]), np.abs(x) - .3, .02), -1)
    hel = S(shell, S(port, off(shell, -.018)), .004)
    ridge = lambda x, y, z: np.maximum(np.abs(shell(x, y, z)) - .003, np.abs(np.abs(x) - (.050 + .10 * np.clip(z + .02, 0, 1))) - .0022 + 10 * np.maximum(.03 - y, 0))
    hel = S(hel, ridge, .002); spoil = panel([(.06, .085), (.10, .100), (.155, .062), (.150, .045), (.11, .075)], lambda z, y: 0 * z + .050, .006); hel = SU(.012, hel, spoil)
    s += bake('pi_helmet', hel, ((-.15, .15), (-.17, .16), (-.18, .19)), .0055, 2600, hel, cyl_uv, ground=False)
    vis = S(S(off(shell, -.004), off(shell, -.012)), lambda x, y, z: -off(port, -.004)(x, y, z)); s += bake('pi_visor', vis, ((-.15, .15), (-.08, .09), (-.18, .0)), .0045, 900, None, cyl_uv, ground=False)
    a = sec([.045, .0, -.10, -.22, -.31], [.052, .064, .060, .054, .052], [.050, .066, .060, .053, .050]); A = lambda x, y, z: a(x, y, z) + fold2(x, y, z) * np.interp(y, [-.3, -.2, -.05, .05], [1.3, .8, .7, .3])
    s += bake('pi_uparm', A, ((-.085, .085), (-.34, .07), (-.085, .085)), .0065, 900, A, cyl_uv, ground=False)
    fb = noise(9, (.16, .06, .16), .004); a2 = sec([.03, .0, -.08, -.18, -.235, -.262], [.042, .054, .053, .043, .038, .042], [.042, .053, .053, .043, .038, .042]); A2 = lambda x, y, z: a2(x, y, z) + fb(x, y, z) * np.interp(y, [-.25, -.15, .0], [.6, .9, 1.3])
    s += bake('pi_forearm', A2, ((-.07, .07), (-.29, .05), (-.07, .07)), .006, 900, A2, cyl_uv, ground=False)
    # gant ferme sur la poignee
    fing = [cap((x, -.075, -.024), (x, -.092, .004), .0125) for x in (-.034, -.0115, .0115, .034)] + [cap((x, -.092, .004), (x, -.070, .028), .0115) for x in (-.034, -.0115, .0115, .034)]
    hand = SU(.014, cap((0, .012, 0), (0, -.02, 0), .034, .034), rbox((0, -.048, -.010), (.046, .036, .020), .017), *fing); s += bake('pi_hand', hand, ((-.06, .06), (-.12, .055), (-.05, .05)), .005, 900, hand, cyl_uv, ground=False)
    ft = noise(12, (.22, .075, .22), .005)
    th = sec([.06, .0, -.14, -.30, -.42, -.46], [.082, .094, .090, .074, .066, .060], [.080, .094, .088, .072, .066, .060], [.0, .0, .0, .0, .0, .0]); T = lambda x, y, z: th(x, y, z) + ft(x, y, z) * np.interp(y, [-.45, -.34, -.15, 0], [1.2, .7, .5, 1.1])
    s += bake('pi_thigh', T, ((-.12, .12), (-.49, .08), (-.12, .12)), .0075, 1100, T, cyl_uv, ground=False)
    fs2 = noise(15, (.2, .08, .2), .0045); sn = sec([.05, .0, -.12, -.27, -.37, -.40], [.054, .066, .063, .052, .050, .053], [.056, .068, .068, .056, .055, .058], [0, 0, .006, .004, 0, 0]); T2 = lambda x, y, z: sn(x, y, z) + fs2(x, y, z) * np.interp(y, [-.4, -.3, -.12, 0], [1.3, .8, .4, 1.1])
    s += bake('pi_shin', T2, ((-.09, .09), (-.43, .07), (-.09, .09)), .007, 1000, T2, cyl_uv, ground=False)
    sole = panel([(.095, -.085), (.105, -.060), (.0, -.062), (-.19, -.070), (-.205, -.085)], lambda z, y: np.interp(z, [-.2, -.14, -.05, .05, .1], [.028, .047, .043, .038, .030]), .008, rnd=False)
    up = panel([(.098, -.070), (.090, .02), (.030, .045), (-.040, .018), (-.12, -.022), (-.195, -.050), (-.20, -.070)], lambda z, y: np.interp(z, [-.2, -.14, -.05, .05, .1], [.022, .042, .040, .038, .030]) * np.interp(y, [-.07, -.02, .04], [1.0, .95, .80]), .022)
    s += bake('pi_sole', sole, ((-.06, .06), (-.10, -.05), (-.22, .12)), .005, 400, U(sole, up), cyl_uv, ground=False); s += bake('pi_shoe', S(SU(.01, up), off(sole, .0)), ((-.06, .06), (-.09, .06), (-.22, .12)), .005, 900, U(sole, up), cyl_uv, ground=False)
    print('pilote total (une piece de chaque)', s)
if __name__ == '__main__':
    w = sys.argv[1] if len(sys.argv) > 1 else 'all'
    if w in ('all', 'scooter'): scooter()
    if w in ('all', 'pilote'): rider()
