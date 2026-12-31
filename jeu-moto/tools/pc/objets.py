# Superette, robe, enseigne Naftal et telephone M32 : fichiers bruts (dump.py) -> glb allege (simplification meshoptimizer, JPEG integres)
import numpy as np,json,struct,io,sys
from PIL import Image
import meshoptimizer as mo, ctypes as ct
from meshoptimizer import simplifier as _sm
_f=_sm.lib.meshopt_simplifyWithAttributes; _u=ct.c_void_p; _z=ct.c_size_t; _f.argtypes=[_u,_u,_z,_u,_z,_z,_u,_z,_u,_z,_u,_z,ct.c_float,ct.c_uint,_u]; _f.restype=_z
R='/home/claude/work/veh/%s/'; OUT='/home/claude/pc/models/'
def lin(c): return [float(x) for x in c]
def charge(k): z=np.load(R%k+'raw.npz'); return z['V'].reshape(-1,3,3),z['N'].reshape(-1,3,3),z['U'].reshape(-1,3,2),z['M'],z['O'],json.load(open(R%k+'info.json'))
def soude(V,N,U,ratio,err,wt=.3):
    P=V.reshape(-1,3).astype('f4'); n=N.reshape(-1,3).astype('f4'); u=U.reshape(-1,2).astype('f4'); K=np.c_[np.round(P*2000),np.round(n*(8 if wt>.1 else .4)),np.round(u*(1024 if wt>.1 else 64))]; _,i,inv=np.unique(K,axis=0,return_index=True,return_inverse=True); P,n,u=P[i],n[i],u[i]; ix=inv.reshape(-1).astype(np.uint32)
    if ratio<1 and len(ix)>90:
        d=np.zeros_like(ix); c=mo.simplify_with_attributes(d,ix,P.copy(order='C'),np.c_[n,u].astype('f4').copy(order='C'),np.array([wt,wt,wt,.4,.4],'f4'),target_index_count=int(len(ix)*ratio)//3*3,target_error=err,options=mo.SIMPLIFY_ERROR_ABSOLUTE|mo.SIMPLIFY_PRUNE); ix=d[:c]
    q,inv=np.unique(ix,return_inverse=True); return P[q],n[q],u[q],inv.astype('<u4')
def glb(f,noeuds,mats,imgs):
    B=bytearray(); bv=[]; ac=[]; J=dict(asset=dict(version='2.0'),scene=0,scenes=[dict(nodes=list(range(len(noeuds))))],nodes=[],meshes=[],materials=mats,samplers=[dict(wrapS=10497,wrapT=10497)],images=[],textures=[])
    def vue(b,tg=None):
        while len(B)%4: B.append(0)
        bv.append(dict(buffer=0,byteOffset=len(B),byteLength=len(b),**(dict(target=tg) if tg else {}))); B.extend(b); return len(bv)-1
    def a(x,t,ct,tg): d=dict(bufferView=vue(x.tobytes(),tg),componentType=ct,count=len(x),type=t); (t=='VEC3' and d.update(min=x.min(0).tolist(),max=x.max(0).tolist())); ac.append(d); return len(ac)-1
    nt=0
    for nm,pr in noeuds:
        ps=[]
        for (P,n,u,i),m in pr: nt+=len(i)//3; ps.append(dict(attributes=dict(POSITION=a(P.astype('<f4'),'VEC3',5126,34962),NORMAL=a(n.astype('<f4'),'VEC3',5126,34962),TEXCOORD_0=a(u.astype('<f4'),'VEC2',5126,34962)),indices=a(i,'SCALAR',5125,34963),material=m))
        J['meshes'].append(dict(name=nm,primitives=ps)); J['nodes'].append(dict(name=nm,mesh=len(J['meshes'])-1))
    for im in imgs: o=io.BytesIO(); im.save(o,'JPEG',quality=88); J['images'].append(dict(mimeType='image/jpeg',bufferView=vue(o.getvalue()))); J['textures'].append(dict(sampler=0,source=len(J['images'])-1))
    J=dict({k:v for k,v in J.items() if v!=[]},bufferViews=bv,accessors=ac,buffers=[dict(byteLength=len(B))]); j=json.dumps(J).encode(); j+=b' '*(-len(j)%4)
    while len(B)%4: B.append(0)
    open(OUT+f,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(j)+len(B))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(B),0x004E4942)+bytes(B)); print(f,nt,'triangles',round((28+len(j)+len(B))/1048576,1),'Mo')
