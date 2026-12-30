# Donnees communes : lecture du plan, repere du jeu, relief a 8 m, masques a 1 m
import json,numpy as np,cv2
from scipy import ndimage as nd
D='/home/claude/alger/ex/'
OX,OZ=4200.0,2100.0; X0,Z0,X1,Z1=-4480,-3200,5280,3200; T=160; G=8
t=json.loads(open(D+'part0.bin','rb').read()); L,ax=json.load(open(D+'axis.json')); ax=np.array(ax,float); ax[:,0]+=OX; ax[:,1]+=OZ
r=open(D+'part1.bin','rb').read(); R=np.frombuffer(r[:832000],'<i2').reshape(520,800)*.01
W=lambda P:np.array(P,float)+[OX,OZ]
blocks=[(b[0],b[1],W(b[2])) for b in t['blocks']]; parks=[W(p) for p in t['parks']]; docks=[W(p) for p in t['docks']]; aven=[W(p) for p in t['avenues']]; river=W(t['river']); coast=W(t['coast']); plazas=[(x+OX,z+OZ,q) for x,z,q in t['plazas']]; bridges=[W(p) for p in t['bridges']]
places=[(p[0],p[1],p[2]+OX,p[3]+OZ) for p in json.load(open(D+'places.json'))]
SEA=-3.6; WALK=2.31
def axpos(s):
    s=np.atleast_1d(np.asarray(s,float)); f=np.clip((s+512)/8,0,len(ax)-1.001); i=f.astype(int); q=ax[i]+(ax[i+1]-ax[i])*(f-i)[:,None]; n=np.hypot(q[:,2],q[:,3]); q[:,2:]/=n[:,None]; return q
def lat(s,v):
    q=axpos(s); return np.stack([q[:,0]-q[:,3]*v,q[:,1]+q[:,2]*v],1)
SMIN,SMAX=-480.0,10100.0
def band(v0,v1,s0=SMIN,s1=SMAX,st=8):
    s=np.arange(s0,s1+.1,st); return np.concatenate([lat(s,v0),lat(s,v1)[::-1]])
def rho(x,z):      # relief d'origine (m), +2 : niveau de la rue du front de mer = 0
    return nd.map_coordinates(R,[(np.asarray(z,float)-OZ+5712)/14,(np.asarray(x,float)-OX+9120)/14],order=1,mode='nearest')+2.0
PX=int(X1-X0); PZ=int(Z1-Z0)      # masques : 1 m par pixel
def fill(polys,val=1,im=None):
    im=np.zeros((PZ,PX),'u1') if im is None else im
    for p in polys: cv2.fillPoly(im,[np.int32(np.round((p-[X0,Z0])*16))],val,shift=4)
    return im
