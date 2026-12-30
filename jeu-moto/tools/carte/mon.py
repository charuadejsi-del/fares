# Monuments : Grande Poste et Djamaa El Djazair, regroupes par matiere ; palmiers releves pour etre replantes avec les notres
import sys,json,struct; sys.path.insert(0,'/home/claude/work'); sys.path.insert(0,'/home/claude/work/carte')
from glbx import *; from base import lat,OX,OZ
O='/home/claude/pc/carte/'; DY=1.85
def glb(path,surfs):
    B=b'';bv=[];ac=[];pr=[];ma=[]
    def add(a,typ,ct,tg,mm=False):
        nonlocal B
        B+=b'\0'*(-len(B)%4); bv.append(dict(buffer=0,byteOffset=len(B),byteLength=a.nbytes,target=tg)); B+=a.tobytes(); d=dict(bufferView=len(bv)-1,componentType=ct,count=len(a) if typ!='SCALAR' else a.size,type=typ)
        if mm: d['min']=a.min(0).tolist(); d['max']=a.max(0).tolist()
        ac.append(d); return len(ac)-1
    for n,V,N,U,I in surfs:
        ma.append(dict(name=n)); at=dict(POSITION=add(V.astype('<f4'),'VEC3',5126,34962,True),NORMAL=add(N.astype('<f4'),'VEC3',5126,34962)); 
        if U is not None: at['TEXCOORD_0']=add(U.astype('<f4'),'VEC2',5126,34962)
        pr.append(dict(attributes=at,indices=add(I.astype('<u4').reshape(-1),'SCALAR',5125,34963),material=len(ma)-1))
    J=dict(asset=dict(version='2.0'),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(mesh=0,name='mon')],meshes=[dict(primitives=pr)],materials=ma,accessors=ac,bufferViews=bv,buffers=[dict(byteLength=len(B))])
    j=json.dumps(J).encode(); j+=b' '*(-len(j)%4); B+=b'\0'*(-len(B)%4); open(path,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(j)+len(B))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(B),b'BIN\0')+B)
def comps(V):      # groupes de sommets proches en plan : pieds des palmiers
    P=V[:,[0,2]]; k={}
    for p in P: k.setdefault((round(p[0]/2.6),round(p[1]/2.6)),[]).append(p)
    c=[np.mean(v,0) for v in k.values()]; o=[]
    for p in c:
        for q in o:
            if np.hypot(*(p-q[0]))<3.2: q[1]+=1; break
        else: o.append([p,1])
    return [q[0] for q in o]
SKIP=('Frondaisons','Stipe','Terre et herbes','Myrte')
def group(names,xf,clip=None):
    G={}; pal=[]
    for nm in names:
        for n,mt,v,no,uv,ix in prims(nm):
            V=v.astype('f8'); 
            if mt=='Stipe': pal+=comps(V[V[:,1]<V[:,1].min()+1.2])
            if mt in SKIP: continue
            if clip is not None: c=V[ix].mean(1); ix=ix[clip(c)]
            if not len(ix): continue
            u,inv=np.unique(ix,return_inverse=True); P,NN=xf(V[u],no[u].astype('f8')); G.setdefault(mt,[]).append((P,NN,uv[u] if uv is not None else np.zeros((len(u),2)),inv.reshape(-1,3)))
    S=[]
    for mt,l in G.items():
        o=0;I=[]
        for P,_,_,ix in l: I.append(ix+o); o+=len(P)
        S.append((mt,np.vstack([a[0] for a in l]),np.vstack([a[1] for a in l]),np.vstack([a[2] for a in l]),np.vstack(I)))
    return S,pal
mq=[m['name'] for m in doc['meshes'] if m['name'].startswith(('0','Joints','Parements','Claustras','Colonnes','Minaret','Coupole','Lanternons','Jardins','Passerelles'))]
S,p1=group(mq,lambda V,N:(V+[0,DY,0],N),lambda c:c[:,2]>-229); glb(O+'mosquee.glb',S); print('mosquee',sum(len(s[4]) for s in S))
pm=[]
for n,mt,v,no,uv,ix in prims('Phoenix*'):
    if mt=='Stipe': pm+=comps(v[v[:,1]<v[:,1].min()+1.2])
pm=[(float(p[0]+OX),float(p[1]+OZ)) for p in pm if abs(p[1])<112 and abs(p[0])<240]
def xp(V,N):
    s=V[:,0]+9104; from base import axpos; q=axpos(s); v=V[:,2]+140.15; P=np.stack([q[:,0]-q[:,3]*v,V[:,1]+DY,q[:,1]+q[:,2]*v],1); M=np.stack([N[:,0]*q[:,2]-N[:,2]*q[:,3],N[:,1],N[:,0]*q[:,3]+N[:,2]*q[:,2]],1); c=PC; return P-c,M
from base import axpos
c0=lat(24,60)[0]; PC=np.array([c0[0],0,c0[1]])
S,p2=group(['Palais postal'],xp,lambda c:~((((c[:,0]+9104<-18.5)|(c[:,0]+9104>66.5))&(c[:,2]+140.15>46.5))|(c[:,2]+140.15>82))); glb(O+'poste.glb',S); print('poste',sum(len(s[4]) for s in S),PC)
pp=[tuple(float(a) for a in lat(p[0]+9104,p[1]+140.15)[0]) for p in p2]
json.dump(dict(mosquee=pm,poste=pp,pc=PC.tolist()),open('/home/claude/work/carte/mon.json','w')); print(len(pm),len(pp),pm[:3],pp[:6])
q=axpos(24)[0]; print('axe',q)
