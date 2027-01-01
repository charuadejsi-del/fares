# Porte du conducteur (python3 tools/pc/porte.py, apres heros.py puis retro.py) : separe la porte avant gauche de models/h_<voiture>.glb et l'ecrit dans models/hp_<voiture>.glb.
# Les portes sont deja des pieces a part dans les modeles : on prend les morceaux entiers ; vitres, baguettes et garnitures qui courent sur deux portes sont coupees net.
# Ecrit aussi carte/heros.json, cle « porte » : charniere [x, y, z] et longueur. Lu par src/auto.gd.
import json,struct,sys,os,numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
exec(open(os.path.dirname(os.path.abspath(__file__))+'/retro.py').read().split("JF=")[0])
M='/home/claude/pc/models/'; JF='/home/claude/pc/carte/heros.json'; J=json.load(open(JF))
Z={'golf2':(-.775,.460),'symbol':(-.938,.112),'clio5':(-.790,.275),'p208':(-.797,.270),'golfr':(-.808,.275),'rs5':(-.912,.170)}      # joints avant et arriere, mesures sur la tole
# tole d'un seul tenant : on suit le joint de la porte, hauteur par hauteur (y, avant, arriere) ; bas : (y a z0, y a z1)
TOLE={'golfr':([(.28,-.794,.258),(.38,-.796,.262),(.55,-.812,.272),(.75,-.814,.280),(.85,-.798,.292),(1.06,-.775,.330)],(.284,.303)),'rs5':([(.26,-.895,.155),(.38,-.902,.158),(.55,-.914,.162),(.75,-.916,.174),(.85,-.898,.190),(1.06,-.860,.232)],(.265,.285))}
def tole(P,k):      # triangles -> (porte, reste)
    B,(b0,b1)=TOLE[k]; por=[]; r=[]; z0,z1=Z[k]; p=(b1-b0)/(z1-z0); n=np.array([0,1.,-p]); P,x=coupe(P,n/np.linalg.norm(n),(b0-p*z0)/np.linalg.norm(n)); r+=x; P,x=coupe(P,np.array([0,-1.,0]),-B[-1][0]); r+=x
    for i in range(len(B)-1):
        (ya,fa,ra),(yb,fb,rb)=B[i],B[i+1]; Q=P
        if i<len(B)-2: Q,P=coupe(P,np.array([0,-1.,0]),-yb)
        for s,za,zb in ((1.,fa,fb),(-1.,ra,rb)): m=(zb-za)/(yb-ya); n=np.array([0,-m*s,s]); d=s*(za-m*ya); l=np.linalg.norm(n); Q,x=coupe(Q,n/l,d/l); r+=x
        por+=Q
    return por,r
def coupe(P,n,d):      # P : liste de polygones (k, 3+attributs) ; garde n.x >= d, rend aussi le reste
    a,b=[],[]
    for q in P:
        s=q[:,:3]@n-d
        if (s>=-1e-6).all(): a.append(q); continue
        if (s<=1e-6).all(): b.append(q); continue
        ia,ib=[],[]
        for i in range(len(q)):
            k=(i+1)%len(q)
            if s[i]>=0: ia.append(q[i])
            if s[i]<=0: ib.append(q[i])
            if s[i]*s[k]<0: t=s[i]/(s[i]-s[k]); x=q[i]+(q[k]-q[i])*t; ia.append(x); ib.append(x)
        if len(ia)>2: a.append(np.array(ia))
        if len(ib)>2: b.append(np.array(ib))
    return a,b
def tri(P): return np.array([[q[0],q[i],q[i+1]] for q in P for i in range(1,len(q)-1)]) if P else np.zeros((0,3,0))
def ecrit(f,S):      # S : [(nom, sommets (n,13))] triangles a plat : pos, normale, uv, uv2, couleur
    B=b''; bv=[];ac=[];pr=[];mt=[]
    def add(a,ct,ty,tg,norm=False,mm=False):
        nonlocal B
        while len(B)%4: B+=b'\0'
        o=len(B); r=a.tobytes(); B+=r; bv.append(dict(buffer=0,byteOffset=o,byteLength=len(r),target=tg)); d=dict(bufferView=len(bv)-1,componentType=ct,count=len(a),type=ty)
        if norm: d['normalized']=True
        if mm: d['min']=a.min(0).tolist(); d['max']=a.max(0).tolist()
        ac.append(d); return len(ac)-1
    noms=[]; [noms.append(n) for n,_ in S if n not in noms]; S=[(n,np.concatenate([v for m_,v in S if m_==n and len(v)]) if any(m_==n and len(v) for m_,v in S) else np.zeros((0,14))) for n in noms]
    for nm,V in S:
        if not len(V): continue
        u,ix=np.unique(np.round(V,5),axis=0,return_inverse=True); ix=ix.reshape(-1)
        n=u[:,3:6]/np.maximum(1e-9,np.linalg.norm(u[:,3:6],axis=1,keepdims=True)); A=dict(POSITION=add(u[:,:3].astype(np.float32),5126,'VEC3',34962,mm=True),NORMAL=add(n.astype(np.float32),5126,'VEC3',34962),TEXCOORD_0=add(u[:,6:8].astype(np.float32),5126,'VEC2',34962),TEXCOORD_1=add(u[:,8:10].astype(np.float32),5126,'VEC2',34962),COLOR_0=add(np.clip(np.round(u[:,10:14]),0,255).astype(np.uint8),5121,'VEC4',34962,norm=True))
        pr.append(dict(attributes=A,indices=add(ix.astype(np.uint32).reshape(-1,1),5125,'SCALAR',34963),material=len(mt),mode=4)); mt.append(dict(name=nm,pbrMetallicRoughness=dict(baseColorFactor=[1,1,1,1])))
    while len(B)%4: B+=b'\0'
    js=dict(asset=dict(version='2.0'),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(mesh=0,name='v')],meshes=[dict(name='v',primitives=pr)],materials=mt,accessors=ac,bufferViews=bv,buffers=[dict(byteLength=len(B))]); t=json.dumps(js,separators=(',',':')).encode(); t+=b' '*(-len(t)%4)
    open(f,'wb').write(struct.pack('<III',0x46546C67,2,12+8+len(t)+8+len(B))+struct.pack('<II',len(t),0x4E4F534A)+t+struct.pack('<II',len(B),0x004E4942)+B)
