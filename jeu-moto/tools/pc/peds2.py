# conducteurs assis et agents des barrages (avatars Rocketbox) : poses par cinematique inverse, cuites pour le jeu
import bpy,sys,os,math,json,numpy as np
from mathutils import Matrix,Vector,Quaternion
src=open('/home/claude/work/peds.py').read().split('def bake(k):')[0]; exec(src)
B='Bip01 '
WHO.update({'pol':'Professions/Police_Male_01','gen':'Professions/Police_Male_01','brg':'Professions/Police_Male_02'})
def upd(): bpy.context.view_layer.update()
class Pose:
    def __init__(s,arm): s.a=arm; s.b=arm.pose.bones; s.W=arm.matrix_world.copy(); s.Wi=s.W.inverted()
    def m(s,n): return s.W@s.b[B+n].matrix
    def h(s,n): return s.m(n).translation.copy()
    def setw(s,n,M): s.b[B+n].matrix=s.Wi@M; upd()
    def rot(s,n,q,at=None):
        M=s.m(n); p=at or M.translation; s.setw(n,Matrix.Translation(p)@q.to_matrix().to_4x4()@Matrix.Translation(-p)@M)
    def arc(s,n,a,b): s.rot(n,a.normalized().rotation_difference(b.normalized()))
    def limb(s,a,b,c,t,pole):
        A=s.h(a); l0=(s.h(b)-A).length; l1=(s.h(c)-s.h(b)).length; d=t-A; L=min(max(d.length,.08),l0+l1-.004); d.normalize(); x=(l0*l0+L*L-l1*l1)/(2*L); y=math.sqrt(max(0,l0*l0-x*x)); p=(pole-d*pole.dot(d)).normalized(); K=A+d*x+p*y; T=A+d*L
        s.arc(a,s.h(b)-A,K-A)
        n1=(s.h(b)-A).cross(s.h(c)-s.h(b)); w=(K-A).cross(T-K); ax=(K-A).normalized()
        if n1.length>1e-3 and w.length>1e-3:
            u=n1-ax*n1.dot(ax); v=w-ax*w.dot(ax); an=u.angle(v); an=an if u.cross(v).dot(ax)>0 else -an; s.rot(a,Quaternion(ax,an))
        s.arc(b,s.h(c)-s.h(b),T-s.h(b))
    def hand(s,S,fd,pn,curl,thumb=.4):      # fd : direction des doigts ; pn : direction de la paume
        H=S+' Hand'; o=s.h(H); f=(s.h(S+' Finger2')-o).normalized(); k=(s.h(S+' Finger1')-s.h(S+' Finger4')).normalized(); sg=1 if S=='R' else -1
        p=k.cross(f).normalized()*sg      # normale de la paume (verifiee au rendu)
        k0=f.cross(p); A=Matrix((f,p,k0)).transposed(); fd=fd.normalized(); pn=(pn-fd*pn.dot(fd)).normalized(); C=Matrix((fd,pn,fd.cross(pn))).transposed(); s.rot(H,(C@A.inverted()).to_quaternion())
        k=fd.cross(pn).normalized()
        for i in range(1,5):
            for j,c in enumerate(curl):
                n=S+' Finger%d%s'%(i,['','1','2'][j])
                if B+n in s.b: s.rot(n,Quaternion(k,c))
        for j in range(3):
            n=S+' Finger0'+['','1','2'][j]
            if B+n in s.b: s.rot(n,Quaternion(fd,0 if j==0 else thumb*sg*-.6))
# repere de la personne : droite = -X, haut = +Z, avant = -Y
def V3(r,u,f): return Vector((-r,-f,u))
def clip(arm,aa,fr):
    S=bpy.context.scene; S.frame_set(int(fr),subframe=fr-int(fr))
    for b in arm.pose.bones:
        o=aa.pose.bones.get(b.name)
        if o is None: b.matrix_basis=Matrix(); continue
        des=(o.parent.matrix.inverted()@o.matrix) if o.parent else o.matrix.copy()
        rl=(b.bone.parent.matrix_local.inverted()@b.bone.matrix_local) if b.bone.parent else b.bone.matrix_local.copy()
        tr=rl.to_translation() if o.parent else des.to_translation(); b.matrix_basis=rl.inverted()@(Matrix.Translation(tr)@des.to_3x3().normalized().to_4x4())
    upd()
