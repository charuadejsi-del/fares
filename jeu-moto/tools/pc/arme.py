# armes et telephone : canon vers -Z, poignee a l'origine, couleurs par sommet (ou texture), allegees
import bpy,sys,json,numpy as np
sys.path.insert(0,'/home/claude/work'); src=open('/home/claude/work/veh_sheet2.py').read().split("k=sys.argv[1]")[0]; exec(src)
import meshoptimizer as mo
from PIL import Image
from veh import glb,srgb,lin
U2='/home/claude/work/up2/'
#      avant blender, longueur m, budget, albedo, rugosite, metal
D={'ak':('-Y',.87,3200,U2+'ak/textures/ak47_Albedo.png'),'fort':('+X',.62,3200,U2+'fort/textures/fort_230_low_new_tri_scalefix_new_new_4k_BaseColor.png'),'glock':('-X',.20,900,U2+'glock/textures/pistol_basecolor_1.png')}
for k in sys.argv[1:]:
    f,L,bud,tx=D[k]; load(P[k]); V=[];U=[];I=[]; n0=0
    for o in bpy.context.scene.objects:
        if o.type!='MESH': continue
        me=o.data; me.calc_loop_triangles(); W=np.array(o.matrix_world); co=np.array([v.co[:] for v in me.vertices]); co=co@W[:3,:3].T+W[:3,3]
        for t in me.loop_triangles: V+=[co[i] for i in t.vertices]; U+=[me.uv_layers.active.data[l].uv[:] for l in t.loops]
    V=np.array(V);U=np.array(U); R={'-Y':np.diag([-1.,-1,1]),'+X':np.array([[0,-1,0],[1,0,0],[0,0,1.]]),'-X':np.array([[0,1,0],[-1,0,0],[0,0,1.]])}[f]; G=np.array([[1,0,0],[0,0,1],[0,-1,0.]])@R; V=V@G.T; lo,hi=V.min(0),V.max(0); s=L/(hi[2]-lo[2]); V=(V-(lo+hi)/2)*s
    # poignee : partie basse la plus en arriere (hors crosse)
    im=np.asarray(Image.open(tx).convert('RGB').resize((1024,1024)))/255.; key=np.round(V/1e-5).astype(np.int64); _,fi,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.reshape(-1); d=np.zeros(len(inv),np.uint32); m=mo.simplify(d,inv.astype(np.uint32),V[fi].astype('f4'),target_index_count=bud*3,target_error=.02); ix=d[:m]
    P3=V[fi][ix]; uv=U[fi][ix]; T=P3.reshape(-1,3,3); fn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); fn/=np.maximum(1e-12,np.linalg.norm(fn,axis=1,keepdims=True)); N=np.repeat(fn,3,0); vn=np.zeros((len(fi),3)); np.add.at(vn,ix,N); vn/=np.maximum(1e-9,np.linalg.norm(vn,axis=1,keepdims=True)); q=(vn[ix]*N).sum(1)>.8; N[q]=vn[ix][q]
    c=im[np.clip(((1-uv[:,1]%1)*1024).astype(int),0,1023),np.clip((uv[:,0]%1*1024).astype(int),0,1023)]; c=c.reshape(-1,3,3).mean(1).repeat(3,0); cc=np.c_[c,np.ones(len(c))]; dark=c.max(1)<.35
    rm=np.where(dark[:,None],[.42,.5],[.45,.0]); g={'ak':(0,-.055,.135),'fort':(0,-.06,.02),'glock':(0,-.05,.05)}[k]; P3=P3-np.array(g)
    kk=np.c_[np.round(P3*1e5),np.round(N*200),np.round(cc*255)].astype(np.int64); _,f2,iv=np.unique(kk,axis=0,return_index=True,return_inverse=True)
    glb(f'/home/claude/pc/models/{k}.glb',[dict(name='op',v=P3[f2],n=N[f2],uv=rm[f2],uv2=np.zeros((len(f2),2)),c=cc[f2],i=iv.reshape(-1,3))],k); print('##',k,'tri',len(ix)//3,'taille',(hi-lo)*s,'min',P3.min(0).round(3),'max',P3.max(0).round(3))
