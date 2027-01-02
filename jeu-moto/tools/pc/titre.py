import bpy, math, sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter
# panneau : une seule grande rosace a seize petales, en anneaux ; aucun carreau repete, donc aucune forme de croix
S=2048; K=3; im=Image.new('L',(S*2,S)); d=ImageDraw.Draw(im); ce=Image.new('RGB',(S*2,S),(3,15,14)); dc=ImageDraw.Draw(ce); cx,cy=S,S*.50; U=S*.5
def et(x,y,r,a0=0): return [(x+(r if i%2==0 else r*.7654)*math.cos(a0+i*math.pi/8), y+(r if i%2==0 else r*.7654)*math.sin(a0+i*math.pi/8)) for i in range(16)]
def pt(r,a): return (cx+U*r*math.cos(a), cy+U*r*math.sin(a))
def trait(P,w,ferme=True): d.line(P+(P[:2] if ferme else []),fill=255,width=w,joint='curve')
def rond(r,w): d.ellipse([cx-U*r,cy-U*r,cx+U*r,cy+U*r],outline=255,width=w)
M=16; h=math.pi/M; dec=h/2
def petale(r0,r1,r2,a,l,col,w):      # ogive : pied, ventre, pointe
    G=[]; D=[]
    for i in range(25):
        t=i/24; r=r0+(r2-r0)*t; e=l*(math.sin(math.pi*t**.80)**.85 if 0<t<1 else 0); G.append(pt(r,a-e)); D.append(pt(r,a+e))
    P=G+D[::-1]; dc.polygon(P,fill=col); trait(P,w)
E1,E2,E3=(5,32,28),(44,8,11),(6,22,40)
for r0,r2,l,col,w,dd in [(1.52,2.20,h*.96,E1,9,0),(1.20,1.74,h*.96,E2,9,h),(.86,1.38,h*.96,E3,9,0),(.56,1.02,h*.96,E1,8,h),(.30,.68,h*.96,E2,8,0)]:
    for i in range(M): petale(r0,0,r2,dec+dd+2*h*i,l,col,w)
    for i in range(M): petale(r0+(r2-r0)*.30,0,r0+(r2-r0)*.80,dec+dd+2*h*i,l*.46,tuple(int(c*.55) for c in col),5)
    for i in range(M): x,y=pt(r0+(r2-r0)*.90,dec+dd+h+2*h*i); q=U*.011*(1+r0); d.ellipse([x-q,y-q,x+q,y+q],fill=255)
dc.ellipse([cx-U*.34,cy-U*.34,cx+U*.34,cy+U*.34],fill=(4,18,17)); d.ellipse([cx-U*.34,cy-U*.34,cx+U*.34,cy+U*.34],fill=0); rond(.34,9); rond(.305,5)
for r in (1.80,1.86): rond(r,7)
# derriere le nom, l'email s'assombrit et l'or s'eteint pour que les lettres se lisent
yy,xx=np.mgrid[0:S,0:S*2]; m=1-.86*np.exp(-(((xx-cx)/(S*.80))**4+((yy-cy)/(S*.30))**4)); A=np.array(im.filter(ImageFilter.GaussianBlur(1.6))).astype(float); Image.fromarray((A*m).astype('uint8')).save('/tmp/pk/z_m.png'); Image.fromarray(A.astype('uint8')).save('/tmp/pk/z_h.png'); Image.fromarray((np.array(ce)*m[...,None]).astype('uint8')).save('/tmp/pk/z_c.png')
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene; W,H=(int(sys.argv[1]),int(sys.argv[2])) if len(sys.argv)>2 else (1280,720)
def mat(nom,col,ro,me):
    m=bpy.data.materials.new(nom); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*col,1); b.inputs['Roughness'].default_value=ro; b.inputs['Metallic'].default_value=me; return m,b
OR,_=mat('or',(.95,.62,.20),.20,1.); ORM,_=mat('orm',(.80,.48,.14),.38,1.)
def texte(t,f,taille,y,ep,bev,m,esp=1.):
    F=bpy.data.fonts.load(f); cu=bpy.data.curves.new(t,'FONT'); cu.body=t; cu.font=F; cu.size=taille; cu.align_x='CENTER'; cu.extrude=ep; cu.bevel_depth=bev; cu.bevel_resolution=4; cu.resolution_u=24; cu.space_character=esp; o=bpy.data.objects.new(t,cu); o.location=(0,y,ep+bev); cu.materials.append(m); sc.collection.objects.link(o); return o
