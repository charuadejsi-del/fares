# lit une moto : triangles, matiere, objet, piece connexe -> npz (repere Godot : avant -Z, haut +Y, droite +X)
import bpy,sys,os,numpy as np,json
sys.path.insert(0,'/home/claude/work'); src=open('/home/claude/work/veh_sheet2.py').read().split("k=sys.argv[1]")[0]; exec(src)
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
k=sys.argv[1]; load(P[k]); V=[];N=[];U=[];M=[];O=[];mats=[];objs=[]
for o in bpy.context.scene.objects:
    if o.type!='MESH' or 'bikestand' in o.name: continue
    me=o.data; me.calc_loop_triangles(); nt=len(me.loop_triangles); L=np.empty(nt*3,np.int32); me.loop_triangles.foreach_get('loops',L); vi=np.empty(nt*3,np.int32); me.loop_triangles.foreach_get('vertices',vi); co=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',co); cn=np.empty(len(me.loops)*3,np.float32); me.corner_normals.foreach_get('vector',cn); mi=np.empty(nt,np.int32); me.loop_triangles.foreach_get('material_index',mi)
    W=np.array(o.matrix_world); p=co.reshape(-1,3)[vi]@W[:3,:3].T+W[:3,3]; Ni=np.linalg.inv(W[:3,:3]).T; n=cn.reshape(-1,3)[L]@Ni.T; n/=np.maximum(1e-9,np.linalg.norm(n,axis=1,keepdims=True))
    if np.linalg.det(W[:3,:3])<0: p=p.reshape(-1,3,3)[:,::-1].reshape(-1,3); n=n.reshape(-1,3,3)[:,::-1].reshape(-1,3); L=L.reshape(-1,3)[:,::-1].reshape(-1)
    u=np.zeros((nt*3,2),np.float32)
    if me.uv_layers.active: u=np.empty(len(me.loops)*2,np.float32); me.uv_layers.active.uv.foreach_get('vector',u); u=u.reshape(-1,2)[L]
    sl=[]
    for s in o.material_slots:
        nm=s.material.name if s.material else '-'
        if nm not in mats: mats.append(nm)
        sl.append(mats.index(nm))
    V.append(p);N.append(n);U.append(u);M.append(np.array(sl or [0])[np.clip(mi,0,max(0,len(sl)-1))]);O.append(np.full(nt,len(objs)));objs.append(o.name)
V=np.concatenate(V);N=np.concatenate(N);U=np.concatenate(U);M=np.concatenate(M);O=np.concatenate(O)
ORI={'r3':('+Y',2.09),'r15':('-Y',1.99)}      # avant du modele et longueur reelle
if k in ORI:
    fr,Lg=ORI[k]; sg=1 if fr=='+Y' else -1; V=np.stack([V[:,1]*sg,-V[:,0]*sg,V[:,2]],-1); N=np.stack([N[:,1]*sg,-N[:,0]*sg,N[:,2]],-1); e=Lg/np.ptp(V[:,0]); V=(V-[(V[:,0].min()+V[:,0].max())/2,(V[:,1].min()+V[:,1].max())/2,V[:,2].min()])*e
f=lambda a: np.stack([a[:,1],a[:,2],-a[:,0]],-1)      # blender (x avant, y gauche) -> godot
g=lambda a: np.stack([-a[:,1],a[:,2],-a[:,0]],-1)
V=g(V);N=g(N)
q=np.round(V/2e-4).astype(np.int64); _,inv=np.unique(q,axis=0,return_inverse=True); w=inv.reshape(-1,3); n=w.max()+1; _,l=connected_components(coo_matrix((np.ones(len(w)*2),(np.r_[w[:,0],w[:,1]],np.r_[w[:,1],w[:,2]])),(n,n)),False); C=l[w[:,0]]
os.makedirs(f'/home/claude/work/moto/{k}',exist_ok=True); np.savez(f'/home/claude/work/moto/{k}/raw.npz',V=V.astype('f4'),N=N.astype('f4'),U=U,M=M,O=O,C=C); json.dump(dict(mats=mats,objs=objs),open(f'/home/claude/work/moto/{k}/info.json','w'))
import os.path
D=f'/home/claude/work/moto/{k}/'
for im in bpy.data.images:
    if im.size[0]<4 or not im.has_data and im.packed_file is None: continue
    try:
        a=np.empty(im.size[0]*im.size[1]*im.channels,np.float32); im.pixels.foreach_get(a); a=a.reshape(im.size[1],im.size[0],im.channels)[::-1]
        from PIL import Image as PI; PI.fromarray((np.clip(a[...,:4] if im.channels>3 else a[...,:3],0,1)*255+.5).astype('u1')).save(D+im.name.replace('/','_')+'.png')
    except Exception as e: print('image',im.name,e)
print('##',k,len(M),'pieces',C.max()+1,V.min(0).round(2),V.max(0).round(2))
T=V.reshape(-1,3,3)
for i,m in enumerate(mats):
    s=M==i
    if s.any(): t=T[s].reshape(-1,3); print('  ',m,s.sum(),'pieces',len(np.unique(C[s])),t.min(0).round(3),t.max(0).round(3))
