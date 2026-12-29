"""Dzair Moto : fabrique les modeles 3D (moto, voiture, pilote) a partir des vues orthographiques."""
import numpy as np, os
from PIL import Image
from scipy import ndimage as ndi
from skimage import measure
import fast_simplification as fs
H=os.path.dirname(os.path.abspath(__file__)); SRC=H+'/src_images/'; OUT=H+'/../assets/'

def load(n): return np.asarray(Image.open(SRC+n+('.png' if os.path.exists(SRC+n+'.png') else '.jpg')).convert('RGB')).astype(np.float32)
def mask_of(im,th=205,sat=30):
    m=(im.min(2)<th)&((im.max(2)<th)|((im.max(2)-im.min(2))>sat))
    m=ndi.binary_closing(m,iterations=3); m=ndi.binary_fill_holes(m)
    l,n=ndi.label(m)
    if n>1:
        s=ndi.sum(m,l,range(1,n+1)); m=l==(1+int(np.argmax(s)))
    return m
def bleed(im,m):
    m=ndi.binary_erosion(m,iterations=4)
    i=ndi.distance_transform_edt(~m,return_distances=False,return_indices=True)
    return im[i[0],i[1]]
def write_obj(path,V,N,faces_uv,UV):
    with open(path,'w') as f:
        for v in V: f.write('v %.5f %.5f %.5f\n'%tuple(v))
        for t in UV: f.write('vt %.5f %.5f\n'%(t[0],1-t[1]))
        for n in N: f.write('vn %.4f %.4f %.4f\n'%tuple(n))
        for fv,ft in faces_uv: f.write('f '+' '.join('%d/%d/%d'%(a+1,b+1,a+1) for a,b in zip(fv,ft))+'\n')
def vnormals(V,F):
    n=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); N=np.zeros_like(V)
    for k in range(3): np.add.at(N,F[:,k],n)
    return N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)

def inflate(hfield,res,xmax,target):
    """hfield[z,y] = demi-largeur en metres (<=0 dehors) -> maillage."""
    nx=int(xmax*2/res)+7; xs=(np.arange(nx)-(nx-1)/2)*res
    h=np.pad(hfield,3,constant_values=-0.05)
    vol=h[None]-np.abs(xs)[:,None,None]
    vol=ndi.gaussian_filter(vol,1.0)
    v,f,_,_=measure.marching_cubes(vol,0.0)
    V=np.stack([xs[0]+v[:,0]*res,(v[:,2]-3)*res,(v[:,1]-3)*res],1)  # x,y,z
    V0=V.astype(np.float32); f0=f
    V,f=fs.simplify(V0,f0.astype(np.int32),target_count=target)
    n=np.cross(V[f[:,1]]-V[f[:,0]],V[f[:,2]]-V[f[:,0]])
    vol6=np.einsum('ij,ij->i',V[f[:,0]],np.cross(V[f[:,1]],V[f[:,2]])).sum()
    if vol6<0: f=f[:,::-1]; f0=f0[:,::-1]
    from scipy.spatial import cKDTree
    N=vnormals(V0,f0)[cKDTree(V0).query(V)[1]]
    return V,f,N
def prof_rows(m,cx,ppm,ybase,ys):
    """demi-largeur par hauteur"""
    out=[]
    for y in ys:
        r=int(round(ybase-y*ppm))
        if 0<=r<m.shape[0] and m[r].any():
            c=np.where(m[r])[0]; out.append((c.max()-c.min())/2/ppm)
        else: out.append(0)
    return np.array(out)

