# Ilots, trottoirs, iles du front de mer, carte des sols, dalles : tout ce qui est au sol
from base import *
import pickle,shapely; from shapely.geometry import LineString,Polygon,Point,MultiPolygon,box
from shapely.ops import unary_union; from shapely.strtree import STRtree
g=pickle.load(open('g1.pkl','rb')); gz=np.load('grid.npz'); Hp,Hv=gz['Hp'],gz['Hv']; hill=pickle.load(open('hill.pkl','rb'))
def hs(x,z,A=Hp):      # meme triangulation que le maillage du jeu : diagonale (i,j)-(i+1,j+1)
    x=np.asarray(x,float); z=np.asarray(z,float); a=np.clip((x-X0)/G,0,A.shape[1]-1.001); b=np.clip((z-Z0)/G,0,A.shape[0]-1.001); i=a.astype(int); j=b.astype(int); u=a-i; v=b-j
    h00=A[j,i]; h10=A[j,i+1]; h01=A[j+1,i]; h11=A[j+1,i+1]; return np.where(u>=v,h00+(h10-h00)*u+(h11-h10)*v,h00+(h11-h01)*u+(h01-h00)*v)
def ccw(P):      # sens tel que la normale exterieure soit a gauche du parcours r=(n.z,-n.x)
    A=np.sum(P[:,0]*np.roll(P[:,1],-1)-P[:,1]*np.roll(P[:,0],-1)); return P if A<0 else P[::-1]
def nrm(P):      # normale exterieure de chaque arete (parcours r ; n=(-r.z,r.x))
    r=np.roll(P,-1,0)-P; L=np.hypot(*r.T); r=r/np.maximum(L,1e-9)[:,None]; return r,np.stack([-r[:,1],r[:,0]],1),L
def clean(P,eps=.4):
    keep=[P[0]]
    for q in P[1:]:
        if np.hypot(*(q-keep[-1]))>eps: keep.append(q)
    if np.hypot(*(keep[0]-keep[-1]))<eps: keep.pop()
    return np.array(keep)
def offset(P,w):      # polygone decale vers l'exterieur, largeur par arete ; meme nombre de sommets
    r,n,L=nrm(P); c=(P*n).sum(1)+w; O=np.zeros_like(P); m=len(P)
    for k in range(m):
        a=(k-1)%m; D=n[a,0]*n[k,1]-n[a,1]*n[k,0]; wm=max(abs(w[a]),abs(w[k]))
        if abs(D)>.12:
            q=np.array([(c[a]*n[k,1]-c[k]*n[a,1])/D,(n[a,0]*c[k]-n[k,0]*c[a])/D]); d=q-P[k]; l=np.hypot(*d)
            O[k]=P[k]+d*min(1,2.3*wm/max(l,1e-6))
        else: O[k]=P[k]+(n[a]*w[a]+n[k]*w[k])*.5
    return O
EL=[LineString(e[2]) for e in g['E']]; ET=STRtree(EL)
def side_w(p,n):      # rue en face de la facade : largeur du trottoir
    q=Point(p+n*4.0); b=ET.query_nearest(q); i=int(b[0]); e=g['E'][i]; d=EL[i].distance(Point(p))
    if e[6] in (4,5,1): return 2.4,0,max(d,8)
    w=min(e[5] if e[5]>0 else 2.4,max(1.2,d-2.7)); return w,e[6],e[3]
