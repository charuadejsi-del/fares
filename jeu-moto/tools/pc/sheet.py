import bpy,sys,math,os
sys.path.insert(0,'/home/claude/work')
from mathutils import Vector
M='/home/claude/mdl/'
P={'bri':'/home/claude/work/src3d/bri/source/BRI algerian .glb','rv':M+'2025-volkswagen-golf-r-variant/src/FINAL_MODEL_RV.fbx','sav':M+'2025-volkswagen-saveiro-robust-l416/src/FINAL_MODEL_Savier_R.fbx','golf4':M+'volkswagen-golf-iv/src/untitled.gltf','scoot':M+'scooter-bmw-c-600-sport/src/Scooter_BMW_125_blue_Mod_le_12.fbx','logan':M+'dacia-logan-low-poly/source/Sketchfab_2022_02_21_00_41_45.blend','skoda':M+'skoda-rapid-spaceback-algeria/source/untitled2.glb','vanhool':M+'van-hool-a500-algerian-bus/source/van hool a500 algerian .glb','ambu':M+'algerian-ambulance/source/ALGERIAN AMBULANCE 4.glb','maqam':M+'maqam-echahid/source/Maqam Echahid.blend','naftal':M+'station-naftal-algerian/src/untitled28.obj','gas':M+'vintage-gas-station-algerian/source/Vintage Gas Station1.glb','police':M+'police-algerian-2/source/untitled1.glb','phone':M+'standing-looking-at-phone-hsr0015-body-009/src/HSR0015-Body-009_Standing_LookingAtPhone.fbx','patrol':M+'nissan-patrol-y61/source/untitled2.glb','worker':M+'construction-worker-in-high-visibility/source/Construction Worker in High-Visibility Orange with Broom.glb','symbol':M+'renault-symbol/source/renault symbol1.glb','bri':M+'bri-algerian/source/BRI algerian .glb','flag':M+'waving-flag-algeria-test-1/source/Sketchfab_2019_02_13_19_01_48.blend','toyota':M+'toyota-bus-algerian/source/TOYOTA BUS ALGERIAN .glb'}
def load(p):
    bpy.ops.wm.read_factory_settings(use_empty=True); e=p.rsplit('.',1)[1].lower()
    if e=='blend': bpy.ops.wm.open_mainfile(filepath=p,use_scripts=False)
    elif e=='obj': bpy.ops.wm.obj_import(filepath=p)
    elif e=='fbx': bpy.ops.import_scene.fbx(filepath=p)
    else: bpy.ops.import_scene.gltf(filepath=p)
k=sys.argv[1]; load(P[k])
S=bpy.context.scene
for o in list(bpy.data.objects):
    if o.type in('CAMERA','LIGHT'): bpy.data.objects.remove(o)
me=[o for o in S.objects if o.type=='MESH' and not o.hide_render]
lo=Vector((1e9,)*3); hi=-lo; tri=0
for o in me:
    o.data.calc_loop_triangles(); tri+=len(o.data.loop_triangles)
    for c in o.bound_box: w=o.matrix_world@Vector(c); lo=Vector(map(min,lo,w)); hi=Vector(map(max,hi,w))
c=(lo+hi)/2; r=(hi-lo).length/2
print('##',k,tri,len(me),[round(v,3) for v in hi-lo],[round(v,3) for v in lo])
W=bpy.data.worlds.new('w'); S.world=W; W.use_nodes=True; W.node_tree.nodes['Background'].inputs[0].default_value=(.75,.82,.95,1); W.node_tree.nodes['Background'].inputs[1].default_value=.9
L=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN')); L.data.energy=3; L.rotation_euler=(.7,.3,.6); S.collection.objects.link(L)
C=bpy.data.objects.new('c',bpy.data.cameras.new('c')); S.collection.objects.link(C); S.camera=C; C.data.lens=50; C.data.clip_start=r*.01; C.data.clip_end=r*50
S.render.engine='CYCLES'; S.cycles.device='CPU'; S.cycles.samples=24; S.cycles.use_denoising=False; S.render.resolution_x=900; S.render.resolution_y=560; S.cycles.max_bounces=4
for i,(a,e) in enumerate([(35,12),(215,12),(90,8)]):
    a=math.radians(a); e=math.radians(e); d=Vector((math.cos(a)*math.cos(e),math.sin(a)*math.cos(e),math.sin(e)))
    C.location=c+d*r*3.0; C.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
    S.render.filepath=f'/home/claude/work/sh/{k}_{i}.png'; bpy.ops.render.render(write_still=True)
