import bpy
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath='/home/claude/mdl/vintage-gas-station-algerian/source/Vintage Gas Station1.glb')
for k_,i in enumerate(bpy.data.images):
    i.name='st%d'%k_; w,h=i.size
    if max(w,h)>1024: s=1024/max(w,h); i.scale(int(w*s),int(h*s))
for o in list(bpy.data.objects):
    if o.type=='MESH' and len(o.data.polygons)<3 and max(o.dimensions)>30: bpy.data.objects.remove(o)
bpy.ops.export_scene.gltf(filepath='/home/claude/pc/models/station/station.glb',export_format='GLB',export_image_format='JPEG',export_jpeg_quality=88,export_animations=False,export_yup=True)
for m in bpy.data.materials: print('MAT',m.name)