def base_of(ms):
    base=[]
    for m in ms:
        me=m.data; me.calc_loop_triangles(); nt=len(me.loop_triangles); L=np.empty(nt*3,np.int32); me.loop_triangles.foreach_get('loops',L); vi=np.empty(nt*3,np.int32); me.loop_triangles.foreach_get('vertices',vi); mi=np.empty(nt,np.int32); me.loop_triangles.foreach_get('material_index',mi)
        u=np.empty(len(me.loops)*2,np.float32); me.uv_layers.active.uv.foreach_get('vector',u); u=u.reshape(-1,2)[L]; key=np.c_[np.repeat(mi,3),vi,np.round(u*8192)].astype(np.int64); _,f,inv=np.unique(key,axis=0,return_index=True,return_inverse=True)
        base.append((m,vi[f],u[f],inv.reshape(-1,3),mi,[s.material.name for s in m.material_slots]))
    return base
def snap(base):
    pp=[];nn=[]; dg=bpy.context.evaluated_depsgraph_get()
    for m,vi,u,ix,mi,mn in base:
        e=m.evaluated_get(dg); me=e.to_mesh(); co=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',co); no=np.empty(len(me.vertices)*3,np.float32); me.vertex_normals.foreach_get('vector',no); W=np.array(m.matrix_world); q=co.reshape(-1,3)@W[:3,:3].T+W[:3,3]; r=no.reshape(-1,3)@W[:3,:3].T; r/=np.maximum(1e-9,np.linalg.norm(r,axis=1,keepdims=True)); pp.append(q[vi]); nn.append(r[vi]); e.to_mesh_clear()
    P=np.concatenate(pp); N=np.concatenate(nn); f=lambda a: np.stack([-a[:,0],a[:,2],a[:,1]],-1)      # avant vers -Z, haut +Y
    return f(P),f(N)
def G3(v): return [-v.x,v.z,v.y]
def scene(k,anim):
    bpy.ops.wm.read_factory_settings(use_empty=True); w=WHO[k]; n=w.split('/')[1]; av=imp(get(f'Assets/Avatars/{w}/Export/{n}.fbx')); arm=[o for o in av if o.type=='ARMATURE'][0]; ms=[o for o in av if o.type=='MESH']
    ao=imp(get(find(anim))); aa=[o for o in ao if o.type=='ARMATURE'][0]; return w,arm,ms,aa
def vue(n,at,r=2.6,az=(20,-60)):      # controle : rendu argile
    S=bpy.context.scene; S.render.engine='CYCLES'; S.cycles.device='CPU'; S.cycles.samples=6; S.cycles.use_denoising=False; S.render.resolution_x=360; S.render.resolution_y=420
    if 'c' not in bpy.data.objects:
        W=bpy.data.worlds.new('w'); S.world=W; W.use_nodes=True; W.node_tree.nodes['Background'].inputs[0].default_value=(.8,.85,.95,1); L=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN')); L.data.energy=2.5; L.rotation_euler=(-.8,.4,0); S.collection.objects.link(L); C=bpy.data.objects.new('c',bpy.data.cameras.new('c')); S.collection.objects.link(C); S.camera=C
        for o in S.objects:
            if o.type=='MESH' and not o.find_armature(): o.hide_render=True
    C=bpy.data.objects['c']
    for i,a in enumerate(az):
        d=Vector((-math.sin(math.radians(a)),-math.cos(math.radians(a)),.12)); C.location=at+d*r; C.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); S.render.filepath=f'/home/claude/work/sv/{n}_{i}.png'; bpy.ops.render.render(write_still=True)
VUE=os.environ.get('VUE')
def uvs(base):
    U=np.concatenate([b[2] for b in base]); off=np.cumsum([0]+[len(b[1]) for b in base]); I=np.concatenate([b[3]+off[i] for i,b in enumerate(base)]); MI=np.concatenate([b[4]+100*i for i,b in enumerate(base)]); names={int(100*i+j):n for i,b in enumerate(base) for j,n in enumerate(b[5])}
    u=U.copy(); vm=np.zeros(len(U),int); vm[I.reshape(-1)]=np.repeat(MI,3)
    for j,nme in names.items():
        q=vm==j; a=np.clip(U[q],0,1)
        if '_body' in nme: u[q]=np.c_[a[:,0]*.5,1-a[:,1]]
        elif '_head' in nme: u[q]=np.c_[.5+a[:,0]*.25,(1-a[:,1])*.5]
        elif 'helmet' in nme: u[q]=np.c_[.75+a[:,0]*.25,.5+(1-a[:,1])*.5]
        elif 'pistol' in nme or 'glass' in nme: u[q]=np.c_[.5+a[:,0]*.25,.5+(1-a[:,1])*.5]
        else: u[q]=np.c_[.75+a[:,0]*.25,(1-a[:,1])*.5]
    return u,I,np.array([('opacity' in names[int(m)]) for m in MI]),names