COTE=Polygon(band(-140,24.0)).buffer(0)
mosque=box(OX-262,OZ-105,OX+262,OZ+128); poste=Polygon(np.vstack([lat(np.arange(-40,92,6),44),lat(np.arange(-40,92,6),104)[::-1]])).buffer(0)
hillL=LineString(hill['P']); hz=hillL.buffer(16.0); MQ=Point(*g['maqam']); ESP=MQ.buffer(46.0,32)
rib=[(LineString(e[2]),e[4],e[5]) for e in g['E'] if e[6]==3]; RIB=unary_union([l.buffer(h+.02,cap_style=2,join_style=2) for l,h,w in rib])
BL=[]      # [I (facade ou bord interieur), O (bordure), w, vert, zone, types de rue]
nb=0
for zone,gr,P in blocks:
    c=P.mean(0)
    if not(X0+2<c[0]<X1-2 and Z0+2<c[1]<Z1-2): continue
    q=Polygon(P).buffer(0).buffer(-1.1,join_style=2)
    if q.is_empty: continue
    if q.geom_type!='Polygon': q=max(q.geoms,key=lambda a:a.area)
    if q.area<60: continue
    I=ccw(clean(np.array(q.exterior.coords)[:-1],.8))
    if len(I)<3 or Polygon(I).intersection(COTE).area>4: continue
    r,n,L=nrm(I); m=(I+np.roll(I,-1,0))*.5; W=[side_w(m[k],n[k]) for k in range(len(I))]; w=np.array([a[0] for a in W]); sh=L<6.5
    for k in range(len(I)):      # pan coupe : trottoir moyen des voisins
        if sh[k]: w[k]=(w[k-1]+w[(k+1)%len(I)])*.5
    BL.append([I,offset(I,w),w,gr,zone,[a[1] for a in W],[a[2] for a in W],1 if not gr else 0]); nb+=1
print('ilots',nb,'trottoir median',np.median(np.concatenate([b[2] for b in BL])))
# ---- iles (bordure peinte + bande pavee + interieur)
ISL=[]; CAP=[]      # (polygone exterieur, largeur de bande) ; (polygone, matiere, y)
def island(poly,w,wall=0):
    for q in (getattr(poly,'geoms',[poly])):
        if q.is_empty or q.area<6: continue
        O=ccw(clean(np.array(q.exterior.coords)[:-1],.5)); 
        if len(O)>=3: ISL.append((O,offset(O,-np.full(len(O),float(w))),w,wall))
def bnd(v0,v1,s0,s1,st=12): 
    n=max(2,int(np.ceil((s1-s0)/st))+1); s=np.linspace(s0,s1,n); return Polygon(np.vstack([lat(s,v0),lat(s,v1)[::-1]])).buffer(0)
DU=unary_union([Polygon(d).buffer(0) for d in docks]); ss=np.arange(-440,10040,4.0); ind=np.array([DU.contains(Point(p)) for p in lat(ss,-62)]); RV=LineString(river).buffer(30)
inr=np.array([RV.contains(Point(p)) for p in lat(ss,-40)])|np.array([RV.contains(Point(p)) for p in lat(ss,-70)]); print('riviere s',ss[inr].min(),ss[inr].max(),'quais',ss[ind].min(),ss[ind].max())
SR0,SR1=ss[inr].min()-6,ss[inr].max()+6
def runs(mask):
    o=[]; k=0
    while k<len(mask):
        if mask[k]:
            j=k
            while j+1<len(mask) and mask[j+1]: j+=1
            o.append((ss[k],ss[j])); k=j+1
        else: k+=1
    return o
J=[a[0] for a in g['J'][1:-1]]; gates=g['gates']
CAP.append((bnd(-24,24,-446,10046),1,0.0))
def cut(a,b,gaps,m):      # intervalles [a,b] prives des ouvertures
    o=[]; x=a
    for q in sorted(gaps):
        if q-m>x: o.append((x,min(b,q-m)))
        x=max(x,q+m)
    if x<b: o.append((x,b))
    return [(u,v) for u,v in o if v-u>6]
PO=(-36,127)
for a,b in cut(-440,10040,J,9):
    if a<0<b: continue      # esplanade de la Grande Poste
    if a<SR1 and b>SR0: 
        for u,v in ((a,SR0-10),(SR1+10,b)):
            if v-u>6: island(bnd(9,22,u,v),1.2); CAP.append((bnd(10.1,20.9,u+1.1,v-1.1),3,.15))
        continue
    island(bnd(9,22,a,b),1.2); CAP.append((bnd(10.1,20.9,a+1.1,b-1.1),3,.15))
