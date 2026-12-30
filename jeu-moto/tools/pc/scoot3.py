# Scooter : composition des textures a partir des champs calcules par scoot2.py
import numpy as np, scipy.ndimage as nd
from PIL import Image
W='/home/claude/work/veh/scoot/'; z=np.load(W+'bake.npz'); pos=z['pos']; nor=z['nor']; b=np.load(W+'bake2.npz'); has=~np.isnan(pos[...,0]); p=pos[has].astype(float); n=nor[has]; n=n/np.maximum(1e-9,np.linalg.norm(n,axis=1,keepdims=True)); c=b['c']; pv=b['pv']; ao=np.clip(b['ao'],0,1); R=pos.shape[0]
st=lambda a,b_,x: np.clip((x-a)/(b_-a),0,1)**2*(3-2*np.clip((x-a)/(b_-a),0,1))
lum=c@np.array([.3,.59,.11]); x,y,zz=np.abs(p[:,0]),p[:,1],p[:,2]
# contours de peinture reguliers, sans trous : moyenne dans l'espace, sur la surface (normales voisines)
from scipy.spatial import cKDTree
k=np.floor(p/.004).astype(np.int64)+500; key=(k[:,0]*1000+k[:,1])*1000+k[:,2]; _,f,iv=np.unique(key,return_index=True,return_inverse=True); q=p[f]; qn=n[f]; vv=np.bincount(iv,pv)/np.bincount(iv); aa=np.bincount(iv,ao)/np.bincount(iv); lm=np.bincount(iv,lum)/np.bincount(iv); T_=cKDTree(q); dd,jj=T_.query(q,k=70,workers=2); wt=np.exp(-(dd/.013)**2)*np.clip((qn[jj]*qn[:,None]).sum(2),0,1)
vv=np.where(vv>.5,1.,0.); al=aa.copy()
for it in range(3): vv=(vv[jj]*wt).sum(1)/wt.sum(1)
for it in range(2): vv=np.where(vv>.5,1.,0.); vv=(vv[jj]*wt).sum(1)/wt.sum(1); vv=(vv[jj]*wt).sum(1)/wt.sum(1)
for it in range(2): al=(al[jj]*wt).sum(1)/wt.sum(1); lm=(lm[jj]*wt).sum(1)/wt.sum(1)
d6,j6=T_.query(p,k=8,workers=2); w6=np.exp(-(d6/.0035)**2)+1e-9; bl=lambda v:(v[j6]*w6).sum(1)/w6.sum(1)
pv=bl(vv); al=bl(al); lm=bl(lm); paint=st(.47,.53,pv); ao=ao*(1-paint)+np.clip(al*1.0+.05,.72,1)*paint
# matieres : plastique noir, selle, metal, optique
seat=st(.690,.705,y)*st(.02,.05,zz)*st(.215,.200,x)*(1-paint)
glass=st(-.49,-.51,zz)*st(.655,.675,y)*st(.205,.190,x)*(1-paint); bub=st(.975,.995,y)*st(-.34,-.37,zz)*(1-paint); opt=np.maximum(glass,bub)
metal=st(66,92,lm)*st(.60,.56,y)*st(.26,.32,zz)*st(.045,.07,x)*(1-paint)*(1-opt)      # bras oscillant, carter et echappement
l=np.clip(lum/255.,0,1); srgb=lambda v: np.clip(v,0,1)
pl=.085+.55*np.clip(l-.10,0,.30); pl=np.clip(pl,.06,.17)      # plastique : noir profond, relief d'origine attenue
me=.40+.35*np.clip(lum-lm,-60,40)/255.+.12*np.clip(lm/255.-.35,-.2,.3); se=.11+.18*np.clip(l-.12,0,.25)
g=pl; g=g*(1-seat)+se*seat; g=g*(1-metal)+me*metal; g=g*(1-opt)+.055*opt
rgb=np.c_[g*.985,g,g*1.02]
rough=.52-.10*np.clip(l-.2,0,.3); rough=rough*(1-seat)+.62*seat; rough=rough*(1-metal)+.36*metal; rough=rough*(1-opt)+.07*opt; rough=rough*(1-paint)+.30*paint
met=.85*metal
def fill(v,ch):
    a=np.zeros((R,R,ch),np.float32); a[has]=v; i=nd.distance_transform_edt(~has,return_distances=False,return_indices=True); return a[i[0],i[1]]
# grain fin des plastiques et de la selle, pour casser l'aspect cire
rg=np.random.default_rng(4); gr=nd.gaussian_filter(rg.standard_normal((R,R)),.8); gr/=gr.std()
A=fill(np.c_[rgb,paint],4); k=1+.05*gr*(1-A[...,3]); A[...,:3]*=k[...,None]
M=fill(np.c_[rough,met,ao],3); M[...,0]+=.03*gr*(1-A[...,3])
T='/home/claude/pc/models/tex/'
im=Image.fromarray(np.clip(A*255,0,255).astype('u1')); im.save(T+'scoot_t0.png'); Image.fromarray(np.clip(M*255,0,255).astype('u1')).save(T+'scoot_t0_m.png')
print('ok',im.size,'peinture',paint.mean().round(2),'selle',seat.mean().round(2),'metal',metal.mean().round(2),'optique',opt.mean().round(2))
