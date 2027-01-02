# Vignettes des jantes pour le menu du garage : assets/jante_<forme>.png, 256 x 256, fond transparent
import bpy,sys,os,math,importlib.util,numpy as np
from mathutils import Vector
ICI=os.path.dirname(os.path.abspath(__file__)); sp=importlib.util.spec_from_file_location('jantes',os.path.join(ICI,'jantes.py')); J=importlib.util.module_from_spec(sp); sp.loader.exec_module(J)
bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene; S.render.engine='CYCLES'; S.cycles.samples=64; S.cycles.use_denoising=True; S.render.film_transparent=True; S.render.resolution_x=S.render.resolution_y=256; S.view_settings.view_transform='AgX'; S.render.image_settings.color_mode='RGBA'
def mat(n,c,r,m): a=bpy.data.materials.new(n); a.use_nodes=True; b=a.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*c,1); b.inputs['Roughness'].default_value=r; b.inputs['Metallic'].default_value=m; return a
MA=[mat('p',(.62,.63,.66),.22,.9),mat('l',(.85,.85,.87),.12,1),mat('b',(.05,.05,.055),.5,.5),mat('v',(.6,.6,.62),.3,1),mat('c',(.02,.02,.022),.3,0)]
w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.55,.60,.72,1); w.node_tree.nodes['Background'].inputs[1].default_value=.55
for p,t,e in [((-3.2,-1.6,2.4),2.4,340),((-2.6,2.4,-.4),1.4,120),((-3.5,0,-2.6),2.,60)]:
    l=bpy.data.lights.new('a','AREA'); l.size=t; l.energy=e; o=bpy.data.objects.new('a',l); S.collection.objects.link(o); o.location=p; o.rotation_euler=(-Vector(p)).to_track_quat('-Z','Y').to_euler()
c=bpy.data.cameras.new('c'); c.type='ORTHO'; c.ortho_scale=2.10; co=bpy.data.objects.new('c',c); S.collection.objects.link(co); S.camera=co; co.location=(-6,-.9,.35); co.rotation_euler=(-Vector((-6,-.9,.35))).to_track_quat('-Z','Y').to_euler()
for q in J.MOD:
    V,N,C,A,I=J.assemble(J.modele(*q,cible=30000)); T=I.reshape(-1,3); me=bpy.data.meshes.new('j'); P=np.stack([-V[:,0]*.45,V[:,2],V[:,1]],1); me.from_pydata([tuple(p) for p in P.astype(float)],[],[tuple(t) for t in T.tolist()]); me.polygons.foreach_set('use_smooth',[True]*len(T))
    for m in MA: me.materials.append(m)
    me.polygons.foreach_set('material_index',np.clip(C[T[:,0]],0,4).astype(np.int32)); n=np.stack([-N[:,0]/.45,N[:,2],N[:,1]],1); n/=np.linalg.norm(n,axis=1,keepdims=True); me.normals_split_custom_set_from_vertices([tuple(x) for x in n.astype(float)]); o=bpy.data.objects.new('j',me); S.collection.objects.link(o)
    S.render.filepath=os.path.join(ICI,'..','..','assets','jante_%s.png'%q[0]); bpy.ops.render.render(write_still=True); bpy.data.objects.remove(o); print('vignette',q[0],flush=True)
