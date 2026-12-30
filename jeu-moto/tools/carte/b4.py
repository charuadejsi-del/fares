# Relief a 8 m (physique et visuel), carte des sols a 2 m
from base import *
import pickle; from scipy.ndimage import gaussian_filter
g=pickle.load(open('g1.pkl','rb')); M=np.load('masks.npz'); nx_,nz_=int((X1-X0)/G)+1,int((Z1-Z0)/G)+1
zz,xx=np.mgrid[0:nz_,0:nx_]; xx=xx*G+X0; zz=zz*G+Z0; H=gaussian_filter(rho(xx,zz),1.1,mode='nearest')
def smp(m,r=0):      # masque 1 m -> noeuds de la grille, dilate de r
    a=m.astype('u1')*255; 
    if r>0: a=cv2.dilate(a,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(2*r+1,2*r+1)))
    if r<0: a=cv2.erode(a,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(-2*r+1,-2*r+1)))
    return a[np.clip((zz-Z0).astype(int),0,PZ-1),np.clip((xx-X0).astype(int),0,PX-1)]>0
sea=~smp(M['land']); flat0=smp(M['strip'],10)|smp(M['dock'],4); mosq=(abs(xx-OX)<250)&(abs(zz-OZ-10)<135); H[H>.02]=H[H>.02]
H[mosq]=0; H[flat0]=0
w=np.clip((np.hypot(xx-g['maqam'][0],zz-g['maqam'][1])-58)/40,0,1); H=87*(1-w)+H*w
# rubans des parcs : la terre suit la route en travers
def carve(P,hP,r0,r1,dh=0.0):
    global H
    s=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; q=np.arange(0,s[-1],2.0); px=np.interp(q,s,P[:,0]); pz=np.interp(q,s,P[:,1]); ph=np.interp(q,s,hP)
    bb=(xx>px.min()-r1)&(xx<px.max()+r1)&(zz>pz.min()-r1)&(zz<pz.max()+r1); ii=np.argwhere(bb)
    for a,b in ii:
        d=np.hypot(px-xx[a,b],pz-zz[a,b]); k=d.argmin()
        if d[k]<r1: u=np.clip((d[k]-r0)/(r1-r0),0,1); u=u*u*(3-2*u); H[a,b]=(ph[k]+dh)*(1-u)+H[a,b]*u
def hs(x,z):
    x=np.asarray(x,float); z=np.asarray(z,float); return nd.map_coordinates(H,[(z-Z0)/G,(x-X0)/G],order=1,mode='nearest')
for e in g['E']:
    if e[6]==3:
        P=e[2]; s=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; h=hs(P[:,0],P[:,1]); k=np.exp(-.5*((s[:,None]-s)/22)**2); h2=(k@h)/k.sum(1); u=np.minimum(s,s[-1]-s)/25; u=np.clip(u,0,1); carve(P,h2*u+h*(1-u),9,24)
# montee : profil adouci, deblais et remblais (talus) comme dans la premiere colline
P=g['hill']; s=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; h=hs(P[:,0],P[:,1]); k=np.exp(-.5*((s[:,None]-s)/60)**2); hp=(k@h)/k.sum(1); hp=.5*np.maximum.accumulate(hp)+.5*(h[0]+(h[-1]-h[0])*s/s[-1])
k=np.exp(-.5*((s[:,None]-s)/30)**2); hp=(k@hp)/k.sum(1); u=np.clip(np.minimum(s,s[-1]-s)/40,0,1); u=u*u*(3-2*u); hp=hp*u+h*(1-u)
tg=np.gradient(P,axis=0); tg/=np.hypot(*tg.T)[:,None]; rt=np.stack([-tg[:,1],tg[:,0]],1); off={}
for sd in (-1,1):
    q=P+rt*sd*22; o=np.clip(hs(q[:,0],q[:,1])-hp,-1.0,5.5); o=np.where((s<34)|(s>s[-1]-34),np.clip(o,-.3,.3)*0,o); kk=np.ones(9)/9; o=np.convolve(np.pad(o,4,mode='edge'),kk,'valid'); off[sd]=o
