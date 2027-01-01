# Essuie-glaces des voitures du joueur : pivots, longueurs et hauteur de la vitre sous chaque balai, mesures sur les modeles (carte/heros.json)
import json,struct,math,sys,numpy as np
sys.path.insert(0,'/home/claude/work'); import trimesh; from trimesh.ray.ray_pyembree import RayMeshIntersector
RA='/home/claude/pc/'
def verre(k):
    b=open(RA+'models/h_%s.glb'%k,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; J=json.loads(b[20:20+n]); B=b[20+n+8:]
    def acc(i): a=J['accessors'][i]; v=J['bufferViews'][a['bufferView']]; t={5126:np.float32,5125:np.uint32,5123:np.uint16,5121:np.uint8}[a['componentType']]; c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]; return np.frombuffer(B,t,a['count']*c,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
    return np.concatenate([acc(p['attributes']['POSITION'])[acc(p['indices']).ravel()].astype(float).reshape(-1,3,3) for m in J['meshes'] for p in m['primitives'] if J['materials'][p['material']]['name']=='gl'])
TM=1.62; jf=RA+'carte/heros.json'; H=json.load(open(jf))
for k in ('rs5','golfr','p208','clio5','symbol','golf2'):
    T=verre(k); c=T.mean(1); f=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); ar=np.linalg.norm(f,axis=1); n=f/ar[:,None]; n*=np.sign(n[:,1])[:,None]; q=(n[:,1]>.45)&(n[:,2]<-.25)&(c[:,1]>.85)&(np.abs(c[:,0])<.75)&(c[:,2]<.2); T=T[q]; N=(n[q]*ar[q][:,None]).sum(0); N[0]=0; N/=np.linalg.norm(N); U=np.cross([1,0,0],N)
    R=RayMeshIntersector(trimesh.Trimesh(T.reshape(-1,3),np.arange(len(T)*3).reshape(-1,3),process=False)); O=T.reshape(-1,3).mean(0)
    def sol(x,v):      # hauteur de la vitre au-dessus du plan, au point (x, v) ; nan hors de la vitre
        o=O+np.array([x-O[0],0,0])+U*v+N*.5; lo,_,_=R.intersects_location(o[None],-N[None],multiple_hits=False); return float((lo[0]-O)@N) if len(lo) else float('nan')
    vs=np.linspace(-.9,.9,361); ok=[v for v in vs if sol(-.25,v)==sol(-.25,v)]; bas,haut=ok[0],ok[-1]; ha=haut-bas; W=.64 if k!='golf2' else .58; L=[min(.72,ha*.76),min(.60,ha*.66)]; P=[-W*.86,-W*.86+L[0]*.92]
    o={'n':N.round(4).tolist(),'L':[round(x,3) for x in L],'p':[],'h':[]}
    for i in (0,1):
        v0=bas+.035; z0=next((z for z in (sol(P[i]*g,v0+e) for e in (0,.03,.06,.1,.15) for g in (1,.9,1.3)) if z==z),0.); p0=O+np.array([P[i]-O[0],0,0])+U*v0+N*z0; o['p'].append(p0.round(4).tolist()); h=[]
        for j in range(10):
            a=TM*j/9; l=[]
            for r in (.22,1.0):
                for g in (1,.97,.94,.9,.85,.8,.7,.5):
                    z=sol(P[i]+math.cos(a)*L[i]*r*g,v0+math.sin(a)*L[i]*r*g)
                    if z==z: break
                l.append(round(z-z0,4) if z==z else 0.)
            h.append(l)
        o['h'].append(h)
    H[k]['essuie']=o; print(k,'vitre',round(ha,2),'m, balais',o['L'],'pivots',o['p'],'creux max',round(max(abs(x) for a in o['h'] for b in a for x in b),3))
json.dump(H,open(jf,'w'),indent=1)
