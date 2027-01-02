# modele fourni -> triangles ranges par objet et matiere, repere de la voiture (x droite, y haut, avant vers -z, en metres), textures a part
import bpy, sys, os, numpy as np, json
f,nom,L,av=sys.argv[1],sys.argv[2],float(sys.argv[3]),float(sys.argv[4]); e=f.lower().rsplit('.',1)[1]; bpy.ops.wm.read_factory_settings(use_empty=True)
if e in('glb','gltf'): bpy.ops.import_scene.gltf(filepath=f)
elif e=='fbx': bpy.ops.import_scene.fbx(filepath=f)
else:
    with bpy.data.libraries.load(f) as (a,b): b.objects=a.objects
    for o in b.objects:
        if o is not None: bpy.context.scene.collection.objects.link(o)
bpy.context.view_layer.update(); D='/tmp/don/'+nom; os.makedirs(D,exist_ok=True); P,N,U,M,O=[],[],[],[],[]; mats=[]; objs=[]
dg=bpy.context.evaluated_depsgraph_get()
for o in bpy.context.scene.objects:
    if o.type!='MESH' or not len(o.data.polygons): continue
    oe=o.evaluated_get(dg); me=oe.to_mesh(); me.calc_loop_triangles(); n=len(me.loop_triangles); W=np.array(o.matrix_world); lt=np.empty(n*3,int); me.loop_triangles.foreach_get('loops',lt); mi=np.empty(n,int); me.loop_triangles.foreach_get('material_index',mi); li=np.empty(len(me.loops),int); me.loops.foreach_get('vertex_index',li); co=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)@W[:3,:3].T+W[:3,3]
    cn=np.empty(len(me.loops)*3,dtype=np.float32); me.corner_normals.foreach_get('vector',cn); R=np.linalg.inv(W[:3,:3]).T; cn=cn.reshape(-1,3)@R.T; cn/=np.maximum(1e-12,np.linalg.norm(cn,axis=1))[:,None]; uv=np.zeros((len(me.loops),2),np.float32)
    if me.uv_layers: q=np.empty(len(me.loops)*2,np.float32); (me.uv_layers.active or me.uv_layers[0]).data.foreach_get('uv',q); uv=q.reshape(-1,2)
    if np.linalg.det(W[:3,:3])<0: lt=lt.reshape(-1,3)[:,::-1].ravel()
    P.append(co[li[lt]]); N.append(cn[lt]); U.append(uv[lt]); nm=[s.material.name if s.material else '-' for s in o.material_slots] or ['-']; ix=[]
    for a in nm:
        if a not in mats: mats.append(a)
        ix.append(mats.index(a))
    M.append(np.array(ix)[np.clip(mi,0,len(ix)-1)]); O.append(np.full(n,len(objs))); objs.append(o.name); oe.to_mesh_clear()
P,N,U,M,O=[np.concatenate(x) for x in (P,N,U,M,O)]; lo,hi=P.min(0),P.max(0); d=hi-lo; ax=0 if d[0]>d[1] else 1; s=L/d[ax]; c=(lo+hi)/2
def rep(Q):      # blender (z haut) -> voiture ; av : sens de l'avant sur l'axe de la longueur
    F=Q[:,ax]*av; G=(-Q[:,1] if ax==0 else Q[:,0])*av; return np.c_[G,Q[:,2],-F]
A=P-np.array([c[0],c[1],lo[2]]); V=rep(A)*s; Nn=rep(N); I={}
for m in mats:
    q=bpy.data.materials.get(m); r=dict(c=[.5,.5,.5],ro=.6,me=0.,a=1.)
    if q and q.use_nodes:
        b=[x for x in q.node_tree.nodes if x.type=='BSDF_PRINCIPLED']
        if b:
            b=b[0]
            def src(k):
                def g(i,d=0):
                    if not i.is_linked or d>5: return None
                    x=i.links[0].from_node
                    if x.type=='TEX_IMAGE': return x.image
                    for j in x.inputs:
                        z=g(j,d+1)
                        if z: return z
                return g(b.inputs[k])
            r.update(c=list(b.inputs['Base Color'].default_value[:3]),ro=b.inputs['Roughness'].default_value,me=b.inputs['Metallic'].default_value,a=b.inputs['Alpha'].default_value)
            for k,t in (('Base Color','tc'),('Roughness','tr'),('Metallic','tm'),('Normal','tn'),('Alpha','ta')):
                im=src(k)
                if im and im.size[0]>0:
                    fn=''.join(ch if ch.isalnum() else '_' for ch in im.name)+'.png'
                    if not os.path.exists(D+'/'+fn): im.file_format='PNG'; im.filepath_raw=D+'/'+fn; im.save()
                    r[t]=fn
            # echelle de repetition eventuelle
            for x in q.node_tree.nodes:
                if x.type=='MAPPING': r['rep']=list(x.inputs['Scale'].default_value[:2])
    I[m]=r
np.savez(D+'/g.npz',V=V,N=Nn,U=U,M=M,O=O); json.dump(dict(mats=mats,objs=objs,info=I),open(D+'/i.json','w'),indent=1); print('LU',nom,len(M),'triangles',V.min(0).round(2),V.max(0).round(2))
