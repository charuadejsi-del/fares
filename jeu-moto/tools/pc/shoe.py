# chaussures du pilote : pointe vers +Z, semelle a y=0, cheville a l'origine ; pied gauche, le droit est obtenu par symetrie
import bpy,sys,numpy as np
sys.path.insert(0,'/home/claude/work'); src=open('/home/claude/work/veh_sheet2.py').read().split("k=sys.argv[1]")[0]; exec(src)
from lod import Part,srgb; from moto import glbn; from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
for k,fr in (('tn','+X'),('nike','+Y')):
    load(P[k]); o=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]; me=o.data; me.calc_loop_triangles(); nt=len(me.loop_triangles); vi=np.empty(nt*3,np.int32); me.loop_triangles.foreach_get('vertices',vi); L=np.empty(nt*3,np.int32); me.loop_triangles.foreach_get('loops',L); co=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',co); W=np.array(o.matrix_world); V=co.reshape(-1,3)[vi]@W[:3,:3].T+W[:3,3]; u=np.empty(len(me.loops)*2,np.float32); me.uv_layers.active.uv.foreach_get('vector',u); U=u.reshape(-1,2)[L]
    w=vi.reshape(-1,3); n=len(me.vertices); _,l=connected_components(coo_matrix((np.ones(len(w)*2),(np.r_[w[:,0],w[:,1]],np.r_[w[:,1],w[:,2]])),(n,n)),False); c=np.bincount(l[w[:,0]]); big=c[l[w[:,0]]]>c.max()*.02; s3=np.repeat(big,3); V=V[s3];U=U[s3]
    x,y,z=V.T; V=np.stack([y,z,x],-1) if fr=='+X' else np.stack([-x,z,y],-1)      # pointe +Z, haut +Y, main droite conservee
    lo,hi=V.min(0),V.max(0); q=V[V[:,1]<lo[1]+.012*(hi[2]-lo[2])/.3]; s=.300/(hi[2]-lo[2]); V=(V-[(lo[0]+hi[0])/2,lo[1],lo[2]])*s; V[:,2]-=.085
    T=V.reshape(-1,3,3); fn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); vn=np.zeros((len(V),3)); _,inv=np.unique(np.round(V*2e4).astype(np.int64),axis=0,return_inverse=True); inv=inv.reshape(-1); a=np.zeros((inv.max()+1,3)); 
    for i in range(3): np.add.at(a[:,i],inv,np.repeat(fn[:,i],3))
    N=a[inv]; N/=np.maximum(1e-12,np.linalg.norm(N,axis=1,keepdims=True)); Q=Part(V,N,U,np.arange(len(T)),True,0); S={}
    for lv,b in ((0,9000),(1,2500)):
        a_,b_=1e-6,.05
        for it in range(12):
            e=(a_*b_)**.5; m=len(Q.lod(e))//3
            if m>b: a_=e
            else: b_=e
        v,nn,uu=Q.corners(Q.lod(b_)); uv=np.c_[uu[:,0],1-uu[:,1]]; kk=np.c_[np.round(v*1e5),np.round(nn*200),np.round(uv*8192)].astype(np.int64); _,f,iv=np.unique(kk,axis=0,return_index=True,return_inverse=True); glbn(f'/home/claude/pc/models/ch_{k}_{lv}.glb',{'ch':[dict(name='t_ch',v=v[f],n=nn[f],uv=uv[f],c=np.ones((len(f),4)),i=iv.reshape(-1,3))]}); print('##',k,lv,len(v)//3,'tri',(hi-lo)*s)
    im=[i for i in bpy.data.images if i.size[0]>500]; print([(i.name,tuple(i.size)) for i in im]); d=[i for i in im if 'normal' not in i.name.lower()][0]
    b=np.empty(d.size[0]*d.size[1]*d.channels,np.float32); d.pixels.foreach_get(b); b=b.reshape(d.size[1],d.size[0],d.channels)[::-1]; Image.fromarray((np.clip(b[...,:3],0,1)*255+.5).astype('u1')).resize((1024,1024),Image.LANCZOS).save(f'/home/claude/pc/models/tex/ch_{k}.png',optimize=True)
