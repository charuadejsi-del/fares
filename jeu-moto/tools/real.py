"""Dzair Moto : textures realistes calculees (mur sans repetition, bordures usees, decalques de chaussee, tissu, pneu, ciel, herbes)."""
import numpy as np, sys
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as ndi
import os
H = os.path.dirname(os.path.abspath(__file__)); SRC = H + '/src_images/'; OUT = H + '/../assets/'      # ne pas importer textures.py : il regenere (et ecrase) ses fichiers
def ld(n, mode='RGB'): return Image.open(SRC + n + ('.png' if os.path.exists(SRC + n + '.png') else '.jpg')).convert(mode)
def sv(a, n): Image.fromarray(np.asarray(a).clip(0, 255).astype(np.uint8)).save(OUT + n)
def wn(N, s, seed, M=None):
    a = ndi.gaussian_filter(np.random.default_rng(seed).normal(0, 1, (N, M or N)).astype(np.float32), s, mode='wrap'); return a / a.std()
def nmap(h, st):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * st; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * st
    n = np.dstack([-dx, dy, np.ones_like(h)]); return (n / np.linalg.norm(n, axis=2, keepdims=True) * .5 + .5) * 255
def cloth():
    N = 256; y, x = np.mgrid[0:N, 0:N]; w = np.sin(x * 6.28318 / 4) * np.sin(y * 6.28318 / 4); f = wn(N, 9, 1) * .8 + wn(N, 22, 2) * 1.6 + wn(N, 3, 3) * .15
    sv(nmap(w * .10 + f * .55, 1.0), 'cloth_n.png')
def tyre():
    N = 256; h = np.ones((N, N), np.float32); y, x = np.mgrid[0:N, 0:N] / N; a = np.abs(x - .5) * 2      # x = largeur du pneu, y = roulement
    for k, (off, w, a0, a1) in enumerate(((0, .050, .06, .62), (.5, .036, .16, .70))):
        t = (y - off - .55 * np.power(np.clip(a, 0, 1), 1.3) * np.sign(1)) % 1.0; d = np.minimum(t, 1 - t); g = np.clip(1 - d / w, 0, 1) * (a > a0) * (a < a1); h -= np.clip(g * 2.5, 0, 1)
    h = ndi.gaussian_filter(h, 1.1, mode='wrap') + wn(N, 1, 4) * .015; sv(nmap(h, 2.6), 'tyre_n.png')
