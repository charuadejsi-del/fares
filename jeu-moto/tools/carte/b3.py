# Reseau complet : rues, rocade, liaisons, port, parcs, montee du Maqam, ponts
from base import *
import pickle,networkx as nx
from shapely.geometry import LineString,Polygon,Point
from shapely.strtree import STRtree
N,E=pickle.load(open('g0.pkl','rb')); ln=lambda P:float(np.hypot(*np.diff(P,axis=0).T).sum())
K=nx.Graph([(e[0],e[1]) for e in E]); big=max(nx.connected_components(K),key=len); E=[e for e in E if e[0] in big]; nid=max(N)+1
N={k:np.array(v) for k,v in N.items() if k in big}
ED=[]      # [a,b,pts,W facades,demi-chaussee,trottoir,type]
SHR=1.1
def prof(W): 
    w=min(max((W-7.0)/2,1.25),3.3) if W<24 else min(5.0,3.3+(W-24)*.28); return (W-2*w)/2,w
for a,b,P,W,wm in E:
    W2=min(W,60)+2*SHR; h,w=prof(min(W2,34)); ED.append([a,b,P,W2,h,w,2 if W2>15.5 else 0])
# avenues : noeuds et rues ramenes sur les lignes du plan
from shapely.ops import substring
DT=np.load('dt.npy'); AV=[LineString(a) for a in aven]; onav={}
for k in N:
    p=Point(N[k]); d=[l.distance(p) for l in AV]; i=int(np.argmin(d))
    if d[i]<9.5: onav[k]=i; N[k]=np.array(AV[i].interpolate(AV[i].project(p)).coords[0])
nav=0
for e in ED:
    a,b,P=e[:3]
    if a in onav and b in onav:
        l=None
        for i in {onav[a],onav[b]}:
            if AV[i].distance(Point(N[a]))<10 and AV[i].distance(Point(N[b]))<10 and max(AV[i].distance(Point(p)) for p in P)<13: l=AV[i]; break
        if l is not None:
            u,v=l.project(Point(N[a])),l.project(Point(N[b]))
            if abs(u-v)<2: continue
            Q=np.array(substring(l,u,v).coords); Q[0]=N[a]; Q[-1]=N[b]
            m=np.array([l.interpolate(u+(v-u)*q).coords[0] for q in np.linspace(.25,.75,7)]); w0=np.median(DT[np.clip((m[:,1]-Z0).astype(int),0,PZ-1),np.clip((m[:,0]-X0).astype(int),0,PX-1)])*2
            W2=max(14.0,min(w0,40))+2*SHR; h,w=prof(min(W2,34)); e[2]=Q; e[3:]=[W2,h,w,2]; nav+=1; continue
    Q=P.copy(); Q[0]=N[a]; Q[-1]=N[b]; e[2]=Q
print('aretes sur avenue',nav,'largeurs',np.percentile([e[3] for e in ED if e[6]==2],[5,25,50,75,95]).round(1))
def new(p):
    global nid; N[nid]=np.array(p,float); nid+=1; return nid-1
# projection sur l'axe de la rocade
SS=np.arange(-470,10090,4.0); AX=axpos(SS)
def sv(p):
    d=np.hypot(AX[:,0]-p[0],AX[:,1]-p[1]); i=d.argmin(); q=AX[i]; s=SS[i]+(p[0]-q[0])*q[2]+(p[1]-q[1])*q[3]; q=axpos(s)[0]; return s,(p[1]-q[1])*q[2]-(p[0]-q[0])*q[3]
ks=list(N); S=np.array([sv(N[k]) for k in ks]); fr=[(S[i][0],S[i][1],k) for i,k in enumerate(ks) if 22<S[i][1]<47]; fr.sort()
wd={}
for e in ED:
    for q in e[:2]: wd.setdefault(q,[]).append(e[3])
def score(k): w=sorted(wd.get(k,[0]),reverse=True); return (w[2] if len(w)>2 else 0)
forb=lambda s:-40<s<92 or 8995<s<9210      # devant la Grande Poste et l'entree de la mosquee
cand=sorted([(-min(score(k),24),s,v,k) for s,v,k in fr if not forb(s)]); J=[]
for s_ in (-52,106): s,v,k=min(fr,key=lambda q:abs(q[0]-s_)); J.append((s,v,k)); print('  acces poste',round(s),round(v))
for sc,s,v,k in cand:
    gap=170 if sc<-16 else 260
    if all(abs(s-j[0])>gap for j in J) and s<9950 and s>-440: J.append((s,v,k))
J.sort(); print('jonctions rocade',len(J),[int(j[0]) for j in J])
RN=[]
for s,v,k in J:
    r=new(lat(s,-6.5)[0]); RN.append((s,r,k)); ED.append([k,r,np.stack([N[k],N[r]]),16,4.6,0,6])