print('montee : pente max %.1f%%'%(100*np.abs(np.diff(hp)/np.diff(s)).max()),'murs max',off[-1].max().round(1),off[1].max().round(1),'min',off[-1].min().round(1),off[1].min().round(1))
SH=16.5; Hv=None
s2=np.arange(0,s[-1],1.5); px=np.interp(s2,s,P[:,0]); pz=np.interp(s2,s,P[:,1]); ph=np.interp(s2,s,hp); rx=np.interp(s2,s,rt[:,0]); rz=np.interp(s2,s,rt[:,1]); ol=np.interp(s2,s,off[-1]); orr=np.interp(s2,s,off[1])
low=np.zeros(H.shape,bool); bb=np.argwhere((xx>px.min()-50)&(xx<px.max()+50)&(zz>pz.min()-50)&(zz<pz.max()+50))
for a,b in bb:
    d=np.hypot(px-xx[a,b],pz-zz[a,b]); k=d.argmin()
    if d[k]<SH+26 and 30<s2[k]<s[-1]-30:
        sd=(xx[a,b]-px[k])*rx[k]+(zz[a,b]-pz[k])*rz[k]; o=orr[k] if sd>0 else ol[k]; u=np.clip((d[k]-SH+.5)/26.5,0,1); u=u*u*(3-2*u); H[a,b]=(ph[k]+o-.25)*(1-u)+H[a,b]*u
Hp=H.copy(); water=(sea&~flat0&~mosq); Hp[water]=-12; Hv=Hp.copy()
side=fill([band(10,420)])>0; inner=((fill([band(-100,10,SMIN+12,SMAX-12)])>0)|(cv2.dilate(fill(docks),np.ones((33,33),'u1'))>0)|(cv2.dilate(fill([band(-100,-40,SMIN+12,SMAX-12)]),np.ones((25,25),'u1'))>0))&~side
hid=inner[np.clip((zz-Z0).astype(int),0,PZ-1),np.clip((xx-X0).astype(int),0,PX-1)]; Hv[hid]=-12
# rues du bord de carte tombees a l'eau : remblai a la cote 0 (les deux ponts de l'oued gardent l'eau dessous)
_wet=np.zeros((PZ,PX),'u1')
for e in g['E']:
    if e[6]==7 or e[6]==1: continue
    P0=np.asarray(e[2]); 
    if P0[:,1].max()>3140 or P0[:,1].min()<-2600: cv2.polylines(_wet,[np.int32((P0-[X0,Z0])*16)],False,1,28,shift=4)
_w=(_wet[np.clip((zz-Z0).astype(int),0,PZ-1),np.clip((xx-X0).astype(int),0,PX-1)]>0)&(Hp<0); Hp[_w]=0; Hv[_w]=0; print('remblai',_w.sum())
# sommets du relief dont une maille touche la chaussee : abaisses sous la route
from shapely.geometry import LineString as _LS, Polygon as _PG
from shapely.prepared import prep as _prep
_c=(s2>27)&(s2<s[-1]-27); _cor=_prep(_LS(np.c_[px,pz][_c]).buffer(7.0)); _t={}
for a,b in bb:
    for tri in (((a,b),(a,b+1),(a+1,b+1)),((a,b),(a+1,b+1),(a+1,b))):
        if a+1<H.shape[0] and b+1<H.shape[1] and _cor.intersects(_PG([(xx[q],zz[q]) for q in tri])):
            for q in tri: _t[q]=1
for q in _t:
    d=np.hypot(px-xx[q],pz-zz[q]); Hv[q]=min(Hv[q],ph[d<max(20,d.min()+4)].min()-.9)
print('sommets abaisses',len(_t))
rv=np.zeros((PZ,PX),'u1'); cv2.polylines(rv,[np.int32((river-[X0,Z0])*16)],False,1,44,shift=4)
rw=(rv[np.clip((zz-Z0).astype(int),0,PZ-1),np.clip((xx-X0).astype(int),0,PX-1)]>0)&(zz>1500); Hv[rw]=-12; Hp[rw&~flat0]=-12
# talus : largeur utile de chaque cote, sans empieter sur un autre lacet
LAT=(9,12.5,16.5,21,26); LM={}
for sg in (-1,1):
    m=np.full(len(P),6.6)
    for i in range(len(P)):
        for L in LAT:
            q=P[i]+rt[i]*sg*L
            if np.hypot(px-q[0],pz-q[1]).min()<L-.9: break
            m[i]=L
    LM[sg]=m
np.savez('grid.npz',Hp=Hp,Hv=Hv); pickle.dump(dict(P=P,s=s,h=hp,ol=off[-1],or_=off[1],lm=LM),open('hill.pkl','wb'))
im=np.clip(Hv*2+40,0,255).astype('u1'); cv2.imwrite('/home/claude/work/sh/hv.png',cv2.resize(im,None,fx=1.35,fy=1.35)); print(H.shape,Hp.min(),Hp.max())
