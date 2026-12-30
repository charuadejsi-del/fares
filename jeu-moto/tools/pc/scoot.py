import sys; sys.path.insert(0,'/home/claude/work')
from veh import *
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
z=np.load(W+'scoot/raw.npz'); V=z['V'].astype(float); N=z['N'].astype(float); U=z['U'].astype(float)
# --- axes : roue arriere (plan de symetrie), roue avant (angle de braquage) ---
def ring(c,r0,r1,ylim):
    d=np.hypot(V[:,0]-c[0],V[:,2]-c[1]); return (d>r0)&(d<r1)&(np.abs(V[:,1]-ylim[0])<ylim[1])
rr=V[ring((7.36,4.87),2.2,3.05,(-.4,1.2))&((V[:,0]>7.6)|(V[:,2]<3.2))]; yc=np.median(rr[:,1]); print('plan y',yc,'n',len(rr), rr.min(0),rr.max(0))
fr=V[(V[:,0]<-7.6)&(V[:,2]<6.2)&(np.hypot(V[:,0]+9.76,V[:,2]-4.47)<3.1)&(np.hypot(V[:,0]+9.76,V[:,2]-4.47)>1.9)&((V[:,0]<-10.3)|(V[:,2]<3.3))]
ew,ev=np.linalg.eigh(np.cov((fr-fr.mean(0)).T)); ax=ev[:,0]; ax*=np.sign(ax[1]); print('essieu avant',ax,'val',ew,'centre',fr.mean(0),fr.min(0),fr.max(0))
np.save(W+'scoot/fr.npy',fr)
# --- repere du jeu : x droite, y haut, z arriere ; metres. Avant du modele = -X -> -Z du jeu ; droite du pilote = +Y source
SC=.0932; zr=.785; RW=(7.36,4.87)
pit=math.atan2(.28,17.1)
def G(p,vec=False):
    q=p.copy().astype(float)
    if not vec: q=q-[RW[0],yc,RW[1]]
    c,s=math.cos(pit),math.sin(pit); x=q[:,0]*c+q[:,2]*s; zz=-q[:,0]*s+q[:,2]*c       # releve l'arriere
    o=np.c_[q[:,1],zz,x]
    return o if vec else o*SC+[0,.279,zr]
P=G(V); Nn=G(N,True); T=P.reshape(-1,3,3); c=T.mean(1)
a=np.array([0,math.cos(math.radians(25.4)),math.sin(math.radians(25.4))]); FA=G(np.array([[-9.76,yc,4.47]]))[0]; print('axe avant',FA,'empattement',zr-FA[2])
A0=FA+np.array([0,0,.045])      # point de l'axe de direction
th=-math.asin(.53); 
def rot(p,ang,o=A0):
    k=a; d=p-o; return o+d*math.cos(ang)+np.cross(k,d)*math.sin(ang)+k*(d@k)[:,None]*(1-math.cos(ang))
# essai des deux sens : l'essieu redresse doit etre parallele a X
fa=G(ax[None],True)[0]; 
for s_ in (1,-1):
    r=rot((fa+A0)[None],s_*abs(th))[0]-A0
    if abs(r[0])>.985: th=s_*abs(th)
