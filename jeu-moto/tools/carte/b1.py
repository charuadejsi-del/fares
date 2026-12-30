from base import *
import time; t0=time.time()
zz,xx=np.mgrid[Z0:Z1:4,X0:X1:4]; h4=rho(xx+2,zz+2); land=cv2.resize(((h4>-0.9)*255).astype('u1'),(PX,PZ),interpolation=cv2.INTER_LINEAR)>127
bl=fill([b[2] for b in blocks if not b[1]]); gr=fill([b[2] for b in blocks if b[1]])
strip=fill([band(-93,24.5)]); dock=fill(docks); pk=fill(parks)
sp=fill([band(4,104,-42,92),W([[-222,-80],[222,-80],[222,80],[-222,80]])])      # Grande Poste, Djamaa El Djazair
plz=np.zeros((PZ,PX),'u1')
for x,z,q in plazas: cv2.circle(plz,(int(x-X0),int(z-Z0)),int(q*.62),1,-1)
land=(land|(strip>0)|(dock>0))
free=land&~(bl>0)&~(gr>0)&~(strip>0)&~(pk>0)&~(sp>0)&~(plz>0)&~((dock>0))
m=12; free[:m]=0; free[-m:]=0; free[:,:m]=0; free[:,-m:]=0
free=nd.binary_opening(free,iterations=2)
dt=cv2.distanceTransform(free.astype('u1'),cv2.DIST_L2,5)
lab,n=nd.label(free); c=np.bincount(lab.ravel()); 
np.savez_compressed('masks.npz',land=land,bl=bl,gr=gr,strip=strip,dock=dock,pk=pk,sp=sp,free=free); np.save('dt.npy',dt.astype('f4'))
from skimage.morphology import skeletonize
sk=skeletonize(free); print('squelette',sk.sum(),round(time.time()-t0)); np.save('sk.npy',sk)