# z : 0 = pneu avant (avant du vehicule), croit vers l'arriere. Dans le jeu l'avant est -Z.
def build(name,side,sbox,wt,wf_f,wf_r,rnd,res,target,views,atlas,pivot_z,zblend,car=False):
    sm,sx0,sppm,sybase=sbox
    L=len(wt); nz=L; ny=len(wf_f)
    zz=np.arange(nz)*res; yy=np.arange(ny)*res
    cx=np.clip((sx0+zz*sppm).round().astype(int),0,sm.shape[1]-1); cy=np.clip((sybase-yy*sppm).round().astype(int),0,sm.shape[0]-1)
    M=sm[np.ix_(cy,cx)].T
    d=ndi.distance_transform_edt(M)*res - ndi.distance_transform_edt(~M)*res
    b=np.clip((zz/zz[-1]-zblend+.15)/.3,0,1)[:,None]
    wf=wf_f[None]*(1-b)+wf_r[None]*b
    t=np.clip(d/rnd,0,1); rr=np.clip(1-(1-t)**(3 if car else 2),0,1)**(1/3. if car else .5)
    h=np.minimum(wt[:,None],wf)*rr
    h=np.where(d>0,h,np.maximum(d,-.05))
    V,F,N=inflate(h,res,max(wt.max(),.1)+.02,target)
    fn=N[F].mean(1); UV=[];FU=[]
    for i,f in enumerate(F):
        n=fn[i]
        if car:
            c=V[f].mean(0)
            if n[1]>.8 and abs(n[2])<.3: k='flat'
            elif n[2]>.42 and abs(n[0])<.75: k='rear'
            elif n[2]<-.3 and abs(n[0])<.75: k='front'
            else: k='side'
        elif n[1]>.72 and 'top' in views: k='top'
        elif n[2]>.62: k='rear'
        elif n[2]<-.62: k='front'
        else: k='side'
        base=len(UV)
        for a in f:
            if k=='flat': UV.append((420/1024.,300/1024.)); continue
            px=views[k](V[a]); ax,ay,sc,AW,AH=atlas[k]; UV.append(((ax+px[0]*sc[0])/AW,(ay+px[1]*sc[1])/AH))
        FU.append((f,(base,base+1,base+2)))
    V=V.copy(); V[:,2]-=pivot_z
    write_obj(OUT+name+'.obj',V,N,FU,UV); print(name,len(V),len(F),V.min(0),V.max(0))

def paste(atlas,im,x,y,w,h):
    atlas.paste(Image.fromarray(im.clip(0,255).astype(np.uint8)).resize((w,h),Image.LANCZOS),(x,y))

def bike():
    side,front,rear,top=[load('bike_'+k) for k in('side','front','rear','top')]
    res=.0085; ppm=664.; gy=868; sx0=165
    ms=mask_of(side); mf=mask_of(front); mr=mask_of(rear,235); mt=mask_of(top)
    ys=np.arange(0,int(1.12/res))*res; zs=np.arange(0,int(2.16/res))*res
    # retirer pare-brise, retros, guidon (modelises a part) et roues
    m=ms.copy(); Y,X=np.mgrid[:m.shape[0],:m.shape[1]]
    m[(Y<200)&(X>560)]=0
    m[(X>690)&(Y<232)&(X<830)]=0
    # tout ce qui est au dessus de la ligne du carenage avant
    line=250+(X-355)*(135-250)/(520-355.); m[(X<530)&(Y<line)]=0; m[(X>=520)&(X<640)&(Y<130)]=0
    fw=(X-355)**2+(Y-683)**2<192**2; m[fw]=0
    m[(X<540)&(Y>640)]=0; m[Y>768]=0
    rw=(X-1385)**2+(Y-683)**2<186**2
    eng=(X<1440)&(Y>500)&(Y<770)
    m[rw&~eng]=0; m[(X>1440)&(Y>560)]=0
    l,n=ndi.label(m); s=ndi.sum(m,l,range(1,n+1)); m=l==(1+int(np.argmax(s)))
    wt=[]
    for z in zs:
        c=int(92+z*926)
        if c<mt.shape[1] and mt[:,c].any():
            r=np.where(mt[:,c])[0]; w=(r.max()-r.min())/2/926
        else: w=0
        if 600<c<850: w=.215
        wt.append(min(w,.262))
    wt=ndi.gaussian_filter1d(np.array(wt),2)
    wt=np.maximum(wt,.05)
    wff=np.minimum(prof_rows(mf,0,968,1265,ys),.255); wfr=np.minimum(prof_rows(mr,0,982,1270,ys),.255)
    wff[ys<.32]=.17; wfr=np.maximum(wfr,0.05)
    A=Image.new('RGB',(2048,2048))
    paste(A,bleed(side,ms),0,0,2048,1024); paste(A,bleed(top,mt),0,1024,1024,341)
    paste(A,bleed(rear,mr),1024,1024,1024,1024); paste(A,bleed(front,mf),0,1366,1024,682)
    A.save(OUT+'bike.png')
    views={'side':lambda v:(sx0+v[2]*ppm,gy-v[1]*ppm),'top':lambda v:(92+v[2]*926,362+v[0]*926),
      'rear':lambda v:(600+v[0]*982,1270-v[1]*982),'front':lambda v:(600-v[0]*968,1265-v[1]*968)}
    at={'side':(0,0,(2048/1774,1024/887),2048,2048),'top':(0,1024,(1024/2172,341/724),2048,2048),
      'rear':(1024,1024,(1024/1199,1024/1312),2048,2048),'front':(0,1366,(1024/1199,682/1312),2048,2048)}
    build('bike_body',side,(m,sx0,ppm,gy),wt,wff,wfr,.085,res,9000,views,at,1.06,.45)

