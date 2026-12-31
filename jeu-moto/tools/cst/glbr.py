# Lecture d'un fichier glTF binaire : triangles par noeud (les noeuds de constantine.glb n'ont pas de transformation).
import json, struct, numpy as np
class Glb:
    def __init__(s, path):
        b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; s.j = json.loads(b[20:20 + n]); s.bin = memoryview(b)[20 + n + 8:]; s.raw = b; s.n = n
    def acc(s, i):
        a = s.j['accessors'][i]; v = s.j['bufferViews'][a['bufferView']]; dt = {5126: '<f4', 5123: '<u2', 5125: '<u4', 5121: 'u1'}[a['componentType']]; k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        off = v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride', 0)
        if st and st != np.dtype(dt).itemsize * k: return np.ndarray((a['count'], k), dt, s.bin, off, (st, np.dtype(dt).itemsize)).copy()
        return np.frombuffer(s.bin, dt, a['count'] * k, off).reshape(-1, k)
    def nodes(s, pred):
        return [n for n in s.j['nodes'] if 'mesh' in n and pred(n.get('name', ''))]
    def tris(s, node):      # [(materiau, P n x 3, I m x 3, UV ou None)]
        out = []
        for p in s.j['meshes'][node['mesh']]['primitives']:
            P = s.acc(p['attributes']['POSITION']).astype('f8'); I = s.acc(p['indices']).astype(int).reshape(-1, 3); uv = s.acc(p['attributes']['TEXCOORD_0']) if 'TEXCOORD_0' in p['attributes'] else None
            out.append((s.j['materials'][p['material']]['name'], P, I, uv))
        return out
