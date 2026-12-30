# Remet la voirie d'aplomb : feux et poteaux sur les trottoirs, voitures garees collees a la bordure. Relit ville.bin et reseau.bin, ecrit ville.bin et feux.bin
from base import *
import pickle,struct,zstandard,json,sys
from shapely.geometry import Polygon,Point,LineString,box
from shapely.strtree import STRtree
from shapely.prepared import prep
O='/home/claude/pc/carte/'; S=pickle.load(open('sol.pkl','rb')); dz=zstandard.ZstdDecompressor(); cx=zstandard.ZstdCompressor(level=15)
raw=open(O+'reseau.bin','rb').read(); n=struct.unpack('<I',raw[4:8])[0]; b=dz.decompress(raw[8:],max_output_size=n); nj=struct.unpack('<I',b[:4])[0]; J=json.loads(b[4:4+nj]); o=4+nj; P=[]
for k in J['parts']: P.append(b[o:o+k]); o+=k
N=np.frombuffer(P[0],'<f4').reshape(-1,2).astype(float); en=np.frombuffer(P[1],'<i4').reshape(-1,2); ea=np.frombuffer(P[2],'<f4').reshape(-1,4).astype(float); eo=np.frombuffer(P[3],'<i4'); pts=np.frombuffer(P[4],'<f4').reshape(-1,2).astype(float)
adj=[[] for _ in N]
for e,(a,c) in enumerate(en): adj[a].append(e); adj[c].append(e)
# trottoirs : contour exterieur (ligne de bordure) des ilots et des iles
G=[Polygon(b_[1]).buffer(0) for b_ in S['BL']]+[Polygon(i[0]).buffer(0) for i in S['ISL']]; G=[g for q in G for g in getattr(q,'geoms',[q]) if g.area>1]; TR=STRtree(G); print('trottoirs',len(G))
def inside(p): 
    q=Point(p); return any(G[i].contains(q) for i in TR.query(q))
def ray(p,d,L):      # premiere entree dans un trottoir le long de d : distance, ou None
    l=LineString([p,p+d*L]); best=None
    for i in TR.query(l):
        x=l.intersection(G[i]); 
        if x.is_empty: continue
        for g in getattr(x,'geoms',[x]):
            t=min(np.dot(np.array(c)-p,d) for c in g.coords); best=t if best is None else min(best,t)
    return best
def epts(e): return pts[eo[e]:eo[e+1]]
# ---- feux
out=[]; mv=0; no=0; dist=[]
for n in J['feux']:
    for e in adj[n]:
        rev=en[e][0]!=n; p=epts(e); p=p[::-1] if rev else p; d=(p[1]-p[0])/np.hypot(*(p[1]-p[0])); ty=int(ea[e][3]); L=np.hypot(*np.diff(p,axis=0).T).sum()
        if ty in(6,5) or L<26: continue
        h=ea[e][1]; back0=13. if ty==1 else min(L*.4,9.); r=np.array([d[1],-d[0]]); old=p[0]+d*back0+r*((h+.7) if ty!=1 else 14.6); bad=not inside(old); mv+=bad; ok=None
        cs=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))]
        for back in [back0]+list(np.arange(back0+1.5,min(L*.5,back0+16),1.5))+list(np.arange(back0-1.5,4,-1.5)):
            i=min(np.searchsorted(cs,back)-1,len(p)-2); i=max(i,0); dd=(p[i+1]-p[i])/np.hypot(*(p[i+1]-p[i])); c=p[i]+dd*(back-cs[i]); rr=np.array([dd[1],-dd[0]]); a=2.0 if ty!=1 else 8.5; t=ray(c+rr*a,rr,16)
            if t is None: continue
            q=c+rr*(a+t+.6)
            if t<h+8 and inside(q) and inside(q+rr*.25): ok=(q,dd); break
        if ok is None: no+=1; continue
        out.append((e*2+(1 if rev else 0),ok[0][0],ok[0][1],ok[1][0],ok[1][1])); dist.append(np.hypot(*(ok[0]-old)))
