"""Dzair Moto : textures tirees de la 2e serie d'images ChatGPT (mur, sol, feuillages, magasins).
A lancer apres details.py : remplace leaves.png, stone*.png et ground*.png, cree pine.png, bougain.png et shops.png."""
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from textures import ld, sv, normal, SRC, OUT

def tone(im, target, sat=1.0, size=1024):
    a = np.asarray(im.resize((size, size), Image.LANCZOS)).astype(np.float32); g = a.mean(2, keepdims=True)
    a = g + (a - g) * sat; return a * (np.array(target) / a.mean((0, 1)))
# mur de soutenement en pierre et sol sec des collines
a = tone(ld('wall'), (164, 151, 132), .62); sv(a, 'stone.png'); sv(normal(Image.fromarray(a.clip(0, 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS), 3.0), 'stone_n.png')
a = tone(ld('soil'), (142, 124, 82), .9); sv(a, 'ground.png'); sv(normal(Image.fromarray(a.clip(0, 255).astype(np.uint8)).resize((512, 512), Image.LANCZOS), 2.2), 'ground_n.png')

def tuft(name, out, n, size, spread, gain, seed, thick=0.0, edge=.94, N=512):
    """assemble une touffe dense a partir d'une seule branche detouree"""
    rs = np.random.default_rng(seed); src = Image.open(SRC + name + '.png').convert('RGBA')
    bb = src.getbbox(); src = src.crop(bb); acc = np.zeros((N, N, 4), np.float32)
    for k in range(n):
        s = size * rs.uniform(.85, 1.15) * N / max(src.size); im = src.resize((max(8, int(src.width * s)), max(8, int(src.height * s))), Image.LANCZOS)
        if rs.random() < .5: im = im.transpose(Image.FLIP_LEFT_RIGHT)
        im = im.rotate(rs.uniform(0, 360), Image.BICUBIC, expand=True); p = np.asarray(im).astype(np.float32) / 255
        an = rs.uniform(0, 6.283); rr = np.sqrt(rs.random()) * spread * N / 2; cy = int(N / 2 + rr * np.sin(an) - p.shape[0] / 2); cx = int(N / 2 + rr * np.cos(an) - p.shape[1] / 2)
        y0, x0 = max(0, cy), max(0, cx); y1, x1 = min(N, cy + p.shape[0]), min(N, cx + p.shape[1]); q = p[y0 - cy:y1 - cy, x0 - cx:x1 - cx]
        sh = rs.uniform(.72, 1.0)                      # les branches du fond sont plus sombres
        al = q[..., 3:4]; acc[y0:y1, x0:x1, :3] = acc[y0:y1, x0:x1, :3] * (1 - al) + q[..., :3] * sh * al; acc[y0:y1, x0:x1, 3:4] = np.maximum(acc[y0:y1, x0:x1, 3:4], al)
    al = acc[..., 3]
    if thick > 0: al = np.clip(ndi.gaussian_filter(al, thick) * 1.9, 0, 1)
    yy, xx = np.mgrid[-1:1:N * 1j, -1:1:N * 1j]; nz = ndi.gaussian_filter(rs.random((N, N)), 9); nz = (nz - nz.min()) / (nz.max() - nz.min())
    al = al * (np.hypot(xx, yy) + (nz - .5) * .5 < edge)
    i = ndi.distance_transform_edt(acc[..., 3] < .5, return_distances=False, return_indices=True); col = acc[..., :3][i[0], i[1]]      # pas de frange claire
    sv(np.dstack([col * 255 * np.array(gain), al * 255]), out); print(out, 'couverture %.2f' % (al > .45).mean(), 'couleur', (col[al > .45].mean(0) * 255 * np.array(gain)).round(0))
tuft('ficus', 'leaves.png', 22, .62, .62, (.82, .86, .7), 3)
tuft('pine_branch', 'pine.png', 16, .66, .6, (.6, .8, 1.35), 5, thick=1.1)
tuft('bougain', 'bougain.png', 12, .42, .68, (.95, .9, .95), 8)
# devantures : l'image est gardee telle quelle, le jeu y decoupe enseigne, store et vitrine
ld('shops').save(OUT + 'shops.png')