a0=new(lat(-445,-6.5)[0]); RN.insert(0,(-445,a0,None)); a1=new(lat(10040,-6.5)[0]); RN.append((10040,a1,None))
for (s0,r0,_),(s1,r1,_) in zip(RN[:-1],RN[1:]):
    n=max(2,int((s1-s0)/20)); P=lat(np.linspace(s0,s1,n),-6.5); P[0]=N[r0]; P[-1]=N[r1]; ED.append([r0,r1,P,28,14.0,0,1])
# --- port : axes au milieu des quais, reliés aux jonctions
mk=fill(docks); st=fill([band(-48,220)])
dk=(mk>0)&(st==0); dk=nd.binary_erosion(dk,iterations=16)
from skimage.morphology import skeletonize
import sknw
dsk=skeletonize(dk); g=sknw.build_sknw(dsk.astype('u2'),multi=True,iso=False,ring=False); M={}
def rdp(P,eps):
    if len(P)<3: return P
    d=P[-1]-P[0]; L=np.hypot(*d); q=np.abs((P[1:-1,0]-P[0,0])*d[1]-(P[1:-1,1]-P[0,1])*d[0])/L if L>1e-6 else np.hypot(*(P[1:-1]-P[0]).T); i=q.argmax()
    return P[[0,-1]] if q[i]<eps else np.vstack([rdp(P[:i+2],eps)[:-1],rdp(P[i+1:],eps)])
DE=[]
for a,b,k in g.edges(keys=True):
    p=g[a][b][k]['pts'].astype(int); P=np.stack([p[:,1]+X0+.5,p[:,0]+Z0+.5],1).astype(float)
    if len(P)<8: continue
    for q in (a,b):
        if q not in M: M[q]=np.array([float(g.nodes[q]['o'][1])+X0+.5,float(g.nodes[q]['o'][0])+Z0+.5])
    if np.hypot(*(P[0]-M[a]))>np.hypot(*(P[-1]-M[a])): P=P[::-1]
    P=np.vstack([M[a],P,M[b]]); DE.append([a,b,P])
for it in range(3):
    dg={}; 
    for a,b,P in DE:
        for q in (a,b): dg[q]=dg.get(q,0)+1
    DE=[e for e in DE if not(min(dg[e[0]],dg[e[1]])==1 and ln(e[2])<55)]
m2={}
for a,b,P in DE:
    for q in (a,b):
        if q not in m2: m2[q]=new(M[q])
    ED.append([m2[a],m2[b],rdp(P,5.0),40,5.0,0,5])
dn=[(q,*sv(N[q])) for q in m2.values()]; gates=[]
for s,r,k in RN[1:-1]:
    if not any(Polygon(d).contains(Point(lat(s,-75)[0])) for d in docks): continue
    c=[(np.hypot(*(N[q]-lat(s,-70)[0])),q) for q,_,_ in dn]; d,q=min(c)
    if d<420: p=new(lat(s,-62)[0]); ED.append([r,p,np.stack([N[r],N[p]]),16,4.6,0,6]); ED.append([p,q,np.stack([N[p],N[q]]),40,5.0,0,5]); gates.append(s)
print('port : noeuds',len(m2),'portes',[int(s) for s in gates])
# --- parcs
def nearest(p,flt=None):
    b=min(((np.hypot(*(N[k]-p)),k) for k in N if flt is None or flt(k))); return b
def smooth(C,step=6.0):
    C=np.array(C,float); out=[]
    for i in range(len(C)-1):
        p0,p1,p2,p3=C[max(i-1,0)],C[i],C[i+1],C[min(i+2,len(C)-1)]; n=max(2,int(np.ceil(np.hypot(*(p2-p1))/step)))
        for t0 in np.arange(n)/n: out.append(.5*((2*p1)+(-p0+p2)*t0+(2*p0-5*p1+4*p2-p3)*t0**2+(-p0+3*p1-3*p2+p3)*t0**3))
    out.append(C[-1]); return np.array(out)
city=set(N)-set(m2.values())-{r for _,r,_ in RN}
def ribbon(C,typ=3,h=4.2,w=1.9,ends=(1,1)):
    C=[np.array(c,float) for c in C]; ids=[]
    for e,idx in zip(ends,(0,-1)):
        if e: d,k=nearest(C[idx],lambda k:k in city); assert d<120,(C[idx],d); ids.append(k); C[idx]=N[k]
        else: ids.append(None)
    P=smooth(C); a=ids[0] if ids[0] is not None else new(P[0]); b=ids[1] if ids[1] is not None else new(P[-1]); P[0]=N[a]; P[-1]=N[b]; ED.append([a,b,P,2*(h+w),h,w,typ]); return a,b
