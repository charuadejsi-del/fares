# vue de controle : chaque partie mobile a sa couleur (gauche et dessus)
import sys,json,numpy as np
sys.path.insert(0,'/home/claude/pc/tools/pc'); import pieces as PC
from PIL import Image,ImageDraw
G=json.load(open('/home/claude/work/moto/geo.json')); COL={'corps':(150,150,155),'fourche':(255,120,0),'guidon':(0,140,255),'roue_av':(0,190,60),'roue_ar':(220,0,160)}
EX=[(255,230,0),(0,255,255),(255,0,0),(120,0,255),(0,90,0),(255,150,200),(90,60,0),(0,0,0),(200,255,120),(0,0,150)]
import struct
def load(f):
    b=open(f,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; J=json.loads(b[20:20+n]); bn=b[28+n:]; R=[]
    def acc(i):
        a=J['accessors'][i]; v=J['bufferViews'][a['bufferView']]; dt={5121:'u1',5125:'<u4',5126:'<f4'}[a['componentType']]; k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        return np.frombuffer(bn,dt,a['count']*k,v.get('byteOffset',0)).reshape(-1,k)
    for nd in J['nodes']:
        for p in J['meshes'][nd['mesh']]['primitives']: R.append((nd['name'],acc(p['attributes']['POSITION'])[acc(p['indices']).reshape(-1)].reshape(-1,3,3)))
    return R
def vue(k,ax,sg):
    F,A,q=G[k]; H,W=560,900; zb=np.full((H,W),-9.); im=np.full((H,W,3),235,np.uint8); rng=np.random.default_rng(1); ex={}
    for nm,T in load(f'/home/claude/pc/models/m_{k}_1.glb'):
        T=T+(np.array([0,F[0],F[1]]) if nm=='roue_av' else np.array([0,A[0],A[1]]) if nm=='roue_ar' else 0); a=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)/2; n=np.clip((a*4e5).astype(int)+2,2,4000); i=np.repeat(np.arange(len(T)),n); r=np.sqrt(rng.random(len(i))); s=rng.random(len(i)); P=T[i,0]*(1-r)[:,None]+T[i,1]*(r*(1-s))[:,None]+T[i,2]*(r*s)[:,None]
        nn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); nn/=np.maximum(np.linalg.norm(nn,axis=1,keepdims=True),1e-9); sh=(.55+.45*np.abs(nn[i]@np.array([.5,.7,.5])/1.0)).clip(0,1)
        if ax==0: u=(P[:,2]*sg*340+W/2).astype(int); d=P[:,0]*sg
        else: u=(P[:,0]*-sg*340+W/2).astype(int); d=-P[:,2]*sg
        v=(H-20-P[:,1]*400).astype(int); ok=(u>=0)&(u<W)&(v>=0)&(v<H); u,v,d,sh=u[ok],v[ok],d[ok],sh[ok]; o=np.argsort(d); u,v,d,sh=u[o],v[o],d[o],sh[o]; m=d>=zb[v,u]; 
        c=np.array(COL.get(nm) or EX[ex.setdefault(nm,len(ex))%10]); u,v,d,sh=u[m],v[m],d[m],sh[m]; zb[v,u]=d; im[v,u]=(c*sh[:,None]).astype('u1')
    I=Image.fromarray(im); D=ImageDraw.Draw(I); D.text((8,8),k+' '+' '.join(f'{a}={EX[b%10]}' for a,b in ex.items()),fill=(0,0,0)); 
    if ax==0: z0=F[1]-q[1]/q[0]*F[0]; D.line([(z0*sg*340+W/2,H-20),((z0+q[1]/q[0]*1.2)*sg*340+W/2,H-20-480)],fill=(255,0,0))
    return I
K=sys.argv[1:]; S=Image.new('RGB',(1800,560*len(K)))
for i,k in enumerate(K): S.paste(vue(k,0,1),(0,560*i)); S.paste(vue(k,2,1),(900,560*i))
S.save('/tmp/part.jpg',quality=85)
