# Remplit les tuiles : immeubles, trottoirs, marquages, arbres, lampadaires, voitures garees, enseignes, collisions
from base import *
import pickle,random,struct,zstandard,time,sys; import mapbox_earcut as ec
from shapely.geometry import LineString,Polygon,Point,box; from shapely.strtree import STRtree; from shapely.ops import unary_union; from shapely.prepared import prep
t0=time.time(); g=pickle.load(open('g1.pkl','rb')); S=pickle.load(open('sol.pkl','rb')); gz=np.load('grid.npz'); Hp,Hv=gz['Hp'],gz['Hv']; hill=pickle.load(open('hill.pkl','rb'))
CATS=['bat','trot','mark','rue','grand','pin','palm','shrub','lamp','park','sign','mur','rond','banc','ilot','cap','cont','bal','born']; NT=(int((X1-X0)/T),int((Z1-Z0)/T)); TL={}
def hs(x,z,A=Hp):
    a=min(max((x-X0)/G,0),A.shape[1]-1.001); b=min(max((z-Z0)/G,0),A.shape[0]-1.001); i=int(a); j=int(b); u=a-i; v=b-j
    h00=A[j,i]; h11=A[j+1,i+1]; h=A[j,i+1] if u>=v else A[j+1,i]
    return float(h00+(h-h00)*u+(h11-h)*v if u>=v else h00+(h11-h)*u+(h-h00)*v)
