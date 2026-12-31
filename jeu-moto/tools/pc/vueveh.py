# planche rapide des vehicules prepares (sans moteur) : 3/4 avant, 3/4 arriere, profil
import sys,json,struct,os,numpy as np
from PIL import Image,ImageDraw
D='/home/claude/pc/models/'
def load(f):
    b=open(f,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; J=json.loads(b[20:20+n]); bn=b[28+n:]
    def acc(i):
        a=J['accessors'][i]; v=J['bufferViews'][a['bufferView']]; dt={5120:'i1',5121:'u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]; k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        return np.frombuffer(bn,dt,a['count']*k,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,k)
    R=[]
    for nd in J['nodes']:
        if 'mesh' not in nd: continue
        for p in J['meshes'][nd['mesh']]['primitives']: at=p['attributes']; i=acc(p['indices']).reshape(-1); R.append((J['materials'][p['material']]['name'],acc(at['POSITION'])[i],acc(at['NORMAL'])[i],acc(at['TEXCOORD_0'])[i],acc(at['COLOR_0'])[i].astype(float)/255 if 'COLOR_0' in at else np.ones((len(i),4))))
    return R
def tex(k,n):
    for q in (f'{D}tex/{k}_{n}.png',f'/home/claude/work/veh/{k}/{n}.png',f'/home/claude/work/veh/{k}/t{int(n[1:])%100}.png'):
        if os.path.exists(q): return np.asarray(Image.open(q).convert('RGBA').resize((1024,1024),0)).astype(float)/255
    return None
def vue(k,R,az,el,W=600,H=400,pt=(.55,.10,.08)):
    a,e=np.radians(az),np.radians(el); f=np.array([np.sin(a)*np.cos(e),np.sin(e),-np.cos(a)*np.cos(e)]); r=np.cross([0,1,0],f); r/=np.linalg.norm(r); u=np.cross(f,r); A=np.concatenate([q[1] for q in R]); c=(A.min(0)+A.max(0))/2; X=(A-c)@r; Y=(A-c)@u; s=min(W/np.ptp(X),H/np.ptp(Y))*.95; cx,cy=(X.min()+X.max())/2,(Y.min()+Y.max())/2
    im=np.full((H,W,3),.80); zb=np.full((H,W),-99.); rng=np.random.default_rng(1); L=np.array([.4,.8,.45])@np.stack([r,u,f]); L/=np.linalg.norm(L)
    for nm,V,N,U,C in sorted(R,key=lambda q:q[0].startswith('gl')):
        T=(V-c).reshape(-1,3,3); ar=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)/2*s*s; n=np.clip((ar*2.2).astype(int)+1,1,60000); i=np.repeat(np.arange(len(T)),n); q=np.sqrt(rng.random(len(i))); t=rng.random(len(i)); w=np.stack([1-q,q*(1-t),q*t],1)[:,:,None]
        P=(T[i]*w).sum(1); Nn=(N.reshape(-1,3,3)[i]*w).sum(1); Uu=(U.reshape(-1,3,2)[i]*w).sum(1); Cc=(C.reshape(-1,3,4)[i]*w).sum(1); x=((P@r-cx)*s+W/2).astype(int); y=(H/2-(P@u-cy)*s).astype(int); d=P@f; ok=(x>=0)&(x<W)&(y>=0)&(y<H)&((Nn@f)>-.05); al=np.ones(len(i)); col=Cc[:,:3].copy()
        g=nm.split('@')[0]
        if g=='pt': col=np.tile(np.array(pt)**(1/2.2),(len(i),1))
        elif g=='plate': col[:]=.9
        elif g[:1]=='t' and g[1:].isdigit():
            Z=tex(k,g)
            if Z is not None:
                v=Uu; px=Z[(np.floor((v[:,1]%1)*1023.9)).astype(int),(np.floor((v[:,0]%1)*1023.9)).astype(int)]; col=px[:,:3]
                if int(g[1:])>=100: al=px[:,3]; ok&=al>.5
        elif g.startswith('gl'): al[:]=.45; col=col*.3+.05
        sh=.35+.65*np.clip(Nn@L,0,1); col=np.clip(col*sh[:,None]+(.25*np.clip(Nn@((f+L)/np.linalg.norm(f+L)),0,1)**20)[:,None],0,1); x,y,d,col=x[ok],y[ok],d[ok],col[ok]; o=np.argsort(d,kind='stable'); x,y,d,col=x[o],y[o],d[o],col[o]; m=d>=zb[y,x]-1e-4; x,y,d,col=x[m],y[m],d[m],col[m]
        if g.startswith('gl'): last=np.full((H,W),-1); last[y,x]=np.arange(len(x)); yy,xx=np.where(last>=0); im[yy,xx]=im[yy,xx]*.5+col[last[yy,xx]]*.5
        else: im[y,x]=col; zb[y,x]=d
    I=Image.fromarray((im*255).astype('u1')); ImageDraw.Draw(I).text((5,5),k,fill=(200,0,0)); return I
if __name__=='__main__':
    out,lod,K=sys.argv[1],sys.argv[2],sys.argv[3:]; S=Image.new('RGB',(1800,400*len(K)))
    for i,k in enumerate(K):
        R=load(f'{D}{k}_{lod}.glb')
        for j,(az,el) in enumerate(((35,12),(145,12),(90,3))): S.paste(vue(k,R,az,el),(600*j,400*i))
    S.save(out,quality=86)
