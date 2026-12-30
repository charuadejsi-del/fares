# charge un modele et l'ecrit en tableaux numpy : sommets par coin, normales, uv, matiere, objet
import bpy,sys,os,json
import numpy as np
sys.argv=[a for a in sys.argv]; k=sys.argv[1]
src=open('/home/claude/work/veh_sheet2.py').read().split("k=sys.argv[1]")[0]; exec(src)
load(P[k]); S=bpy.context.scene; dg=bpy.context.evaluated_depsgraph_get()
V=[];N=[];U=[];M=[];O=[]; mats=[]; objs=[]
def mid(m):
    n=m.name if m else '-'
    if n not in mats: mats.append(n)
    return mats.index(n)
for o in S.objects:
    if o.type!='MESH' or o.hide_render: continue
    e=o.evaluated_get(dg); me=e.to_mesh(); me.calc_loop_triangles(); nt=len(me.loop_triangles)
    if nt==0: continue
    L=np.empty(nt*3,np.int32); me.loop_triangles.foreach_get('loops',L); vi=np.empty(nt*3,np.int32); me.loop_triangles.foreach_get('vertices',vi)
    co=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
    cn=np.empty(len(me.loops)*3,np.float32); me.corner_normals.foreach_get('vector',cn); cn=cn.reshape(-1,3)
    mi=np.empty(nt,np.int32); me.loop_triangles.foreach_get('material_index',mi)
    W=np.array(o.matrix_world); p=co[vi]@W[:3,:3].T+W[:3,3]; Ni=np.linalg.inv(W[:3,:3]).T; n=cn[L]@Ni.T; n/=np.maximum(1e-9,np.linalg.norm(n,axis=1,keepdims=True))
    if np.linalg.det(W[:3,:3])<0: p=p.reshape(-1,3,3)[:,::-1].reshape(-1,3); n=n.reshape(-1,3,3)[:,::-1].reshape(-1,3); L=L.reshape(-1,3)[:,::-1].reshape(-1)
    if me.uv_layers.active: u=np.empty(len(me.loops)*2,np.float32); me.uv_layers.active.uv.foreach_get('vector',u); u=u.reshape(-1,2)[L]
    else: u=np.zeros((nt*3,2),np.float32)
    sl=[mid(s.material) for s in o.material_slots] or [mid(None)]
    V.append(p.astype('f4'));N.append(n.astype('f4'));U.append(u);M.append(np.array(sl,np.int32)[np.clip(mi,0,len(sl)-1)]);O.append(np.full(nt,len(objs),np.int32)); objs.append(o.name); e.to_mesh_clear()
info={}
def sock(nt,b,name):
    s=b.inputs.get(name)
    if s is None: return None,None
    if s.is_linked:
        nd=s.links[0].from_node; seen=0
        while nd and nd.type!='TEX_IMAGE' and seen<6:
            seen+=1; q=[i for i in nd.inputs if i.is_linked]; nd=q[0].links[0].from_node if q else None
        return (list(s.default_value) if hasattr(s.default_value,'__len__') else s.default_value),(nd.image if nd and nd.type=='TEX_IMAGE' else None)
    return (list(s.default_value) if hasattr(s.default_value,'__len__') else s.default_value),None
out=f'/home/claude/work/veh/{k}'; os.makedirs(out,exist_ok=True); saved={}
def save(im):
    if im is None: return None
    if im.name in saved: return saved[im.name]
    f=f'{out}/t{len(saved)}.png'
    try: im.filepath_raw=im.filepath_raw; im.file_format='PNG'; c=im.copy(); c.filepath_raw=f; c.file_format='PNG'; c.save()
    except Exception as ex:
        try:
            from PIL import Image as PI
            w,h=im.size; a=np.empty(w*h*im.channels,np.float32); im.pixels.foreach_get(a); a=a.reshape(h,w,im.channels)[::-1]; PI.fromarray((np.clip(a[...,:4] if im.channels>=3 else np.repeat(a[...,:1],3,2),0,1)*255+.5).astype('u1')).save(f)
        except Exception as e2: print('image',im.name,ex,e2); f=None
    saved[im.name]=f; return f
for n in mats:
    m=bpy.data.materials.get(n); d=dict(c=[.5,.5,.5,1],r=.5,m=0,a=1,t=0,e=[0,0,0,1],es=0)
    if m and m.node_tree:
        b=[x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED']
        g=[x for x in m.node_tree.nodes if x.type in('BSDF_GLASS','BSDF_TRANSPARENT','EMISSION','BSDF_GLOSSY')]
        if b:
            b=b[0]
            for q,nm in dict(c='Base Color',r='Roughness',m='Metallic',a='Alpha',t='Transmission Weight',e='Emission Color',es='Emission Strength').items():
                v,im=sock(m.node_tree,b,nm)
                if v is not None: d[q]=v
                if im: d['tx_'+q]=save(im); d['nm_'+q]=im.name
            nd=[x for x in m.node_tree.nodes if x.type=='NORMAL_MAP']
            if nd and nd[0].inputs['Color'].is_linked and nd[0].inputs['Color'].links[0].from_node.type=='TEX_IMAGE': d['tx_n']=save(nd[0].inputs['Color'].links[0].from_node.image)
        elif g: d['alt']=[x.type for x in g]; d['c']=list(g[0].inputs['Color'].default_value)
        elif m: d['c']=list(m.diffuse_color)
    info[n]=d
V=np.concatenate(V);N=np.concatenate(N);U=np.concatenate(U);M=np.concatenate(M);O=np.concatenate(O)
np.savez(f'{out}/raw.npz',V=V,N=N,U=U,M=M,O=O); json.dump(dict(mats=mats,objs=objs,info=info),open(f'{out}/info.json','w'))
T=V.reshape(-1,3,3); ar=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)/2; tot=ar.sum()
print('##',k,len(M),'tri', V.min(0),V.max(0))
for i in np.argsort([-ar[M==i].sum() for i in range(len(mats))]):
    s=M==i; d=info[mats[i]]; u=U.reshape(-1,3,2)[s].reshape(-1,2)
    print(f"{mats[i][:34]:34s} tri {s.sum():7d} aire {100*ar[s].sum()/tot:5.1f}% c={[round(float(x),2) for x in d['c'][:3]]} r={float(d['r']):.2f} m={float(d['m']):.2f} a={float(d['a']):.2f} t={float(d['t']):.2f} e={float(d['es']):.1f} {[(q,d[q].split('/')[-1]) for q in d if q.startswith('tx_') and d[q]]} uv={u.min(0).round(1).tolist() if len(u) else ''}{u.max(0).round(1).tolist() if len(u) else ''}")
