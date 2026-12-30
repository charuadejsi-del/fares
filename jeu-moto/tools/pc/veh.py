# Dzair Moto : prepare un vehicule (retire l'invisible, separe les roues, 3 niveaux de detail, un GLB par niveau)
import numpy as np, json, sys, os, struct, trimesh, math
import meshoptimizer as mo
from trimesh.ray.ray_pyembree import RayMeshIntersector
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
W='/home/claude/work/veh/'
#  front : direction de l'avant dans le modele source ; L : longueur reelle (m)
C={
 'logan':dict(front='+X',L=4.35,tex={'exterior':0,'exterior_transparent':0,'interior':4},glass=['exterior_transparent'],bud=(21000,9000,1900)),
 'golf4':dict(front='-Y',L=4.15,sx=.86,atlas=1,glass=['Extra21Mtl','Extra20141Mtl'],bud=(33000,9000,1900)),
 'skoda':dict(front='+Y',L=4.36,tex={'Material.003':5,'Default_OBJ':6,'Material.004':6,'Material.006':10},glass=['Default_OBJ_041'],bud=(46000,10000,2200),pick='near',col={'Material.014 doo':(.8,.8,.8),'tyre':(.03,.03,.03),'chair_inner_map':(.06,.06,.06),'inner__map':(.07,.07,.07),'door_inner_map':(.06,.06,.06)},rgh={'tyre':.85,'plastic':.55,'Material.014':.25,'Material.003':.22,'Default_OBJ':.22,'Material.004':.22,'Material.006':.22},met={'plastic':0,'tyre':0,'chair_inner_map':0,'inner__map':0,'door_inner_map':0,'BAD_L':.3}),
 'rv':dict(front='-Y',L=4.64,paint=['CarPaint'],glass=['Windows','D_glass','Glass_Light','red_glass'],pal=1,bud=(50000,10000,2200)),
 'sav':dict(front='+Y',L=4.47,paint=['CarPaint'],glass=['Windows','STR_Glass','Glass_Light','red_glass'],pal=1,bud=(46000,10000,2200),drop=['Shadow']),
 'vanhool':dict(front='-X',L=11.9,tex={'Material.011':0,'Material.069':0,'Material.070':1,'Material.074':2},wo='^Object_49',bud=(42000,11000,2600)),
 'ambu':dict(front='-Y',L=5.95,tex={'55':0,'Material.047':0,'Material.050':1},wo='^mesh1(0|7|6.*)$',bud=(50000,11000,2400)),
 'police':dict(front='-Y',L=4.76,tex={'Material.007':3,'bodyParts':0,'v_interior':4,'tirel':9,'paint.002':8,'Material.005':7,'Untitled66_20261024131542':11},wo=r'^w[fr][lr]_',bud=(50000,11000,2400)),
 'patrol':dict(front='-Y',L=5.05,tex={'carpaint':0},drop=['material_0'],wo=r'^Object_(37\.001|6\.002|68|69|72|73|65|67|33|36|6|48)$',level=1,bud=(48000,11000,2400)),
 'bri':dict(front='-Y',L=4.87,tex={'Material.051':0,'Material.014':0},wo=r'^Wheel_dirt(\.00[234])?$',dropo=r'^(Wheel_dirt\.001|Object_682\.004|Object_700|Object_706|Object_704x)$',bud=(60000,18000,5000)),
 'symbol':dict(front='-Y',L=4.35,paint=['Material.001'],wo=r'\.03[2456]$',tex={'Material.030':0},bud=(46000,10000,2200)),
 'toyota':dict(front='-Y',L=7.0,tex={'Material.019':0},bud=(48000,11000,2400)),
}
def srgb(c): c=np.clip(np.asarray(c,float),0,1); return np.where(c<=.0031308,c*12.92,1.055*c**(1/2.4)-.055)
def lin(c): c=np.asarray(c,float); return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def glb(path,surfs,name):
    bin_=b''; acc=[];bv=[];prims=[];mats=[]
    def add(a,typ,ct,target,mm=False):
        nonlocal bin_
        while len(bin_)%4: bin_+=b'\0'
        b=a.tobytes(); bv.append(dict(buffer=0,byteOffset=len(bin_),byteLength=len(b),target=target)); bin_+=b
        d=dict(bufferView=len(bv)-1,componentType=ct,count=len(a),type=typ)
        if mm: d['min']=[float(x) for x in a.min(0)]; d['max']=[float(x) for x in a.max(0)]
        if ct==5121: d['normalized']=True
        acc.append(d); return len(acc)-1
    for s in surfs:
        at=dict(POSITION=add(s['v'].astype('<f4'),'VEC3',5126,34962,True),NORMAL=add(s['n'].astype('<f4'),'VEC3',5126,34962),TEXCOORD_0=add(s['uv'].astype('<f4'),'VEC2',5126,34962),TEXCOORD_1=add(s['uv2'].astype('<f4'),'VEC2',5126,34962),COLOR_0=add(np.clip(s['c']*255+.5,0,255).astype('u1'),'VEC4',5121,34962))
        prims.append(dict(attributes=at,indices=add(s['i'].astype('<u4').reshape(-1),'SCALAR',5125,34963),material=len(mats))); mats.append(dict(name=s['name']))
    while len(bin_)%4: bin_+=b'\0'
    j=dict(asset=dict(version='2.0',generator='dzair-moto'),scene=0,scenes=[dict(nodes=[0])],nodes=[dict(mesh=0,name=name)],meshes=[dict(name=name,primitives=prims)],materials=mats,accessors=acc,bufferViews=bv,buffers=[dict(byteLength=len(bin_))])
    js=json.dumps(j).encode(); js+=b' '*((4-len(js)%4)%4)
    open(path,'wb').write(struct.pack('<III',0x46546C67,2,12+8+len(js)+8+len(bin_))+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(bin_),0x004E4942)+bin_)
