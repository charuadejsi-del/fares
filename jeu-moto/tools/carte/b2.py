from base import *
import sknw,networkx as nx,pickle,time; t0=time.time()
sk=np.load('sk.npy'); dt=np.load('dt.npy')
g=sknw.build_sknw(sk.astype('u2'),multi=True,iso=False,ring=False); print('brut',g.number_of_nodes(),g.number_of_edges(),round(time.time()-t0))
N={i:np.array([float(g.nodes[i]['o'][1])+X0+.5,float(g.nodes[i]['o'][0])+Z0+.5]) for i in g.nodes}
E=[]
for a,b,k in g.edges(keys=True):
    p=g[a][b][k]['pts'].astype(int); w=dt[p[:,0],p[:,1]]*2; P=np.stack([p[:,1]+X0+.5,p[:,0]+Z0+.5],1).astype(float)
    if np.hypot(*(P[0]-N[a]))>np.hypot(*(P[-1]-N[a])): P=P[::-1]
    E.append([a,b,np.vstack([N[a],P,N[b]]),float(np.median(w)),float(np.percentile(w,15))])
ln=lambda P:float(np.hypot(*np.diff(P,axis=0).T).sum())
# 1) impasses courtes (coins des ilots) supprimees, par passes ; 2) fusion des noeuds proches
def deg(E):
    d={}
    for e in E:
        for q in e[:2]: d[q]=d.get(q,0)+1
    return d
for it in range(4):
    d=deg(E); E=[e for e in E if not ((d[e[0]]==1 or d[e[1]]==1) and ln(e[2])<max(18,e[3]*1.3))]
    # noeuds de degre 2 : on recolle
    d=deg(E); inc={}
    for i,e in enumerate(E):
        for q in e[:2]: inc.setdefault(q,[]).append(i)
    dead=set()
    for q,l in inc.items():
        if d[q]!=2 or len(set(l))!=2: continue
        i,j=l
        while i in dead: i=E[i][5]
        while j in dead: j=E[j][5]
        if i==j: continue
        a,b=E[i],E[j]; Pa=a[2] if a[1]==q else a[2][::-1]; na=a[0] if a[1]==q else a[1]; Pb=b[2] if b[0]==q else b[2][::-1]; nb=b[1] if b[0]==q else b[0]
        la,lb=ln(Pa),ln(Pb); E.append([na,nb,np.vstack([Pa,Pb[1:]]),(a[3]*la+b[3]*lb)/(la+lb+1e-6),min(a[4],b[4])]); k=len(E)-1
        a.append(k) if len(a)==5 else None; b.append(k) if len(b)==5 else None; dead|={i,j}
    E=[e[:5] for i,e in enumerate(E) if i not in dead]
    # fusion : aretes tres courtes devant la largeur de rue
    par={}
    def root(x):
        while par.get(x,x)!=x: x=par[x]
        return x
    for e in E:
        if ln(e[2])<max(9.0,min(e[3]*.85,16)): 
            a,b=root(e[0]),root(e[1])
            if a!=b: par[a]=b
    gr={}
    for q in set(x for e in E for x in e[:2]): gr.setdefault(root(q),[]).append(q)
    for r0,l in gr.items():
        if len(l)>1: N[r0]=np.mean([N[q] for q in l],0)
    F=[]
    for e in E:
        a,b=root(e[0]),root(e[1])
        if a==b and ln(e[2])<60: continue
        P=e[2].copy(); P[0]=N[a]; P[-1]=N[b]; F.append([a,b,P,e[3],e[4]])
    E=F; print('passe',it,len(set(x for e in E for x in e[:2])),len(E))
# redressement : on retire les points proches des carrefours puis Douglas-Peucker
def rdp(P,eps):
    if len(P)<3: return P
    d=P[-1]-P[0]; L=np.hypot(*d); 
    q=np.abs((P[1:-1,0]-P[0,0])*d[1]-(P[1:-1,1]-P[0,1])*d[0])/L if L>1e-6 else np.hypot(*(P[1:-1]-P[0]).T)
    i=q.argmax()
    if q[i]<eps: return P[[0,-1]]
    return np.vstack([rdp(P[:i+2],eps)[:-1],rdp(P[i+1:],eps)])
out=[]
for a,b,P,w,wm in E:
    s=np.r_[0,np.cumsum(np.hypot(*np.diff(P,axis=0).T))]; k=min(w*.6,s[-1]*.3); keep=(s>k)&(s<s[-1]-k); keep[0]=keep[-1]=True; Q=rdp(P[keep],1.6); out.append([a,b,Q,w,wm])
E=out; K=nx.MultiGraph(); 
for i,e in enumerate(E): K.add_edge(e[0],e[1],i=i,l=ln(e[2]))
cc=sorted(nx.connected_components(K),key=len,reverse=True); print('composantes',[len(c) for c in cc[:6]],len(cc)); 
LL=np.array([ln(e[2]) for e in E]); w=np.array([e[3] for e in E]); print('km',LL.sum()/1000,'longueur p10 50 90',np.percentile(LL,[10,50,90]),'largeur',np.percentile(w,[5,25,50,75,90,97]),'pts',np.mean([len(e[2]) for e in E]))
print('degres',np.bincount(list(dict(K.degree()).values())))
pickle.dump((N,E),open('g0.pkl','wb')); print(round(time.time()-t0))
S=1.2; x0,z0=-3400,-2450; im=np.full((1100,1700,3),40,'u1')
f=lambda P:np.int32(np.round((np.asarray(P)-[x0,z0])*S*16))
for z,q,P in blocks: cv2.fillPoly(im,[f(P)],(110,170,200) if not q else (80,140,80),cv2.LINE_AA,4)
for a,b,P,wd,wm in E: cv2.polylines(im,[f(P)],False,(60,60,255) if wd<14 else (40,200,255),2,cv2.LINE_AA,4)
for q in set(x for e in E for x in e[:2]): cv2.circle(im,tuple(int(v) for v in ((N[q]-[x0,z0])*S)),4,(255,255,255),-1)
cv2.imwrite('/home/claude/work/sh/g0.jpg',im)