esp=unary_union([bnd(9,44.5,*PO),bnd(44,106,-42,94)]); island(esp,2.0); CAP.append((esp.buffer(-1.9,join_style=2),2,.155))
for a,b in cut(-446,10046,J,11): island(bnd(-7.7,-5.3,a,b,14),.55); CAP.append((bnd(-7.25,-5.75,a+.5,b-.5,14),4,.15))
prom=[]
for a,b in runs(~ind&~((ss>SR0)&(ss<SR1))): prom.append((a,b)); island(bnd(-91,-21,a,b),2.6); CAP.append((bnd(-44,-23.5,a+2.5,b-2.5),3,.15)); CAP.append((bnd(-88.5,-44,a+2.5,b-2.5),2,.155))
for a,b in runs(ind&~((ss>SR0)&(ss<SR1))):
    for u,v in cut(a+2,b-2,gates,11): island(bnd(-31,-21,u,v),1.0); CAP.append((bnd(-30.1,-21.9,u+.9,v-.9),3,.15))
quai=unary_union([DU,*[bnd(-91,-20,a-3,b+3) for a,b in runs(ind)]]).difference(bnd(-23.5,420,-470,10080)).buffer(-.01); CAP.append((quai,5,0.0))
MOLE=unary_union([bnd(-91,24,-446,SR0),bnd(-24,24,SR0-2,SR1+2),bnd(-91,24,SR1,10046),quai])      # terre ferme cote mer : murs de quai autour
beach=[(4700,min(SR0-60,7350))]; print('promenades',[(int(a),int(b)) for a,b in prom],'plage',beach)
# places rondes, parcs
for x,z,q in plazas: island(Point(x,z).buffer(q*.62-1.0,16),2.0)
PK=[]
for i,p in enumerate(parks):
    q=Polygon(p).buffer(0).difference(RIB).difference(hz).difference(ESP).buffer(-.6)
    for a in getattr(q,'geoms',[q]):
        if a.area>40: PK.append((i,a)); island(a,1.8)
print('iles',len(ISL),'dalles',len(CAP))
# ---- carte des sols, 2 m par pixel : R distance a la bordure (x10 cm), G herbe, B dallage
raised=np.zeros((PZ,PX),'u1')
for b in BL: cv2.fillPoly(raised,[np.int32((b[1]-[X0,Z0])*16)],1,shift=4)
for O,I,w,_ in ISL: cv2.fillPoly(raised,[np.int32((O-[X0,Z0])*16)],1,shift=4)
sd=cv2.distanceTransform(1-raised,cv2.DIST_L2,5)
gra=np.zeros((PZ,PX),'u1'); pav=np.zeros((PZ,PX),'u1')
for i,a in PK: cv2.fillPoly(gra,[np.int32((np.array(a.exterior.coords)-[X0,Z0])*16)],255,shift=4)
cv2.fillPoly(gra,[np.int32((np.array(a.exterior.coords)-[X0,Z0])*16) for a in getattr(hz,'geoms',[hz])],255,shift=4)
from shapely.ops import substring as _ss
for q in (_ss(hillL,0,36),_ss(hillL,hillL.length-38,hillL.length)): cv2.fillPoly(gra,[np.int32((np.array(q.buffer(5.4,cap_style=2).exterior.coords)-[X0,Z0])*16)],0,shift=4)
for b in BL:
    if b[3]: cv2.fillPoly(gra,[np.int32((b[0]-[X0,Z0])*16)],255,shift=4)
for x,z,q in plazas: cv2.circle(pav,(int(x-X0),int(z-Z0)),int(q*.62),255,-1)
cv2.fillPoly(pav,[np.int32((np.array(mosque.exterior.coords)-[X0,Z0])*16)],255,shift=4); cv2.fillPoly(pav,[np.int32((np.array(ESP.exterior.coords)-[X0,Z0])*16)],255,shift=4)
half=lambda a,m=cv2.INTER_AREA:cv2.resize(a,(PX//2,PZ//2),interpolation=m)
sol=np.dstack([half(np.clip(sd*20,0,255).astype('u1')),half(gra),half(pav)]); cv2.imwrite('sol.png',sol[:,:,::-1]); print('sol',sol.shape)
pickle.dump(dict(BL=BL,ISL=ISL,CAP=CAP,PK=PK,MOLE=MOLE,prom=prom,beach=beach,docks=runs(ind),SR=(SR0,SR1),quai=quai,hz=hz,RIB=RIB,rib=rib,gates=gates,J=J,mosque=mosque,poste=poste,ESP=ESP),open('sol.pkl','wb'))
