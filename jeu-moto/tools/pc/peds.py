# passants : maillage + animation de marche cuite en texture (positions et normales par image)
import bpy,sys,os,math,subprocess,numpy as np
from PIL import Image
from mathutils import Matrix
G='/home/claude/dl/rb/r'; T='/home/claude/work/rb/'; O='/home/claude/work/pedraw/'; os.makedirs(O,exist_ok=True); os.makedirs(T,exist_ok=True)
FL=[l.strip() for l in open('/tmp/rb.txt')]
def get(p):
    f=T+os.path.basename(p)
    if not os.path.exists(f): open(f,'wb').write(subprocess.run(['git','-C',G,'show','HEAD:'+p],capture_output=True).stdout)
    return f
WHO={'m02':'Adults/Male_Adult_02','m05':'Adults/Male_Adult_05','m07':'Adults/Male_Adult_07','m08':'Adults/Male_Adult_08','m10':'Adults/Male_Adult_10','m13':'Adults/Male_Adult_13','m15':'Adults/Male_Adult_15','m20':'Adults/Male_Adult_20','b07':'Professions/Business_Male_07','f06':'Adults/Female_Adult_06','f09':'Adults/Female_Adult_09','f14':'Adults/Female_Adult_14','f10':'Adults/Female_Adult_10','bf1':'Professions/Business_Female_01'}
WALK={'m':'Assets/Animations/all_animations_max_motextr_xy/m_walk_neutral_01.max.fbx','f':'Assets/Animations/all_animations_max_motextr_xy/f_walk_neutral_01.max.fbx'}
IDLE={}
def find(s):
    r=[l for l in FL if s in l]; return r[0] if r else None
def imp(f):
    a=set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=f,automatic_bone_orientation=False); return [o for o in bpy.data.objects if o not in a]