def car():
    im=load('car_sheet'); full=mask_of
    g=np.abs(im-im[5,5]).max(2)
    side=im[0:505]; front=im[510:1005,150:720]; rear=im[510:1005,830:1370]
    def mk(a,th=244):
        # carrosserie blanche sur fond blanc : contour + remplissage
        e=(a.min(2)<th); e=ndi.binary_closing(e,iterations=5); e=ndi.binary_fill_holes(e); e=ndi.binary_opening(e,iterations=4)
        l,n=ndi.label(e); s=ndi.sum(e,l,range(1,n+1)); return l==(1+int(np.argmax(s)))
    ms,mf,mr=mk(side),mk(front),mk(rear)
    Image.fromarray(np.hstack([ms[:495],mf,mr]).astype(np.uint8)*255).save('/tmp/carmask.png')
    res=.02; L=3.75; x0=245; x1=1285; ppm=(x1-x0)/L; gy=488
    ys=np.arange(0,int(1.66/res))*res; zs=np.arange(0,int(L/res)+1)*res
    m=ms.copy(); Y,X=np.mgrid[:m.shape[0],:m.shape[1]]
    m[(Y<40)]=0; m[Y>432]=0
    for cx in (438,1142): m[(X-cx)**2+(Y-400)**2<94**2]=0
    # demi-largeurs lues sur les vues avant/arriere (retros exclus)
    def rows(mm,base,pp):
        w=prof_rows(mm,0,pp,base,ys); return np.minimum(w,.83)
    pf=(480)/1.68
    wff=rows(mf,481,pf); wfr=rows(mr,481,pf)
    for w in (wff,wfr):
        w[ys<.3]=w[(ys>.3)&(ys<.6)].max()*.97
        w[:]=ndi.gaussian_filter1d(np.maximum(w,.3),1.2)
    u=zs/L; wt=.84*(1-.22*np.clip(1-u/.17,0,1)**2.2-.16*np.clip(1-(1-u)/.12,0,1)**2.2)
    A=Image.new('RGB',(1024,1024))
    bs,bf,br=bleed(side,ms),bleed(front,mf),bleed(rear,mr)
    paste(A,bs[:, 225:1305],0,0,1024,512); paste(A,bf,0,512,512,512); paste(A,br,512,512,512,512)
    # alpha = masque peinture (clair et peu sature)
    a=np.asarray(A).astype(np.float32); lum=a.mean(2); sat=a.max(2)-a.min(2)
    pm=np.clip((lum-165)/40,0,1)*np.clip((28-sat)/14,0,1)
    pm=ndi.gaussian_filter(pm,.7)
    # vitres : verre fume opaque
    gl=np.zeros(pm.shape,bool)
    yy,xx=np.mgrid[:1024,:1024]
    def poly(pts,ox,oy,sx,sy):
        from skimage.draw import polygon
        p=np.array(pts,float); r,c=polygon(oy+p[:,1]*sy,ox+p[:,0]*sx,gl.shape); gl[r,c]=True
    ss=(1024/1080,512/505)
    poly([(612-225,150),(700-225,88),(858-225,66),(846-225,180),(625-225,196)],0,0,*ss)
    poly([(890-225,66),(1050-225,82),(1112-225,110),(1118-225,140),(1085-225,160),(888-225,178)],0,0,*ss)
    f=(512/570,512/495)
    poly([(288-150,588-510),(585-150,588-510),(615-150,690-510),(258-150,690-510)],0,512,*f)
    f=(512/540,512/495)
    poly([(955-830,594-510),(1255-830,594-510),(1285-830,680-510),(925-830,680-510)],512,512,*f)
    dark=np.array([26,32,36.]); g=ndi.gaussian_filter(gl.astype(np.float32),1)[...,None]
    a=a*(1-g)+(a*.18+dark*.8)*g; pm=pm*(1-g[...,0])
    out=np.dstack([a,pm*255]).clip(0,255).astype(np.uint8); Image.fromarray(out).save(OUT+'car.png')
    views={'side':lambda v:(x0-225+v[2]*ppm,gy-v[1]*ppm),'front':lambda v:(437-150-v[0]*pf,481-v[1]*pf),'rear':lambda v:(1104-830+v[0]*pf,481-v[1]*pf)}
    at={'side':(0,0,ss,1024,1024),'front':(0,512,(512/570,512/495),1024,1024),'rear':(512,512,(512/540,512/495),1024,1024)}
    build('car_body',side,(m,x0,ppm,gy),wt,wff,wfr,.16,res,1700,views,at,L/2,.5,True)
    build('car_far',side,(m,x0,ppm,gy),wt,wff,wfr,.16,res,420,views,at,L/2,.5,True)


