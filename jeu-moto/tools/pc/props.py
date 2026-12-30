import sys; sys.path.insert(0,'/home/claude/work')
import numpy as np, bpy, json, math
exec(open('/home/claude/work/sheet.py').read().split("k=sys.argv[1]")[0]); 
import mathutils
sys.argv=[sys.argv[0]]+sys.argv[1:]
from lod import Part, glb
from veh import weld, srgb
def arrays(objs):
    dg=bpy.context.evaluated_depsgraph_get(); V=[];N=[];U=[];MI=[];names=[]
    for o in objs:
        e=o.evaluated_get(dg); me=e.to_mesh(); me.calc_loop_triangles(); nt=len(me.loop_triangles)
        if nt==0: continue
        L=np.empty(nt*3,np.int32); me.loop_triangles.foreach_get('loops',L); vi=np.empty(nt*3,np.int32); me.loop_triangles.foreach_get('vertices',vi); co=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',co); cn=np.empty(len(me.loops)*3,np.float32); me.corner_normals.foreach_get('vector',cn); mi=np.empty(nt,np.int32); me.loop_triangles.foreach_get('material_index',mi)
        W=np.array(o.matrix_world); p=co.reshape(-1,3)[vi]@W[:3,:3].T+W[:3,3]; n=cn.reshape(-1,3)[L]@W[:3,:3].T; n/=np.maximum(1e-9,np.linalg.norm(n,axis=1,keepdims=True)); 
        if me.uv_layers.active: u=np.empty(len(me.loops)*2,np.float32); me.uv_layers.active.uv.foreach_get('vector',u); u=u.reshape(-1,2)[L]
        else: u=np.zeros((nt*3,2),np.float32)
        V.append(p);N.append(n);U.append(u); MI+= [ (o.name,(o.material_slots[m].material.name if len(o.material_slots)>m and o.material_slots[m].material else '-')) for m in mi]; e.to_mesh_clear()
    V=np.concatenate(V);N=np.concatenate(N);U=np.concatenate(U); G=np.array([[1,0,0],[0,0,1],[0,-1,0.]]); return V@G.T,N@G.T,U,MI
def out(name,V,N,U,buds,tex=True):
    pa=Part(V,N,U,np.arange(len(V)//3),tex,0)
    for L,b in enumerate(buds):
        lo,hi=1e-5,.2
        for it in range(12):
            e=math.sqrt(lo*hi); 
            if len(pa.lod(e))//3>b: lo=e
            else: hi=e
        ix=pa.lod(hi); q,nn,u=pa.corners(ix); u=np.c_[u[:,0],1-u[:,1]] if tex else q[:,[0,1]]; m=len(q); key=np.c_[np.round(q*1e4),np.round(nn*200),np.round(u*16384)].astype(np.int64); _,f,inv=np.unique(key,axis=0,return_index=True,return_inverse=True)
        glb(f'/home/claude/pc/models/{name}_{L}.glb',[dict(name='t0',v=q[f],n=nn[f],uv=u[f],uv2=np.zeros((len(f),2)),c=np.ones((len(f),4)),i=inv.reshape(-1,3))],name); print(name,L,m//3,'tri erreur %.1f mm'%(hi*1000),q.min(0).round(2),q.max(0).round(2))
from PIL import Image; Image.MAX_IMAGE_PIXELS=None
T='/home/claude/pc/models/tex/'
for k in sys.argv[1:]:
    load(P[k]) if k in P else None
    ms=[o for o in bpy.context.scene.objects if o.type=='MESH']; V,N,U,MI=arrays(ms); print('##',k,len(V)//3,V.min(0).round(2),V.max(0).round(2),sorted(set(m[1] for m in MI))[:12],sorted(set(m[0] for m in MI))[:16])
    if k=='maqam':
        top=V[V[:,1]>V[:,1].max()*.8]; c=(top.min(0)+top.max(0))/2; print('axe',c); V-= [c[0],V[:,1].min(),c[2]]; r=np.hypot(V[:,0],V[:,2]); print('rayon',r.max(),'h',V[:,1].max()); V=V*[.50,.98,.50]; N=N/[.50,.98,.50]; N/=np.linalg.norm(N,axis=1,keepdims=True); out('maqam',V,N,U,(5600,2500),False)
    if k in('phone','worker'):
        V-=[(V[:,0].min()+V[:,0].max())/2,V[:,1].min(),(V[:,2].min()+V[:,2].max())/2]; h=1.68 if k=='phone' else 1.80
        if k=='worker': V*=h/ (V[:,1].max())
        out(k,V,N,U,(26000,7000))
        if k=='phone': Image.open('/home/claude/mdl/standing-looking-at-phone-hsr0015-body-009/src/HSR0015-Body-009_Standing_LookingAtPhone_u1_v1_diffuse.jpg').convert('RGB').resize((2048,2048),Image.LANCZOS).save(T+'phone.png')
        else:
            D='/home/claude/mdl/construction-worker-in-high-visibility/textures/'; Image.open(D+'Image_1_2.png').convert('RGB').resize((2048,2048),Image.LANCZOS).save(T+'worker_a.png'); Image.open(D+'Image_3_1.png').convert('RGB').resize((1024,1024),Image.LANCZOS).save(T+'worker_b.png')
