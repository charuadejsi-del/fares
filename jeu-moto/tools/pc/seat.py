import sys; sys.path.insert(0,'/home/claude/work')
import numpy as np, json, struct, matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
M='/home/claude/pc/models/'
def tri(k,l=0):
    b=open(M+f'{k}_{l}.glb','rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); o=20+n+8; T=[]
    for p in j['meshes'][0]['primitives']:
        def g(a,dt,c): v=j['bufferViews'][a['bufferView']]; return np.frombuffer(b,dt,a['count']*c,o+v['byteOffset']+a.get('byteOffset',0)).reshape(-1,c)
        P=g(j['accessors'][p['attributes']['POSITION']],'<f4',3); I=g(j['accessors'][p['indices']],'<u4',1).reshape(-1,3); T.append(P[I])
    return np.concatenate(T)
K=sys.argv[2:]; n=len(K); C=4; R=(n+C-1)//C; fig,ax=plt.subplots(R,C,figsize=(22,4.1*R)); ax=ax.reshape(-1)
for a,k in zip(ax,K):
    T=tri(k); x0=-.36 if k not in('renc','vanhool','dyna','toyota') else -.6
    rng=np.random.default_rng(0); ar=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1); m=np.clip((ar*9000).astype(int)+1,1,60); t=np.repeat(T,m,0); u=rng.random((len(t),2)); s=u.sum(1)>1; u[s]=1-u[s]; P=t[:,0]+(t[:,1]-t[:,0])*u[:,:1]+(t[:,2]-t[:,0])*u[:,1:]
    q=np.abs(P[:,0]-x0)<.13; z=P[q]; a.scatter(z[:,2],z[:,1],s=.35,c='k'); L=T[:,:,2].min(); a.set_xlim(L,min(L+4.4,T[:,:,2].max())); a.set_ylim(0,3 if k in('renc','vanhool','dyna','toyota') else 2); a.set_aspect('equal'); a.set_title(k,fontsize=10); a.set_xticks(np.arange(np.ceil(L*5)/5,min(L+4.4,T[:,:,2].max()),.2)); a.set_yticks(np.arange(0,2.1,.2)); a.grid(alpha=.5,lw=.4); a.tick_params(labelsize=6)
plt.tight_layout(pad=.4); plt.savefig(sys.argv[1],dpi=72); 