def weld(p,tol):
    q=np.round(p/tol).astype(np.int64); q-=q.min(0); m=q.max(0)+1; h=(q[:,0]*m[1]+q[:,1])*m[2]+q[:,2]
    _,f,inv=np.unique(h,return_index=True,return_inverse=True); return f,inv.reshape(-1)
def visible(V,gl):
    T=V.reshape(-1,3,3); lo=V.min(0); hi=V.max(0); c=(lo+hi)/2; R=np.linalg.norm(hi-lo)/2; keep=np.zeros(len(T),bool); rng=np.random.default_rng(1)
    for ps in range(2):
        ids=np.arange(len(T)) if ps==0 else np.where(~gl)[0]
        I=RayMeshIntersector(trimesh.Trimesh(T[ids].reshape(-1,3),np.arange(len(ids)*3).reshape(-1,3),process=False))
        for el in (-4,4,14,28,48,75):
            for az in np.arange(0,360,15 if el<40 else 45)+el:
                a,e=np.radians([az,el]); d=np.array([math.cos(a)*math.cos(e),math.sin(e),math.sin(a)*math.cos(e)]); r=np.cross(d,[0,1,0]); r/=np.linalg.norm(r); u=np.cross(r,d)
                n=170000; o=c+d*R*2+r[None]*rng.uniform(-R,R,(n,1))+u[None]*rng.uniform(-R*.6,R*.6,(n,1))
                h=I.intersects_first(o,np.repeat(-d[None],n,0)); keep[ids[h[h>=0]]]=True
        if ps==0: outer=keep.copy()
    # voisinage : meme cellule de 2 cm
    cen=T.mean(1); q=np.floor((cen-lo)/.02).astype(np.int64); m=q.max(0)+3; key=(q[:,0]*m[1]+q[:,1])*m[2]+q[:,2]; ks=np.unique(key[keep]); ko=np.unique(key[outer]); return keep|np.isin(key,ks), outer|np.isin(key,ko)