def driver(k):
    fem=k[0]=='f' or k=='bf1'; w,arm,ms,aa=scene(k,('f' if fem else 'm')+'_sit_chair_idle_neutral_01.max.fbx'); base=base_of(ms); clip(arm,aa,aa.animation_data.action.frame_range[0]+5); p=Pose(arm); hip=p.h('Pelvis')
    # dossier incline, tete droite, mains sur le volant a 9 h 15
    X=Vector((1,0,0)); up=p.h('Neck')-hip; cur=math.atan2(up.y,up.z); p.rot('Spine',Quaternion(X,-(math.radians(17)-cur))) ; hd=p.h('Head')
    up=p.h('Neck')-hip; print('  ',k,'inclinaison',round(math.degrees(math.atan2(up.y,up.z)),1))
    p.rot('Neck',Quaternion(X,math.radians(11)))
    c=hip+V3(0,.33,.47); r=.185; nrm=V3(0,.42,-.9).normalized(); wu=V3(0,.9,.42).normalized()
    for S,sg in (('R',1),('L',-1)):
        g=c+V3(sg,0,0)*r+wu*.03; fd=(V3(-sg*.15,0,0)-nrm*.75+wu*.62).normalized(); pn=V3(-sg,0,0)
        p.limb(S+' UpperArm',S+' Forearm',S+' Hand',g-fd*.085-pn*.03,V3(sg*.55,-.8,-.1)); p.hand(S,fd,pn,(.75,1.0,.6))
        p.limb(S+' Thigh',S+' Calf',S+' Foot',hip+V3(sg*.15,-.20,.80),V3(sg*.25,.9,.2))
    if VUE: vue(k,hip+Vector((0,-.2,.25)),1.9)
    P,N=snap(base); h=np.array(G3(hip)); P-=h; u,I,hair,names=uvs(base); y=P[:,1]; keep=~((y[I]<-.30).all(1)); I=I[keep]; hair=hair[keep]
    with open(O+'d_'+k+'.drv','wb') as fh: np.array([len(P),(~hair).sum(),hair.sum()],np.int32).tofile(fh); P.astype('<f4').tofile(fh); N.astype('<f4').tofile(fh); u.astype('<f4').tofile(fh); I[~hair].astype('<i4').tofile(fh); I[hair].astype('<i4').tofile(fh)
    print('  ',k,'tri',len(I),'taille',P.min(0).round(2),P.max(0).round(2),'volant',np.round(np.array(G3(c))-h,2))
def recolor(a,k):
    f=a[...,:3].astype(float)/255; mx=f.max(2); mn=f.min(2); L=f@[.3,.59,.11]; blue=np.clip((f[...,2]-f[...,0]-.05)/.08,0,1)[...,None]
    if k=='pol': t=np.stack([L*.50,L*.74,L*1.10],-1)*1.08
    else: t=np.stack([L*.50,L*.60,L*.36],-1)*.92      # vert gendarmerie
    return (np.clip(f*(1-blue)+t*blue,0,1)*255).astype('u1')