def bake(k):
    bpy.ops.wm.read_factory_settings(use_empty=True); w=WHO[k]; n=w.split('/')[1]; fem='Female' in w
    av=imp(get(f'Assets/Avatars/{w}/Export/{n}.fbx')); arm=[o for o in av if o.type=='ARMATURE'][0]; ms=[o for o in av if o.type=='MESH']
    clips=[]
    for c,(p,nf) in {'marche':(WALK['f' if fem else 'm'],16),'debout':(find(('f' if fem else 'm')+'_idle_neutral_01.max.fbx'),6)}.items():
        ao=imp(get(p)); aa=[o for o in ao if o.type=='ARMATURE'][0]; act=aa.animation_data.action; clips.append((c,act,nf,aa))
    print('##',k,[m.name for m in ms],[(c,a.frame_range[:]) for c,a,*_ in clips])
    dg=bpy.context.evaluated_depsgraph_get(); S=bpy.context.scene
    # sommets eclates par (sommet, uv) et par matiere
    data=dict(names=[],frames=[]); base=[]
    for m in ms:
        me=m.data; me.calc_loop_triangles(); nt=len(me.loop_triangles); L=np.empty(nt*3,np.int32); me.loop_triangles.foreach_get('loops',L); vi=np.empty(nt*3,np.int32); me.loop_triangles.foreach_get('vertices',vi); mi=np.empty(nt,np.int32); me.loop_triangles.foreach_get('material_index',mi)
        u=np.empty(len(me.loops)*2,np.float32); me.uv_layers.active.uv.foreach_get('vector',u); u=u.reshape(-1,2)[L]; key=np.c_[np.repeat(mi,3),vi,np.round(u*8192)].astype(np.int64); _,f,inv=np.unique(key,axis=0,return_index=True,return_inverse=True)
        base.append((m,vi[f],u[f],inv.reshape(-1,3),mi,[s.material.name for s in m.material_slots]))
    P=[];Nn=[];cnt=[]
    for c,act,nf,aa in clips:
        f0,f1=act.frame_range; cnt.append(nf)
        for i in range(nf):
            fr=f0+(f1-f0)*i/nf; S.frame_set(int(fr),subframe=fr-int(fr))
            for b in arm.pose.bones:
                o=aa.pose.bones.get(b.name)
                if o is None: b.matrix_basis=Matrix(); continue
                des=(o.parent.matrix.inverted()@o.matrix) if o.parent else o.matrix.copy()
                rl=(b.bone.parent.matrix_local.inverted()@b.bone.matrix_local) if b.bone.parent else b.bone.matrix_local.copy()
                tr=rl.to_translation() if o.parent else des.to_translation()
                b.matrix_basis=rl.inverted()@(Matrix.Translation(tr)@des.to_3x3().normalized().to_4x4())
            bpy.context.view_layer.update(); pp=[];nn=[]
            for m,vi,u,ix,mi,mn in base:
                e=m.evaluated_get(bpy.context.evaluated_depsgraph_get()); me=e.to_mesh(); co=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',co); no=np.empty(len(me.vertices)*3,np.float32); me.vertex_normals.foreach_get('vector',no); W=np.array(m.matrix_world); q=co.reshape(-1,3)@W[:3,:3].T+W[:3,3]; r=no.reshape(-1,3)@W[:3,:3].T; r/=np.maximum(1e-9,np.linalg.norm(r,axis=1,keepdims=True)); pp.append(q[vi]); nn.append(r[vi]); e.to_mesh_clear()
            P.append(np.concatenate(pp)); Nn.append(np.concatenate(nn))
    P=np.array(P); Nn=np.array(Nn); P=np.stack([P[...,0],P[...,2],-P[...,1]],-1); Nn=np.stack([Nn[...,0],Nn[...,2],-Nn[...,1]],-1)
    U=np.concatenate([b[2] for b in base]); off=np.cumsum([0]+[len(b[1]) for b in base]); I=np.concatenate([b[3]+off[i] for i,b in enumerate(base)]); MI=np.concatenate([b[4]+100*i for i,b in enumerate(base)]); names={int(100*i+j):n for i,b in enumerate(base) for j,n in enumerate(b[5])}
    # recentre : le corps marche sur place
    walk=P[:cnt[0]]; hipz=walk.mean(1)[:,2]; P[:cnt[0],:,2]-=hipz[:,None]-hipz.mean(); P[:,:,0]-=np.median(P[0,:,0]); c0=np.median(P[0,:,2]); P[:,:,2]-=c0; 
    for a_,b_ in ((0,cnt[0]),(cnt[0],cnt[0]+cnt[1])):      # redresse le corps : la tete au-dessus des appuis
        Q=P[a_:b_]; hy=Q[0,:,1].max(); hd=Q[:,Q[0,:,1]>hy-.2,2].mean(); lowz=np.mean([Q[i][Q[i][:,1]<Q[i][:,1].min()+.05][:,2].mean() for i in range(len(Q))]); th=math.atan2(hd-lowz,hy)-.05; c_,s_=math.cos(th),math.sin(th)
        for X in (P,Nn): y=X[a_:b_,:,1].copy(); z_=X[a_:b_,:,2].copy(); X[a_:b_,:,1]=y*c_+z_*s_; X[a_:b_,:,2]=z_*c_-y*s_
        P[a_:b_,:,1]-=np.quantile(P[a_:b_,:,1].min(1),.3)
    low=P[:cnt[0]]; fz=np.array([low[i][low[i][:,1]<.06][:,2] for i in range(1)][0]) if False else None
    sp=max(np.ptp(low[i][low[i][:,1]<.12][:,2]) for i in range(cnt[0])); ln=(clips[0][1].frame_range[1]-clips[0][1].frame_range[0])/30.
    print('   sommets',P.shape,'tri',len(I),'taille',P[0].min(0).round(2),P[0].max(0).round(2),'ecart pieds',round(float(sp),2),'duree',round(ln,2),names)
    # export brut pour Godot : une face vers -Z, atlas de texture, positions 16 bits par image
    P[...,0]*=-1; P[...,2]*=-1; Nn[...,0]*=-1; Nn[...,2]*=-1
    u=U.copy(); vm=np.zeros(len(U),int); 
    for j,t in enumerate(I): vm[t]=MI[j]
    for j,nme in names.items():
        q=vm==j; a=np.clip(U[q],0,1)
        if '_body' in nme: u[q]=np.c_[a[:,0]*.5,1-a[:,1]]
        elif '_head' in nme: u[q]=np.c_[.5+a[:,0]*.25,(1-a[:,1])*.5]
        else: u[q]=np.c_[.75+a[:,0]*.25,(1-a[:,1])*.5]
    hair=np.array([('opacity' in names[int(m)]) for m in MI]); nv=len(u); rows=-(-nv//1024); nf=len(P); pt=np.zeros((nf,rows*1024,4),np.float16); pt[:,:nv,:3]=P; nt_=np.full((nf,rows*1024,3),128,np.uint8); nt_[:,:nv]=np.clip(Nn*127+128,0,255)
    with open(O+k+'.bin','wb') as fh:
        np.array([nv,(~hair).sum(),hair.sum(),rows,cnt[0],cnt[1]],np.int32).tofile(fh); P[0].astype('<f4').tofile(fh); Nn[0].astype('<f4').tofile(fh); u.astype('<f4').tofile(fh); I[~hair].astype('<i4').tofile(fh); I[hair].astype('<i4').tofile(fh); pt.astype('<f2').tofile(fh); nt_.tofile(fh)
    np.savez(O+k+'.npz',P=P.astype('f4'),N=Nn.astype('f4'),U=U,I=I,MI=MI,cnt=cnt,sp=sp,ln=ln); 
    # atlas : corps a gauche, tete a droite, cheveux dessous
    d=f'Assets/Avatars/{w}/Textures/'; pre=sorted({os.path.basename(l).split('_body_')[0] for l in FL if l.startswith(d) and '_body_color' in l})[0]
    for kind in('color','normal'):
        A=Image.new('RGBA',(2048,1024),(128,128,255,255) if kind=='normal' else (0,0,0,255))
        for part,box in (('body',(0,0,1024,1024)),('head',(1024,0,1536,512)),('opacity',(1536,0,2048,512))):
            p=d+f'{pre}_{part}_{kind}.tga'
            if p in FL: im=Image.open(get(p)).convert('RGBA'); A.paste(im.resize((box[2]-box[0],box[3]-box[1]),Image.LANCZOS),box[:2])
        A.save(O+f'{k}_{kind}.png')
    import json; json.dump(dict(names=names,pre=pre),open(O+k+'.json','w'))
for k in sys.argv[1:]: bake(k)