def fait(k,f,perm,sc,off,groupes,ratio,err,coul={},taille=1024,garde=None):
    V,N,U,M,O,I=charge(k); 
    if garde is not None: g=garde(V,M,O,I); V,N,U,M=V[g],N[g],U[g],M[g]
    T=lambda a:np.stack([a[...,abs(p)-1]*np.sign(p) for p in perm],-1); lo=T(V).reshape(-1,3); c=np.array(off(lo.min(0),lo.max(0))); V=(T(V)-c)*sc; N=T(N); mats=[];imgs=[];tx={};no=[]
    for nm,fl in groupes:
        pr=[]
        for i,m in enumerate(I['mats']):
            q=M==i
            if not q.any() or not fl(m): continue
            inf=dict(I['info'].get(m,{})); inf.update(coul.get(m,{})); r=ratio(m,int(q.sum())); g=soude(V[q],N[q],U[q],r,err*(2 if r<.2 else 1),.02 if r<.2 else .3)
            if len(g[3])<3: continue
            if r<.2: print('  ',m,int(q.sum()),'->',len(g[3])//3)
            pb=dict(baseColorFactor=lin(inf.get('c',[.8,.8,.8,1])[:3])+[inf.get('a',1.)],metallicFactor=float(inf.get('m',0)),roughnessFactor=float(max(.04,inf.get('r',.6)))); d=dict(name=m,pbrMetallicRoughness=pb,doubleSided=bool(inf.get('ds',0)))
            t=inf.get('tx_c')
            if t:
                if t not in tx: tx[t]=len(imgs); im=Image.open(t).convert('RGB'); im.thumbnail((taille,taille)); imgs.append(im)
                pb['baseColorTexture']=dict(index=tx[t]); pb['baseColorFactor']=[1,1,1,1]
            if inf.get('em'): d['emissiveFactor']=inf['em']
            if inf.get('a',1.)<1: d['alphaMode']='BLEND'
            mats.append(d); pr.append((g,len(mats)-1))
        if pr: no.append((nm,pr))
    glb(f,no,mats,imgs)
RAY={'Material.002','Material.007','Material.019','Material.001','Material.003','Material.004','Material.005','Material.008','Material','Material.006','Material.010','Material.011','Material.017','Material.018','Material.024','Material.016','Material.020','Material.023','Material.015','Material.021','Material.022','Material.012','Material.013','Material.014'}
SOL={'Material.031','Material.037'}
fait('store','superette.glb',(2,3,1),.40,lambda a,b:(0,-.45,1.4),[('murs',lambda m:m not in RAY and m not in SOL),('rayons',lambda m:m in RAY)],lambda m,n:{'Material.004':.035,'Material.003':.12,'Material.008':.07,'Material.005':.16,'Material.034':.5,'Material.035':.5}.get(m,.6 if n>3000 else 1.),.02,
  {'Material.028':dict(c=[.62,.60,.56],r=.85),'Material.025':dict(c=[.25,.32,.33],a=.07,r=.04),'Material.032':dict(c=[.75,.73,.68],r=.8),'Material.033':dict(em=[1.,.86,.55]),'Material.034':dict(em=[1.,.04,.04],r=.4),'Material.035':dict(em=[.05,1.,.08],r=.4),'Material.009':dict(r=.25)})
if len(sys.argv)>1: sys.exit()
fait('robe','robe.glb',(-2,3,-1),.92,lambda a,b:((a[0]+b[0])/2,a[1],(a[2]+b[2])/2),[('robe',lambda m:1)],lambda m,n:.45,.002,{'SimBytes_PurpleVelvetDress':dict(ds=1,r=.75)},1024)
fait('naftal','naftal.glb',(1,3,-2),.40,lambda a,b:((a[0]+b[0])/2,a[1],(a[2]+b[2])/2),[('totem',lambda m:1)],lambda m,n:.22 if n>4000 else .7,.01)
fait('m32','m32.glb',(2,3,1),.159/1.7524,lambda a,b:(0,(a[1]+b[1])/2,(a[2]+b[2])/2),[('m32',lambda m:1)],lambda m,n:.35 if n>1500 else .8,.004,{},512,lambda V,M,O,I:V.reshape(-1,9)[:,[1,4,7]].min(1)>-.415)
