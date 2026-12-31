# Constantine 4 : monuments, ponts et eau du modele constantine.glb, recopies dans un fichier leger (carte/cst/monuments.glb).
from base import *; from glbr import Glb
import struct
g = Glb(os.environ.get('CST_GLB', '/home/claude/cst/src/constantine.glb')); j = g.j; names = [n.get('name') for n in j['nodes']]
sel = [c for c in j['nodes'][names.index('monuments')]['children']] + [names.index('ponts_secondaires'), names.index('eau')]
COR = json.load(open(W + 'recalage.json'))
buf = bytearray(); views = []; accs = []; mats = {}; meshes = []; nodes = []
def add(arr, target=None):
    while len(buf) % 4: buf.append(0)
    v = dict(buffer=0, byteOffset=len(buf), byteLength=arr.nbytes)
    if target: v['target'] = target
    buf.extend(arr.tobytes()); views.append(v); return len(views) - 1
def accessor(arr, ctype, typ, target=None, mm=False, norm=False):
    a = dict(bufferView=add(arr, target), componentType=ctype, count=len(arr), type=typ)
    if mm: a['min'] = [float(v) for v in arr.min(0)]; a['max'] = [float(v) for v in arr.max(0)]
    if norm: a['normalized'] = True
    accs.append(a); return len(accs) - 1
nt = 0
for ni in sel:
    nd = j['nodes'][ni]
    if 'mesh' not in nd: continue
    prims = []
    for p in j['meshes'][nd['mesh']]['primitives']:
        P = g.acc(p['attributes']['POSITION']).astype('<f4').copy()
        for br, c in COR.items():      # ouvrage recale sur le relief (c2.py)
            if nd['name'].startswith(br): P[:, 1] += (c[4] + c[5] * ((P[:, 0] - c[0]) * c[2] + (P[:, 2] - c[1]) * c[3])).astype('<f4')
        P = P.astype('<f4'); Nn = g.acc(p['attributes']['NORMAL']).astype('<f4'); I = g.acc(p['indices']).astype('<u4').reshape(-1)
        at = dict(POSITION=accessor(P, 5126, 'VEC3', 34962, True), NORMAL=accessor(Nn, 5126, 'VEC3', 34962))
        if 'COLOR_0' in p['attributes']:
            a = j['accessors'][p['attributes']['COLOR_0']]; C = g.acc(p['attributes']['COLOR_0']) if a['componentType'] in (5126, 5123, 5121) else None
            if C is not None:
                C = C.astype('f4') / {5126: 1.0, 5123: 65535.0, 5121: 255.0}[a['componentType']]; C4 = np.ones((len(C), 4), 'u1') * 255; C4[:, :C.shape[1]] = np.clip(C * 255, 0, 255); at['COLOR_0'] = accessor(C4, 5121, 'VEC4', 34962, norm=True)
        m = p['material']
        if m not in mats: mats[m] = len(mats)
        prims.append(dict(attributes=at, indices=accessor(I, 5125, 'SCALAR', 34963), material=mats[m])); nt += len(I) // 3
    meshes.append(dict(primitives=prims, name=nd['name'])); nodes.append(dict(name=nd['name'], mesh=len(meshes) - 1))
ml = [None] * len(mats)
for m, k in mats.items(): ml[k] = j['materials'][m]
while len(buf) % 4: buf.append(0)
out = dict(asset=dict(version='2.0', generator='dzair-moto'), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=meshes, materials=ml, accessors=accs, bufferViews=views, buffers=[dict(byteLength=len(buf))])
js = json.dumps(out, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
open(OUT + 'monuments.glb', 'wb').write(struct.pack('<4sII', b'glTF', 2, 12 + 8 + len(js) + 8 + len(buf)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(buf), b'BIN\0') + bytes(buf))
print('monuments.glb', nt, 'triangles', round((len(buf) + len(js)) / 1e6, 1), 'Mo', len(nodes), 'objets')
