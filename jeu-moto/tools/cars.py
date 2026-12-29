"""Dzair Moto : voitures procedurales. Carrosserie par sections, materiaux par zones d'atlas."""
import numpy as np, os
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi
H = os.path.dirname(os.path.abspath(__file__)); OUT = H + '/../assets/'
A = 512; C = 64
ZONE = {'paint': 0, 'glass': 1, 'trim': 2, 'chrome': 3, 'rubber': 4, 'red': 5, 'white': 6, 'orange': 7}
FRONT = (0, 64, 256, 192); REAR = (256, 64, 512, 192); WHEEL = (0, 192, 128, 320)
def zuv(n): return ((ZONE[n] + .5) * C / A, .5 * C / A)

TYPES = {
 'hatch': dict(L=4.0, Wh=.87, r=.31, wz=(.82, 3.28), inset=.17, clear=.20,
   T=[(0, .70), (.10, .78), (.55, .86), (1.10, .95), (1.30, 1.05), (1.85, 1.40), (2.20, 1.46), (2.90, 1.46), (3.25, 1.42), (3.80, 1.08), (3.93, .98), (4.0, .94)],
   belt=[(0, .70), (1.1, .93), (2.4, .98), (3.5, 1.04), (4.0, .94)],
   wind=(1.16, 1.82), side=(1.50, 3.42), pillar=[(2.36, 2.46)], rear=(3.30, 3.76), seams=(1.42, 2.41, 3.30)),
 'sedan': dict(L=4.36, Wh=.87, r=.31, wz=(.85, 3.48), inset=.17, clear=.19,
   T=[(0, .70), (.10, .78), (.6, .87), (1.2, .96), (1.40, 1.06), (1.95, 1.41), (2.3, 1.47), (2.95, 1.46), (3.25, 1.40), (3.72, 1.10), (3.85, 1.04), (4.25, 1.02), (4.36, .96)],
   belt=[(0, .70), (1.2, .94), (2.5, .99), (3.7, 1.04), (4.36, .96)],
   wind=(1.26, 1.92), side=(1.60, 3.40), pillar=[(2.45, 2.55)], rear=(3.28, 3.68), seams=(1.50, 2.50, 3.36)),
 'van': dict(L=4.45, Wh=.90, r=.32, wz=(.90, 3.60), inset=.08, clear=.21,
   T=[(0, .74), (.10, .84), (.65, .98), (.95, 1.10), (1.55, 1.72), (1.85, 1.82), (4.30, 1.84), (4.42, 1.80), (4.45, 1.72)],
   belt=[(0, .74), (.9, 1.0), (2.2, 1.08), (4.45, 1.08)],
   wind=(1.02, 1.52), side=(1.30, 2.25), pillar=[], rear=None, seams=(1.22, 2.30, 3.10)),
 'suv': dict(L=4.3, Wh=.91, r=.35, wz=(.86, 3.46), inset=.15, clear=.26,
   T=[(0, .82), (.10, .92), (.6, 1.02), (1.15, 1.10), (1.35, 1.20), (1.90, 1.56), (2.3, 1.63), (3.2, 1.63), (3.6, 1.58), (4.05, 1.25), (4.2, 1.12), (4.3, 1.08)],
   belt=[(0, .82), (1.1, 1.08), (2.4, 1.12), (3.7, 1.18), (4.3, 1.08)],
   wind=(1.22, 1.86), side=(1.55, 3.68), pillar=[(2.40, 2.50)], rear=(3.64, 4.02), seams=(1.46, 2.45, 3.36)),
}