def loft(rings,fpts,bpts,seg=14):
    """rings: [(y, a, b, zoff)] ; fpts/bpts: (cx,cy,demi-largeur px) alignes sur les anneaux."""
    V=[];F=[];UV=[]
    for i,(y,a,b,zo) in enumerate(rings):
        for s in range(seg+1):
            t=2*np.pi*s/seg; x=a*np.cos(t); z=b*np.sin(t)
            V.append((x,y,z+zo))
    # deux jeux d'UV : avant (-z) et arriere (+z)
    n=seg+1
    def uv(i,s,back):
        t=2*np.pi*s/seg; c=np.cos(t)*.93
        if back: cx,cy,w=bpts[i]; return ((cx+c*w+1024)/2048.,cy/1536.)
        cx,cy,w=fpts[i]; return ((cx-c*w)/2048.,cy/1536.)
    for i in range(len(rings)-1):
        for s in range(seg):
            back=np.sin(2*np.pi*(s+.5)/seg)>0
            q=[(i,s),(i,s+1),(i+1,s+1),(i+1,s)]
            ids=[r*n+k for r,k in q]; b0=len(UV); UV+= [uv(r,k,back) for r,k in q]
            F.append(((ids[0],ids[1],ids[2]),(b0,b0+1,b0+2))); F.append(((ids[0],ids[2],ids[3]),(b0,b0+2,b0+3)))
    V=np.array(V); fi=np.array([f[0] for f in F]); N=vnormals(V,fi)
    for i in range(len(rings)):  # souder la couture
        m=N[i*n]+N[i*n+seg]; m/=max(np.linalg.norm(m),1e-9); N[i*n]=N[i*n+seg]=m
    return V,N,F,UV
def limb(name,length,f,b,ratio=1.0,cap0=.7,cap1=.5,zo=None):
    for pre,seg,k,q0,q1 in (('r_',14,9,(1,.9,.6,.25),(.3,.65,.92,1)),('p_',6,3,(1,.6),(.6,1))): _limb(pre+name,length,f,b,ratio,cap0,cap1,zo,seg,k,q0,q1)
