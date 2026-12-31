# Constantine : repere commun. Sources = archive « constantine-sources » (donnees Overture / OpenStreetMap, relief, emprises).
# Monde du jeu : x = est (m), z = -nord (m), y = altitude - 360. Origine 36.365 N, 6.612 E. Meme repere que le modele constantine.glb.
import json, os, numpy as np
from pyproj import CRS, Transformer
SRC = os.environ.get('CST_SRC', '/home/claude/cst/zip/data/'); W = os.environ.get('CST_W', '/home/claude/cst/w/'); OUT = os.environ.get('CST_OUT', '/home/claude/pc/carte/cst/')
_fw = Transformer.from_crs('EPSG:4326', CRS.from_proj4('+proj=tmerc +lat_0=36.365 +lon_0=6.612 +k=1 +x_0=0 +y_0=0 +datum=WGS84 +units=m'), always_xy=True)
X0, X1, Z0, Z1 = -1280.0, 1280.0, -1600.0, 2400.0      # emprise du jeu : 16 x 25 tuiles de 160 m
T = 160.0; G = 4.0; BASE = 360.0
NX = int((X1 - X0) / G) + 1; NZ = int((Z1 - Z0) / G) + 1
def xz(lon, lat):
    x, n = _fw.transform(lon, lat); return np.c_[np.asarray(x), -np.asarray(n)]
def load(t):
    out = []
    for l in open(SRC + t + '.jsonl', encoding='utf-8'):
        l = l.strip('\x1e\n ')
        if l: out.append(json.loads(l))
    return out
def name(p): return (p.get('names') or {}).get('primary')
# relief des sources : grille de 4 m, ligne 0 = nord (z = -1600), colonne 0 = x = -1250
_h = None
def relief():
    global _h
    if _h is None: _h = np.load(SRC + 'terrain.npy').astype('f8') - BASE
    return _h
def alt(x, z):      # altitude du terrain naturel (bilineaire) ; hors emprise : bord
    h = relief(); j = np.clip((np.asarray(x, float) + 1250.0) / 4.0, 0, h.shape[1] - 1.001); i = np.clip((np.asarray(z, float) + 1600.0) / 4.0, 0, h.shape[0] - 1.001)
    a = i.astype(int); b = j.astype(int); u = i - a; v = j - b
    return h[a, b] * (1 - u) * (1 - v) + h[a + 1, b] * u * (1 - v) + h[a, b + 1] * (1 - u) * v + h[a + 1, b + 1] * u * v