class Mesh:
    def __init__(s): s.v = []; s.n = []; s.t = []; s.f = []
    def vert(s, p, n): s.v.append(tuple(p)); s.n.append(tuple(n)); return len(s.v) - 1
    def uv(s, t): s.t.append(tuple(t)); return len(s.t) - 1
    def tri(s, a, b, c, ta, tb, tc): s.f.append(((a, ta), (b, tb), (c, tc)))
    def quad_flat(s, P, zone=None, uvs=None):
        """P : 4 points dans l'ordre anti-horaire vu de l'exterieur."""
        P = [np.array(p, float) for p in P]; n = np.cross(P[1] - P[0], P[3] - P[0]); n /= max(np.linalg.norm(n), 1e-9)
        ids = [s.vert(p, n) for p in P]; ts = [s.uv(zuv(zone))] * 4 if uvs is None else [s.uv(u) for u in uvs]
        s.tri(ids[0], ids[1], ids[2], ts[0], ts[1], ts[2]); s.tri(ids[0], ids[2], ids[3], ts[0], ts[2], ts[3])
    def box(s, c, sz, zone):
        c = np.array(c, float); h = np.array(sz, float) / 2
        for ax in range(3):
            for sg in (-1, 1):
                u = np.zeros(3); u[(ax + 1) % 3] = h[(ax + 1) % 3]; w = np.zeros(3); w[(ax + 2) % 3] = h[(ax + 2) % 3]; o = np.zeros(3); o[ax] = sg * h[ax]
                P = [c + o - u - w, c + o + u - w, c + o + u + w, c + o - u + w]
                s.quad_flat(P if sg > 0 else P[::-1], zone)
    def write(s, name):
        with open(OUT + name + '.obj', 'w') as f:
            for v in s.v: f.write('v %.4f %.4f %.4f\n' % v)
            for t in s.t: f.write('vt %.5f %.5f\n' % (t[0], 1 - t[1]))
            for n in s.n: f.write('vn %.3f %.3f %.3f\n' % n)
            for tri in s.f: f.write('f ' + ' '.join('%d/%d/%d' % (a + 1, t + 1, a + 1) for a, t in tri) + '\n')
        return len(s.f)

def curve(pts, z):
    xs = np.linspace(pts[0][0], pts[-1][0], 600); ys = np.interp(xs, [p[0] for p in pts], [p[1] for p in pts])
    ys = ndi.gaussian_filter1d(ys, 5, mode='nearest'); return np.interp(z, xs, ys)

def profile(d, z, arches=True):
    L = d['L']; T = curve(d['T'], z); belt = curve(d['belt'], z)
    u0 = max(0, 1 - z / .6); u1 = max(0, 1 - (L - z) / .45); W = d['Wh'] * (1 - .20 * u0 ** 2 - .14 * u1 ** 2)
    B = d['clear'] + .07 * max(0, 1 - z / .25) + .10 * max(0, 1 - (L - z) / .2); arch = False
    if arches:
        for zc in d['wz']:
            Ra = d['r'] + .07
            if abs(z - zc) < Ra: B = max(B, d['r'] + np.sqrt(max(0, Ra * Ra - (z - zc) ** 2))); arch = True
    S = min(belt, T - .075); c = np.clip((T - S - .075) / .3, 0, 1); Wr = W - d['inset'] * c
    y2 = B + (.02 if arch else .11); y3a = max(S - .22, y2 + .02); y3 = max(S - .04, y3a + .02); y4 = max(S, y3 + .02)
    x5 = (W - .03) * (1 - c) + (Wr + .02) * c; y5 = max(y4 + .02, T - .10)
    return [(0, B), (.82 * W, B), (W, y2), (W, y3a), (W, y3), (W - .012, y4), (x5, y5), (x5 - .085, T - .02), (0, T + .015)]

def stations(d, ds, arches):
    L = d['L']; zs = list(np.arange(0, L + 1e-6, ds)) + [L]
    if arches:
        for zc in d['wz']:
            Ra = d['r'] + .07; zs += [zc + Ra * np.cos(a) for a in np.linspace(0, np.pi, 9)] + [zc - Ra - .001, zc + Ra + .001]
        for k in ('wind', 'side', 'rear'):
            if d[k]: zs += list(d[k])
        for p in d['pillar']: zs += list(p)
        zs += [.17, L - .16]
    zs = sorted(z for z in zs if 0 <= z <= L); out = [zs[0]]
    for z in zs[1:]:
        if z - out[-1] > .028: out.append(z)
    out[-1] = L; return out

def inr(z, r): return r is not None and r[0] - 1e-3 <= z <= r[1] + 1e-3

def seg_zone(d, k, z, far):
    L = d['L']
    if k <= 1: return 'trim'
    if k == 3:
        if z < .17: return 'white'
        if z > L - .16: return 'red'
    if k == 5 and inr(z, d['side']) and not any(inr(z, p) for p in d['pillar']): return 'glass'
    if k == 7 and (inr(z, d['wind']) or inr(z, d['rear'])): return 'glass'
    return 'paint'

def region_uv(R, u, v): return ((R[0] + 3 + u * (R[2] - R[0] - 6)) / A, (R[1] + 3 + v * (R[3] - R[1] - 6)) / A)

