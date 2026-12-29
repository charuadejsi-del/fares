"""Dzair Moto : passants (homme, femme) a partir des vues face/dos sur fond blanc.
Sorties : ped_man.obj, ped_woman.obj, peds.png (couleurs), peds_m.png (zones a recolorer : R=haut, V=pantalon, B=foulard).
Les reperes affiches a la fin (PED = {...}) sont a recopier dans src/life.gd."""
import numpy as np, sys
from PIL import Image
from scipy import ndimage as ndi
from meshes import SRC, OUT, inflate, write_obj, bleed

CW, CH = 512, 1024            # une case de l'atlas par vue
DBG = sys.argv[1] if len(sys.argv) > 1 else ''

def runs(row):
    d = np.diff(np.concatenate([[0], row.astype(np.int8), [0]])); return list(zip(np.where(d == 1)[0], np.where(d == -1)[0]))

def views(n):
    a = np.asarray(Image.open(SRC + n + '.jpg').convert('RGB')).astype(np.float32)
    m = a.min(2) < 246; m = ndi.binary_opening(m, iterations=1); m = ndi.binary_closing(m, iterations=4); m = ndi.binary_fill_holes(m)
    l, k = ndi.label(m); s = ndi.sum(m, l, range(1, k + 1)); ob = ndi.find_objects(l); out = []
    for i in sorted(np.argsort(s)[::-1][:2], key=lambda i: ob[i][1].start):       # face a gauche, dos a droite
        mm = l == i + 1; ys, xs = ob[i]; y1 = ys.stop
        ref = mm[y1 - 26].copy()                                                   # ombre au sol sous les chaussures
        for r in range(y1 - 26, y1): mm[r] &= ndi.binary_dilation(ref, iterations=3)
        out.append((mm, (xs.start, xs.stop, ys.start, y1)))
    return a, out

def person(n, height, col, lum_head):
    a, vs = views(n); (mf, bf), (mb, bb) = vs
    x0, x1, y0, y1 = bf; ppm = (y1 - y0) / height; H = y1 - y0
    rows = {r: runs(mf[r]) for r in range(y0, y1)}
    # axe du corps : milieu du buste
    mid = [(a_ + b_) / 2 for r in range(y0 + int(H * .25), y0 + int(H * .4)) for a_, b_ in [max(rows[r], key=lambda q: q[1] - q[0])]]
    cx = float(np.median(mid)); ci = int(round(cx))
    # entrejambe (ou bas du manteau) : la colonne centrale se vide
    split = next(r for r in range(y0 + int(H * .4), y1) if not mf[r:r + 12, ci - 2:ci + 3].any())
    # aisselle : premiere ligne a 3 morceaux dont le central contient l'axe
    def three(r):
        q = rows[r]; return len(q) >= 3 and any(a_ <= ci < b_ for a_, b_ in q[1:-1])
    arm_rows = [r for r in range(y0 + int(H * .12), split + int(H * .12)) if three(r) and r < y0 + int(H * .62)]
    armpit = arm_rows[0]; hand = max(r for r in arm_rows)
    # ligne de separation bras / corps (milieu du vide), ajustee en fonction de la hauteur
    ys_, xs_ = [], []
    for r in arm_rows:
        q = rows[r]; k = next(i for i, (a_, b_) in enumerate(q) if a_ <= ci < b_)
        ys_ += [r, r]; xs_ += [cx - (q[k - 1][1] + q[k][0]) / 2, (q[k][1] + q[k + 1][0]) / 2 - cx]
    sb, sa = np.polyfit((y1 - np.array(ys_)) / ppm, np.array(xs_) / ppm, 1)     # x = sa + sb * y   (metres)
    hand_b = max(r for r in range(armpit, y1) if len(rows[r]) >= 3 and r < split + int(H * .2) and rows[r][0][1] < cx - sa * ppm * .5)
    # cou : ligne la plus etroite du haut
    wid = [(rows[r][-1][1] - rows[r][0][0], r) for r in range(y0 + int(H * .06), y0 + int(H * .2))]; neck = min(wid)[1]
    # champ d'epaisseur
    d = ndi.distance_transform_edt(mf) / ppm; h = .212 * np.sqrt(d)
    yy = (y1 - np.arange(mf.shape[0])) / ppm; boost = 1 + (lum_head - 1) * np.clip((yy - (y1 - neck) / ppm + .02) / .05, 0, 1)
    h = h * boost[:, None]; h[~mf] = -.03
    res = .01; nxm = int(np.ceil(max(cx - x0, x1 - cx) / ppm / res)) + 2; nym = int(np.ceil(height / res)) + 2
    gx = cx + (np.arange(-nxm, nxm + 1) * res) * ppm; gy = y1 - (np.arange(nym) * res) * ppm
    hf = ndi.map_coordinates(h, np.meshgrid(gy, gx, indexing='ij'), order=1, cval=-.03).T        # [x, y]
    V, F, N = inflate(hf, res, .17, 1100)
    P = np.stack([-(V[:, 2] - nxm * res), V[:, 1], V[:, 0]], 1); Nn = np.stack([-N[:, 2], N[:, 1], N[:, 0]], 1); F = F[:, ::-1]   # face = -Z
    foot = P[:, 1] < .10; P[foot, 2] = P[foot, 2] * 1.9 - .05 * (1 - P[foot, 1] / .10)
    # UV : projection de face (normale -Z) ou de dos
    fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])[:, 2]
    bx0, bx1, by0, by1 = bb; cxb = (bx0 + bx1) / 2; sxb = (bx1 - bx0) / (x1 - x0); syb = (by1 - by0) / H
    mg = 8
    def uv(p, back):
        if back: px = cxb + p[0] * ppm * sxb; py = by1 - p[1] * ppm * syb; b = (bx0, bx1, by0, by1)
        else: px = cx - p[0] * ppm; py = y1 - p[1] * ppm; b = (x0, x1, y0, y1)
        u = (px - (b[0] - mg)) / (b[1] - b[0] + 2 * mg); v = (py - (b[2] - mg)) / (b[3] - b[2] + 2 * mg)
        return ((col + (1 if back else 0) + np.clip(u, .01, .99)) * CW / (4 * CW), np.clip(v, .004, .996))
    UV = []; faces = []
    for f, z in zip(F, fn):
        ids = []
        for vi in f: UV.append(uv(P[vi], z > 0)); ids.append(len(UV) - 1)
        faces.append((f, ids))
    write_obj(OUT + 'ped_' + n + '.obj', P, Nn, faces, UV)
    L = dict(split=(y1 - split) / ppm, armpit=(y1 - armpit) / ppm, hand=(y1 - hand_b) / ppm, sa=float(sa), sb=float(sb), h=height)
    print(n, 'triangles', len(F), 'reperes', {k: round(v, 3) for k, v in L.items()}, 'cou', round((y1 - neck) / ppm, 2), 'profondeur', round(float(np.ptp(P[:, 2])), 2))
    return a, (mf, bf), (mb, bb), L, ppm, (split, armpit, hand_b, neck, cx)

