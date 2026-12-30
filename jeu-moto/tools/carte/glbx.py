import json,struct,numpy as np
D='/home/claude/alger/ex/'; g=open(D+'ville.glb','rb').read(); n=struct.unpack('<I',g[12:16])[0]; doc=json.loads(g[20:20+n]); off=28+n
DT={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1',5120:'i1',5122:'<i2'}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def acc(i):
    a=doc['accessors'][i]; b=doc['bufferViews'][a['bufferView']]; o=off+b.get('byteOffset',0)+a.get('byteOffset',0); c=NC[a['type']]; dt=np.dtype(DT[a['componentType']]); st=b.get('byteStride',0) or dt.itemsize*c
    if st==dt.itemsize*c: v=np.frombuffer(g,dt,a['count']*c,o).reshape(-1,c)
    else: v=np.stack([np.frombuffer(g[o+k*st:o+k*st+dt.itemsize*c],dt) for k in range(a['count'])])
    if a.get('normalized'): v=v/np.iinfo(dt).max
    return v
MAT=[m['name'] for m in doc['materials']]
def prims(name):
    for m in doc['meshes']:
        if m['name']==name or (name.endswith('*') and m['name'].startswith(name[:-1])):
            for p in m['primitives']:
                A=p['attributes']; yield m['name'],MAT[p['material']],acc(A['POSITION']).astype('f4'),acc(A['NORMAL']).astype('f4'),(acc(A['TEXCOORD_0']).astype('f4') if 'TEXCOORD_0' in A else None),acc(p['indices']).astype('i4').reshape(-1,3)