def _limb(name,length,f,b,ratio,cap0,cap1,zo,seg,nk,q0,q1):
    """membre : origine a l'articulation, vers -Y."""
    S=1/814.; f=np.array(f,float); b=np.array(b,float)
    d=np.r_[0,np.cumsum(np.hypot(np.diff(f[:,0]),np.diff(f[:,1])))]; d/=d[-1]
    db=np.r_[0,np.cumsum(np.hypot(np.diff(b[:,0]),np.diff(b[:,1])))]; db/=db[-1]
    R=[];FP=[];BP=[]
    def at(t): return [np.interp(t,d,f[:,k]) for k in range(3)],[np.interp(t,db,b[:,k]) for k in range(3)]
    a0=f[0,2]*S; a1=f[-1,2]*S
    for q in q0:
        A,B=at(0); w=np.sqrt(1-min(q,.999)**2); R.append((a0*cap0*q,a0*w,a0*w*ratio,0)); FP.append((A[0],A[1],A[2]*w));BP.append((B[0],B[1],B[2]*w))
    for t in np.linspace(0,1,nk):
        A,B=at(t); R.append((-length*t,A[2]*S,A[2]*S*ratio,(zo or (lambda t:0))(t))); FP.append(A);BP.append(B)
    for q in q1:
        A,B=at(1); w=np.sqrt(1-min(q,.999)**2); R.append((-length-a1*cap1*q,a1*w,a1*w*ratio,(zo or (lambda t:0))(1))); FP.append((A[0],A[1],A[2]*w));BP.append((B[0],B[1],B[2]*w))
    V,N,F,UV=loft(R,FP,BP,seg)
    v=V[np.array([q[0] for q in F])]; vol=np.einsum('ij,ij->i',v[:,0],np.cross(v[:,1],v[:,2])).sum()
    if vol<0: F=[(q[0][::-1],q[1][::-1]) for q in F]; N=-N
    write_obj(OUT+name+'.obj',V,N,F,UV); print(name,len(F))
def rider():
    fr,ba=load('rider_front'),load('rider_back')
    A=Image.new('RGB',(2048,1536))
    for i,(im,ox) in enumerate(((fr,0),(ba,1024))):
        m=mask_of(im,215); im=bleed(im,m); im=255*(im/255)**.9   # noir trop profond : on releve
        paste(A,im,ox,0,1024,1536)
    A.resize((1024,768),Image.LANCZOS).save(OUT+'rider.png')
    limb('uparm',.29,[(345,350,50),(325,430,50),(295,520,46),(272,590,41)],[(672,360,48),(700,440,48),(722,530,45),(735,600,41)],1.05)
    limb('forearm',.25,[(272,590,41),(258,650,36),(250,690,38)],[(735,600,41),(752,680,36),(755,735,38)],1.0)
    limb('hand',.12,[(246,705,30),(238,770,38),(245,820,28)],[(755,750,30),(755,800,36),(750,850,26)],.75)
    limb('thigh',.44,[(438,710,80),(428,850,72),(412,1000,58),(402,1080,52)],[(585,740,78),(592,850,70),(610,1000,58),(615,1080,52)],1.05)
    limb('shin',.43,[(402,1080,52),(388,1200,50),(380,1330,43)],[(615,1080,52),(625,1250,50),(632,1420,43)],1.05,zo=lambda t:.02*np.sin(t*np.pi))
    limb('torso',.50,[(512,300,118),(512,345,158),(512,420,142),(512,520,131),(512,600,130),(512,668,136)],[(508,262,118),(508,315,162),(508,410,146),(508,530,134),(508,640,138),(508,712,146)],.70,.45,.4,lambda t:.028*np.sin(t*np.pi))
    limb('neck',.10,[(512,235,56),(512,275,62)],[(508,205,56),(508,245,62)],1.0,.3,.3)
    limb('helmet',.17,[(512,55,70),(512,80,86),(512,125,93),(512,170,84),(512,215,62)],[(506,40,76),(506,70,92),(506,125,100),(506,175,90),(506,222,66)],1.18,.55,.25)
if __name__=='__main__':
    bike(); car(); rider()