def sky():
    """coucher de soleil mediterraneen : bleu-lilas en haut, peche a l'horizon, nuages roses ; soleil au centre du panorama"""
    W, H = 2048, 1024; yy, xx = np.mgrid[0:H, 0:W].astype(np.float32); el = (.5 - yy / H) * 180; az = (xx / W - .5) * 360
    def ramp(e, ks, cs): return np.stack([np.interp(e, ks, [c[i] for c in cs]) for i in range(3)], -1)
    ks = [-90, -6, 0, 4, 10, 20, 38, 90]
    sunny = ramp(el, ks, [(120, 104, 98), (196, 160, 138), (252, 208, 164), (252, 206, 168), (238, 200, 178), (200, 188, 196), (150, 170, 204), (104, 138, 186)])
    anti = ramp(el, ks, [(110, 104, 106), (176, 152, 146), (244, 204, 180), (238, 198, 182), (214, 184, 190), (174, 176, 204), (134, 158, 200), (100, 134, 184)])
    w = (np.cos(np.radians(az)) * .5 + .5)[..., None] ** 1.6; c = anti * (1 - w) + sunny * w
    # nuages : masque tire du ciel de jour (blanc sur bleu) et voiles tires du coucher de soleil
    d = np.asarray(ld('sky_day').resize((W, 620), Image.LANCZOS)).astype(np.float32); m = np.clip((d[..., 0] / np.maximum(d[..., 2], 1) - .42) / .5, 0, 1)
    e = np.asarray(ld('sky_sunset').resize((W, 620), Image.LANCZOS)).astype(np.float32); l = e.mean(2); l = l - ndi.gaussian_filter(l, 90); v = np.clip(l / 34 + .28, 0, 1)
    def place(a):      # raccord horizontal puis mise en place entre 2 et 62 degres
        r = np.roll(a, W // 2, 1); x = np.abs(np.arange(W) - W / 2); q = np.clip(1 - x / 220, 0, 1); q = (q * q * (3 - 2 * q))[None]; a = r * (1 - q) + np.roll(a, W // 4, 1) * q
        o = np.zeros((H, W), np.float32); a = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).resize((W, 400), Image.LANCZOS)).astype(np.float32) / 255
        f = np.clip(np.arange(400) / 90, 0, 1)[:, None] * np.clip((400 - np.arange(400)) / 36, 0, 1)[:, None]; o[100:500] = a * f; return o
    m, v = place(m), place(v); t = np.clip((el - 2) / 40, 0, 1)[..., None]
    lit = np.array([255, 214, 188.]) * (1 - t) + np.array([246, 214, 212.]) * t; shade = np.array([214, 168, 164.]) * (1 - t) + np.array([170, 164, 190.]) * t
    dens = np.clip(m * 1.10 + v * .85, 0, 1); under = np.clip(ndi.shift(dens, (-10, 0), order=1, mode='nearest') - dens + .5, 0, 1)[..., None]
    cl = shade * (1 - under) + lit * under; a = (dens ** 1.15 * .80)[..., None]; c = c * (1 - a) + cl * a
    ang = np.degrees(np.arccos(np.clip(np.sin(np.radians(el)) * np.sin(np.radians(15)) + np.cos(np.radians(el)) * np.cos(np.radians(15)) * np.cos(np.radians(az)), -1, 1)))
    g = (np.exp(-(ang / 16) ** 1.3) * .40 + np.exp(-(ang / 2.4) ** 2) * .9)[..., None]; c = c + (np.array([255, 236, 206.]) - c) * np.clip(g, 0, 1)
    c += np.random.default_rng(0).normal(0, .8, c.shape); sv(c, 'sky_sunset.png')
def seam_h(cost, y0, band):
    """chemin horizontal de cout minimal autour de la ligne y0 (raccord assure entre les deux bords)"""
    H, W = cost.shape; ys = (np.arange(-band, band + 1) + y0) % H; c = cost[ys]; n = len(ys)
    def run(c, pin=None):
        D = c.copy(); 
        if pin is not None: D[:, 0] = 1e9; D[pin, 0] = c[pin, 0]
        B = np.zeros(D.shape, np.int8)
        for x in range(1, W):
            p = np.pad(D[:, x - 1], 1, constant_values=1e9); q = np.stack([p[:-2], p[1:-1], p[2:]]); k = q.argmin(0); D[:, x] += q[k, np.arange(n)]; B[:, x] = k - 1
        e = D[:, -1].argmin() if pin is None else pin; o = np.zeros(W, int); o[-1] = e
        for x in range(W - 1, 0, -1): o[x - 1] = o[x] + B[o[x], x]
        return o
    a = run(c); return run(c, int(a[0])) - band + y0
# classement pierre / mortier appris sur des zones reperees a la main dans wall.jpg (regression logistique)
MU = [204.706, 140.5, 204.607, 140.351, 204.308, 139.98, 15.316, 15.553, 4.112]; SD = [14.112, 18.636, 10.976, 14.578, 9.239, 12.144, 3.676, 2.727, 10.015]
BE = [-0.78, 0.155, 2.011, -3.52, -7.003, 4.8, -0.77, 1.236, 2.566, -0.082, -0.102, 0.183, -0.982, 0.095, 0.511, 0.375, -0.513, 0.666, -4.362]
def mortar(a):
    G = lambda q, k: ndi.gaussian_filter(q, k, mode='wrap'); L = a.mean(2); F = []
    for k in (2, 6, 12): F += [G(a[..., 0], k), G(a[..., 2], k)]
    for k in (4, 9): F.append(np.sqrt(np.maximum(G((L - G(L, 2)) ** 2, k), 0)))
    F.append(G(L, 6) - G(L, 45)); Q = (np.stack(F, -1) - MU) / SD; q = np.concatenate([Q, Q ** 2, np.ones(Q.shape[:2] + (1,))], -1) @ np.array(BE)
    return (1 / (1 + np.exp(-np.clip(q, -30, 30)))).astype(np.float32)