for k,(z0,z1) in Z.items():
    if len(sys.argv)>1 and k not in sys.argv[1:]: continue
    src=os.environ.get('ORIG',M)+f'/h_{k}.glb'; j,acc=load(src); C=[];D=[]; zc=z1+.045
    for m in j['meshes']:
        for q in m['primitives']:
            A=q['attributes']; nm=j['materials'][q['material']]['name']; V=np.hstack([acc(A[a]).astype(float) for a in ('POSITION','NORMAL','TEXCOORD_0','TEXCOORD_1','COLOR_0')]); I=acc(q['indices']).reshape(-1,3).astype(int)
            u,inv=np.unique(np.round(V[:,:3],4),axis=0,return_inverse=True); inv=inv.reshape(-1); W=inv[I]; g=coo_matrix((np.ones(len(W)*2),(np.r_[W[:,0],W[:,1]],np.r_[W[:,1],W[:,2]])),(len(u),len(u))); nc,lab=connected_components(g,False); tl=lab[W[:,0]]; T=V[I]
            lo=np.full((nc,3),9.);hi=np.full((nc,3),-9.)
            for a in range(3): np.minimum.at(lo,tl,T[:,a,:3]); np.maximum.at(hi,tl,T[:,a,:3])
            retro=(hi[:,0]<-.66)&(lo[:,1]>.74)&(lo[:,2]>z0-.20)&(hi[:,2]<z1)
            ent=retro|((hi[:,0]<-.45)&(lo[:,0]<-.66)&(hi[:,1]>np.where(lo[:,0]>-.765,.74,.46))&(lo[:,2]>z0-.07)&((lo[:,0]<-.765)|(hi[:,0]<-.52))&(lo[:,1]>.17)&(lo[:,2]>z0-.07)&(hi[:,2]<z1+.14)); cot=(~ent)&(hi[:,0]<-.45)&(hi[:,1]>.50)&(lo[:,1]>.17)&(hi[:,2]>z0+.1)&(lo[:,2]<z1-.05)&(lo[:,2]>z0-.45)
            if nm=='pt': cot&=False      # toles de la caisse et de la porte arriere : jamais coupees
            inte=(~ent)&(~cot)&(hi[:,0]>=-.45) if nm not in ('pt','gl') and k=='symbol' else np.zeros(nc,bool)      # seule la Symbol a sa garniture soudee a l'habitacle
            e=ent[tl]; D.append((nm,T[e])); reste=[T[~(e|cot[tl]|inte[tl])]]; por=[]; ga=e&(T[:,:,0].max(1)>-.725)&(T[:,:,1].min(1)<.54) if nm not in ('gl','pt') else e&False
            if ga.any(): a,b=coupe([t for t in T[ga]],np.array([0,1.,0]),.54); por.append(tri(a)); reste.append(tri(b))      # bas de garniture : des lambeaux, il reste avec la caisse
            P=[t for t in T[cot[tl]]]
            if P: a,b=coupe(P,np.array([0,0,-1.]),-zc); a,b2=coupe(a,np.array([0,0,1.]),z0-.05); por.append(tri(a)); reste.append(tri(b+b2))
            c=T[:,:,:3]
            if nm=='pt' and k in TOLE:
                w=(~e)&(c[:,:,0].max(1)<-.55)&(c[:,:,2].max(1)>z0-.06)&(c[:,:,2].min(1)<z1+.10)&(c[:,:,1].min(1)<1.06)&(c[:,:,1].max(1)>.25)&(c[:,:,0].max(1)<-.62); a,b=tole([t for t in T[w]],k); por.append(tri(a)); reste=reste[1:]+[T[~(e|w|cot[tl]|inte[tl])],tri(b)]
            s=inte[tl]; pres=s&(c[:,:,0].min(1)<-.62)&(c[:,:,2].max(1)>z0+.03)&(c[:,:,2].min(1)<zc)&(c[:,:,1].max(1)>.34)&(c[:,:,1].min(1)<1.02)&(np.abs(T[:,:,3].mean(1))>.6); reste.append(T[s&~pres]); P=[t for t in T[pres]]      # garniture interieure prise dans l'habitacle
            if P:
                r=[]
                for n,d in (((-1.,0,0),.62),((0,0,1.),z0+.03),((0,0,-1.),-zc),((0,1.,0),.34),((0,-1.,0),-1.02)): P,b=coupe(P,np.array(n),d); r+=b
                por.append(tri(P)); reste.append(tri(r))
            D[-1]=(nm,np.concatenate([x.reshape(-1,14) for x in [T[e&~ga]]+por if x.size])) if (e.any() or any(x.size for x in por)) else (nm,np.zeros((0,14))); C.append((nm,np.concatenate([x.reshape(-1,14) for x in reste if x.size]) if any(x.size for x in reste) else np.zeros((0,14))))
    for i,(nm,Vd) in enumerate(D):      # lambeaux de garniture en bas : ils restent dans la caisse
        if nm in ('pt','gl') or not len(Vd): continue
        T=Vd.reshape(-1,3,14); ga=(T[:,:,0].max(1)>-.725)&(T[:,:,1].min(1)<.56)
        if ga.any(): a,b=coupe([t for t in T[ga]],np.array([0,1.,0]),.56); D[i]=(nm,np.concatenate([x.reshape(-1,14) for x in (T[~ga],tri(a)) if x.size])); C.append((nm,tri(b).reshape(-1,14)))
    # doublure : la porte ouverte est pleine (panneau derriere la garniture, tranche tout autour) ; fermee, elle ne se voit pas
    V=np.concatenate([d[1] for d in D if len(d[1])]); S_=V[V[:,0]<-.70]; B=TOLE[k][0] if k in TOLE else [(.26,z0,z1),(.55,z0,z1),(.85,z0+.01,z1+.02),(1.06,z0+.03,z1+.05)]
    ys=np.array([.325,.45,.58,.70,.82,.90]); by=[q[0] for q in B]; zf=np.interp(ys,by,[q[1] for q in B])+.022; zr=np.interp(ys,by,[q[2] for q in B])-.022
    def peau(y,z): q=S_[(np.abs(S_[:,1]-y)<.07)&(np.abs(S_[:,2]-z)<.09)&(S_[:,1]<.97)]; return (float(np.quantile(q[:,0],.15)) if len(q) else -.80)+.022
    xi=-.735; G=[]
    def quad(a,b,c,d,n): G.extend([list(p)+list(n)+[.72,0.,0.,3.,31,31,33,205] for p in (a,b,c,a,c,d)])
    for i in range(len(ys)-1):
        y,Y=ys[i],ys[i+1]; quad((xi,y,zf[i]),(xi,y,zr[i]),(xi,Y,zr[i+1]),(xi,Y,zf[i+1]),(1,0,0))
        for zz,n in ((zf,(0,0,-1)),(zr,(0,0,1))): quad((xi,y,zz[i]),(peau(y,zz[i]),y,zz[i]),(peau(Y,zz[i+1]),Y,zz[i+1]),(xi,Y,zz[i+1]),n); quad((xi,y,zz[i]),(xi,Y,zz[i+1]),(peau(Y,zz[i+1]),Y,zz[i+1]),(peau(y,zz[i]),y,zz[i]),n)
    zs=np.linspace(0,1,6)
    for i in range(5):
        for l,ny in ((0,-1),(-1,1)): a=zf[l]+(zr[l]-zf[l])*zs[i]; b=zf[l]+(zr[l]-zf[l])*zs[i+1]; y=ys[l]; quad((xi,y,a),(peau(y,a),y,a),(peau(y,b),y,b),(xi,y,b),(0,ny,0)); quad((xi,y,a),(xi,y,b),(peau(y,b),y,b),(peau(y,a),y,a),(0,ny,0))
    quadb=[q for q in G]; G2=np.array(G,float); D.append(('op',np.concatenate([G2,G2.reshape(-1,3,14)[:,::-1].reshape(-1,14)])))      # deux faces
    V=np.concatenate([d[1] for d in D if len(d[1])]); w=V[(V[:,1]>.4)&(V[:,1]<.8)]; ch=[round(float(w[:,0].min())+.05,3),0.,round(z0+.03,3)]; ecrit(M+f'h_{k}.glb',C); ecrit(M+f'hp_{k}.glb',D); J[k]['porte']=dict(ch=ch,L=round(z1-z0,3))
    print(k,'porte',len(V)//3,'triangles, boite',V[:,:3].min(0).round(2).tolist(),V[:,:3].max(0).round(2).tolist(),'charniere',ch,'caisse',sum(len(c[1]) for c in C)//3,[(d[0],len(d[1])//3) for d in D if len(d[1])])
json.dump(J,open(JF,'w'),separators=(',',':'))
