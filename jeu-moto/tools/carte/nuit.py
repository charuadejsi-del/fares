"""Carte sombre de l'interface : carte/plan_nuit.png a partir de carte/plan.png (a relancer si le plan change)."""
import numpy as np, os
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'carte')
P=[((22,54,77),(9,24,38)),((224,214,196),(27,34,43)),((221,211,192),(27,34,43)),((186,172,150),(38,46,55)),((188,174,152),(38,46,55)),((244,240,232),(62,73,86)),((239,234,225),(50,60,72)),((128,168,120),(24,58,49)),((138,176,132),(27,66,55)),((158,196,150),(34,80,66)),((250,216,150),(112,120,128)),((214,208,170),(70,76,72)),((255,190,84),(190,150,86))]
a = np.asarray(Image.open(os.path.join(D, 'plan.png')).convert('RGB')); src = np.array([p[0] for p in P], np.float32); dst = np.array([p[1] for p in P], np.float32)
u, inv = np.unique(a.reshape(-1, 3), axis=0, return_inverse=True); r = np.zeros((len(u), 3), np.float32)
for i in range(0, len(u), 20000):
    d = ((u[i:i + 20000].astype(np.float32)[:, None] - src[None]) ** 2).sum(-1); w = 1 / (d + 40.0) ** 2; r[i:i + 20000] = (w / w.sum(-1, keepdims=True)) @ dst
Image.fromarray(r.astype(np.uint8)[inv.reshape(-1)].reshape(a.shape)).save(os.path.join(D, 'plan_nuit.png'), optimize=True)
