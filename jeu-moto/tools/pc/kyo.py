# telephone de commande : ecran face camera (+Z), haut +Y, metres, origine au centre de l'ecran
import sys; sys.path.insert(0,'/home/claude/work')
from moto import *
z=np.load(D0+'kyo/raw.npz'); V=z['V'].astype(float);N=z['N'].astype(float);U=z['U'].astype(float);M=z['M']
u=np.array([-.8237,.5670,0]); n=np.array([.5670,.8237,0]); r=np.array([0,0,-1.]); R=np.stack([r,u,n]); V=V@R.T; N=N@R.T; T=V.reshape(-1,3,3); s=T[M==1].reshape(-1,3); c=(s.min(0)+s.max(0))/2; k=.0290; V=(V-c)*k; s=(s-c)*k; print('ecran',s.min(0).round(4),s.max(0).round(4),'tout',V.min(0).round(3),V.max(0).round(3))
S=[]
for m,g in ((0,'t_kyo'),(1,'ecran')):
    q=np.repeat(M==m,3); v=V[q]; nn=N[q]; uv=np.c_[U[q][:,0],1-U[q][:,1]]; kk=np.c_[np.round(v*1e5),np.round(nn*200),np.round(uv*8192)].astype(np.int64); _,f,iv=np.unique(kk,axis=0,return_index=True,return_inverse=True); S.append(dict(name=g,v=v[f],n=nn[f],uv=uv[f],c=np.ones((len(f),4)),i=iv.reshape(-1,3)))
glbn(OUTM+'tel.glb',{'tel':S}); Image.open(D0+'kyo/222.png').convert('RGB').resize((512,512),Image.LANCZOS).save(OUTM+'tex/tel.png',optimize=True)