def body(name, d, far):
    L = d['L']; m = Mesh(); zs = stations(d, .34 if far else .10, not far); rings = []
    for z in zs:
        hp = profile(d, z, not far); rings.append([(x, y, z - L / 2) for x, y in hp] + [(-x, y, z - L / 2) for x, y in hp[-2:0:-1]])
    R = np.array(rings); ns, nr = R.shape[:2]
    # normales lissees sur la grille
    N = np.zeros_like(R)
    for i in range(ns - 1):
        for j in range(nr):
            j2 = (j + 1) % nr; a, b, c, e = R[i, j], R[i + 1, j], R[i + 1, j2], R[i, j2]; n = np.cross(b - a, e - a) + np.cross(c - b, e - c) * 0
            n = np.cross(c - a, e - b)
            for q in ((i, j), (i + 1, j), (i + 1, j2), (i, j2)): N[q] += n
    cen = np.array([0, .8, 0.])
    for i in range(ns):
        for j in range(nr):
            n = N[i, j]; n /= max(np.linalg.norm(n), 1e-9); out = R[i, j] - np.array([0, .75, R[i, j, 2]])
            if n.dot(out) < 0: n = -n
            N[i, j] = n
    ids = [[m.vert(R[i, j], N[i, j]) for j in range(nr)] for i in range(ns)]
    for i in range(ns - 1):
        zm = (zs[i] + zs[i + 1]) / 2
        for j in range(nr):
            j2 = (j + 1) % nr; k = j if j < 8 else nr - 1 - j; t = m.uv(zuv(seg_zone(d, k, zm, far)))
            a, b, c, e = ids[i][j], ids[i + 1][j], ids[i + 1][j2], ids[i][j2]
            fn = np.cross(R[i + 1, j] - R[i, j], R[i, j2] - R[i, j]); o = (R[i, j] + R[i + 1, j2]) / 2 - np.array([0, .75, (R[i, j, 2] + R[i + 1, j2, 2]) / 2])
            if fn.dot(o) >= 0: m.tri(a, b, c, t, t, t); m.tri(a, c, e, t, t, t)
            else: m.tri(a, c, b, t, t, t); m.tri(a, e, c, t, t, t)
    # faces avant et arriere (calandre, plaque, feux)
    for end, REG, zdir in ((0, FRONT, -1), (ns - 1, REAR, 1)):
        hp = profile(d, zs[end], False); z = zs[end] - L / 2; Bm = hp[0][1]; Tm = hp[-1][1]; top = min(Tm, Bm + .72); wm = d['Wh'] * .86
        for k in range(8):
            (x0, y0), (x1, y1) = hp[k], hp[k + 1]
            if k == 0: x0 = hp[1][0] * .0 + 0.0
            xa, xb = (hp[k][0] if k > 0 else hp[1][0]), (hp[k + 1][0] if k < 7 else hp[7][0])
            if k == 0: continue
            P = [(-xa, y0, z), (xa, y0, z), (xb, y1, z), (-xb, y1, z)]
            def tuv(x, y): return region_uv(REG, np.clip(.5 + x * (1 if zdir > 0 else -1) / (2 * wm), 0, 1), np.clip((top - y) / (top - Bm), 0, 1))
            uv = [tuv(-xa, y0), tuv(xa, y0), tuv(xb, y1), tuv(-xb, y1)]
            if zdir > 0: m.quad_flat(P, uvs=uv)
            else: m.quad_flat(P[::-1], uvs=uv[::-1])
    # passages de roue sombres, retroviseurs, joints de portes
    for zc in d['wz']:
        Ra = d['r'] + .07; m.box((0, (d['r'] + Ra + .14) / 2 + .0, zc - L / 2), (2 * (d['Wh'] - .05), d['r'] + Ra - .16, 2 * Ra - .03), 'trim')
    m.box((0, d['clear'] + .06, 0), (2 * d['Wh'] - .3, .1, L - .5), 'trim')
    if not far:
        zmr = d['side'][0] + .06; ym = float(curve(d['belt'], zmr)) + .07
        for s in (-1, 1):
            m.box((s * (d['Wh'] + .075), ym, zmr - L / 2), (.17, .11, .07), 'paint'); m.box((s * (d['Wh'] + .075), ym, zmr - L / 2 + .037), (.14, .085, .006), 'glass')
            for zs_ in d['seams']:
                hp = profile(d, zs_, True); x = hp[2][0] + .003; y0 = hp[2][1] + .01; y1 = hp[5][1]
                P = [(s * x, y0, zs_ - L / 2 - .007), (s * x, y0, zs_ - L / 2 + .007), (s * x, y1, zs_ - L / 2 + .007), (s * x, y1, zs_ - L / 2 - .007)]
                m.quad_flat(P if s < 0 else P[::-1], 'trim')
            # poignees
            for zs_ in d['seams'][1:]:
                hp = profile(d, zs_ - .14, True); m.box((s * (hp[4][0] + .008), hp[4][1] - .05, zs_ - .14 - L / 2), (.02, .028, .13), 'chrome' if name != 'van' else 'trim')
    else:
        for zc in d['wz']:
            for s in (-1, 1): m.box((s * (d['Wh'] - .1), d['r'] * .98, zc - L / 2), (.2, d['r'] * 1.9, d['r'] * 1.9), 'rubber')
    return m.write('car_' + name + ('_far' if far else ''))