g=texte('DzticieN','/tmp/pol/cinzel-decorative-latin-900-normal.ttf',1.26,-.44,.11,.020,OR,1.03); texte('Développé par','/tmp/pol/aref-ruqaa-latin-700-normal.ttf',.44,.86,.035,.007,OR,1.08)
bpy.ops.mesh.primitive_plane_add(size=2); p=bpy.context.object; p.scale=(8,4,1); m,b=mat('fond',(1,1,1),.36,0); N=m.node_tree; L=N.links
def img(f,nc): t=N.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f); t.image.colorspace_settings.name='Non-Color' if nc else 'sRGB'; return t
tm,tc=img('/tmp/pk/z_m.png',True),img('/tmp/pk/z_c.png',False); mx=N.nodes.new('ShaderNodeMixRGB'); mx.inputs[2].default_value=(.34,.18,.05,1); L.new(tm.outputs[0],mx.inputs[0]); L.new(tc.outputs[0],mx.inputs[1]); L.new(mx.outputs[0],b.inputs['Base Color']); L.new(tm.outputs[0],b.inputs['Metallic']); bu=N.nodes.new('ShaderNodeBump'); bu.inputs['Distance'].default_value=.02; bu.inputs['Strength'].default_value=.8; L.new(tm.outputs[0],bu.inputs['Height']); L.new(bu.outputs[0],b.inputs['Normal']); p.data.materials.append(m)
# filet et etoile sous le nom
def poly(P,z,ep,m):
    cu=bpy.data.curves.new('o','CURVE'); cu.dimensions='2D'; cu.fill_mode='BOTH'; cu.extrude=ep; cu.bevel_depth=.008; s=cu.splines.new('POLY'); s.points.add(len(P)-1)
    for q,(x,y) in zip(s.points,P): q.co=(x,y,0,1)
    s.use_cyclic_u=True; o=bpy.data.objects.new('o',cu); o.location=(0,0,z); cu.materials.append(m); sc.collection.objects.link(o)
y0=-1.02
for s in (-1,1): poly([(s*.34,y0),(s*.9,y0+.022),(s*3.3,y0),(s*.9,y0-.022)],.05,.03,ORM)
poly(et(0,y0,.20),.05,.04,OR); poly(et(0,y0,.10,math.pi/8),.10,.03,ORM)
def zone(loc,e,sz,col):
    l=bpy.data.lights.new('l','AREA'); l.energy=e; l.size=sz; l.color=col; o=bpy.data.objects.new('l',l); o.location=loc; d_=-np.array(loc)/np.linalg.norm(loc); from mathutils import Vector; o.rotation_euler=Vector(d_).to_track_quat('-Z','Y').to_euler(); sc.collection.objects.link(o)
w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.02,.022,.03,1)
ca=bpy.data.cameras.new('c'); ca.lens=46; o=bpy.data.objects.new('c',ca); o.location=(0,-1.9,8.6); o.rotation_euler=(math.radians(12.2),0,0); sc.collection.objects.link(o); sc.camera=o
sc.render.engine='CYCLES'; sc.cycles.samples=int(sys.argv[3]) if len(sys.argv)>3 else 48; sc.cycles.use_denoising=True; sc.render.resolution_x=W; sc.render.resolution_y=H; sc.view_settings.view_transform='Standard'; sc.render.image_settings.file_format='PNG'
def nettoie():
    for o in [o for o in sc.objects if o.type=='LIGHT']: bpy.data.objects.remove(o)
PA=[('0',[((0,-5.2,3.2),300,2.2,(1,.80,.55)),((0,3.4,9.5),300,1.6,(1,.93,.84)),((5,1.5,1.9),60,.8,(.62,.8,1))])]+[(str(n+1),[((x,2.5,2.1),230,.8,(1,.86,.66))]) for n,x in enumerate((-5.6,-2.8,0.,2.8,5.6))]
for nom,L_ in PA:
    nettoie(); [zone(*l) for l in L_]; w.node_tree.nodes['Background'].inputs[1].default_value=1. if nom=='0' else 0.; sc.view_settings.exposure=-1.; sc.render.filepath='/tmp/gen/p'+nom+'.png'; bpy.ops.render.render(write_still=True); print('PASSE',nom,flush=True)