RIB=[]
mq=np.array([-2012.0,956.0]); ER=40.0
a,top=ribbon([(-2076,761),(-2092,820),(-2075,880),mq+[-34,-31]],3,4.6,2.0,(1,0))       # arrivee sur l'esplanade
b,_=ribbon([(-2723,1475),(-2560,1345),(-2400,1215),(-2240,1090),(-2110,1010),mq+[-44,10]],3,4.2,1.9,(0,0)); 
ribbon([(-3038,1865),(-2940,1740),(-2830,1600),N[b]],3,4.2,1.9,(1,0)); ED[-1][1]=b; ED[-1][2][-1]=N[b]
wst=ED[-2][1]
ribbon([(-4338,590),(-4150,505),(-3950,420),(-3799,351)]); ribbon([(2546,1970),(2600,2045),(2676,2152)]); ribbon([(2434,2316),(2500,2150),(2578,1976)]); ribbon([(956,2211),(985,2080),(1026,1929)]); ribbon([(3904,2474),(3908,2410),(3911,2354)])
ribbon([(-1905,806),(-1940,880),mq+[38,-26]],3,4.2,1.9,(1,0)); est=ED[-1][1]
# esplanade : anneau
import math
ring=[(math.atan2(*(N[q]-mq)[::-1]),q) for q in (top,wst,est)]; ring.sort()
for (a0_,q0),(a1_,q1) in zip(ring,ring[1:]+[(ring[0][0]+2*math.pi,ring[0][1])]):
    A=np.linspace(a0_,a1_,max(4,int((a1_-a0_)*31/6))); P=mq+31*np.stack([np.cos(A),np.sin(A)],1); P=np.vstack([N[q0],P[1:-1],N[q1]]); ED.append([q0,q1,P,20,5.0,0,8])
# --- montee en lacets
_,k0=nearest(np.array([-1437.0,412.0]),lambda k:k in city); _,k1=nearest(np.array([-2024.0,672.0]),lambda k:k in city)
C=[N[k0],(-1475,432),(-1530,424),(-1600,402),(-1690,380),(-1765,366),(-1815,370),(-1836,394),(-1824,420),(-1776,440),(-1690,480),(-1604,538),(-1540,588),(-1492,640),(-1470,686),(-1484,716),(-1524,722),(-1590,704),(-1680,684),(-1770,676),(-1850,684),(-1920,694),(-1980,684),N[k1]]
P=smooth(C,3.0)
for q in range(6): P[1:-1]=(P[:-2]+2*P[1:-1]+P[2:])/4
ED.append([k0,k1,P,13.2,5.0,1.6,4]); print('montee',round(ln(P)),'m',rho(P[::20,0],P[::20,1]).round(1).tolist())
# --- ponts
for B in bridges[:2]:
    a=nearest(B[0],lambda k:k in city and N[k][0]<B[0][0]+30)[1]; b=nearest(B[1],lambda k:k in city and N[k][0]>B[1][0]-30)[1]; ED.append([a,b,np.array([N[a],B[0]+[20,0],B[1]-[20,0],N[b]]),14,4.4,1.9,7]); print('pont',np.round(N[a]),np.round(N[b]))
# --- controle
K=nx.MultiGraph(); [K.add_edge(e[0],e[1]) for e in ED]; cc=sorted(nx.connected_components(K),key=len,reverse=True); print('composantes',[len(c) for c in cc[:5]]); keep=cc[0]
ED=[e for e in ED if e[0] in keep]; ids=sorted(keep); mp={k:i for i,k in enumerate(ids)}; NN=np.array([N[k] for k in ids]); ED=[[mp[e[0]],mp[e[1]]]+e[2:] for e in ED]
print('noeuds',len(NN),'aretes',len(ED),'km',sum(ln(e[2]) for e in ED)/1000,'types',np.bincount([e[6] for e in ED]))
pickle.dump(dict(N=NN,E=ED,J=[(s,mp.get(r),mp.get(k) if k is not None else -1) for s,r,k in RN],gates=gates,maqam=mq,hill=P,k0=mp[k0],k1=mp[k1]),open('g1.pkl','wb'))
S=.42; im=np.full((int((Z1-Z0)*S),int((X1-X0)*S),3),40,'u1'); f=lambda P:np.int32(np.round((np.asarray(P)-[X0,Z0])*S*16))
for z,q,P in blocks: cv2.fillPoly(im,[f(P)],(100,130,150) if not q else (80,140,80),cv2.LINE_AA,4)
col={0:(70,70,200),1:(0,220,255),2:(60,160,255),3:(120,255,120),4:(255,80,255),5:(255,200,60),6:(255,255,255),7:(255,0,255),8:(0,255,0)}
for e in ED: cv2.polylines(im,[f(e[2])],False,col[e[6]],1 if e[6]==0 else 2,cv2.LINE_AA,4)
cv2.imwrite('/home/claude/work/sh/g1.png',im); print(im.shape)
