# Decalques de chaussee : nid-de-poule, gravier, plaque en fonte, rustine. Atlas 2 x 2 (couleur + opacite, relief + hauteur dans B)
import numpy as np, sys
from PIL import Image
from scipy.ndimage import gaussian_filter as G
R = np.random.default_rng(1962); N = 512; O = sys.argv[1] if len(sys.argv) > 1 else 'assets/'
y, x = np.mgrid[0:N, 0:N]; u = (x + .5) / N * 2 - 1; v = (y + .5) / N * 2 - 1; r = np.hypot(u, v); a = np.arctan2(v, u)
def br(s, k=0): n = G(R.standard_normal((N, N)), s, mode='wrap'); return (n - n.min()) / (n.max() - n.min())
def frac(): return .5 * br(28) + .28 * br(11) + .14 * br(4) + .08 * br(1.4)
def st(a0, b0, z): t = np.clip((z - a0) / (b0 - a0), 0, 1); return t * t * (3 - 2 * t)
def nor(h, k): gx = np.gradient(h, axis=1) * k; gy = np.gradient(h, axis=0) * k; n = np.dstack([-gx, gy, np.ones_like(h)]); return n / np.linalg.norm(n, axis=2, keepdims=True)
def pose(A, H, c, o, h, k): i, j = c; A[j * N:(j + 1) * N, i * N:(i + 1) * N] = np.dstack([np.clip(o[0], 0, 1), np.clip(o[1], 0, 1)[..., None]]); n = nor(h, k); H[j * N:(j + 1) * N, i * N:(i + 1) * N] = np.dstack([n[..., 0] * .5 + .5, n[..., 1] * .5 + .5, h])
A = np.zeros((2 * N, 2 * N, 4)); H = np.zeros((2 * N, 2 * N, 3))
def pierres(nb, r0, r1, dens):
    h = np.zeros((N, N)); c = np.zeros((N, N))
    for _ in range(nb):
        cx, cy = R.random(2) * N; q = np.hypot(cx / N * 2 - 1, cy / N * 2 - 1)
        if R.random() > dens(q): continue
        s = R.uniform(r0, r1); e = R.uniform(.65, 1.); t = R.random() * np.pi; m = int(s * 1.6) + 2; X0, X1, Y0, Y1 = max(0, int(cx) - m), min(N, int(cx) + m), max(0, int(cy) - m), min(N, int(cy) + m)
        if X1 <= X0 or Y1 <= Y0: continue
        yy, xx = np.mgrid[Y0:Y1, X0:X1]; p = (xx - cx) * np.cos(t) + (yy - cy) * np.sin(t); w = (-(xx - cx) * np.sin(t) + (yy - cy) * np.cos(t)) / e; z = np.sqrt(np.clip(1 - (p * p + w * w) / (s * s), 0, 1)); b = h[Y0:Y1, X0:X1]; k = z > b; b[k] = z[k]; c[Y0:Y1, X0:X1][k] = R.random()
    return h, c
# nid-de-poule : bord arrache clair, fond terreux, granulats a nu
f = frac(); an = sum(R.uniform(.02, .07) * np.sin(k * a + R.random() * 7) for k in (2, 3, 5, 7, 11)); q = r + an + (f - .5) * .34
creux = 1 - st(.42, .66, q); bord = st(.40, .62, q) * (1 - st(.62, .86, q)); ph, pc = pierres(900, 3, 9, lambda q: 1.0 if q < .62 else .15)
h = .55 - .46 * creux + ph * .10 * creux + (br(1.2) - .5) * .06; col = np.zeros((N, N, 3)); fond = .085 + .06 * br(9) + .05 * br(2)
for k, m in enumerate((1.10, 1.0, .88)): col[..., k] = fond * m * creux + (1 - creux) * (.125 + .10 * bord + .035 * br(1.0)) + creux * (ph > .1) * (.05 + .09 * pc)
fis = np.abs(br(14) - .5); al = np.clip(creux + bord * .95 + (fis < .012) * (1 - st(.72, .95, q)) * .8, 0, 1) * (1 - st(.88, .98, r)); pose(A, H, (0, 0), (col, al), h, 26.)
# gravier et sable au bord de la chaussee
ph, pc = pierres(2600, 2.2, 6.5, lambda q: max(0., 1 - q * 1.05) ** .8); sable = np.clip((1 - r) * 1.5 * frac() * 1.35, 0, .62); col = np.dstack([(.30 + .22 * pc) * m for m in (1., .94, .83)]) * (ph > .06)[..., None] + np.dstack([.27 * m + .08 * br(1) for m in (1., .90, .74)]) * (ph <= .06)[..., None]
pose(A, H, (1, 0), (col, np.maximum((ph > .06) * .97, sable) * (1 - st(.86, .99, r))), .3 + ph * .5, 16.)
# plaque d'egout en fonte
g = ((np.abs(((u + v) * 9) % 1 - .5) < .20) ^ (np.abs(((u - v) * 9) % 1 - .5) < .20)); h = .5 + .10 * G(g.astype(float), 1.2) * (r < .70) + .12 * (np.abs(r - .77) < .035) - .30 * (np.abs(r - .835) < .014); h = G(h, .8)
us = br(6); col = np.dstack([(.055 + .05 * us + .05 * g * (r < .7)) * m for m in (1.08, 1., .94)]); ro = (br(5) > .62) & (r < .82); col[ro] = col[ro] * np.array([1.5, 1.02, .75]); joint = (r > .85); col[joint] = (.10 + .05 * us[joint])[..., None]
pose(A, H, (0, 1), (col, 1 - st(.90, .97, r + (f - .5) * .06)), h, 30.)
# rustine : enrobe plus noir, bourrelet de bitume au pourtour
d = np.maximum(np.abs(u), np.abs(v)) + (frac() - .5) * .10; h = .5 + .10 * st(.90, .80, d) + .07 * np.exp(-((d - .84) / .03) ** 2) + (br(1.1) - .5) * .10; grain = br(.9); col = np.dstack([(.040 + .045 * grain) * m for m in (1., 1., 1.04)]); bi = np.exp(-((d - .84) / .035) ** 2); col = col * (1 - .6 * bi[..., None])
pose(A, H, (1, 1), (col, (1 - st(.86, .92, d)) * .93), h, 12.)
def enr(z, n): Image.fromarray((np.clip(z, 0, 1) * 255 + .5).astype(np.uint8)).save(O + n)
A[..., :3] = np.power(np.clip(A[..., :3], 0, 1), 1 / 2.2); enr(A, 'chaussee.png'); enr(H, 'chaussee_n.png'); print('ok', A.shape)
