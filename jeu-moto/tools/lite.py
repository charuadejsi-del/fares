#!/usr/bin/env python3
"""Copie allegee du projet pour le site et le telephone : tools/lite.py <destination>
Retire les fichiers reserves a la version PC et reduit les textures.
Les modeles complets (*_0.glb) restent dans la copie : les exports « Web » et « Android » (telephone) les excluent, « WebPC » (site sur ordinateur) les garde."""
import os, shutil, sys, fnmatch
from PIL import Image
SRC = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); DST = sys.argv[1]
DROP = ['.godot', 'build', 'test', 'tools', 'carte/cst', 'carte/plan.png*', '*.md', 'models/trees/*_0.res',  'assets/fac_*_h.png*', 'models/*.json'] + ['models/peds/d_%s_*' % k for k in ('m02', 'm20', 'm13', 'b07', 'm10', 'f14', 'bf1')] + ['models/peds/%s.res*' % k for k in ('m02', 'm20', 'm13', 'b07', 'm10', 'f14', 'bf1')]
LIMIT = [('assets/cover.jpg', 960), ('assets/wall*.png', 1024), ('assets/ferron.png', 512), ('assets/drape.png', 512), ('assets/decals.png', 512), ('assets/fac_*.png', 512), ('assets/ground*.png', 512), ('assets/stone*.png', 512), ('carte/imm.png', 3072), ('carte/imm_n.png', 3072), ('carte/imm_h.png', 1536), ('carte/sol.png', 1220), ('carte/plan_nuit.png', 1832), ('carte/enseignes.png', 1024), ('models/station/*', 384), *[('models/peds/%s_color.png' % k, 512) for k in ('m02', 'm20', 'm13', 'b07', 'm10', 'f14', 'bf1')], ('models/peds/*_color.png', 1024), ('models/peds/*_normal.png', 256), ('models/rider/*body*', 1024), ('models/rider/*head*', 256), ('models/tex/*', 512), ('models/trees/*', 512)]
KEEP = {'s1000_livree.png': 1024, 'ch_tn.png': 512, 'plate.png': 512, 'logan_t0.png': 512}
def reduit(im, m, a_part):      # a_part : dans les textures des vehicules, l'alpha dit ou va la peinture ; reduit avec les couleurs, il les effacait (voitures et plaques noires)
    s = m / max(im.size); t = (max(4, round(im.width * s / 4) * 4), max(4, round(im.height * s / 4) * 4))
    if a_part and im.mode == 'RGBA': r = im.convert('RGB').resize(t, Image.LANCZOS); r.putalpha(im.getchannel('A').resize(t, Image.LANCZOS)); return r
    return im.resize(t, Image.LANCZOS)
shutil.rmtree(DST, ignore_errors=True); n = 0
for d, ds, fs in os.walk(SRC):
    r = os.path.relpath(d, SRC); r = '' if r == '.' else r + '/'
    ds[:] = [x for x in ds if not any(fnmatch.fnmatch(r + x, p) for p in DROP)]
    for f in fs:
        p = r + f
        if any(fnmatch.fnmatch(p, q) for q in DROP): continue
        os.makedirs(os.path.join(DST, r), exist_ok=True); o = os.path.join(DST, p); shutil.copy2(os.path.join(d, f), o)
        if f.endswith(('.png', '.jpg')):
            for q, m in LIMIT:
                if fnmatch.fnmatch(p, q):
                    m = KEEP.get(f, m); im = Image.open(o)
                    if max(im.size) > m: reduit(im, m, p.startswith('models/tex/')).save(o); n += 1
                    break
for f in ('imm.png', 'imm_n.png', 'plan_nuit.png', 'sol.png'):      # compression standard : comprise par tous les navigateurs et telephones
    o = os.path.join(DST, 'carte', f + '.import'); t = open(o).read().replace('compress/high_quality=true', 'compress/high_quality=false'); open(o, 'w').write(t.replace('compress/mode=2', 'compress/mode=0') if f == 'sol.png' else t)
o = os.path.join(DST, 'assets/cover.jpg.import'); t = open(o).read()      # image du menu : petite et nette, sans compression de carte graphique
open(o, 'w').write(t.replace('compress/mode=2', 'compress/mode=1').replace('mipmaps/generate=true', 'mipmaps/generate=false'))
open(os.path.join(DST, 'project.godot'), 'a').write('\n[compression]\n\nformats/zstd/compression_level=19\n')
print('copie allegee :', DST, n, 'textures reduites')
