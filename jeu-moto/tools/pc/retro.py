# Glaces des retroviseurs (python3 tools/pc/retro.py, apres heros.py) : prend dans models/h_<voiture>.glb les triangles argentes tournes vers l'arriere
# et les ecrit dans carte/heros.json, cle « retro » : {G, D, C} = gauche, droite, interieur ; liste plate de sommets. Lu par src/miroirs.gd.
import struct,json,numpy as np
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def load(f):
    d=open(f,'rb').read(); n=struct.unpack('<I',d[12:16])[0]; j=json.loads(d[20:20+n]); b=d[20+n+8:]
    def acc(i):
        a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); t=CT[a['componentType']]; c=NC[a['type']]; st=v.get('byteStride',0); sz=c*np.dtype(t).itemsize
        if st and st!=sz: return np.stack([np.frombuffer(b,t,c,o+k*st) for k in range(a['count'])])
        return np.frombuffer(b,t,a['count']*c,o).reshape(-1,c)
    return j,acc
JF='/home/claude/pc/carte/heros.json'; J=json.load(open(JF))
Z={'G':(-1.2,-.68,.85,1.20,-.95,-.35),'D':(.68,1.2,.85,1.20,-.95,-.35),'C':(-.16,.16,1.10,1.35,-.65,-.20)}
for k in ['golf2','symbol','clio5','p208','golfr','rs5']:
    j,acc=load(f'/home/claude/pc/models/h_{k}.glb'); R={}
    for m in j['meshes']:
        for q in m['primitives']:
            if j['materials'][q['material']]['name']!='op': continue
            A=q['attributes']; V=acc(A['POSITION']); N=acc(A['NORMAL']); C=acc(A['COLOR_0']).astype(float); U=acc(A['TEXCOORD_0']); I=acc(q['indices']).reshape(-1,3)
            T=V[I].astype(float); nn=N[I].mean(1); c=T.mean(1); ar=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)/2
            arg=(U[I][:,:,1].min(1)>.80)&(U[I][:,:,0].max(1)<.10)&(C[I][:,:,0].min(1)>205)
            for z,(xa,xb,ya,yb,za,zb) in Z.items():
                s=arg&(c[:,0]>xa)&(c[:,0]<xb)&(c[:,1]>ya)&(c[:,1]<yb)&(c[:,2]>za)&(c[:,2]<zb)&(nn[:,2]>.55)
                if not s.any(): continue
                i=np.where(s)[0]
                # seul le grand morceau : plan moyen pondere, on jette ce qui s'en ecarte
                for _ in range(3): w=ar[i]; o=(c[i]*w[:,None]).sum(0)/w.sum(); n=(nn[i]*w[:,None]).sum(0); n/=np.linalg.norm(n); dd=np.abs((c[i]-o)@n); i=i[(dd<max(.012,np.median(dd)*3))&(nn[i]@n>.80)]
                P=T[i]; fl=(np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0])@n)>0; P[fl]=P[fl][:,[0,2,1]]      # Godot : sens horaire vu de face
                R[z]=[round(float(x),4) for x in P.reshape(-1)]; lo=P.reshape(-1,3).min(0); hi=P.reshape(-1,3).max(0); print(k,z,len(i),'aire',round(float(ar[i].sum()),4),'taille',(hi-lo).round(3).tolist(),'centre',((hi+lo)/2).round(3).tolist(),'n',n.round(2).tolist())
    J[k]['retro']=R
json.dump(J,open(JF,'w'),separators=(',',':'))