print('angle',math.degrees(th),(rot((fa+A0)[None],th)[0]-A0).round(3))
cd=rot(c,th)       # centres dans le repere redresse
fw=np.hypot(cd[:,1]-FA[1],cd[:,2]-FA[2])
kill=np.zeros(len(c),bool)
low=(c[:,2]<-.42)&(c[:,1]<.74)
front=(fw<.42)&(np.abs(cd[:,0])<.17)&(c[:,2]<-.44)&(c[:,1]<.70)
blueT=None
import scipy.ndimage as nd, scipy.sparse as sp
D=np.asarray(Image.open(W+'scoot/d4.png').convert('RGB')).astype(np.float32); H=D.shape[0]
# --- position 3D de chaque texel ---
pm=np.full((H,H,3),np.nan,np.float32); bw=np.zeros((H,H,2),np.float32); ti=np.full((H,H),-1,np.int32); uv=np.c_[U[:,0]*H-.5,(1-U[:,1])*H-.5].reshape(-1,3,2); Tf=T.astype(np.float32)
for t in range(len(uv)):
    q=uv[t]; x0,y0=np.maximum(np.floor(q.min(0)).astype(int)-1,0); x1,y1=np.minimum(np.ceil(q.max(0)).astype(int)+2,H)
    if x1<=x0 or y1<=y0: continue
    d=(q[1,0]-q[0,0])*(q[2,1]-q[0,1])-(q[2,0]-q[0,0])*(q[1,1]-q[0,1])
    if abs(d)<1e-6: continue
    X,Y=np.meshgrid(np.arange(x0,x1),np.arange(y0,y1)); w1=((X-q[0,0])*(q[2,1]-q[0,1])-(Y-q[0,1])*(q[2,0]-q[0,0]))/d; w2=((q[1,0]-q[0,0])*(Y-q[0,1])-(q[1,1]-q[0,1])*(X-q[0,0]))/d
    ins=(w1>-.03)&(w2>-.03)&(w1+w2<1.03)
    if ins.any(): bw[Y[ins],X[ins]]=np.c_[w1[ins],w2[ins]]; ti[Y[ins],X[ins]]=t; pm[Y[ins],X[ins]]=Tf[t,0]+w1[ins][:,None]*(Tf[t,1]-Tf[t,0])+w2[ins][:,None]*(Tf[t,2]-Tf[t,0])
np.save(W+'scoot/pm.npy',pm); ok=~np.isnan(pm[...,0]); print('texels couverts',ok.mean())
# --- zones de peinture : bleu majoritaire dans un voisinage de 3 cm (efface rayures, logos et inscriptions) ---
P3=pm[ok]; C3=D[ok]; r,g,b=C3.T; blue=None
mx=C3.max(1); sat=(b-r)/np.maximum(mx,1); blue=(sat>.38)&(b>62)&(b>g*1.08)
f,inv=weld(P,1e-4); w=inv.reshape(-1,3); nv=len(f); X=P[f]; e=np.r_[w[:,[0,1]],w[:,[1,2]],w[:,[2,0]]]; e=np.r_[e,e[:,::-1]]; A=sp.coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(nv,nv)).tocsr(); A.data[:]=1; dg=np.asarray(A.sum(1)).ravel()
num=np.zeros(nv); den=np.zeros(nv); tt=ti[ok]
for j in range(3): np.add.at(num,w[tt,j],blue); np.add.at(den,w[tt,j],1)
F=num/np.maximum(den,1); fnn=np.cross(X[w[:,1]]-X[w[:,0]],X[w[:,2]]-X[w[:,0]]); vn=np.zeros((nv,3))
for j in range(3): np.add.at(vn,w[:,j],fnn)
vn/=np.maximum(1e-12,np.linalg.norm(vn,axis=1,keepdims=True))
deny=((np.abs(X[:,0])<.215)&(X[:,1]>.77)&(X[:,2]>.03)&(vn[:,1]>.45))|((np.abs(X[:,0])<.13)&(X[:,2]<-.60)&(X[:,1]>.62))|((X[:,1]>1.02)&(np.abs(X[:,0])<.17))|((X[:,1]<.50)&(X[:,2]>-.55))|(X[:,1]>1.15)|((np.abs(X[:,0])<.15)&(X[:,2]>.8)&(vn[:,2]>.5))
import scipy.sparse as _s
Amax=lambda v: np.maximum(v,np.maximum.reduceat(v[A.indices],np.minimum(A.indptr[:-1],len(A.indices)-1)))
Amin=lambda v: -Amax(-v)
for q_ in range(3): F=(F+(A@F)/np.maximum(dg,1))/2
B=(F>.42).astype(float)
for q_ in range(5): B=Amax(B)
for q_ in range(5): B=Amin(B)
for q_ in range(5): B=Amin(B)
for q_ in range(5): B=Amax(B)
B[deny]=0
for q_ in range(6): B=(B+(A@B)/np.maximum(dg,1))/2
wb=bw[ok]; pv=B[w[tt,0]]*(1-wb[:,0]-wb[:,1])+B[w[tt,1]]*wb[:,0]+B[w[tt,2]]*wb[:,1]; paint=np.clip((pv-.44)/.12,0,1)
def vox(p,s): q=np.floor(p/s).astype(np.int64)+400; return (q[:,0]*1000+q[:,1])*1000+q[:,2]
# le bleu n'existe que sur les flancs, le garde-boue et l'avant
lum=C3@[.3,.59,.11]; ls=np.where(blue,lum,np.nan)
# ombrage lisse de la peinture : moyenne locale de la luminance du bleu
k=vox(P3,.035); u,inv=np.unique(k,return_inverse=True); num=np.bincount(inv,np.where(blue,lum,0)); den=np.bincount(inv,blue.astype(float)); sh=(num/np.maximum(den,1))[inv]; sh[den[inv]<8]=np.median(lum[blue])
med=np.median(lum[blue]); shade=np.clip(.55+.45*sh/med,.55,1.15)
out=np.zeros((H,H,4),np.float32); base=C3.copy()
# plastiques : neutralise la dominante brune et les taches claires
gl=base@[.3,.59,.11]; kf=np.where((base[:,2]-base[:,0])>6,.05,.35)[:,None]; base=gl[:,None]*(1-kf)+base*kf
seat=(P3[:,1]>.62)&(P3[:,2]>.0)&(paint<.5); base[seat]=base[seat]*.72
stain=(gl>118)&(paint<.5)&(P3[:,1]>.55)&(np.abs(P3[:,0])<.21)&(P3[:,2]>-.15)&(P3[:,2]<.75); base[stain]*=.6
hl=(paint<.5)&(P3[:,1]>.50)&(P3[:,2]>-.55); g2=base[hl]@np.array([.3,.59,.11]); base[hl]*=(np.where(g2>70,70+(g2-70)*.28,g2)/np.maximum(g2,1))[:,None]      # reflets du soleil figes dans le scan
q=np.zeros((len(P3),4),np.float32); q[:,:3]=base*(1-paint[:,None])+(shade*204)[:,None]*paint[:,None]; q[:,3]=paint*255
out[ok]=q
# remplit les bords des ilots
i=nd.distance_transform_edt(~ok,return_distances=False,return_indices=True) if False else None
cur=nd.binary_erosion(ok,iterations=3); out[~cur]=0      # les bords du scan ont bave sur le fond blanc
for it in range(12):
    n=np.zeros((H,H),np.float32); s_=np.zeros_like(out)
    for dy,dx in((0,1),(0,-1),(1,0),(-1,0)): m=np.roll(cur,(dy,dx),(0,1)); n+=m; s_+=np.roll(out*cur[...,None],(dy,dx),(0,1))
    new=(~cur)&(n>0); out[new]=s_[new]/n[new][:,None]; cur|=new
