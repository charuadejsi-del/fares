# Scooter : reprise du scan. Geometrie lissee par zone, depliage neuf, couleurs debruitees dans l'espace, matieres par zone, occlusion calculee.
src=open('/home/claude/work/scoot.py').read(); i=src.index("def smooth(p3,ids")
src=src[:i].replace("TX='/home/claude/pc/models/tex/'","TX='/tmp/'"); exec(src)
AX=a.copy()
def rot2(p,ang=th,o=A0): d=p-o; return o+d*math.cos(ang)+np.cross(np.broadcast_to(AX,d.shape),d)*math.sin(ang)+AX*(d@AX)[:,None]*(1-math.cos(ang))
import xatlas, trimesh, time
from scipy.spatial import cKDTree
from trimesh.ray.ray_pyembree import RayMeshIntersector
import lod
from lod import Part
RES=2048; t0=time.time()
# --- champ de couleur debruite : mediane par petit volume, sans les bords d'ilots
core=nd.binary_erosion(ok,iterations=3)[ok]; lumb=base@np.array([.3,.59,.11]); s3=.004
def field(sel):
    k=vox(P3[sel],s3); o=np.lexsort((lumb[sel],k)); k=k[o]; st=np.r_[0,np.where(np.diff(k))[0]+1]; en=np.r_[st[1:],len(k)]; mid=o[(st+en)//2]; idx=np.where(sel)[0][mid]; return P3[idx],base[idx],en-st
pa_,ca_,na_=field(core); pb_,cb_,_=field(np.ones(len(P3),bool)); print('volumes',len(pa_),len(pb_),round(time.time()-t0))
Ta=cKDTree(pa_); Tb=cKDTree(pb_)
# seconde passe : mediane des voisins (taches isolees)
d_,j_=Ta.query(pa_,k=17,distance_upper_bound=.014); j_[~np.isfinite(d_)]=-1
la=np.r_[ca_@np.array([.3,.59,.11]),np.nan]; m_=np.nanmedian(la[j_],1); cl=la[:-1]; bad=np.abs(cl-m_)>14+.18*m_; ca2=ca_.copy(); ca2[bad]=(ca_[bad]*(m_[bad]/np.maximum(cl[bad],1))[:,None]); print('taches corrigees',bad.mean().round(3))
def color(p):
    d,j=Ta.query(p,k=8,distance_upper_bound=.016,workers=2); miss=~np.isfinite(d[:,0]); w=np.exp(-(np.where(np.isfinite(d),d,1)/.0045)**2)+1e-9*np.isfinite(d); jj=np.where(np.isfinite(d),j,0); c=(ca2[jj]*w[...,None]).sum(1)/np.maximum(w.sum(1),1e-12)[:,None]
    if miss.any(): _,j2=Tb.query(p[miss],workers=2); c[miss]=cb_[j2]
    return c
# --- masque de peinture porte par la surface d'origine
fv=X; Tv=cKDTree(fv)
def paintv(p):
    d,j=Tv.query(p,k=6,workers=2); w=1/np.maximum(d,1e-4)**2; return (B[j]*w).sum(1)/w.sum(1)
def zone(p):      # 0 plastique, 1 selle, 2 metal, 3 verre et optique, 4 bulle
    x,y,z=np.abs(p[:,0]),p[:,1],p[:,2]; o=np.zeros(len(p),int)
    o[(y>.70)&(z>.02)&(x<.205)]=1
    o[(z<-.50)&(y>.66)&(y<=.985)&(x<.20)]=3; o[(y>.985)&(z<-.36)]=4
    return o
def smooth2(p3):
    f,inv=weld(p3,1e-4); w=inv.reshape(-1,3); n=len(f); Q=p3[f].copy(); e=np.r_[w[:,[0,1]],w[:,[1,2]],w[:,[2,0]]]; e=np.r_[e,e[:,::-1]]; A_=sp.coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(n,n)).tocsr(); A_.data[:]=1; dg_=np.asarray(A_.sum(1)).ravel()
    pv=paintv(Q); zz=zone(Q); isP=pv>.5; ec=np.sort(np.r_[w[:,[0,1]],w[:,[1,2]],w[:,[2,0]]],1); key=ec[:,0].astype(np.int64)*n+ec[:,1]; u_,c_=np.unique(key,return_counts=True); bd=np.zeros(n,bool); b1=u_[c_==1]; bd[b1//n]=1; bd[b1%n]=1
    amt=np.where(isP,1.0,np.where(np.isin(zz,(3,4)),1.0,np.where(zz==1,.8,.45))); amt[bd]=0
    for q_ in range(4): amt=np.minimum(amt,(amt+(A_@amt)/dg_)/2+.02)
    for k_ in range(34):
        for lam in(.5,-.515): Q+=(lam*amt)[:,None]*((A_@Q)/dg_[:,None]-Q)
    fn=np.cross(Q[w[:,1]]-Q[w[:,0]],Q[w[:,2]]-Q[w[:,0]]); vn=np.zeros((n,3))
    for j in range(3): np.add.at(vn,w[:,j],fn)
    vn/=np.maximum(1e-12,np.linalg.norm(vn,axis=1,keepdims=True)); same=np.where(isP,1,np.where(np.isin(zz,(3,4)),2,0)); it=np.where(same>0,26,np.where(zz==1,14,5))
    co=A_.tocoo(); ks=same[co.row]==same[co.col]; A2=sp.coo_matrix((ks.astype(float)[ks],(co.row[ks],co.col[ks])),(n,n)).tocsr()
    for k_ in range(26):
        m=(A2@vn)+vn*2; m/=np.maximum(1e-12,np.linalg.norm(m,axis=1,keepdims=True)); go=it>k_
        ag=(m*vn).sum(1)>(.55 if k_>3 else -1)      # garde les aretes franches
        vn=np.where((go&ag)[:,None],m,vn)
    return Q[inv],vn[inv]
ax_=np.abs(c[:,0]); cut_=((ax_<.170)&(c[:,1]>.66)&(c[:,1]<1.03)&(c[:,2]<-.56))|((ax_<.236)&(c[:,1]>1.012)&(c[:,2]<-.42)); body=clean(~kill&~cut_,400)      # face avant : refaite proprement dans le jeu (verre et bulle illisibles pour le scanner)
full=trimesh.Trimesh(P[(body[:,None]*3+np.arange(3)).reshape(-1)],np.arange(len(body)*3).reshape(-1,3),process=False)
parts=[]
for ids,name,tr in((body,'scoot',None),):
    i3=(ids[:,None]*3+np.arange(3)).reshape(-1); p,n=smooth2(P[i3]); part=Part(p,n,np.zeros((len(p),2)),np.arange(len(ids)),False,0); ix=part.lod(.0007); r=part.corners(ix); q,nn=r[0],r[1]
    key=np.c_[np.round(q*1e5),np.round(nn*60)].astype(np.int64); _,f,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); parts.append((name,q[f],nn[f],inv.reshape(-1,3),tr)); print(name,len(inv)//3,'tri',round(time.time()-t0))
# --- depliage commun
at=xatlas.Atlas()
for _,q,nn,f,_ in parts: at.add_mesh(q.astype('f4'),f.astype('u4'),nn.astype('f4'))
co_=xatlas.ChartOptions(); co_.max_cost=8.0; co_.normal_deviation_weight=.8; co_.max_iterations=2; po=xatlas.PackOptions(); po.resolution=RES; po.padding=5; po.bilinear=True; po.create_image=False; po.bruteForce=False
at.generate(co_,po); print('ilots',at.chart_count,'atlas',at.width,at.height,'usage',at.utilization,round(time.time()-t0))
S=max(at.width,at.height); pos=np.full((RES,RES,3),np.nan,np.float32); nor=np.zeros((RES,RES,3),np.float32); res=[]
for k,(name,q,nn,f,tr) in enumerate(parts):
    vm,fi,uv=at[k]; uv=uv*np.array([at.width,at.height])/S if uv.max()<=1.001 else uv/S; res.append((name,q[vm],nn[vm],uv,fi,tr)); g=uv[fi]*RES-.5; tp=q[vm][fi]; tn=nn[vm][fi]
    for t in range(len(fi)):
        a=g[t]; x0,y0=np.maximum(np.floor(a.min(0)).astype(int)-1,0); x1,y1=np.minimum(np.ceil(a.max(0)).astype(int)+2,RES); d=(a[1,0]-a[0,0])*(a[2,1]-a[0,1])-(a[2,0]-a[0,0])*(a[1,1]-a[0,1])
        if abs(d)<1e-9 or x1<=x0 or y1<=y0: continue
        XX,YY=np.meshgrid(np.arange(x0,x1),np.arange(y0,y1)); w1=((XX-a[0,0])*(a[2,1]-a[0,1])-(YY-a[0,1])*(a[2,0]-a[0,0]))/d; w2=((a[1,0]-a[0,0])*(YY-a[0,1])-(a[1,1]-a[0,1])*(XX-a[0,0]))/d; e_=min(.5,.8/max(abs(d)**.5,.1)); ins=(w1>-e_)&(w2>-e_)&(w1+w2<1+e_)
        if ins.any(): w1=w1[ins][:,None]; w2=w2[ins][:,None]; pos[YY[ins],XX[ins]]=tp[t,0]+w1*(tp[t,1]-tp[t,0])+w2*(tp[t,2]-tp[t,0]); nor[YY[ins],XX[ins]]=tn[t,0]+w1*(tn[t,1]-tn[t,0])+w2*(tn[t,2]-tn[t,0])
has=~np.isnan(pos[...,0]); pp_=pos[has].astype(float); pn=nor[has]; pn/=np.maximum(1e-9,np.linalg.norm(pn,axis=1,keepdims=True)); print('texels',has.mean().round(3),round(time.time()-t0))
np.savez('/home/claude/work/veh/scoot/bake.npz',pos=pos,nor=nor,**{f'{r[0]}_{n}':v for r in res for n,v in zip('pnuf',r[1:5])})
c=color(pp_); pv=paintv(pp_); zz=zone(pp_); lum=c@np.array([.3,.59,.11]); print('couleurs',round(time.time()-t0))
# --- occlusion : rayons autour de la normale, lissee
I=RayMeshIntersector(full); sub=np.zeros((RES,RES),bool); sub[::2,::2]=1; sb=sub[has]; sp_=pp_[sb]; sn=pn[sb]; acc=np.zeros(len(sp_)); rng=np.random.default_rng(1); NR=40
for r in range(NR):
    v=rng.normal(size=sn.shape); v/=np.linalg.norm(v,axis=1,keepdims=True); d=sn+v*.98; d/=np.linalg.norm(d,axis=1,keepdims=True); o=sp_+sn*.004; h=np.zeros(len(o),bool)
    loc,ir,_t=I.intersects_location(o,d,multiple_hits=False); dist=np.linalg.norm(loc-o[ir],axis=1); h2=np.zeros(len(o)); h2[ir]=np.clip(1-dist/.35,0,1); acc+=h2
ao=1-acc/NR; print('occlusion',ao.mean().round(3),round(time.time()-t0)); Tao=cKDTree(sp_); d,j=Tao.query(pp_,k=9,workers=2); ao=ao[j].mean(1)
np.savez('/home/claude/work/veh/scoot/bake2.npz',c=c,pv=pv,ao=ao)
for name,q,nn,uv,fi,tr in res:
    if tr is not None: q=tr(q); nn=tr(nn+A0)-A0
    lod.glb(f'/home/claude/pc/models/{name}_0.glb',[dict(name='t0',v=q,n=nn,uv=uv,uv2=np.zeros((len(q),2)),c=np.ones((len(q),4)),i=fi)],name); print(name,len(fi),'tri',len(q),'sommets')