def wall():
    im = np.asarray(ld('wall')).astype(np.float32); N = im.shape[0]; mx, mn = im.max(2), im.min(2); sat = (mx - mn) / mx; lum = im.mean(2)
    G = lambda a, k: ndi.gaussian_filter(a, k, mode='wrap')
    mort = mortar(im)
    im = np.dstack([im, mort * 255]); prof = G(mort.mean(1), 14); pk = [y for y in range(N) if prof[y] == max(prof[np.arange(y - 60, y + 61) % N])]
    print('joints horizontaux', pk); seams = [ndi.gaussian_filter1d(seam_h(1.05 - G(mort, 3), y, 30).astype(np.float32), 42, mode='wrap') for y in pk]; R = len(pk); HR = 200
    # rangees redressees : [rangee][HR, N, 3]
    x = np.arange(N); rows = []
    for k in range(R):
        a = seams[k].astype(np.float32); b = seams[(k + 1) % R] + (N if k == R - 1 else 0); t = np.arange(HR)[:, None] / HR; y = a[None] * (1 - t) + b[None] * t
        rows.append(np.stack([ndi.map_coordinates(im[..., c], [y, np.broadcast_to(x, y.shape)], order=1, mode='grid-wrap') for c in range(4)], -1))
    rs = np.random.default_rng(4); W2 = N * 2; H2 = N * 2; OV = 110; out = np.zeros((H2, W2, 4), np.float32); lines = [np.roll(np.tile(seams[k % R], 2), int(rs.integers(N)) if k else 0) + N * (k // R) for k in range(2 * R)]; lines.append(lines[0] + H2)
    for k in range(2 * R):
        strip = None; last = -1
        while strip is None or strip.shape[1] < W2 + OV:
            r = int(rs.integers(R)); r = (r + 1) % R if r == last else r; last = r; w = int(rs.integers(330, 620)); x0 = int(rs.integers(N)); seg = np.take(rows[r], np.arange(x0, x0 + w) % N, 1)
            if rs.random() < .5: seg = seg[:, ::-1]
            if strip is None: strip = seg; continue
            A, B = strip[:, -OV:], seg[:, :OV]; e = ((A - B) ** 2).sum(2); D = e.copy()       # coupe verticale la moins visible
            for y in range(1, HR): p = np.pad(D[y - 1], 1, constant_values=1e12); D[y] += np.minimum(np.minimum(p[:-2], p[1:-1]), p[2:])
            cut = np.zeros(HR, int); cut[-1] = D[-1].argmin()
            for y in range(HR - 1, 0, -1): c = cut[y]; lo = max(0, c - 1); cut[y - 1] = lo + D[y - 1, lo:c + 2].argmin()
            m = np.clip((np.arange(OV)[None] - cut[:, None]) / 5 + .5, 0, 1)[..., None]; strip = np.concatenate([strip[:, :-OV], A * (1 - m) + B * m, seg[:, OV:]], 1)
        A, B = strip[:, W2:W2 + OV], strip[:, :OV]; m = np.linspace(0, 1, OV)[None, :, None]; strip = np.concatenate([A * (1 - m) + B * m, strip[:, OV:W2]], 1)
        a, b = lines[k].astype(np.float32), lines[k + 1].astype(np.float32)
        for xx in range(W2):
            y0, y1 = int(a[xx]), int(b[xx]); ys = np.arange(y0, y1); q = np.clip((ys - a[xx]) / (b[xx] - a[xx]) * (HR - 1), 0, HR - 1); i0 = q.astype(int); f = (q - i0)[:, None]; i1 = np.minimum(i0 + 1, HR - 1)
            out[ys % H2, xx] = strip[i0, xx] * (1 - f) + strip[i1, xx] * f
    out = np.roll(out, -int(np.median(seams[0])) + 6, 0)
    # pierres separees du mortier : teinte par pierre, relief, ombre dans les joints
    mx, mn = out.max(2), out.min(2); sat = (mx - mn) / np.maximum(mx, 1); lum = out.mean(2)
    st = G(out[..., 3] / 255, 2.0) < .5; out = out[..., :3]; lum = out.mean(2); st = ndi.binary_opening(ndi.binary_closing(st, iterations=3), iterations=5); st = ndi.binary_fill_holes(st)
    st = ndi.binary_dilation(st, iterations=9) & ~ndi.binary_dilation(ndi.binary_erosion(~st, iterations=4), iterations=2)
    lab, n = ndi.label(st); sz = ndi.sum(st, lab, range(1, n + 1)); d = ndi.distance_transform_edt(st); print('pierres', int((sz > 1500).sum()))
    tint = np.ones((n + 1, 3), np.float32)
    for i in range(1, n + 1):
        if sz[i - 1] < 1500: continue
        g = rs.random(); b = rs.uniform(.86, 1.05); tint[i] = b * (np.array([.985, .995, 1.03]) if g < .30 else (np.array([1.03, .995, .93]) if g < .55 else np.array([1, 1, .98])))
    i = ndi.distance_transform_edt(lab == 0, return_distances=False, return_indices=True); T = tint[lab[i[0], i[1]]]; T = np.stack([G(T[..., c], 5) for c in range(3)], -1)
    dome = np.power(np.clip(d / 26, 0, 1), .55); hi = lum - G(lum, 14); h = dome * 1.0 + np.clip(hi / 60, -.5, .5) * .30; h = G(h, 1.2)
    big = G(h, 7); ao = np.clip(.70 + .34 * np.clip(d / 11, 0, 1) ** .7, 0, 1.0); g = out.mean(2, keepdims=True); a = g + (out - g) * .74; a = a * T * ao[..., None]
    a *= (1 + .07 * wn(H2, 120, 6, W2))[..., None]; a = a * (np.array([172, 156, 134.]) / a.mean((0, 1)))
    z = lambda q, n_: np.asarray(Image.fromarray(q.clip(0, 255).astype(np.uint8)).resize((2048, 2048), Image.LANCZOS))
    sv(z(a, 0), 'wall.png'); hs = np.asarray(Image.fromarray(h).resize((2048, 2048), Image.BICUBIC)); sv(nmap(hs, 3.4), 'wall_n.png')
def curb():
    """R = peinture (0 : ecaillee), V = crasse, B = grain"""
    H, W = 256, 1024; a = wn(H, 14, 1, W) * .5 + wn(H, 5, 2, W) * .5 + wn(H, 1.6, 3, W) * .35; pt = np.clip((1.18 - a) * 3.2, 0, 1); sc = wn(H, 1.0, 5, W); pt *= np.clip((2.3 - sc) * 4, 0, 1)
    gr = np.clip(.42 + .30 * wn(H, 26, 7, W) + .16 * wn(H, 3, 8, W), 0, 1); b = np.clip(.5 + .13 * wn(H, .9, 9, W) + .10 * wn(H, 6, 10, W), 0, 1); sv(np.dstack([pt, gr, b]) * 255, 'curb.png')
def decals():
    """atlas 4x4 (cases de 256) : fissures, joints de goudron, reparations, plaques, grille, huile, traces, poussiere, petales, feuilles"""
    C = 256; A = np.zeros((C * 4, C * 4, 4), np.float32); rs = np.random.default_rng(12)
    def put(i, rgb, al): y, x = divmod(i, 4); A[y * C:(y + 1) * C, x * C:(x + 1) * C, :3] = np.asarray(rgb, np.float32) * np.ones((C, C, 1)); A[y * C:(y + 1) * C, x * C:(x + 1) * C, 3] = np.clip(al, 0, 1) * 255
    yy, xx = np.mgrid[0:C, 0:C].astype(np.float32); edge = np.clip(np.minimum(np.minimum(xx, C - 1 - xx), np.minimum(yy, C - 1 - yy)) / 10, 0, 1)
    def crack(starts, seed, w=1.4, br=.035, stp=230, wob=.30):
        r = np.random.default_rng(seed); im = Image.new('L', (C * 2, C * 2)); d = ImageDraw.Draw(im); Q = list(starts)
        while Q and len(Q) < 60:
            x, y, a, l, ww = Q.pop(0); p = (x, y); a0 = a
            for _ in range(int(l)):
                a += r.normal(0, wob) + (a0 - a) * .12; q = (p[0] + np.cos(a) * 4.5, p[1] + np.sin(a) * 4.5); d.line((*p, *q), fill=255, width=max(1, int(round(ww * r.uniform(.5, 1.5) * 2)))); p = q
                if r.random() < br and ww > .7: Q.append((p[0], p[1], a + r.choice([-1, 1]) * r.uniform(.6, 1.4), l * .35, ww * .6))
        return ndi.gaussian_filter(np.asarray(im.resize((C, C), Image.LANCZOS)).astype(np.float32) / 255, .5)
    put(0, (26, 25, 24), crack([(250, 8, 1.55, 118, 1.5)], 3) * edge * .95); put(1, (26, 25, 24), crack([(20, 200, .1, 110, 1.3), (300, 230, 1.3, 50, 1.0)], 8) * edge * .95)
    # faiencage : cellules de Voronoi
    pts = rs.uniform(0, C, (70, 2)); D = np.sqrt((xx[..., None] - pts[:, 0]) ** 2 + (yy[..., None] - pts[:, 1]) ** 2); D.sort(-1); v = np.clip(1.5 - (D[..., 1] - D[..., 0]) * .8, 0, 1); rad = np.clip(1.15 - np.hypot(xx - 128, yy - 128) / 118 + wn(C, 14, 3) * .14, 0, 1); put(2, (30, 29, 28), v * rad * .9)
    tar = ndi.gaussian_filter(crack([(240, 4, 1.6, 120, 4.2)], 21, 3.6, .012, wob=.18), 1.2) * 1.7; put(3, (22, 22, 23), np.clip(tar, 0, 1) * edge * .93)
    def patch(x0, x1, y0, y1, base, seed):
        n = wn(C, 6, seed) * 2.2; d = np.minimum(np.minimum(xx - x0, x1 - xx), np.minimum(yy - y0, y1 - yy)) + n; al = np.clip(d / 2.5, 0, 1); g = base + wn(C, .8, seed + 1) * 9 + wn(C, 12, seed + 2) * 4; rim = np.clip(1 - np.abs(d - 3) / 3.5, 0, 1); g = g * (1 - rim * .45); return np.dstack([g, g * .985, g * .96]), al * .93
    for i, q in ((4, (22, 234, 34, 222, 58, 31)), (5, (40, 216, 12, 244, 82, 37))): c, al = patch(*q); put(i, c, al)
    # plaque d'egout ronde en fonte
    r = np.hypot(xx - 128, yy - 128); an = np.arctan2(yy - 128, xx - 128); g = 74 + wn(C, 1.2, 41) * 6 + wn(C, 18, 42) * 7; q = ((xx + yy) // 11 % 2) * ((xx - yy) // 11 % 2); g = np.where(r < 92, g + q * 22 - 8, g); g = np.where((r > 92) & (r < 98), 34, g); g = np.where(r > 112, 30, g); g = np.where((np.abs(r - 60) < 2.2), 40, g)
    for a in (.6, 3.74): g = np.where(np.hypot(xx - 128 - np.cos(a) * 76, yy - 128 - np.sin(a) * 76) < 6, 16, g)
    put(6, np.dstack([g * 1.03, g * .98, g * .92]), np.clip((118 - r) / 2, 0, 1))
    # plaque carree (telecom) et grille d'avaloir
    m = np.maximum(np.abs(xx - 128), np.abs(yy - 128)); g = 96 + wn(C, 1.1, 51) * 7 + wn(C, 20, 52) * 8; g = np.where((m > 90) & (m < 95), 36, g); g = np.where((np.abs(xx - 128) < 1.6) & (m < 90), 40, g); put(7, np.dstack([g * 1.02, g * .99, g * .94]), np.clip((112 - m) / 2, 0, 1) * .96)
    b = (np.abs(((xx - 28) % 25) - 12.5) < 6.6) & (yy > 74) & (yy < 182) & (xx > 28) & (xx < 228); g = 66 + wn(C, 1.2, 61) * 6; g = np.where(b, 10, g); fr = (xx > 14) & (xx < 242) & (yy > 60) & (yy < 196); put(8, np.dstack([g, g * .97, g * .93]), fr * .98)
    bl = lambda s, k: np.clip(1.08 - np.hypot(xx - 128, (yy - 128) * k) / 112 + wn(C, 16, s) * .20, 0, 1); put(9, (20, 19, 19), bl(71, 1.0) ** 1.4 * .62)
    sk = np.zeros((C, C), np.float32)
    for x0 in (112, 146): sk += np.exp(-((xx - x0 - 7 * np.sin(yy / 70)) / 7) ** 2) * (.6 + .4 * np.sin(xx * 1.4))
    put(10, (17, 17, 18), np.clip(sk, 0, 1) * np.clip(np.sin(yy / C * 3.1416) * 1.6, 0, 1) * (.62 + wn(C, 3, 81) * .10)); put(11, (158, 138, 110), bl(91, 1.5) ** 1.3 * (.50 + .10 * wn(C, 1.4, 92)))
    def litter(i, cols, n, a, b, seed):
        r = np.random.default_rng(seed); im = Image.new('RGBA', (C * 3, C * 3), (0, 0, 0, 0))
        for _ in range(n):
            t = Image.new('RGBA', (90, 90), (0, 0, 0, 0)); d = ImageDraw.Draw(t); c = np.array(cols[r.integers(len(cols))]) * r.uniform(.75, 1.1); w, h = r.uniform(*a), r.uniform(*b); d.ellipse((45 - w, 45 - h, 45 + w, 45 + h), fill=tuple(int(min(255, k)) for k in c) + (255,)); d.line((45 - w, 45, 45 + w, 45), fill=tuple(int(k * .7) for k in c) + (255,), width=2)
            t = t.rotate(r.uniform(0, 360), Image.BICUBIC); an, rr = r.uniform(0, 6.28), np.sqrt(r.random()) * 330; im.alpha_composite(t, (int(np.clip(384 + np.cos(an) * rr - 45, 0, 677)), int(np.clip(384 + np.sin(an) * rr - 45, 0, 677))))
        q = np.asarray(im.resize((C, C), Image.LANCZOS)).astype(np.float32); al = q[..., 3] > 60; k = ndi.distance_transform_edt(~al, return_distances=False, return_indices=True); put(i, q[..., :3][k[0], k[1]], q[..., 3] / 255)
    litter(12, [(214, 58, 128), (232, 92, 156), (190, 40, 104)], 34, (9, 15), (6, 10), 5); litter(13, [(150, 118, 58), (120, 96, 48), (96, 104, 50), (168, 132, 70)], 40, (10, 18), (4, 7), 6)
    c = crack([(128, 10, 1.2, 60, 1.2), (380, 500, -1.5, 70, 1.2)], 33); put(14, (28, 27, 26), c * edge * .9); c, al = patch(16, 240, 96, 160, 52, 77); put(15, c, al)
    sv(A, 'decals.png')
def plants():
    """tuft.png : herbes folles (gauche) et plante basse (droite) ; drape.png : bougainvillier retombant sur le mur"""
    rs = np.random.default_rng(2); S = 3; W, H = 512, 256; im = Image.new('RGBA', (W * S, H * S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for k in range(150):
        x = 128 + rs.normal(0, 34); l = rs.uniform(90, 232) * (1 - abs(x - 128) / 190); b = (x - 128) / 90 + rs.normal(0, .35); c = np.array([[96, 112, 48], [128, 134, 62], [160, 150, 84], [74, 98, 40]][rs.integers(4)]) * rs.uniform(.7, 1.1); p = []
        for t in np.linspace(0, 1, 9): p.append((x + b * 58 * t ** 1.8, 252 - l * (t - .16 * abs(b) * t * t)))
        for i in range(8): d.line([tuple(q * S for q in p[i]), tuple(q * S for q in p[i + 1])], fill=tuple(int(v) for v in c * (.72 + .05 * i)) + (255,), width=max(2, int((4.4 - i * .46) * S * .62)))
    lf = Image.open(SRC + 'ficus.png').convert('RGBA'); lf = lf.crop(lf.getbbox())
    for k in range(17):
        q = lf.resize((int(150 * S * .62), int(150 * S * .62)), Image.LANCZOS).rotate(rs.uniform(-70, 110), Image.BICUBIC, expand=True); a = np.asarray(q).astype(np.float32); a[..., :3] *= rs.uniform(.72, 1.05); q = Image.fromarray(a.clip(0, 255).astype(np.uint8)); im.alpha_composite(q, (int(np.clip((384 + rs.normal(0, 46)) * S - q.width / 2, 258 * S, 510 * S - q.width)), int(np.clip((198 - abs(rs.normal(0, 52))) * S - q.height / 2, 0, H * S - q.height))))
    q = np.asarray(im.resize((W, H), Image.LANCZOS)).astype(np.float32); al = q[..., 3]; k = ndi.distance_transform_edt(al < 150, return_distances=False, return_indices=True); sv(np.dstack([q[..., :3][k[0], k[1]], al * 1.15]), 'tuft.png')
    N = 1024; im = Image.new('RGBA', (N, N), (0, 0, 0, 0)); fl = Image.open(SRC + 'bougain.png').convert('RGBA'); fl = fl.crop(fl.getbbox()); L = []
    for s in range(13):      # lianes qui partent du haut et tombent
        x = 185 + s * 54 + rs.normal(0, 14); ln = rs.uniform(.34, .97) * (1 - abs(s - 6) / 11); y = 10; dx = rs.normal(0, .10)
        while y < N * ln: L.append((x + rs.normal(0, 20), y, y / (N * ln))); y += rs.uniform(46, 76); x += dx * 60
    for x, y, t in sorted(L, key=lambda q: rs.random()):
        pink = rs.random() < .30 + .52 * t; src = fl if pink else lf; sz = int(rs.uniform(150, 235) * (1 - .30 * t) * (1.0 if pink else 1.35)); q = src.resize((sz, sz), Image.LANCZOS).rotate(rs.uniform(0, 360), Image.BICUBIC, expand=True); a = np.asarray(q).astype(np.float32); a[..., :3] *= rs.uniform(.66, 1.02); a[..., :3] *= [.93, .88, .93] if pink else [.86, .90, .74]
        q = Image.fromarray(a.clip(0, 255).astype(np.uint8)); px, py = int(x - q.width / 2), int(y - q.height / 2); cx, cy = max(0, -px), max(0, -py); q = q.crop((cx, cy, min(q.width, N - px), min(q.height, N - py))); im.alpha_composite(q, (max(0, px), max(0, py)))
    q = np.asarray(im).astype(np.float32); al = q[..., 3]; k = ndi.distance_transform_edt(al < 150, return_distances=False, return_indices=True); sv(np.dstack([q[..., :3][k[0], k[1]], al]), 'drape.png')
def crown():
    """houppier de ficus : branches courtes, trous de ciel, feuilles eclairees sur le dessus"""
    rs = np.random.default_rng(9); N = 1024; im = Image.new('RGBA', (N, N), (0, 0, 0, 0)); lf = Image.open(SRC + 'ficus.png').convert('RGBA'); lf = lf.crop(lf.getbbox())
    for k in range(46):
        an, rr = rs.uniform(0, 6.283), np.sqrt(rs.random()) * 345; sz = int(rs.uniform(230, 330)); q = lf.resize((sz, sz), Image.LANCZOS).rotate(rs.uniform(0, 360), Image.BICUBIC, expand=True); a = np.asarray(q).astype(np.float32); a[..., :3] *= .50 + .50 * k / 46 * rs.uniform(.85, 1.15); a[..., :3] *= [1.02, 1.0, .74]
        q = Image.fromarray(a.clip(0, 255).astype(np.uint8)); px, py = int(512 + np.cos(an) * rr - q.width / 2), int(512 + np.sin(an) * rr - q.height / 2); cx, cy = max(0, -px), max(0, -py); q = q.crop((cx, cy, min(q.width, N - px), min(q.height, N - py))); im.alpha_composite(q, (max(0, px), max(0, py)))
    q = np.asarray(im.resize((512, 512), Image.LANCZOS)).astype(np.float32); al = q[..., 3]; k = ndi.distance_transform_edt(al < 140, return_distances=False, return_indices=True); sv(np.dstack([q[..., :3][k[0], k[1]], al]), 'leaves.png')
def pinetuft():
    rs = np.random.default_rng(31); N = 1024; im = Image.new('RGBA', (N, N), (0, 0, 0, 0)); lf = Image.open(SRC + 'pine_branch.png').convert('RGBA'); lf = lf.crop(lf.getbbox())
    for k in range(17):      # rameaux rayonnants : pointe vers l'exterieur, vides entre les rameaux
        an = k * 2.39996 + rs.normal(0, .2); rr = 120 + 190 * np.sqrt((k + .5) / 17); sz = int(rs.uniform(330, 430)); q = lf.resize((sz, sz), Image.LANCZOS).rotate(-np.degrees(an) - 90 + rs.normal(0, 14), Image.BICUBIC, expand=True); a = np.asarray(q).astype(np.float32); a[..., :3] *= (.60 + .42 * rs.random()); a[..., :3] *= [.66, .80, .92]; a[..., 3] = np.clip(a[..., 3] * 1.35, 0, 255)
        q = Image.fromarray(a.clip(0, 255).astype(np.uint8)); px, py = int(512 + np.cos(an) * rr - q.width / 2), int(512 + np.sin(an) * rr - q.height / 2); cx, cy = max(0, -px), max(0, -py); q = q.crop((cx, cy, min(q.width, N - px), min(q.height, N - py))); im.alpha_composite(q, (max(0, px), max(0, py)))
    q = np.asarray(im.resize((512, 512), Image.LANCZOS)).astype(np.float32); al = np.clip(q[..., 3] * 1.2, 0, 255); k = ndi.distance_transform_edt(al < 140, return_distances=False, return_indices=True); sv(np.dstack([q[..., :3][k[0], k[1]], al]), 'pine.png')
if __name__ == '__main__':
    for f in (sys.argv[1:] or ['cloth', 'tyre']): globals()[f]()
