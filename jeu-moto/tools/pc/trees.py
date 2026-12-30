# arbres : met a l'echelle, normales arrondies, occlusion, versions proche / moyenne
import numpy as np,sys; sys.path.insert(0,'/home/claude/work')
import meshoptimizer as mo
D='/home/claude/work/trees/'
H={'rue0':(5.9,None),'rue1':(5.7,None),'grand0':(8.6,None),'pin0':(8.6,None),'pin1':(9.4,None)}
def rd(f):
    b=open(f,'rb').read(); o=0; r=[]
    for k in range(2):
        n,m=np.frombuffer(b,'<i4',2,o); o+=8; v=np.frombuffer(b,'<f4',n*8,o).reshape(-1,8).copy(); o+=n*32; i=np.frombuffer(b,'<i4',m,o).copy(); o+=m*4; r.append((v,i))
    return r
for k,(h,_) in H.items():
    (bv,bi),(lv,li)=rd(D+k+'.bin'); y1=max(bv[:,1].max(),lv[:,1].max()); s=h/y1; bv[:,:3]*=s; lv[:,:3]*=s
    q=lv.reshape(-1,4,8); low={'r':2.15,'g':2.5,'p':3.3}[k[0]]; pr=q.reshape(-1,8,8); q=pr[pr[:,:,1].min(1)>low].reshape(-1,4,8); n0=len(lv)//4; c=q[:,:,:3].mean(1); cr=np.array([c[:,0].mean(),np.quantile(c[:,1],.35),c[:,2].mean()]); R=np.quantile(np.linalg.norm(c-cr,axis=1),.95)
    rng=np.random.default_rng(3)
    def leaves(q,scale,keep):
        # les feuilles sont en croix : paires de cartes conservees ensemble
        np_=len(q)//2; sel=rng.permutation(np_)[:int(np_*keep)]; ids=np.sort(np.r_[sel*2,sel*2+1]); z=q[ids].copy(); m=z[:,:,:3].mean(1,keepdims=True); z[:,:,:3]=m+(z[:,:,:3]-m)*scale
        d=z[:,:,:3]-cr; n=d/np.maximum(1e-6,np.linalg.norm(d,axis=2,keepdims=True)); fn=z[:,:,3:6]; sg=np.sign((fn*n).sum(2,keepdims=True)); sg[sg==0]=1; nn=n*.78+fn*sg*.22; nn/=np.linalg.norm(nn,axis=2,keepdims=True); z[:,:,3:6]=nn
        r=np.linalg.norm(z[:,:,:3]-cr,axis=2)/R; up=(z[:,:,1]-z[:,:,1].min())/(np.ptp(z[:,:,1])+1e-6); ao=np.clip(.38+.62*r**1.4,.35,1.05)*(.72+.36*up); return z.reshape(-1,8),ao.reshape(-1),np.arange(len(z)*4).reshape(-1,4)
    pat=li[:6]
    def branches(err):
        d=np.zeros(len(bi),np.uint32); n=mo.simplify(d,bi.astype(np.uint32),bv[:,:3].astype('f4'),target_index_count=30,target_error=err,options=mo.SIMPLIFY_ERROR_ABSOLUTE|mo.SIMPLIFY_PRUNE) if err else 0
        i=d[:n].astype(int) if err else bi; u,inv=np.unique(i,return_inverse=True); return bv[u],inv.astype('<i4')
    for L,(ls,lk,be) in enumerate(((1.,1.,.004),(1.75,.30,.05))):
        z,ao,ix=leaves(q,ls,lk); li2=(ix[:,:1]+pat).reshape(-1).astype('<i4'); b,ib=branches(be)
        with open(D+f'{k}_{L}.out','wb') as f:
            np.array([len(b),len(ib),len(z),len(li2)],'<i4').tofile(f); b.astype('<f4').tofile(f); ib.tofile(f); z.astype('<f4').tofile(f); ao.astype('<f4').tofile(f); li2.tofile(f)
        print(k,L,'branches',len(ib)//3,'feuilles',len(li2)//3,'rayon %.1f'%R,'couronne',cr.round(1),'bas des feuilles %.1f'%z[:,1].min())