def wheel(name, r, w=.2, seg=14):
    m = Mesh(); prof = [(-w / 2, r * .55), (-w / 2, r * .93), (-w / 2 + .03, r), (w / 2 - .03, r), (w / 2, r * .93), (w / 2 - .012, r * .66)]
    ang = np.linspace(0, 2 * np.pi, seg + 1)
    def pt(x, rr, a): return (x, rr * np.cos(a), rr * np.sin(a))
    nrm = [(-1, 0), (-.6, .8), (0, 1), (0, 1), (.6, .8), (1, 0)]
    ids = [[m.vert(pt(x, rr, a), (nx, ny * np.cos(a), ny * np.sin(a))) for a in ang] for (x, rr), (nx, ny) in zip(prof, nrm)]
    t = m.uv(zuv('rubber'))
    for k in range(len(prof) - 1):
        for i in range(seg): a, b, c, e = ids[k][i], ids[k][i + 1], ids[k + 1][i + 1], ids[k + 1][i]; m.tri(a, c, b, t, t, t); m.tri(a, e, c, t, t, t)
    # face de jante texturee
    x = w / 2 - .014; rr = r * .67; c0 = m.vert((x, 0, 0), (1, 0, 0)); tc = m.uv(region_uv(WHEEL, .5, .5))
    rim = [(m.vert(pt(x, rr, a), (1, 0, 0)), m.uv(region_uv(WHEEL, .5 + .5 * np.sin(a), .5 - .5 * np.cos(a)))) for a in ang]
    for i in range(seg): m.tri(c0, rim[i][0], rim[i + 1][0], tc, rim[i][1], rim[i + 1][1])
    return m.write('wheel_' + name)

