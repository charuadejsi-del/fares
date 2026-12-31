import bpy,sys,math,os
sys.path.insert(0,'/home/claude/work')
from mathutils import Vector
M='/home/claude/mdl/'
P={'bri':'/home/claude/work/src3d/bri/source/BRI algerian .glb','rv':M+'2025-volkswagen-golf-r-variant/src/FINAL_MODEL_RV.fbx','sav':M+'2025-volkswagen-saveiro-robust-l416/src/FINAL_MODEL_Savier_R.fbx','golf4':M+'volkswagen-golf-iv/src/untitled.gltf','scoot':M+'scooter-bmw-c-600-sport/src/Scooter_BMW_125_blue_Mod_le_12.fbx','logan':M+'dacia-logan-low-poly/source/Sketchfab_2022_02_21_00_41_45.blend','skoda':M+'skoda-rapid-spaceback-algeria/source/untitled2.glb','vanhool':M+'van-hool-a500-algerian-bus/source/van hool a500 algerian .glb','ambu':M+'algerian-ambulance/source/ALGERIAN AMBULANCE 4.glb','maqam':M+'maqam-echahid/source/Maqam Echahid.blend','naftal':M+'station-naftal-algerian/src/untitled28.obj','gas':M+'vintage-gas-station-algerian/source/Vintage Gas Station1.glb','police':M+'police-algerian-2/source/untitled1.glb','phone':M+'standing-looking-at-phone-hsr0015-body-009/src/HSR0015-Body-009_Standing_LookingAtPhone.fbx','patrol':M+'nissan-patrol-y61/source/untitled2.glb','worker':M+'construction-worker-in-high-visibility/source/Construction Worker in High-Visibility Orange with Broom.glb','symbol':M+'renault-symbol/source/renault symbol1.glb','bri':M+'bri-algerian/source/BRI algerian .glb','flag':M+'waving-flag-algeria-test-1/source/Sketchfab_2019_02_13_19_01_48.blend','toyota':M+'toyota-bus-algerian/source/TOYOTA BUS ALGERIAN .glb'}
P.update({'tn':'/home/claude/work/up2/tn/source/08_08_2025.glb','s1000':'/home/claude/work/up2/s1000/source/bmw_s1krr_gen2.glb','rs5':'/home/claude/work/up2/rs5/src2/FINAL_MODEL_21_I.fbx','sport':'/home/claude/work/up2/sport/src2/FINAL_23_GT.fbx','pic':'/home/claude/work/up2/pic/src2/FINAL_MODEL_17gt.fbx','tipo':'/home/claude/work/up2/tipo/source/Fiat Tipo Sedan 2021.gltf','nike':'/home/claude/work/up2/nike/src2/model.fbx'})
P.update({'pcv1': '/home/claude/work/up2/pcv1/source/PROTECTION CIVILE fire1.glb', 'pcv5': '/home/claude/work/up2/pcv5/source/PROTECTION CIVILE fire5.glb', 'dyna': '/home/claude/work/up2/dyna/source/toyota dyna box algerian.blend', 'aba': '/home/claude/work/up2/aba/src2/unpacked-abarth500/500_Fiat_LOD_A.fbx', 'may': '/home/claude/work/up2/may/source/5.glb', 'renc': '/home/claude/work/up2/renc/source/Renault1.glb', 'passat': '/home/claude/work/up2/passat/src2/FINAL_MODEL_1525.fbx', 'ak': '/home/claude/work/up2/ak/src2/ak47/ak47.fbx', 'fort': '/home/claude/work/up2/fort/src2/fort_230_low_new_tri_scalefix_new_new.fbx', 'golf2': '/home/claude/work/up2/golf2/src2/FINBAL_MODEL_92.fbx', 'tig': '/home/claude/work/up2/tig/src2/FINAL_MODEL_R.fbx', 'kyo': '/home/claude/work/up2/kyo/source/flipphone.glb', 'glock': '/home/claude/work/up2/glock/src2/pistol_lowpoly.glb', 'expert': '/home/claude/work/up2/expert/src2/Peugeot Expert.fbx', 'j5': '/home/claude/work/up2/j5/source/j11 peugeot algerie .blend', 'jet84': '/home/claude/work/up2/jet84/source/Volkswagen Jetta.glb', 'jetgli': '/home/claude/work/up2/jetgli/src2/FINAL_MODEL_25GLI.fbx', 'golfr': '/home/claude/work/up2/golfr/src2/FINAL_MODEL_R.fbx', 'p106': '/home/claude/work/up2/p106/source/Peugeot 106 Rallye.fbx', 'p3008': '/home/claude/work/up2/p3008/src2/Peugeout 3008.fbx'})
P.update({'tmax':'/mnt/user-data/uploads/962afa9d-TMAX_560.glb'})
P.update({'gclass': '/mnt/user-data/uploads/b6907335-mercedes-benz_g-class.glb', 'naftal': '/mnt/user-data/uploads/57fcaee6-naftal_sign.glb', 'm32': '/mnt/user-data/uploads/d85ae7cc-samsung_m32.glb', 'robe': '/mnt/user-data/uploads/8becbbfc-purple_velvet_chain_dress__free_3d_model.glb', 'symb2': '/home/claude/work/up3/symb2/src2/clio_symbol_FINAL_MODEL.fbx', 'cliors': '/mnt/user-data/uploads/d03671f4-2013_renault_clio_rs_200.glb', 'r3': '/mnt/user-data/uploads/7a081d0f-yamaha_yzf-r3_2017.glb', 'superb': '/mnt/user-data/uploads/0d774b7e-2017_skoda_superb.glb', 'fabia': '/mnt/user-data/uploads/0c4bca05-2025_skoda_fabia.glb', 'cuxi': '/mnt/user-data/uploads/4042074f-CUXi_100.glb', 'vmax': '/mnt/user-data/uploads/17257948-VMAX_1700.glb', 'store': '/home/claude/work/up3/store/source/uploads_files_4498769_convience_store.fbx', 'trailer': '/home/claude/work/up3/trailer/source/trailer ifri algeria1.glb', 'coaster': '/mnt/user-data/uploads/toyota_bus_algerian_2.glb', 'clio5': '/mnt/user-data/uploads/renault_clio_rs_line.glb', 'r15': '/mnt/user-data/uploads/yamaha_r15.glb', 'scania': '/mnt/user-data/uploads/scania_touring_2026.glb', 'p208': '/mnt/user-data/uploads/peugeot_208.glb', 'm800': '/mnt/user-data/uploads/maruti_800_ac.glb'})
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
g=bpy.data; print('##mat',k,len(g.materials),'images',len(g.images),'armatures',len(g.armatures),sorted(m.name for m in g.materials)[:60]); print('##obj',[(o.name,len(o.data.loop_triangles)) for o in sorted(me,key=lambda o:-len(o.data.loop_triangles))[:14]])
print('##',k,tri,len(me),[round(v,3) for v in hi-lo],[round(v,3) for v in lo])
W=bpy.data.worlds.new('w'); S.world=W; W.use_nodes=True; W.node_tree.nodes['Background'].inputs[0].default_value=(.75,.82,.95,1); W.node_tree.nodes['Background'].inputs[1].default_value=.9
L=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN')); L.data.energy=3; L.rotation_euler=(.7,.3,.6); S.collection.objects.link(L)
C=bpy.data.objects.new('c',bpy.data.cameras.new('c')); S.collection.objects.link(C); S.camera=C; C.data.lens=50; C.data.clip_start=r*.01; C.data.clip_end=r*50
S.render.engine='CYCLES'; S.cycles.device='CPU'; S.cycles.samples=10; S.cycles.use_denoising=False; S.render.resolution_x=720; S.render.resolution_y=450; S.cycles.max_bounces=4
for i,(a,e) in enumerate([(35,12),(215,12),(90,8)]):
    a=math.radians(a); e=math.radians(e); d=Vector((math.cos(a)*math.cos(e),math.sin(a)*math.cos(e),math.sin(e)))
    C.location=c+d*r*3.0; C.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
    S.render.filepath=f'/home/claude/work/sh/{k}_{i}.png'; bpy.ops.render.render(write_still=True)