ii=nd.distance_transform_edt(~cur,return_distances=False,return_indices=True); out=out[ii[0],ii[1]]; cur[:]=True
TX='/home/claude/pc/models/tex/'; a8=np.clip(out,0,255).astype('u1')
Image.fromarray(a8).save(TX+'scoot_t0.png'); 
w8=cur.reshape(H//2,2,H//2,2).mean((1,3)); c8=(out*cur[...,None]).reshape(H//2,2,H//2,2,4).mean((1,3))/np.maximum(w8,1e-6)[...,None]; ii=nd.distance_transform_edt(w8<.3,return_distances=False,return_indices=True); c8=c8[ii[0],ii[1]]; Image.fromarray(np.clip(c8,0,255).astype('u1')).save(TX+'scoot_t0_s.png')
# rugosite / metal
l=out[...,:3]@np.array([.3,.59,.11],np.float32); ro=np.full((H,H),.56,np.float32); me=np.zeros((H,H),np.float32); pz=np.nan_to_num(pm)
grey=(l>95)&(out[...,3]<100)&(pz[...,1]<.62)&(pz[...,2]>.05); ro[grey]=.42; me[grey]=.55
st=(pz[...,1]>.62)&(pz[...,2]>.0)&(np.abs(pz[...,0])<.2)&(out[...,3]<100); ro[st]=.70
ro=nd.uniform_filter(ro,5); Image.fromarray(np.dstack([ro*255,me*255,ro*0]).astype('u1')).resize((1024,1024),Image.LANCZOS).save(TX+'scoot_t0_m.png')
# --- decoupe ---
r_=np.hypot(c[:,1]-.279,c[:,2]-zr); tb=np.asarray(out)[np.clip(((1-U.reshape(-1,3,2).mean(1)[:,1])*H).astype(int),0,H-1),np.clip((U.reshape(-1,3,2).mean(1)[:,0]*H).astype(int),0,H-1),3]>128
fender=front&(tb|(fw>.315))&(cd[:,1]>.40)&(cd[:,2]>-1.12)
kill|=front
kill|=(r_<.305)&(np.abs(c[:,0])<.092)
kill|=(c[:,1]<.20)&(c[:,2]>.27)&(c[:,2]<.56)
kill|=(c[:,1]>.885)&(c[:,2]>-.37)&(c[:,2]<.05)
kill|=(c[:,0]>.235)&(c[:,1]>1.06)&(c[:,2]>-.47)&(c[:,2]<0)
kill|=(c[:,2]<-.55)&(c[:,1]<.42)      # restes de fourche
def clean(sel,mn):
    ids=np.where(sel)[0]; i3=(ids[:,None]*3+np.arange(3)).reshape(-1); f,inv=weld(P[i3],1e-4); w=inv.reshape(-1,3); n=len(f); _,l=connected_components(coo_matrix((np.ones(len(w)*2),(np.r_[w[:,0],w[:,1]],np.r_[w[:,1],w[:,2]])),(n,n)),False); cnt=np.bincount(l[w[:,0]]); return ids[cnt[l[w[:,0]]]>=mn]
body=clean(~kill,400); fend=clean(fender,150); print('corps',len(body),'garde-boue',len(fend))
def smooth(p3,ids,it=6):
    f,inv=weld(p3,1e-4); w=inv.reshape(-1,3); n=len(f); X=p3[f].copy(); e=np.r_[w[:,[0,1]],w[:,[1,2]],w[:,[2,0]]]; e=np.r_[e,e[:,::-1]]; A=sp.coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(n,n)).tocsr(); A.data[:]=1; dg=np.asarray(A.sum(1)).ravel(); 
    for k_ in range(it):
        for lam in(.5,-.53): X+=lam*((A@X)/dg[:,None]-X)
    fn=np.cross(X[w[:,1]]-X[w[:,0]],X[w[:,2]]-X[w[:,0]]); vn=np.zeros((n,3))
    for j in range(3): np.add.at(vn,w[:,j],fn)
    tp=np.zeros(n); np.add.at(tp,w.reshape(-1),np.repeat(tb[ids],3)); cntp=np.bincount(w.reshape(-1),minlength=n); isP=tp/cntp>.5
    vn/=np.maximum(1e-12,np.linalg.norm(vn,axis=1,keepdims=True))
    for k_ in range(14):
        m=(A@vn)+vn*2; m/=np.maximum(1e-12,np.linalg.norm(m,axis=1,keepdims=True)); vn=np.where(isP[:,None] if k_>1 else True,m,vn)
    return X[inv],vn[inv]
