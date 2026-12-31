# voitures de police : la porte du conducteur devient des surfaces a part (« nom@p ») dans le modele le plus fin. Peut etre relance.
import sys,os,json; import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import struct
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','models','')
CT={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4',5120:'i1',5122:'<i2'}; NK={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
MAIN={'police':'t3','patrol':'t0','bri':'t0','gclass':'t30'}      # matiere de la grande peau de porte
def run(k):
    f=R+k+'_0.glb'; b=open(f,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; J=json.loads(b[20:20+n]); bn=bytearray(b[28+n:])
    def acc(i):
        a=J['accessors'][i]; v=J['bufferViews'][a['bufferView']]; c=NK[a['type']]; return np.frombuffer(bytes(bn),CT[a['componentType']],a['count']*c,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
    def add(a):
        while len(bn)%4: bn.append(0)
        J['bufferViews'].append(dict(buffer=0,byteOffset=len(bn),byteLength=a.nbytes,target=34963)); bn.extend(a.tobytes()); J['accessors'].append(dict(bufferView=len(J['bufferViews'])-1,componentType=5125,count=a.size,type='SCALAR')); return len(J['accessors'])-1
    pr=[p for m in J['meshes'] for p in m['primitives']]; nom=lambda p: J['materials'][p['material']]['name']
    if any(nom(p).endswith('@p') for p in pr): print(k,'deja fait'); return
    def comps(p):
        P=acc(p['attributes']['POSITION']); I=acc(p['indices']).reshape(-1,3).astype(int); _,w=np.unique(np.round(P/.0008).astype(int),axis=0,return_inverse=True); W=w.ravel()[I]; nv=W.max()+1; e=np.concatenate([W[:,[0,1]],W[:,[1,2]]]); l=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(nv,nv)),directed=False)[1][W[:,0]]; return P,I,l
    best=None
    for p in pr:
        if nom(p)!=MAIN[k]: continue
        P,I,l=comps(p)
        for c in np.unique(l):
            q=P[I[l==c]].reshape(-1,3); a,z=q.min(0),q.max(0)
            if z[0]<-.55 and z[1]-a[1]>1.0 and .7<z[2]-a[2]<1.4 and a[2]<-.6 and (best is None or (l==c).sum()>best[0]): best=((l==c).sum(),a,z)
    _,a0,z0=best; nt=0; new=[]
    for m in J['meshes']:
        for p in list(m['primitives']):
            P,I,l=comps(p); d=np.zeros(len(I),bool)
            for c in np.unique(l):
                q=P[I[l==c]].reshape(-1,3); a,z=q.min(0),q.max(0)
                if z[0]<-.60 and a[2]>a0[2]-.03 and z[2]<z0[2]+.03 and a[1]>a0[1]-.13 and z[1]<z0[1]+.04 and a[0]>a0[0]-.06: d|=l==c
            if not d.any(): continue
            nm=nom(p)+'@p'; mats=[x['name'] for x in J['materials']]
            if nm not in mats: J['materials'].append(dict(name=nm)); mats.append(nm)
            if d.all(): p['material']=mats.index(nm)
            else: m['primitives'].append(dict(p,indices=add(I[d].astype('<u4')),material=mats.index(nm))); p['indices']=add(I[~d].astype('<u4'))
            nt+=int(d.sum())
    while len(bn)%4: bn.append(0)
    J['buffers'][0]['byteLength']=len(bn); js=json.dumps(J).encode(); js+=b' '*(-len(js)%4); open(f,'wb').write(struct.pack('<III',0x46546C67,2,28+len(js)+len(bn))+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(bn),0x004E4942)+bytes(bn))
    print(k,'porte',nt,'triangles, de',a0.round(3),'a',z0.round(3))
for k in (sys.argv[1:] or MAIN): run(k)