def cell(a, m, b, mg=8):
    c = bleed(a, m)[max(0, b[2] - mg):b[3] + mg, b[0] - mg:b[1] + mg]
    return np.asarray(Image.fromarray(c.clip(0, 255).astype(np.uint8)).resize((CW, CH), Image.LANCZOS)).astype(np.float32)
def cellm(k, b, mg=8):
    c = k[max(0, b[2] - mg):b[3] + mg, b[0] - mg:b[1] + mg].astype(np.float32) * 255
    return np.asarray(Image.fromarray(c.astype(np.uint8)).resize((CW, CH), Image.BILINEAR)).astype(np.float32) / 255

atlas = np.zeros((CH, 4 * CW, 3), np.float32); masks = np.zeros((CH, 4 * CW, 3), np.float32); out = {}
for pi, (n, hgt, boost) in enumerate((('man', 1.76, 1.6), ('woman', 1.64, 1.25))):
    a, (mf, bf), (mb, bb), L, ppm, (split, armpit, hand_b, neck, cx) = person(n, hgt, pi * 2, boost); out[n] = L
    r, g, b = a[..., 0], a[..., 1], a[..., 2]; lum = a.mean(2); yy = np.arange(a.shape[0])[:, None] * np.ones((1, a.shape[1]))
    for vi, (m, bbx) in enumerate(((mf, bf), (mb, bb))):
        y0, y1 = bbx[2], bbx[3]; Hh = y1 - y0; t = (yy - y0) / Hh                # 0 = tete, 1 = pieds
        if n == 'man':
            blue = (b - r > 14) & m
            band = slice(y0 + int(Hh * .38), y0 + int(Hh * .62)); xc = int((bbx[0] + bbx[1]) / 2)
            prof = ndi.gaussian_filter1d(np.median(lum[band, xc - 40:xc + 40], 1), 3); hem = band.start + int(np.argmin(np.diff(prof)))   # bas de la chemise
            top = blue & (yy < hem + 2); pants = blue & (yy >= hem + 2) & (t < .97); scarf = np.zeros_like(m)
        else:
            scarf = (b - r > 14) & m & (t < .36)
            sp = (y1 - split) / ppm; tsplit = 1 - sp / hgt
            top = (r - b > 28) & m & (t > .135) & (lum < 215) & ~scarf & (t < tsplit + .02)
            xm = (bbx[0] + bbx[1]) / 2; arm = np.abs(np.arange(a.shape[1])[None, :] - xm) > (L['sa'] + L['sb'] * (1 - t) * hgt) * ppm * (Hh / (bf[3] - bf[2]))
            top &= ~(arm & ((t > 1 - (L['hand'] + .13) / hgt) | ((t > 1 - (L['hand'] + .2) / hgt) & (lum > 170))))   # les mains ne sont pas du manteau
            pants = m & (lum > 26) & (lum < 120) & (a.max(2) - a.min(2) < 34) & (t > tsplit - .01) & (t < .9)
        ks = []
        for k in (top, pants, scarf):
            k = ndi.binary_opening(k, iterations=1); k = ndi.binary_closing(k, iterations=3); ks.append(k)
        c = a.copy()
        for k in ks:
            if k.sum() < 50: continue
            ke = ndi.binary_erosion(k, iterations=2); mu = lum[ke].mean(); det = np.clip(lum / mu * .5, 0, 1) * 255
            ksoft = ndi.gaussian_filter(k.astype(np.float32), 1.0)[..., None]; c = c * (1 - ksoft) + det[..., None] * ksoft
        x = (pi * 2 + vi) * CW; atlas[:, x:x + CW] = cell(c, m, bbx)
        for ch, k in enumerate(ks): masks[:, x:x + CW, ch] = cellm(ndi.gaussian_filter(k.astype(np.float32), 1.0) > .5, bbx)
Image.fromarray(atlas.clip(0, 255).astype(np.uint8)).save(OUT + 'peds.png')
Image.fromarray((masks.clip(0, 1) * 255).astype(np.uint8)).resize((2 * CW, CH // 2), Image.BILINEAR).save(OUT + 'peds_m.png')
print('PED =', {n: {k: round(v, 3) for k, v in L.items()} for n, L in out.items()})
if DBG:
    v = atlas * .55 + masks * 255 * .45; Image.fromarray(np.hstack([atlas[:, 2 * CW:], v[:, 2 * CW:]]).clip(0, 255).astype(np.uint8)).resize((1100, 550)).save(DBG, quality=85)