def atlas():
    S = 4; col = Image.new('RGB', (A * S, A * S), (128, 128, 128)); mat = Image.new('RGB', (A * S, A * S), (0, 150, 0)); dc = ImageDraw.Draw(col); dm = ImageDraw.Draw(mat)
    font = ImageFont.truetype(OUT + 'Tajawal-Bold.ttf', 15 * S)
    def R(box, c, m_, rad=0):
        b = [v * S for v in box]
        (dc.rounded_rectangle(b, rad * S, fill=c) if rad else dc.rectangle(b, fill=c)); (dm.rounded_rectangle(b, rad * S, fill=m_) if rad else dm.rectangle(b, fill=m_))
    def P(pts, c, m_): q = [(x * S, y * S) for x, y in pts]; dc.polygon(q, fill=c); dm.polygon(q, fill=m_)
    def E(box, c, m_): b = [v * S for v in box]; dc.ellipse(b, fill=c); dm.ellipse(b, fill=m_)
    PAINT = ((255, 255, 255), (255, 72, 0)); GLASS = ((14, 18, 23), (0, 15, 0)); TRIM = ((9, 9, 10), (0, 190, 0)); CHR = ((190, 193, 198), (0, 50, 0)); RUB = ((10, 10, 11), (0, 230, 0))
    RED = ((200, 10, 6), (0, 50, 255)); WHT = ((245, 243, 232), (0, 40, 255)); ORG = ((255, 130, 15), (0, 50, 90))
    for k, z in enumerate((PAINT, GLASS, TRIM, CHR, RUB, RED, WHT, ORG)): R((k * C, 0, k * C + C, C), *z)
    # --- face avant
    x0, y0, x1, y1 = FRONT; W_ = x1 - x0; H_ = y1 - y0; R(FRONT, *PAINT)
    def f(u, v): return (x0 + u * W_, y0 + v * H_)
    for s in (0, 1):
        m_ = (lambda u: 1 - u) if s else (lambda u: u)
        P([f(m_(.015), .10), f(m_(.25), .13), f(m_(.27), .33), f(m_(.10), .40), f(m_(.015), .34)], (40, 42, 46), (0, 30, 0))
        P([f(m_(.035), .14), f(m_(.235), .165), f(m_(.25), .30), f(m_(.10), .355), f(m_(.035), .30)], *WHT)
        E([*f(m_(.16) - .035, .19), *f(m_(.16) + .035, .31)], (250, 250, 245), (0, 20, 255))
        P([f(m_(.03), .355), f(m_(.10), .40), f(m_(.10), .425), f(m_(.03), .39)], *ORG)
        E([*f(m_(.10) - .028, .71), *f(m_(.10) + .028, .83)], (225, 225, 215), (0, 40, 200))
    R((*f(.29, .12), *f(.71, .37)), *TRIM, rad=4)
    for i in range(4): R((*f(.31, .155 + i * .052), *f(.69, .168 + i * .052)), (45, 46, 50), (0, 90, 0))
    R((*f(.47, .19), *f(.53, .30)), *CHR, rad=3)
    R((*f(.18, .63), *f(.82, .90)), *TRIM, rad=5)
    for i in range(3): R((*f(.21, .68 + i * .07), *f(.79, .69 + i * .07)), (40, 41, 44), (0, 100, 0))
    R((*f(.365, .425), *f(.635, .60)), (236, 236, 228), (0, 120, 0), rad=1)
    # --- face arriere
    x0, y0, x1, y1 = REAR; R(REAR, *PAINT)
    for s in (0, 1):
        m_ = (lambda u: 1 - u) if s else (lambda u: u)
        P([f(m_(.01), .07), f(m_(.20), .09), f(m_(.22), .30), f(m_(.12), .36), f(m_(.01), .36)], (120, 6, 4), (0, 40, 120))
        P([f(m_(.025), .10), f(m_(.19), .12), f(m_(.20), .23), f(m_(.025), .25)], *RED)
        P([f(m_(.025), .27), f(m_(.19), .25), f(m_(.13), .33), f(m_(.025), .33)], *ORG)
        R((*f(m_(.10) - .05, .80), *f(m_(.10) + .05, .85)), (170, 8, 6), (0, 60, 60))
    R((*f(.0, .70), *f(1, 1)), *TRIM)
    R((*f(.37, .30), *f(.63, .475)), (236, 178, 22), (0, 120, 0), rad=1)
    R((*f(.44, .13), *f(.56, .20)), *CHR, rad=2)
    for REG, ink in ((FRONT, (20, 20, 20)), (REAR, (20, 20, 20))):
        x0, y0, x1, y1 = REG; cy = .513 if REG is FRONT else .388; dc.text((f(.5, cy)[0] * S, f(.5, cy)[1] * S), '04718 119 16', font=font, fill=ink, anchor='mm')
    # --- jante
    x0, y0, x1, y1 = WHEEL; R(WHEEL, (16, 16, 18), (0, 170, 0)); cx, cy = (x0 + x1) / 2, (y0 + y1) / 2; rr = (x1 - x0) / 2 - 3
    E([cx - rr, cy - rr, cx + rr, cy + rr], (150, 153, 158), (0, 70, 0)); E([cx - rr * .88, cy - rr * .88, cx + rr * .88, cy + rr * .88], (18, 18, 20), (0, 160, 0))
    for k in range(5):
        a = k * 2 * np.pi / 5
        for da in (-.2, .2):
            a0 = a + da; ax = np.array([np.sin(a0), -np.cos(a0)]); px = np.array([ax[1], -ax[0]])
            pts = [np.array([cx, cy]) + ax * rr * .16 - px * rr * .06, np.array([cx, cy]) + ax * rr * .9 - px * rr * .045, np.array([cx, cy]) + ax * rr * .9 + px * rr * .045, np.array([cx, cy]) + ax * rr * .16 + px * rr * .06]
            P([tuple(p) for p in pts], (172, 175, 180), (0, 70, 0))
    E([cx - rr * .26, cy - rr * .26, cx + rr * .26, cy + rr * .26], (165, 168, 173), (0, 70, 0)); E([cx - rr * .1, cy - rr * .1, cx + rr * .1, cy + rr * .1], (60, 62, 66), (0, 90, 0))
    col.resize((A, A), Image.LANCZOS).save(OUT + 'cars.png'); mat.resize((A, A), Image.LANCZOS).save(OUT + 'cars_m.png')

if __name__ == '__main__':
    atlas()
    for n, d in TYPES.items(): print(n, body(n, d, False), body(n, d, True), wheel(n, d['r']))