def tl(x,z):
    k=(int((x-X0)//T),int((z-Z0)//T))
    if not(0<=k[0]<NT[0] and 0<=k[1]<NT[1]): return None,0,0
    if k not in TL: TL[k]={c:[] for c in CATS}
    return TL[k],X0+k[0]*T,Z0+k[1]*T
def tr(o,bx,by,bz,ox,oz): return [bx[0],by[0],bz[0],o[0]-ox,bx[1],by[1],bz[1],o[1],bx[2],by[2],bz[2],o[2]-oz]
def put(cat,x,z,bx,by,bz,o,extra=()):
    t,ox,oz=tl(x,z)
    if t is not None: t[cat].extend(tr(o,bx,by,bz,ox,oz)); t[cat].extend(extra)
def yaw(cat,x,y,z,a,s=1.0,sy=None,extra=()):      # rotation autour de la verticale, comme Basis(UP,a)
    c,q=np.cos(a)*s,np.sin(a)*s; put(cat,x,z,(c,0,-q),(0,sy or s,0),(q,0,c),(x,y,z),extra)
def rond(x,z,r):
    t,_,_=tl(x,z)
    if t is not None: t['rond'].extend((x,z,r))
def mur(a,b,w,k):
    n=max(1,int(np.hypot(*(b-a))//60)+1)
    for i in range(n):
        p,q=a+(b-a)*i/n,a+(b-a)*(i+1)/n; m=(p+q)/2; t,_,_=tl(m[0],m[1])
        if t is not None: t['mur'].extend((p[0],p[1],q[0],q[1],w,k))
rng=random.Random(7); U=rng.uniform
def nrm(P):
    r=np.roll(P,-1,0)-P; L=np.hypot(*r.T); r=r/np.maximum(L,1e-9)[:,None]; return r,np.stack([-r[:,1],r[:,0]],1),L
CURB=.16
# ---------------- trottoirs
def strip(I,O,lip,w,skip=None):      # I bord interieur, O bordure ; parcours -r
    n=len(I); s0=U(0,40)
    for k in range(n):
        a,b=O[(k+1)%n],O[k]; ia,ib=I[(k+1)%n],I[k]; d=b-a; L=float(np.hypot(*d))
        if L<.12: continue
        if skip is not None and skip((a+b)/2): continue
        d=d/L; nin=np.array([-d[1],d[0]]); 
        # vers l'interieur : du cote de I
        if np.dot((ia+ib)/2-(a+b)/2,nin)<0: nin=-nin
        wd=max(.3,float(np.dot((ia+ib)/2-(a+b)/2,nin))); e0=float(np.dot(ia-a,d)); e1=float(np.dot(ib-b,d))
        hh=[hs(*(a+d*L*q)) for q in np.linspace(0,1,max(2,int(L/4)+1))]; N=1 if max(abs(h-(hh[0]+(hh[-1]-hh[0])*i/(len(hh)-1))) for i,h in enumerate(hh))<.02 and L<45 else max(1,int(np.ceil(L/7.0)))
        for j in range(N):
            p,q=a+d*L*j/N,a+d*L*(j+1)/N; hp,hq=hs(*p),hs(*q); m=(p+q)/2+nin*wd; hi=hs(*m)-(hp+hq)/2
            put('trot',*((p+q)/2),(q[0]-p[0],hq-hp,q[1]-p[1]),(0,1,0),(nin[0]*wd,hi,nin[1]*wd),(p[0],hp,p[1]),(e0 if j==0 else 0.0,e1 if j==N-1 else 0.0,(s0+L*j/N)%600,lip)); 
        s0+=L
for I,O,w,gr,zone,ty,W,wall in S['BL']: strip(I,O,0.0 if wall else 1.0,w)
hzp=prep(S['hz'].buffer(1.5)); 
for O,I,w,_ in S['ISL']: strip(I,O,1.0,w,lambda p:hzp.contains(Point(p)))
print('trottoirs',sum(len(t['trot'])//16 for t in TL.values()),round(time.time()-t0))
# ---------------- immeubles
FL,GR,CO,LW=3.25,4.35,1.0,8.6; nb=0; ns=0; FAR=[]
P_C=[.17,.10,.13,.22,.20,.18]; P_M=[.22,.30,.10,.14,.13,.11]; P_O=[.20,.46,.09,.08,.09,.08]
GMIX={0:[0,0,4,1],1:[1,1,1,0],2:[2,2,2,3],3:[3,3,5,4],4:[4,4,3,5],5:[5,5,4,3]}
def pick(p,q):
    s=0
    for i,a in enumerate(p):
        s+=a
        if q<s: return i
    return len(p)-1
for I,O,w,gr,zone,ty,W,wall in S['BL']:
    if gr: continue
    r,n,L=nrm(I); m=len(I); c=I.mean(0); PP=Polygon(I); D=float(np.clip(PP.area/PP.length*1.9*.62,4.5,13)); 
    ctr=np.clip((-1900-c[0])/900,0,1)*np.clip((500-c[1])/500,0,1); far=np.clip((hs(*c)-60)/60,0,1); mix=[P_C[i]*ctr+(1-ctr)*(P_M[i]*(1-far)+P_O[i]*far) for i in range(6)]
    fr=[]      # [arete, t0, t1, court]
    for k in range(m):
        if L[k]<.6: continue
        if L[k]<6.6: fr.append([k,0,L[k],1]); continue
        q=max(1,round(L[k]/U(9.5,15.5))); ws=np.array([U(.8,1.2) for _ in range(q)]); ws=ws/ws.sum()*L[k]; x=0
        for a in ws: fr.append([k,x,x+a,0]); x+=a
    if not fr: continue
    # un immeuble d'angle garde le meme style sur ses deux rues
    ids=list(range(len(fr)))
    for a in range(len(fr)):
        b=(a+1)%len(fr)
        if fr[a][0]!=fr[b][0] and len(fr)>1:
            ia,ib=ids[a],ids[b]; ids=[ia if v==ib else v for v in ids]
    BB={}
    for v in set(ids):
        fs=[fr[i] for i in range(len(fr)) if ids[i]==v]; av=max(1 if ty[f[0]] in (2,1,6) else 0 for f in fs); st=pick(mix,rng.random()); gs=GMIX[st][rng.randrange(4)]
        base=rng.choice([3,4,4,5,5,6]) if ctr>.4 else rng.choice([3,3,4,4,5,5,6]); nf=min(7,base+av*(rng.random()<.6)); nf=7 if rng.random()<.04 else nf
        ys=[]; 
        for k,a,b,_ in fs: ys+=[hs(*(I[k]+r[k]*q+n[k]*.3)) for q in (a,(a+b)/2,b)]
        y0=max(ys)+CURB-.06; 
        if max(ys)-min(ys)>2.6: y0=min(ys)+.72*(max(ys)-min(ys))+CURB
        wh=rng.random(); tint=(1,1,1) if wh<.45 else rng.choice([(1.0,.965,.90),(.95,.97,1.0),(1.0,.93,.84),(.93,.92,.90),(1.02,.95,.92)]); k=U(.90,1.04); BB[v]=(st,gs,nf,y0,tuple(c*k for c in tint),U(.96,1.05),rng.randrange(1,900),av)
    hh=[]
    for i,(k,a,b,sh) in enumerate(fr):
        st,gs,nf,y0,tint,sc,seed,av=BB[ids[i]]; H=(GR+nf*FL+CO)*sc; l=b-a; p=I[k]+r[k]*a; q=I[k]+r[k]*b; lo=min(hs(*p),hs(*q),hs(*((p+q)/2))); pl=max(.25,y0-lo+.35)
        cols=float(max(1,round(l/LW))) if not sh and l>5.6 else l/LW; mid=(p+q)/2
        put('bat',*mid,(r[k][0]*l,0,r[k][1]*l),(0,H,0),(n[k][0]*D,0,n[k][1]*D),(p[0],y0,p[1]),(*tint,pl,st+8*gs,nf,seed+(0 if cols>=1 else 1000),cols)); nb+=1; hh.append((H+y0)*l)
        if gs!=2 and cols>=1 and pl<1.3 and rng.random()<(.8 if av else .42):      # enseigne
            cw=l/cols
            for cc in range(int(cols)):
                if rng.random()<.72: 
                    sw=min(cw*.62,5.0); x=a+cw*(cc+.5)-sw/2; o=I[k]+r[k]*x+n[k]*.06; put('sign',*o,(r[k][0]*sw,0,r[k][1]*sw),(0,.62,0),(n[k][0]*.16,0,n[k][1]*.16),(o[0],y0+GR*sc*.795,o[1]),(rng.randrange(32),rng.random(),0,0)); ns+=1
    FAR.append((I,sum(hh)/max(L.sum(),1e-6),lo if fr else 0))
    for k in range(m):
        if L[k]>.05: mur(I[k],I[(k+1)%m],float(w[k]),0)
# immeubles voisins de la Grande Poste
AN=[(-36,-20,49.2,67.2,1),(68,84,49.2,67.2,1),(-11,13,84.2,102.2,2),(13,36,84.2,102.2,2),(36,59,84.2,102.2,2)]; APOL=[]
for s0,s1,v0,v1,av in AN:
    P=np.array([lat(s0,v0)[0],lat(s1,v0)[0],lat(s1,v1)[0],lat(s0,v1)[0]],float).reshape(4,2); r,n,L=nrm(P)
    if ((P-P.mean(0))*n).sum()<0: P=P[::-1]; r,n,L=nrm(P)
    if ((P+np.roll(P,-1,0))/2-P.mean(0)).ravel()@n.ravel()<0: n=-n
    st=rng.randrange(2); gs=rng.choice([1,3]); nf=5; H=GR+nf*FL+CO; seed=rng.randrange(1,900); APOL.append(P)
    for k in range(4):
        cols=float(max(1,round(L[k]/LW))); put('bat',*((P[k]+P[(k+1)%4])/2),(r[k][0]*L[k],0,r[k][1]*L[k]),(0,H,0),(n[k][0]*8.5,0,n[k][1]*8.5),(P[k][0],CURB-.02,P[k][1]),(1.0,.985,.95,.3,st+8*gs,nf,seed,cols)); mur(P[k],P[(k+1)%4],0,2)
print('immeubles',nb,'enseignes',ns,round(time.time()-t0))
# ---------------- collisions des iles (bordure seule : k=1, w = largeur) et polygones pour les passants
def offset(P,w):
    r,n,L=nrm(P); c=(P*n).sum(1)+w; O=np.zeros_like(P); m=len(P)
    for k in range(m):
        a=(k-1)%m; Dd=n[a,0]*n[k,1]-n[a,1]*n[k,0]
        if abs(Dd)>.12: O[k]=[(c[a]*n[k,1]-c[k]*n[a,1])/Dd,(n[a,0]*c[k]-n[k,0]*c[a])/Dd]
        else: O[k]=P[k]+(n[a]*w[a]+n[k]*w[k])*.5
    return O
def ilot(Q,kind):      # polygone dans toutes les tuiles touchees
    lo=Q.min(0); hi=Q.max(0)
    for i in range(int((lo[0]-X0)//T),int((hi[0]-X0)//T)+1):
        for j in range(int((lo[1]-Z0)//T),int((hi[1]-Z0)//T)+1):
            if 0<=i<NT[0] and 0<=j<NT[1] and Polygon(Q).buffer(0).intersects(box(X0+i*T,Z0+j*T,X0+i*T+T,Z0+j*T+T)): 
                if (i,j) not in TL: TL[(i,j)]={c:[] for c in CATS}
                TL[(i,j)]['ilot'].extend([len(Q),kind,*Q.reshape(-1).tolist()])
for I,O,w,gr,zone,ty,W,wall in S['BL']:
    ilot(O,(2 if gr else 0)+10*int(round(float(w.min())*10)))
    c=I.mean(0); t,_,_=tl(*c)
for O,I,w,_ in S['ISL']: 
    if len(O)<400: ilot(O,1)
# ---------------- arbres, lampadaires le long des bordures
ribs=[(l,h+w+1.5) for l,h,w in S['rib']]; edges=g['E']; EL=[LineString(e[2]) for e in edges]; ET=STRtree(EL); NN=g['N']; deg=np.zeros(len(NN),int); wn=np.zeros(len(NN))
for e in edges:
    for q in e[:2]: deg[q]+=1; wn[q]=max(wn[q],e[4])
NTr=STRtree([Point(p) for p in NN]); cnt={}
def near_node(p,d): return NTr.query_nearest(Point(p),max_distance=d).size>0
for I,O,w,gr,zone,ty,W,wall in S['BL']:
    r,n,L=nrm(O); 
    for k in range(len(O)):
        if L[k]<14: continue
        av=ty[k] in (1,2,6) and W[k]>15; wk=float(w[k])
        x=U(6.0,8.0); pal=ty[k]==1
        while x<L[k]-6 and (av or (wk>1.85 and hash((round(I[0][0]),k))%5<2)):
            p=O[k]+r[k]*x-n[k]*.85; y=hs(*p)+CURB
            if rng.random()<.9: s=U(.86,1.2); yaw('rue',p[0],y,p[1],U(0,6.28),s,s*U(.95,1.12)); rond(p[0],p[1],.25)
            x+=9.4 if av else 13.0
        if av and wk>2.2 and L[k]>26:
            for e in (0,1):
                for q in range(4):
                    x=2.6+1.7*q; x=x if e==0 else L[k]-x; p=O[k]+r[k]*x-n[k]*.42; yaw('born',p[0],hs(*p)+CURB,p[1],0.0); rond(p[0],p[1],.08)
        x=U(3.5,5.0)+4.5+(3.5 if av else 0); st=27 if av else 38
        if av or (round(I[0][0])+k)%2==0:
            while x<L[k]-3:
                p=O[k]+r[k]*x-n[k]*.45; yaw('lamp',p[0],hs(*p)+CURB,p[1],np.arctan2(n[k][0],n[k][1])); rond(p[0],p[1],.14); x+=st
    if gr:      # square : arbres, bancs, buissons
        Q=Polygon(I).buffer(-1.6); 
        if Q.is_empty: continue
        a,b,c2,d=Q.bounds; k=0
        for _ in range(int(Q.area/42)):
            p=(U(a,c2),U(b,d))
            if not Q.contains(Point(p)): continue
            y=hs(*p); q=rng.random()
            if q<.30: s=U(.8,1.15); yaw('grand',p[0],y-.1,p[1],U(0,6.28),s); rond(*p,.4)
            elif q<.42: s=U(.85,1.1); yaw('palm',p[0],y,p[1],U(0,6.28),s); rond(*p,.3)
            elif q<.55: yaw('rue',p[0],y,p[1],U(0,6.28),U(1.0,1.35)); rond(*p,.25)
            else: yaw('shrub',p[0],y,p[1],U(0,6.28),U(.9,1.7))
        for _ in range(3):
            p=(U(a,c2),U(b,d))
            if Q.contains(Point(p)): yaw('banc',p[0],hs(*p),p[1],U(0,6.28),1.0,None,(0,0,0,0))
# front de mer : palmiers, lampadaires, bancs, balustrade
J=S['J']; gates=S['gates']; SR0,SR1=S['SR']; inJ=lambda s,m:any(abs(s-q)<m for q in J); PO=(-46,137)
def along(s,v): p=lat(s,v)[0]; q=axpos(s)[0]; return p,np.array([q[2],q[3]]),np.array([-q[3],q[2]])
for s in np.arange(-430,10030,13.0):
    if inJ(s,14) or SR0-14<s<SR1+14: continue
    if not PO[0]<s<PO[1]:
        p,_,_=along(s,15.5); k=U(.92,1.12); yaw('palm',p[0],CURB,p[1],U(0,6.28),k); rond(p[0],p[1],.35)
        for q in (11.6,19.4):
            p,_,_=along(s+6.5,q); yaw('shrub',p[0],CURB,p[1],U(0,6.28),U(1.0,1.5))
    if int(round(s/13))%2==0: 
        for sg in (1,-1): p,d,nn=along(s+3,-6.5); nn=nn*sg; q=p+nn*.05; yaw('lamp',q[0],CURB,q[1],np.arctan2(nn[0],nn[1]),1.55)
        rond(p[0],p[1],.2)
isd=lambda s:any(a-3<=s<=b+3 for a,b in S['docks'])
for a,b in S['prom']:
    for s in np.arange(a+6,b-5,11.0):
        for v,kd in ((-27.0,'palm'),(-41.0,'palm'),(-34.0,'grand')):
            if kd=='grand' and (int(s/11)%3 or rng.random()<.25): continue
            p,_,_=along(s+U(-1,1)+(5 if v==-41 else 0),v+U(-.5,.5)); k=U(.9,1.15); yaw(kd,p[0],CURB-.02,p[1],U(0,6.28),k); rond(p[0],p[1],.35)
        if rng.random()<.8: p,_,_=along(s+3,-31+U(-3,3)); yaw('shrub',p[0],CURB,p[1],U(0,6.28),U(1,1.8))
    for s in np.arange(a+10,b-8,22.0):
        p,d,nn=along(s,-46.5); yaw('banc',p[0],CURB,p[1],np.arctan2(-nn[0],-nn[1]),1.0,None,(0,0,0,0)); rond(p[0],p[1],.7)
        for v,sg in ((-49,-1),(-86.5,1)): p,d,nn=along(s+11,v); nn=nn*sg; yaw('lamp',p[0],CURB,p[1],np.arctan2(nn[0],nn[1]),1.0); rond(p[0],p[1],.14)
    k=max(1,int((b-a)/3.0)); ss=np.linspace(a,b,k+1); Q=lat(ss,-90.2)
    for i in range(k):
        d=Q[i+1]-Q[i]; l=np.hypot(*d); put('bal',*Q[i],(d[0]/3.0,0,d[1]/3.0),(0,1,0),(-d[1]/l,0,d[0]/l),(Q[i][0],CURB,Q[i][1]))
    for i in range(0,k,8): mur(Q[i],Q[min(i+8,k)],0,3)
for a,b in S['docks']:
    for s in np.arange(a+8,b-6,14.0):
        if any(abs(s-q)<16 for q in gates): continue
        p,_,_=along(s,-26); yaw('palm',p[0],CURB,p[1],U(0,6.28),U(.9,1.1)); rond(p[0],p[1],.35)
# parcs : foret, degagee autour des routes et du monument
MQ=g['maqam']; MP=Point(*MQ); near=unary_union([LineString(l.coords).buffer(d) for l,d in ribs]+[S['hz']]); np_=prep(near)
for i,a in S['PK']:
    Q=a.buffer(-3); 
    if Q.is_empty: continue
    x0,z0_,x1,z1=Q.bounds; pq=prep(Q); n=int(Q.area/(105 if i in(0,3) else 150)); 
    for _ in range(int(n*(x1-x0)*(z1-z0_)/Q.area)):
        p=(U(x0,x1),U(z0_,z1))
        if not pq.contains(Point(p)): continue
        d=np.hypot(p[0]-MQ[0],p[1]-MQ[1])
        if d<75 or (d<330 and p[0]>MQ[0]-60 and p[1]<MQ[1]+40 and rng.random()<.85): continue
        if np.sin(p[0]*.021)*np.cos(p[1]*.017)+U(-.9,.9)<-.35: continue
        y=hs(*p)-.12; q=rng.random(); s=U(.85,1.35)
        kd=('pin' if q<.62 else 'grand' if q<.85 else 'palm') if i in(1,2,5) else ('grand' if q<.45 else 'palm' if q<.72 else 'pin')
        yaw(kd,p[0],y,p[1],U(0,6.28),s,s*U(.92,1.2)); rond(p[0],p[1],.4)
        if rng.random()<.4: q=(p[0]+U(-4,4),p[1]+U(-4,4)); yaw('shrub',q[0],hs(*q),q[1],U(0,6.28),U(.9,1.8))
for l,h,w in S['rib']:      # allees des parcs : lampadaires et grands arbres
    for s in np.arange(12,l.length-10,17.0):
        a,b=np.array(l.interpolate(s-1).coords[0]),np.array(l.interpolate(s+1).coords[0]); d=(b-a)/np.hypot(*(b-a)); nn=np.array([-d[1],d[0]]); c=(a+b)/2
        for sg in (1,-1):
            p=c+nn*sg*(h+w+2.6); 
            if np.hypot(*(p-MQ))<60: continue
            yaw('grand',p[0],hs(*p)-.1,p[1],U(0,6.28),U(.85,1.1)); rond(p[0],p[1],.4)
        if int(s/17)%2==0: sg=1 if int(s/34)%2 else -1; p=c+nn*sg*(h+.5); yaw('lamp',p[0],hs(*p)+CURB,p[1],np.arctan2(-nn[0]*sg,-nn[1]*sg)); rond(p[0],p[1],.14)
for x,z,q in plazas:
    R=q*.62-1.0; y=hs(x,z); rond(x,z,4.6)
    for k in range(14): a=k*2*np.pi/14; p=(x+np.cos(a)*R*.80,z+np.sin(a)*R*.80); yaw('palm' if k%2 else 'grand',p[0],hs(*p)+.02,p[1],U(0,6.28),.95); rond(*p,.35)
    for k in range(8): a=(k+.5)*np.pi/4; p=(x+np.cos(a)*R*.5,z+np.sin(a)*R*.5); yaw('banc',p[0],hs(*p)+.02,p[1],-a-np.pi/2,1.0,None,(0,0,0,0)); rond(*p,.7)
import json; MJ=json.load(open('mon.json'))
for x,z in MJ['mosquee']: yaw('palm',x,.9,z,U(0,6.28),U(.95,1.2))
for x,z in MJ['poste']: yaw('palm',x,CURB,z,U(0,6.28),U(1.0,1.2)); rond(x,z,.35)
for s_ in np.arange(-28,124,8.5):
    if -14<s_<62: continue
    for v_ in (16,27): p=lat(s_,v_)[0]; yaw('palm' if v_==16 else 'grand',p[0],CURB,p[1],U(0,6.28),U(.8,1.0)); rond(p[0],p[1],.35)
for s_ in (-22,2,46,70,96): p,d,nn=along(s_,13); yaw('lamp',p[0],CURB,p[1],np.arctan2(-nn[0],-nn[1])); rond(p[0],p[1],.14)
def solide(P,k=2):
    for a,b in zip(P,np.roll(P,-1,0)): mur(np.array(a,float),np.array(b,float),0,k)
solide(np.vstack([lat(np.linspace(5.5,42.5,3),44.5),lat(np.linspace(5.5,42.5,3),79)[::-1]])); solide(np.array([[OX-236,OZ-101],[OX+236,OZ-101],[OX+236,OZ+101],[OX-236,OZ+101]]))
print('vegetation',{c:sum(len(t[c]) for t in TL.values())//12 for c in ('rue','grand','pin','palm','shrub','lamp')},round(time.time()-t0))
# ---------------- marquages et voitures garees
def polyat(P,cs,s):
    i=min(max(np.searchsorted(cs,s)-1,0),len(P)-2); d=P[i+1]-P[i]; L=cs[i+1]-cs[i]; return P[i]+d*(s-cs[i])/max(L,1e-6),d/max(L,1e-6)
def mark(P,cs,a,b,v,wd,kind,u0=0.0,step=8.0):
    n=max(1,int(np.ceil((b-a)/step)))
    for i in range(n):
        s0,s1=a+(b-a)*i/n,a+(b-a)*(i+1)/n; p,d=polyat(P,cs,s0+1e-3); q,d2=polyat(P,cs,s1-1e-3); r0=np.array([-d[1],d[0]]); r1=np.array([-d2[1],d2[0]]); p=p+r0*v; q=q+r1*v
        hp,hq=hs(*p),hs(*q); L=np.hypot(*(q-p)); 
        if L<.05: continue
        dd=(q-p)/L; rt=np.array([-dd[1],dd[0]]); m=(p+q)/2; hr=(hs(*(m+rt*wd*.5))-hs(*(m-rt*wd*.5)))
        # x = le long, z = a droite ; repere direct : x,y,z avec z = droite
        put('mark',*m,(q[0]-p[0],hq-hp,q[1]-p[1]),(0,1,0),(rt[0]*wd,hr,rt[1]*wd),(p[0]-rt[0]*wd*.5,hp-hr*.5+.012,p[1]-rt[1]*wd*.5),(kind,(u0+s0-a)%600,0,0))
KINDS=7; npk=0; lp=STRtree([Point(x,z) for x,z in [(l[3]+0,0) for l in [[0,0,0,0]]]])
for e,l in zip(edges,EL):
    a,b,P,W,h,w,ty=e; L=l.length; cs=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]
    if ty in (0,2,3):
        ea=min(wn[a]+3.5,L*.4) if deg[a]>2 else 1.0; eb=min(wn[b]+3.5,L*.4) if deg[b]>2 else 1.0
        if ty==0: ea,eb=min(ea,6.5),min(eb,6.5)
        if h>=3.1 and L-ea-eb>6:
            if h>=8.6:
                mark(P,cs,ea,L-eb,-.12,.12,1); mark(P,cs,ea,L-eb,.12,.12,1)
                for sg in (1,-1): mark(P,cs,ea,L-eb,sg*3.4,.12,0)
            else: mark(P,cs,ea,L-eb,0,.12,0 if ty!=3 else 1)
        if ty==2 and L>34:
            for end,E0,k in ((0,ea,a),(1,eb,b)):
                if deg[k]>2: s=E0-1.2 if end==0 else L-E0+1.2; mark(P,cs,max(.2,s-1.6),min(L-.2,s+1.6),0,2*h-1.2,2,0,10); s2=s+3.0 if end==0 else L-E0-1.8; mark(P,cs,s2-.2,s2+.2,(h/2) if end==1 else -(h/2),h-.4,1,0,10)
        if h>=3.4 and ty!=3:
            for sg in ((1,-1) if h>=5.1 else (1 if (a+b)%2 else -1,)):
                s=ea+7
                while s<L-eb-7:
                    if rng.random()<(.62 if ty==2 else .42):
                        p,d=polyat(P,cs,s); r=np.array([-d[1],d[0]]); q=p+r*sg*(h-1.12); f=d*sg; y=(hs(*(q+f*1.4))+hs(*(q-f*1.4)))/2; pit=np.arctan((hs(*(q+f*1.4))-hs(*(q-f*1.4)))/2.8); rol=np.arctan((hs(*(q+r*.8))-hs(*(q-r*.8)))/1.6)*sg
                        t,_,_=tl(*q); 
                        if t is not None and y>-.3 and abs(pit)<.2: t['park'].extend((q[0],y,q[1],np.arctan2(-f[0],-f[1])+U(-.03,.03),pit,rol,rng.randrange(KINDS),rng.random())); npk+=1
                    s+=5.7
    elif ty==1:      # rocade : 2 x 3 voies autour du terre-plein
        s0=J_s=None
sv=np.arange(-440,10040,12.0)
def rline(v,kind,a,b,wd=.13):
    n=max(1,int((b-a)/12)); s=np.linspace(a,b,n+1); Q=lat(s,v); 
    for i in range(n):
        d=Q[i+1]-Q[i]; L_=np.hypot(*d); d=d/L_; rt=np.array([-d[1],d[0]]); put('mark',*((Q[i]+Q[i+1])/2),(Q[i+1][0]-Q[i][0],0,Q[i+1][1]-Q[i][1]),(0,1,0),(rt[0]*wd,0,rt[1]*wd),(Q[i][0]-rt[0]*wd/2,.012,Q[i][1]-rt[1]*wd/2),(kind,(s[i]+440)%600,0,0))
JJ=[-440]+list(J)+[10040]
for a,b in zip(JJ[:-1],JJ[1:]):
    a2,b2=a+12,b-12
    for v,k in ((7.4,1),(-4.9,1),(3.3,3),(-.8,3),(-8.1,1),(-20.4,1),(-12.2,3),(-16.3,3)): rline(v,k,a2,b2)
    for s,v0,v1 in ((b2-1.0,-4.9,7.4),(a2+1.0,-20.4,-8.1)):      # lignes d'arret et passages
        if J[0]<=(b if v0>-6 else a)<=J[-1]:
            p=lat(s,(v0+v1)/2)[0]; q=axpos(s)[0]; d=np.array([q[2],q[3]]); rt=np.array([-d[1],d[0]]); wd=v1-v0; put('mark',*p,(d[0]*.45,0,d[1]*.45),(0,1,0),(rt[0]*wd,0,rt[1]*wd),(p[0]-rt[0]*wd/2,.012,p[1]-rt[1]*wd/2),(1,0,0,0))
            p=lat(s+(3.6 if v0>-6 else -3.6)-1.5,(v0+v1)/2)[0]; put('mark',*p,(d[0]*3,0,d[1]*3),(0,1,0),(rt[0]*wd,0,rt[1]*wd),(p[0]-rt[0]*wd/2,.012,p[1]-rt[1]*wd/2),(2,0,0,0))
print('marquages',sum(len(t['mark'])//16 for t in TL.values()),'garees',npk,round(time.time()-t0))
# ---------------- murs de quai, plage, port
MO=S['MOLE']; dk=unary_union([Polygon(d).buffer(0) for d in docks]); cap=[]
def capq(a,b,y0,y1,mat):      # quadrilatere vertical a->b (exterieur a gauche du parcours) ou en pente
    cap.append((np.array([[a[0],y0,a[1]],[b[0],y0,b[1]],[b[0],y1,b[1]],[a[0],y1,a[1]]]),mat))
from base import coast as _c
land=np.load('masks.npz')['land']
def isl(p): i,j=int(p[1]-Z0),int(p[0]-X0); return 0<=i<PZ and 0<=j<PX and land[i,j]
nq=0
for q in getattr(MO,'geoms',[MO]):
    for ir,ring in enumerate([q.exterior,*q.interiors]):
        P=np.array(ring.coords); P=P if np.sum(P[:-1,0]*P[1:,1]-P[:-1,1]*P[1:,0])<0 else P[::-1]
        if ir>0: P=P[::-1]
        for a,b in zip(P[:-1],P[1:]):
            d=b-a; L=np.hypot(*d); 
            if L<.05: continue
            nn=np.array([-d[1],d[0]])/L; m=(a+b)/2; k,vv=None,None
            if isl(m+nn*6) and isl(m+nn*14): continue
            capq(a,b,-12.5,0.02,7); nq+=1
            if dk.buffer(3).contains(Point(m)): mur(a,b,0,3)
            elif not any(Point(m).distance(Point(lat(s,-91)[0]))<60 for s in (0,)): mur(a,b,0,3)
print('murs de quai',nq)
for a,b in S['beach']:
    s=np.arange(a,b,14.0); 
    for u,v in zip(s[:-1],s[1:]):
        e=lambda q:1.0 if a+30<q<b-30 else 0.55
        A,B=lat([u,v],-90.7); prev=(A,B,-.55)
        for vv,y in ((-104,-1.6),(-122,-3.0),(-142,-4.4),(-175,-8.0)):
            C,Dd=lat([u,v],-91-(abs(vv)-91)*1.0); cap.append((np.array([[prev[0][0],prev[2],prev[0][1]],[prev[1][0],prev[2],prev[1][1]],[Dd[0],y,Dd[1]],[C[0],y,C[1]]]),6)); prev=(C,Dd,y)
# ponts : tablier, garde-corps
def parapet(a,b):
    d=b-a; n=max(1,int(round(np.hypot(*d)/3.0))); u=d/n; l=np.hypot(*u); 
    for i in range(n): p=a+u*i; put('bal',*p,(u[0]/3.0,0,u[1]/3.0),(0,1,0),(-u[1]/l,0,u[0]/l),(p[0],.03,p[1]))
    mur(a,b,0,3)
DECK=[]
for e in edges:
    if e[6]==7:
        P=e[2]; a,b=P[1],P[-2]; d=(b-a)/np.hypot(*(b-a)); nn=np.array([-d[1],d[0]]); hw=e[4]+e[5]; q=Polygon([a+nn*hw,b+nn*hw,b-nn*hw,a-nn*hw]); DECK.append(q); S['CAP'].append((q,1,.03))
        for sg in (1,-1): parapet(a+nn*sg*hw,b+nn*sg*hw); capq(*((a+nn*hw,b+nn*hw) if sg>0 else (b-nn*hw,a-nn*hw)),-1.4,.05,7)
for v in (-23.6,23.6):
    s=np.linspace(SR0-6,SR1+6,8); Q=lat(s,v)
    for a,b in zip(Q[:-1],Q[1:]): parapet(a,b)
# dalles decoupees par tuile
MAT={1:'asphalte',2:'dallage',3:'herbe',4:'beton',5:'quai',6:'sable',7:'pierre'}
def tri(q):
    ring=[np.array(q.exterior.coords)[:-1]]+[np.array(i.coords)[:-1] for i in q.interiors]; V=np.vstack(ring).astype('f4'); idx=ec.triangulate_float32(V,np.cumsum([len(a) for a in ring]).astype('u4')).reshape(-1,3); return V,idx
for q0,mat,y in S['CAP']:
    for q in getattr(q0,'geoms',[q0]):
        if q.is_empty: continue
        x0,z0_,x1,z1=q.bounds
        for i in range(int((x0-X0)//T),int((x1-X0)//T)+1):
            for j in range(int((z0_-Z0)//T),int((z1-Z0)//T)+1):
                if not(0<=i<NT[0] and 0<=j<NT[1]): continue
                c=q.intersection(box(X0+i*T,Z0+j*T,X0+i*T+T,Z0+j*T+T))
                for a in getattr(c,'geoms',[c]):
                    if a.geom_type!='Polygon' or a.area<.05: continue
                    V,ix=tri(a); t,ox,oz=tl(X0+i*T+1,Z0+j*T+1)
                    for f in ix:
                        A,B,C=V[f]
                        if (B[0]-A[0])*(C[1]-A[1])-(B[1]-A[1])*(C[0]-A[0])<0: B,C=C,B      # face vers le haut (sens horaire vu de dessus, x droite z bas)
                        for p in (A,B,C): t['cap'].extend((p[0]-ox,y,p[1]-oz,mat))
for Q,mat in cap:
    m=Q.mean(0); t,ox,oz=tl(m[0],m[2])
    if t is None: continue
    for f in ((0,2,1),(0,3,2)):
        for k in f: t['cap'].extend((Q[k][0]-ox,Q[k][1],Q[k][2]-oz,mat))
# conteneurs : piles rangees, loin des axes du port et de l'eau
qz=prep(S['quai'].buffer(-9)); DL=[LineString(e[2]).buffer(9.5) for e in edges if e[6] in (5,6)]; dl=prep(unary_union(DL)); nc=0; bx=S['quai'].bounds
for gx in np.arange(bx[0],bx[2],31.0):
    for gz_ in np.arange(bx[1],bx[3],24.0):
        c=np.array([gx+15,gz_+12]); s,v=None,None
        if rng.random()<.30 or not qz.contains(Point(c)): continue
        k=int(np.argmin(np.hypot(ax[:,0]-c[0],ax[:,1]-c[1]))); d=ax[k,2:4]; nn=np.array([-d[1],d[0]])
        if abs(np.dot(c-ax[k,:2],nn))<46: continue
        if np.hypot(*(c-lat(1235,-60)[0]))<44: continue      # place de la station-service
        for row in range(3):
            hgt=rng.randrange(1,5)
            for col in range(2):
                p=c+nn*(row-1)*2.75*1.0+d*(col-.5)*12.6
                if not qz.contains(Point(p)) or dl.contains(Point(p)): continue
                for lv in range(max(1,hgt-rng.randrange(0,2))):
                    put('cont',*p,(d[0]*12.19,0,d[1]*12.19),(0,2.59,0),(-d[1]*2.44,0,d[0]*2.44) if True else 0,(p[0],lv*2.6,p[1]),(rng.randrange(7),rng.random(),0,0)); nc+=1
                a=p-d*6.1-nn*1.22; b=p+d*6.1-nn*1.22; a2=p-d*6.1+nn*1.22; b2=p+d*6.1+nn*1.22
                for u,v_ in ((a,b),(b,b2),(b2,a2),(a2,a)): mur(u,v_,0,2)
print('conteneurs',nc,round(time.time()-t0))
pickle.dump((TL,FAR,DECK),open('tl.pkl','wb')); print({c:sum(len(t[c]) for t in TL.values())*4//1024 for c in CATS},'Ko',len(TL),'tuiles')