print('feux',len(out)+no,'hors trottoir avant',mv,'replaces',len(out),'supprimes',no,'deplacement median',np.median(dist).round(1),'max',np.max(dist).round(1)); open(O+'feux.bin','wb').write(np.array(out,'<f4').tobytes())
# ---- tuiles
raw=open('ville_07.bin','rb').read(); _,NX,NZ,NC=struct.unpack('<4sIII',raw[:16]); idx=np.frombuffer(raw[16:16+NX*NZ*12],'<u4').reshape(-1,3); CATS=['bat','trot','mark','rue','grand','pin','palm','shrub','lamp','park','sign','mur','rond','banc','ilot','cap','cont','bal','born']; assert NC==len(CATS)
st={c:[0,0,0] for c in('lamp','born','rue','grand','palm','pin')}; pk=[0,0,0]; sh=[]; blob=b''; nid=np.zeros_like(idx); base=16+NX*NZ*12
TI={}; EL=[LineString(epts(e)) for e in range(len(en))]; ET=STRtree(EL); clear=[]
for k in range(NX*NZ):
    if idx[k][0]==0: continue
    r_=dz.decompress(raw[idx[k][0]:idx[k][0]+idx[k][1]],max_output_size=int(idx[k][2])); c_=np.frombuffer(r_[:NC*4],'<u4'); o=NC*4; A={}
    for c,m in zip(CATS,c_): A[c]=np.frombuffer(r_[o:o+m*4],'<f4').copy(); o+=int(m)*4
    ox,oz=X0+(k%NX)*T,Z0+(k//NX)*T; rd=A['rond'].reshape(-1,3); drop=np.zeros(len(rd),bool)
    for c in st:
        a=A[c].reshape(-1,12); keep=np.ones(len(a),bool)
        for i in range(len(a)):
            p=np.array([a[i,3]+ox,a[i,11]+oz],float); st[c][0]+=1
            if inside(p): continue
            near=ET.query_nearest(Point(p),max_distance=30)
            if len(near)==0: continue
            e=int(near[0]); ty=int(ea[e][3]); dd=EL[e].distance(Point(p))
            if ty in(4,8,3) or dd>ea[e][1]-.2 and ty!=1: continue      # montee, allees de parc, ou deja hors chaussee
            if ty==1 and (dd<2.8 or dd>13.2): continue
            st[c][1]+=1; keep[i]=False; j=np.where(np.hypot(rd[:,0]-p[0],rd[:,1]-p[1])<.35)[0]; drop[j]=True
        A[c]=a[keep].reshape(-1)
    A['rond']=rd[~drop].reshape(-1)
    a=A['park'].reshape(-1,8); keep=np.ones(len(a),bool)
    for i in range(len(a)):
        p=a[i,[0,2]].astype(float); y=a[i,3]; f=np.array([-np.sin(y),-np.cos(y)]); r=np.array([-f[1],f[0]]); pk[0]+=1
        T_=[]
        for s in(-1.7,0,1.7): t=ray(p+f*s-r*.6,r,4.5); T_.append(None if t is None else t-.6)
        if any(t is None for t in T_): keep[i]=False; pk[1]+=1; continue
        t=min(T_)
        if max(T_)-t>.7: keep[i]=False; pk[1]+=1; continue      # bordure en biais ou angle de rue
        m=t-.88-.10; p=p+r*m; a[i,0],a[i,2]=p; sh.append(m); near=int(ET.nearest(Point(p))); clear.append((EL[near].distance(Point(p))-.88,ea[near][1],near))
    A['park']=a[keep].reshape(-1)
    TI[k]=A
# ---- couloir libre de chaque rue : bordures reelles moins les voitures garees
def side(e,p):      # abscisse et ecart signe (+ a droite de a vers b)
    P_=epts(e); s0=EL[e].project(Point(p)); q=np.array(EL[e].interpolate(s0).coords[0]); u=np.array(EL[e].interpolate(min(s0+.5,EL[e].length)).coords[0])-np.array(EL[e].interpolate(max(s0-.5,0)).coords[0]); u/=max(np.hypot(*u),1e-6); return s0,float(np.dot(p-q,np.array([-u[1],u[0]])))
PKE={}
for k,A in TI.items():
    a=A['park'].reshape(-1,8)
    for i in range(len(a)):
        p=a[i,[0,2]].astype(float); e=int(ET.nearest(Point(p))); s0,v=side(e,p); PKE.setdefault(e,[]).append((k,i,v))
V=np.zeros((len(en),8),'<f4'); rem={}; W=[]; nar=0; sup=0
for e in range(len(en)):
    ty=int(ea[e][3]); h=ea[e][1]; L=EL[e].length; m=min(9.,L*.3); R=[];Q=[]
    for s0 in np.linspace(m,L-m,max(2,int((L-2*m)/6)+1)):
        q=np.array(EL[e].interpolate(s0).coords[0]); u=np.array(EL[e].interpolate(min(s0+.5,L)).coords[0])-np.array(EL[e].interpolate(max(s0-.5,0)).coords[0]); u/=max(np.hypot(*u),1e-6); r=np.array([-u[1],u[0]])
        a=ray(q,r,16.); c=ray(q,-r,16.); R.append(min(a if a is not None else h+1,h+3)); Q.append(min(c if c is not None else h+1,h+3))
    hi=float(np.percentile(R,15))-.25; lo=-(float(np.percentile(Q,15))-.25)
    if ty in(1,4,8): V[e,:6]=[0,0,0,0,2*h,0]; continue
    for it in range(2):
        a,b_=lo,hi
        for k,i,v in PKE.get(e,[]) if it==0 else []:
            if v>0: b_=min(b_,v-.88-.30)
            else: a=max(a,v+.88+.30)
        w=b_-a
        if w>=4.5 or not PKE.get(e): break
        for k,i,v in PKE[e]: rem.setdefault(k,set()).add(i); sup+=1
    c=(a+b_)/2; W.append(w)
    if w>=12.6: q0=1.8; q1=min(5.2,w/2-1.3); V[e,:6]=[c+q0,c+q1,-(c-q0),-(c-q1),w,2]
    else:
        q0=min(max(w/4,1.05),2.1); V[e,:6]=[c+q0,c+q0,-(c-q0),-(c-q0),w,1]; nar+=w<4.2
# ---- radars fixes, panneaux de vitesse et barrages
def pt(e,rev,s0):      # point de l'axe, sens de marche, droite
    L=EL[e].length; x=L-s0 if rev else s0; q=np.array(EL[e].interpolate(x).coords[0]); u=np.array(EL[e].interpolate(min(x+1,L)).coords[0])-np.array(EL[e].interpolate(max(x-1,0)).coords[0]); u/=max(np.hypot(*u),1e-6); u=-u if rev else u; return q,u,np.array([-u[1],u[0]])
def bord(e,rev,s0,plus):      # point sur le trottoir de droite
    q,u,r=pt(e,rev,s0); a=ray(q+r*(.5 if ea[e][3]!=1 else 9.),r,22.)
    if a is None: return q+r*15.4 if ea[e][3]==1 else None
    p=q+r*((.5 if ea[e][3]!=1 else 9.)+a+plus); return p if inside(p) or ea[e][3]==1 else None
droite=lambda e: EL[e].length/max(1e-6,np.hypot(*(np.array(EL[e].coords[0])-np.array(EL[e].coords[-1]))))
RAD=[]; pris=[]
def loin_(p,d): return all(np.hypot(*(p-q))>d for q in pris)
BAR=[]; cand=[]
for e in range(len(en)):
    ty=int(ea[e][3]); L=EL[e].length
    if ty==1 and L>230: cand.append((e,0,L*.5)); cand.append((e,1,L*.5))
    if ty==2 and V[e][5]==2 and L>105 and droite(e)<1.03: cand.append((e,0,L*.5)); cand.append((e,1,L*.5))
C1=[c for c in cand if ea[c[0]][3]==1]; C2=[c for c in cand if ea[c[0]][3]==2]; print('barrages possibles',len(C1),len(C2))
def choisir(C,n,dmin,centre):
    C=sorted(C,key=lambda c:np.hypot(*(pt(*c)[0]-centre))); k=0
    for c in C:
        if k>=n: break
        q,u,r=pt(*c); b=bord(*c,.8)
        if b is None or not loin_(q,dmin): continue
        BAR.append((c[0],c[1],c[2],q[0],q[1],u[0],u[1],float(np.dot(b-q,r))-.8)); pris.append(q); k+=1
        # rue degagee : pas de voiture garee a moins de 45 m
        for (kk,i,v) in PKE.get(c[0],[]):
            pp=TI[kk]['park'].reshape(-1,8)[i,[0,2]]
            if np.hypot(*(pp-q))<45: rem.setdefault(kk,set()).add(i)
dep_=np.array([-2790.,-2440.]); choisir(C1,1,500,np.array([-2950.,-1500.])); choisir([c for c in C1 if c[1]==1],1,1500,np.array([1500.,800.])); choisir(C2,3,800,np.array([-2400.,-1300.]))
for e in sorted(range(len(en)),key=lambda e:(e!=12615,ea[e][3]!=1,-EL[e].length)):
    ty=int(ea[e][3]); L=EL[e].length
    if ty not in(1,2,7) or L<(150 if ty==1 else 68) : continue
    for rev in((0,1) if ty==1 else ((e*7919)%2,)):
        s0=min(L-25,L*.72); q,u,r=pt(e,rev,s0); b=bord(e,rev,s0,.55); sg=bord(e,rev,max(6,s0-(150 if ty==1 else 75)),.55)
        if b is None or sg is None or not loin_(b,(330 if e in(12615,) else 720) if ty==1 else 560): continue
        RAD.append((e,rev,80 if ty==1 else 60,b[0],b[1],sg[0],sg[1],u[0],u[1])); pris.append(b)
print('radars',len(RAD),'dont rocade',sum(ea[r[0]][3]==1 for r in RAD),'barrages',[(int(b[0]),b[1],round(b[3]),round(b[4]),'type',int(ea[b[0]][3]),'bord',round(b[7],1)) for b in BAR])
np.array(RAD,'<f4').tofile(O+'radars.bin'); np.array(BAR,'<f4').tofile(O+'barrages.bin')
for k in range(NX*NZ):
    if k not in TI: continue
    A=TI[k]; a=A['park'].reshape(-1,8)
    if k in rem: a=np.delete(a,sorted(rem[k]),0)
    A['park']=a.reshape(-1); v=[A[c].astype('<f4') for c in CATS]; w=np.array([len(q) for q in v],'<u4').tobytes()+b''.join(q.tobytes() for q in v); z=cx.compress(w); nid[k]=[base+len(blob),len(z),len(w)]; blob+=z
# sens interdits aux voitures du jeu : 1 = mene forcement au bout de la rocade ; 2 = un bus peut y passer et en ressortir
def dirs(e,rev):
    p=epts(e); p=p[::-1] if rev else p; a=p[1]-p[0]; b=p[-1]-p[-2]; return a/max(np.hypot(*a),1e-6),b/max(np.hypot(*b),1e-6)
D={(e,r):dirs(e,r) for e in range(len(en)) for r in(0,1)}; SU={}
for (e,r),(a,b) in D.items():
    n=en[e][0 if r else 1]; L=[]
    for x in adj[n]:
        if x==e or en[x][0]==en[x][1]: continue
        q=(x,0 if en[x][0]==n else 1)
        if np.dot(b,D[q][0])>=-.75: L.append(q)
    SU[(e,r)]=L
cul={k for k in D if ea[k[0]][3]==1 and len(adj[en[k[0]][0 if k[1] else 1]])==1}
while True:
    new={k for k in D if k not in cul and SU[k] and all(q in cul for q in SU[k])}
    if not new: break
    cul|=new
gros={k for k in D if (V[k[0],4]>=6.2 or ea[k[0]][3]==1) and k not in cul}
while True:
    new={k for k in gros if not any(q in gros for q in SU[k])}
    if not new: break
    gros-=new
for k in cul: V[k[0],6+k[1]]+=1
for k in gros: V[k[0],6+k[1]]+=2
print('sens sans issue',len(cul),[int(k[0]) for k in cul][:12],'sens pour bus',len(gros),'sur',len(D),{int(t):sum(ea[k[0]][3]==t for k in gros) for t in range(9)})
open(O+'voies.bin','wb').write(V.tobytes()); print('rues',len(en),'largeur libre centiles',np.percentile(W,[1,5,25,50,75]).round(1),'etroites (<4.2 m)',nar,'garees retirees car bouchent la rue',sup,'restantes',sum(len(A['park'])//8 for A in TI.values()))
open(O+'ville.bin','wb').write(raw[:16]+nid.tobytes()+blob); print({c:v[:2] for c,v in st.items()}); cl=np.array(clear); print('garees',pk[0],'retirees',pk[1],'decalage median',np.median(sh).round(2),np.percentile(sh,[1,99]).round(2)); print('bord interieur des voitures garees / axe : centiles',np.percentile(cl[:,0],[1,5,25,50,75]).round(2)); np.save('garees.npy',cl)