def officer(k):
    w,arm,ms,aa=scene(k,'m_idle_neutral_01.max.fbx'); base=base_of(ms); fr=aa.animation_data.action.frame_range; F=[];Nn=[]; p=Pose(arm); info={}
    NG,NI=16,6
    for i in range(NG+NI):
        ges=i<NG; j=i if ges else i-NG; clip(arm,aa,fr[0]+(fr[1]-fr[0])*(j/16 if ges else j/NI)*.5); hip=p.h('Pelvis'); fx=Vector((hip.x,hip.y,0)); q=lambda r,u,f: fx+V3(r,u,f)
        if ges and j<8:      # STOP : bras droit tendu, paume vers les voitures
            s_=math.sin(j/8*2*math.pi); p.limb('R UpperArm','R Forearm','R Hand',q(.24,1.46+.012*s_,.50),V3(.7,-.7,0)); p.hand('R',V3(0,1,.10),V3(0,0,1),(.05,.05,.05),.1)
        elif ges:      # AVANCEZ : l'avant-bras balaie devant la poitrine
            t=(1-math.cos((j-8)/8*2*math.pi))/2; p.limb('R UpperArm','R Forearm','R Hand',q(.46-.44*t,1.26+.10*math.sin(t*math.pi),.36+.08*math.sin(t*math.pi)),V3(.8,-.6,-.1)); p.hand('R',V3(-.55+.2*t,.35,.75),V3(-1,.1,-.2),(.12,.15,.1),.1)
        else:      # arme en bandouliere, canon vers le bas a gauche
            br=.006*math.sin(j/NI*2*math.pi); gr=q(.13,1.10+br,.23); d=V3(-.80,-.42,.36).normalized(); lo=.30 if k!='pol' else .27; fo=gr+d*lo+V3(0,.055,0)
            p.limb('R UpperArm','R Forearm','R Hand',gr+V3(.075,-.01,-.055),V3(.8,-.5,-.45)); p.hand('R',V3(-.75,-.12,.62),V3(-.45,.25,-.85),(.85,1.0,.6))
            p.limb('L UpperArm','L Forearm','L Hand',fo+V3(-.075,-.055,-.05),V3(-.8,-.6,-.2)); p.hand('L',V3(.55,.30,.75),V3(.35,.80,-.45),(.75,.95,.6))
            if j==0: info=dict(grip=gr-fx,dir=d)
        if VUE and i in (0,12,16): vue(f'{k}{i}',fx+Vector((0,-.1,.95)),3.4)
        a,b=snap(base); a-=np.array([-fx.x,0,fx.y]); F.append(a); Nn.append(b)
    P=np.array(F); Nn=np.array(Nn); P[...,1]-=np.quantile(P[...,1].min(1),.3); u,I,hair,names=uvs(base); nv=len(u); rows=-(-nv//1024); nf=len(P)
    if k=='brg': I=I[~hair]; hair=hair[~hair]
    pt=np.zeros((nf,rows*1024,4),np.float16); pt[:,:nv,:3]=P; nt=np.full((nf,rows*1024,3),128,np.uint8); nt[:,:nv]=np.clip(Nn*127+128,0,255)
    with open(O+k+'.bin','wb') as fh: np.array([nv,(~hair).sum(),hair.sum(),rows,NG,NI],np.int32).tofile(fh); P[NG].astype('<f4').tofile(fh); Nn[NG].astype('<f4').tofile(fh); u.astype('<f4').tofile(fh); I[~hair].astype('<i4').tofile(fh); I[hair].astype('<i4').tofile(fh); pt.astype('<f2').tofile(fh); nt.tofile(fh)
    json.dump(dict(grip=G3(info['grip']),dir=G3(info['dir'])),open(O+k+'_arme.json','w')); print('  ',k,'sommets',nv,'tri',len(I),P[NG].min(0).round(2),P[NG].max(0).round(2),names,G3(info['grip']))
    d=f'Assets/Avatars/{w}/Textures/'; pre=sorted({os.path.basename(l).split('_body_')[0] for l in FL if l.startswith(d) and '_body_color' in l})[0]
    for kind in('color','normal'):
        A=Image.new('RGBA',(2048,1024),(128,128,255,255) if kind=='normal' else (0,0,0,255))
        for part,box in (('body',(0,0,1024,1024)),('head',(1024,0,1536,512)),('opacity',(1536,0,2048,512)),('equipment',(1536,0,2048,512)),('pistol',(1024,512,1536,1024)),('helmet',(1536,512,2048,1024))):
            if k=='brg' and part=='opacity': continue
            f=d+f'{pre}_{part}_{kind}.tga'
            if f not in FL: continue
            im=Image.open(get(f)).convert('RGBA')
            if kind=='color' and k=='gen' and part=='head': a=np.asarray(im).copy(); a[...,:3]=recolor(a,k); im=Image.fromarray(a)
            if kind=='color' and k!='brg' and part=='body':
                from PIL import ImageDraw
                a=np.asarray(im).copy(); a[...,:3]=recolor(a,k); im=Image.fromarray(a); W_=im.size[0]; dr=ImageDraw.Draw(im); x0,y0,x1,y1=[int(v*W_) for v in (.108,.505,.172,.548)]; dr.rectangle([x0,y0,(x0+x1)//2,y1],fill=(0,98,51,255)); dr.rectangle([(x0+x1)//2,y0,x1,y1],fill=(240,240,240,255)); c=((x0+x1)/2,(y0+y1)/2); r=(y1-y0)*.28; dr.ellipse([c[0]-r,c[1]-r,c[0]+r,c[1]+r],fill=(210,16,52,255)); dr.ellipse([c[0]-r*.45,c[1]-r*.75,c[0]+r*1.15,c[1]+r*.75],fill=(240,240,240,255)); dr.ellipse([c[0]+r*.1,c[1]-r*.3,c[0]+r*.7,c[1]+r*.3],fill=(210,16,52,255))
            A.paste(im.resize((box[2]-box[0],box[3]-box[1]),Image.LANCZOS),box[:2])
        A.save(O+f'{k}_{kind}.png')
for k in sys.argv[1:]:
    if k in('pol','gen','brg'): officer(k)
    else: driver(k)