from lod import Part, glb as _g
import lod
def export(ids,name,tr=None):
    i3=(ids[:,None]*3+np.arange(3)).reshape(-1); p,n=smooth(P[i3],ids)
    if tr is not None: p=tr(p); n=tr(n+A0)-A0
    pa=Part(p,n,U[i3],np.arange(len(ids)),True,0)
    for L,(e) in enumerate((.0008,.0035)):
        ix=pa.lod(e) if L or True else pa.idx; q,nn,u=pa.corners(ix); u=np.c_[u[:,0],1-u[:,1]]; m=len(q)
        key=np.c_[np.round(q*1e5),np.round(nn*200),np.round(u*16384)].astype(np.int64); _,f,inv=np.unique(key,axis=0,return_index=True,return_inverse=True)
        glb(f'/home/claude/pc/models/{name}_{L}.glb',[dict(name='t0',v=q[f],n=nn[f],uv=u[f],uv2=np.zeros((len(f),2)),c=np.ones((len(f),4)),i=inv.reshape(-1,3))],name); print(name,L,m//3,'tri',len(f),'sommets',os.path.getsize(f'/home/claude/pc/models/{name}_{L}.glb')//1024,'Ko')
export(body,'scoot'); export(fend,'scootf',lambda p: rot(p,th))
print('avant',FA,'arriere',[0,.279,zr])