def run(k):
    cf=C[k]; z=np.load(W+k+'/raw.npz'); inf=json.load(open(W+k+'/info.json')); mats=inf['mats']; I=inf['info']
    V=z['V'].astype(float);N=z['N'].astype(float);U=z['U'].astype(float);M=z['M'];O=z['O']
    f=cf['front']; R={'+Y':np.eye(3),'-Y':np.diag([-1.,-1,1]),'+X':np.array([[0,-1,0],[1,0,0],[0,0,1.]]),'-X':np.array([[0,1,0],[-1,0,0],[0,0,1.]])}[f]
    # R amene l'avant sur +Y ; puis Blender -> Godot (x, z, -y)
    G=np.array([[1,0,0],[0,0,1],[0,-1,0.]])@R; V=V@G.T; N=N@G.T; T=V.reshape(-1,3,3)
    def sub(s):
        nonlocal V,N,U,M,O,T
        s3=np.repeat(s,3); V=V[s3];N=N[s3];U=U[s3];M=M[s];O=O[s];T=V.reshape(-1,3,3)
    if cf.get('drop'): sub(~np.isin(M,[mats.index(n) for n in cf['drop']]))
    if cf.get('dropo'):
        import re as _re; sub(~np.isin(O,[i for i,n in enumerate(inf['objs']) if _re.search(cf['dropo'],n)]))
    z0=z['V'].reshape(-1,3,3)      # cube par defaut de Blender oublie dans la scene
    for o in range(len(inf['objs'])):
        q=z0[z['O']==o].reshape(-1,3)
        if len(q) and (inf['objs'][o].startswith('Icosphere') or np.abs(q.min(0)+1).max()<1e-3 and np.abs(q.max(0)-1).max()<1e-3): print('   cube retire',inf['objs'][o]); sub(O!=o)
    if cf.get('pick')=='near':      # deux voitures dans le fichier : garde celle dont l'avant va vers -Z
        ox=np.array([T[O==o][:,:,0].mean() if (O==o).any() else 0 for o in range(len(inf['objs']))]); srt=np.sort(ox); gap=np.argmax(np.diff(srt)); cut=(srt[gap]+srt[gap+1])/2; sub(ox[O]>cut if cf.get('side',1)>0 else ox[O]<cut)
    lo=V.min(0);hi=V.max(0)
    # sol parasite / plan : objets tres plats plus larges que le vehicule
    s=cf['L']/(hi[2]-lo[2]); V=(V-[(lo[0]+hi[0])/2,0,(lo[2]+hi[2])/2])*s*[cf.get('sx',1),1,1]; T=V.reshape(-1,3,3); y=np.sort(V[:,1]); V[:,1]-=y[0]; T=V.reshape(-1,3,3)
    print('##',k,'tri',len(M),'taille',np.round(V.max(0)-V.min(0),2))
    isg=np.array([(n in cf.get('glass',[])) or float(I[n]['a'])<.75 and float(I[n]['a'])>.0 and n not in cf.get('tex',{}) and float(I[n]['a'])!=.25 or float(I[n]['t'])>.5 for n in mats])
    if cf.get('glass') and k in('logan','golf4'): isg=np.array([n in cf['glass'] for n in mats])
    wh=np.zeros(len(M),np.int8); axles=[]
    if cf.get('wo'):
        import re
        if cf['wo'][0]=='@':
            mi=[i for i,n in enumerate(mats) if n==cf['wo'][1:]]; os_=[o for o in range(len(inf['objs'])) if (np.isin(M,mi)&(O==o)).any()]
        else: os_=[o for o,n in enumerate(inf['objs']) if re.search(cf['wo'],n)]
        ws=np.where(np.isin(O,os_))[0]; cen=T[ws].mean(1); mz=(cen[:,2].min()+cen[:,2].max())/2; q=(cen[:,0]>0)*1+(cen[:,2]>mz)*2
        if cf.get('level'):
            g=[T[ws[q==c]].reshape(-1,3) for c in range(4)]; P=np.array([a[a[:,1].argmin()] for a in g]); A=np.c_[P[:,0],P[:,2],np.ones(4)]; a,b,c0=np.linalg.lstsq(A,P[:,1],rcond=None)[0]; n=np.array([-a,1,-b]); n/=np.linalg.norm(n)
            v=np.cross(n,[0,1,0]); c1=n[1]; K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); Q=np.eye(3)+K+K@K/(1+c1); V=V@Q.T; N=N@Q.T; V[:,1]-=min(x@Q.T[:,1] for x in P); T=V.reshape(-1,3,3); print('   mis a plat',np.round([a,b],3))
        grp_=[]
        for c in range(4):
            w=ws[q==c]
            if len(w)==0: continue
            a=T[w].reshape(-1,3); m=(a.min(0)+a.max(0))/2; d=a-m; r=np.linalg.norm(d,axis=1); d2=d[r>np.quantile(r,.6)]; ew,ev=np.linalg.eigh(np.cov(d2.T)); ax=ev[:,0]*np.sign(ev[0,0] or 1); an=math.atan2(ax[2],ax[0]); Q=np.array([[math.cos(an),0,math.sin(an)],[0,1,0],[-math.sin(an),0,math.cos(an)]])
            w3=(w[:,None]*3+np.arange(3)).reshape(-1); V[w3]=(V[w3]-m)@Q.T+m; N[w3]=N[w3]@Q.T; a=V[w3]; m=(a.min(0)+a.max(0))/2; R=(a[:,1].max()-a[:,1].min())/2; wh[w]=1; axles.append((R,m[2],m[0],np.degrees(an))); grp_.append(w3)
        for a,b in ((0,1),(2,3)) if len(axles)==4 else ():      # roues d'un meme essieu alignees
            z_=(axles[a][1]+axles[b][1])/2; x_=(abs(axles[a][2])+abs(axles[b][2]))/2
            for j in (a,b): V[grp_[j],2]+=z_-axles[j][1]; V[grp_[j],0]+=math.copysign(x_,axles[j][2])-axles[j][2]; axles[j]=(axles[j][0],z_,math.copysign(x_,axles[j][2]),axles[j][3])
        T=V.reshape(-1,3,3)
    else:
        from scipy.sparse import coo_matrix
        from scipy.sparse.csgraph import connected_components
        f,inv=weld(V,1e-3); t=inv.reshape(-1,3); n=len(f); _,l=connected_components(coo_matrix((np.ones(len(t)*2),(np.r_[t[:,0],t[:,1]],np.r_[t[:,1],t[:,2]])),(n,n)),False); lv=l[inv]; y=V[:,1]; a0=np.full(l.max()+1,9.); a1=-a0; np.minimum.at(a0,lv,y); np.maximum.at(a1,lv,y)
        for c in np.where((a0<.06)&(a1-a0>.5)&(a1-a0<.9))[0]:
            P=V[lv==c]
            if np.ptp(P[:,0])>.6: continue
            x0,x1=P[:,0].min(),P[:,0].max(); R=np.ptp(P[:,1])/2; zc=(P[:,2].min()+P[:,2].max())/2; r=np.hypot(T[:,:,1]-R,T[:,:,2]-zc).max(1); ins=(r<R*1.004)&(T[:,:,0].min(1)>x0-.07)&(T[:,:,0].max(1)<x1+.07); wh[ins]=1; axles.append((R,zc,(x0+x1)/2,0))
    axles=sorted(axles,key=lambda a:a[1]); print('   roues (rayon, z, x, angle retire)',[tuple(round(float(v),2) for v in a) for a in axles],wh.sum())
    keep,outer=visible(V,isg[M]); print('   visibles',keep.sum(),'/',len(keep)); wh=wh[keep]; outer=outer[keep]; sub(keep)
    np.savez(W+k+'/step.npz',V=V.astype('f4'),N=N.astype('f4'),U=U.astype('f4'),M=M,O=O,isg=isg,wh=wh,outer=outer,ax=np.array([a[:3] for a in axles]))
if __name__=='__main__':
    for k in sys.argv[1:]: run(k)
