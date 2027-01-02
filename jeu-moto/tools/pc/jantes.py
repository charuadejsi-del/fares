# Jantes, disques et etriers du garage : formes calculees (champs de distance), maillees, allegees, occlusion par sommet.
# Repere : axe X vers l'exterieur, 0 = plan exterieur du pneu, 1 = rayon interieur du pneu. Sortie : carte/jantes.bin
# usage : python3 jantes.py [apercu]
import sys,struct,os,ctypes
import numpy as np
from skimage import measure
import meshoptimizer as mo
from meshoptimizer import simplifier as _sm
_f=_sm.lib.meshopt_simplifyWithAttributes; _u=ctypes.c_void_p; _z=ctypes.c_size_t; _f.argtypes=[_u,_u,_z,_u,_z,_z,_u,_z,_u,_z,_u,_z,ctypes.c_float,ctypes.c_uint,_u]; _f.restype=_z
ICI=os.path.dirname(os.path.abspath(__file__)); R0=os.path.join(ICI,'..','..'); TAU=2*np.pi
def smin(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b*(1-h)+a*h-k*h*(1-h)
def smax(a,b,k): return -smin(-a,-b,k)
def boite(x,y,hx,hy,r): a=np.abs(x)-hx+r; b=np.abs(y)-hy+r; return np.hypot(np.maximum(a,0),np.maximum(b,0))+np.minimum(np.maximum(a,b),0)-r
def pli(y,z,n,dec=0.0): a=np.arctan2(z,y)+dec; p=TAU/n; return (a+p/2)%p-p/2
def mix(a,b,t): return a+(b-a)*t
def rampe(x,a,b): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
# --- rayons : chaque modele rend la distance a son etoile ; xf : profondeur de la face avant selon le rayon
def rayon(x,r,f,v0,hw,xf,th,rond=.016):      # f : angle replie ; v0 : decalage lateral ; hw : demi-largeur
    v=r*np.sin(f)-v0; return boite(v,x-(xf-th/2),hw,th/2,rond)
def r_sport(x,y,z,r):      # cinq branches doubles, face concave
    f=pli(y,z,5); u=r*np.cos(f); xf=mix(-.20,-.045,rampe(u,.18,.95)); th=mix(.17,.11,rampe(u,.2,.9)); d=9
    for s in (-1,1): d=np.minimum(d,rayon(x,r,f,s*(.066+.150*np.clip(u-.16,0,2)),mix(.060,.050,rampe(u,.2,.9)),xf,th))
    return d
def r_course(x,y,z,r):      # six branches pleines, tres concaves, rainure sur le dessus
    f=pli(y,z,6); u=r*np.cos(f); xf=mix(-.30,-.040,np.clip((u-.16)/.8,0,1)**1.5); th=mix(.20,.12,rampe(u,.2,.9)); hw=mix(.112,.094,rampe(u,.2,.7))+.05*rampe(u,.80,.98)
    d=rayon(x,r,f,0,hw,xf,th,.022); v=r*np.sin(f); g=boite(v,x-xf,mix(.040,.030,rampe(u,.3,.8)),.022,.010); g=np.maximum(g,np.maximum(.36-u,u-.82)); return smax(d,-g,.012)
def r_y(x,y,z,r):      # sept branches qui s'ouvrent en deux
    f=pli(y,z,7); u=r*np.cos(f); xf=mix(-.17,-.045,rampe(u,.15,.95)); th=mix(.16,.10,rampe(u,.2,.9)); d=rayon(x,r,f,0,.060,xf,th); d=np.maximum(d,u-.62)
    for s in (-1,1): e=rayon(x,r,f,s*.52*np.clip(u-.46,0,2),.041,xf,th,.014); d=smin(d,np.maximum(e,.44-u),.020)
    return d
def r_turbine(x,y,z,r):      # quatorze pales inclinees
    dec=-.85*(np.clip(r,0,1)-.2)**1.25 if False else -.80*np.clip(r-.2,0,1); f=pli(y,z,14,dec); xf=mix(-.16,-.04,rampe(r,.15,.95)); th=mix(.15,.12,rampe(r,.2,.9)); v=r*np.sin(f); hw=mix(.030,.060,rampe(r,.25,.95))
    return boite(v,(x-(xf-th/2))+v*.55,hw,th/2,.014)
def r_fond(x,y,z,r):      # etoile courte au fond d'un grand bord poli
    f=pli(y,z,5); u=r*np.cos(f); xf=mix(-.36,-.34,rampe(u,.2,.7)); d=9
    for s in (-1,1): d=np.minimum(d,rayon(x,r,f,s*(.062+.21*np.clip(u-.2,0,2)),.044,xf,.13,.018))
    return d
def r_multi(x,y,z,r):      # vingt branches fines
    f=pli(y,z,20); xf=mix(-.12,-.045,rampe(r,.15,.95)); return rayon(x,r,f,0,mix(.022,.029,rampe(r,.3,.95)),xf,.12,.013)
#      nom, rayons, rayon ou l'etoile rejoint le fut, congé, profondeur du moyeu, nombre de vis
MOD=[('sport',r_sport,.915,.045,-.19,5),('course',r_course,.915,.060,-.27,5),('igrek',r_y,.915,.035,-.16,5),('turbine',r_turbine,.915,.030,-.15,5),('fond',r_fond,.70,.045,-.345,5),('multi',r_multi,.915,.022,-.11,5)]
PAS=.0066
def etoile(fn,rj,k,xh,nv):
    xs=np.arange(-.56,.06,PAS); ys=np.arange(-rj-.03,rj+.03+PAS,PAS); X,Y,Z=np.meshgrid(xs,ys,ys,indexing='ij'); R=np.hypot(Y,Z); d=fn(X,Y,Z,R)
    d=np.maximum(d,R-rj-.012)
    an=boite(R-rj,X-(xh*.35-.07 if rj>.8 else -.40),.022,.075,.012); d=smin(d,an,k)      # anneau de raccord au fut
    moy=np.maximum(boite(R,X-(xh-.11),.245,.11,.03),-9); d=smin(d,moy,.045)
    d=smax(d,-np.maximum(R-.122,-(X-(xh-.045))),.008)      # logement du cache
    f=pli(Y,Z,nv,TAU/nv/2); t=np.hypot(R*np.cos(f)-.178,R*np.sin(f)); d=smax(d,-np.maximum(t-.030,-(X-(xh-.075))),.006)      # puits des vis
    V,I,_,_=measure.marching_cubes(d.astype('f4'),0.,spacing=(PAS,)*3); V=V+[xs[0],ys[0],ys[0]]
    def champ(P):
        x,y,z=P.T; r=np.hypot(y,z); q=np.maximum(fn(x,y,z,r),r-rj-.012); q=smin(q,boite(r-rj,x-(xh*.35-.07 if rj>.8 else -.40),.022,.075,.012),k); q=smin(q,boite(r,x-(xh-.11),.245,.11,.03),.045); q=smax(q,-np.maximum(r-.122,-(x-(xh-.045))),.008); f=pli(y,z,nv,TAU/nv/2); t=np.hypot(r*np.cos(f)-.178,r*np.sin(f)); return smax(q,-np.maximum(t-.030,-(x-(xh-.075))),.006)
    def grad(P): e=.0022; return np.stack([champ(P+np.eye(3)[i]*e)-champ(P-np.eye(3)[i]*e) for i in range(3)],1)
    for _ in range(6): g=grad(V); n=g/np.maximum(np.linalg.norm(g,axis=1,keepdims=True),1e-9); V=V-n*np.clip(champ(V),-.006,.006)[:,None]
    g=grad(V); N=g/np.maximum(np.linalg.norm(g,axis=1,keepdims=True),1e-9); I=I.astype(np.uint32)
    a=np.cross(V[I[:,1]]-V[I[:,0]],V[I[:,2]]-V[I[:,0]]); 
    if (a*N[I[:,0]]).sum()<0: I=I[:,::-1]
    o=sum(np.clip(champ(V+N*h)/h,0,1) for h in (.03,.08,.16))/3; o=np.clip(.25+.75*o,0,1)*mix(.45,1.,rampe(V[:,0],-.42,-.10) if rj>.8 else 1.)
    return V.astype('f4'),N.astype('f4'),I.reshape(-1).copy(),o.astype('f4')
def allege(V,N,I,cible,o=None,err=.0016):
    d=np.zeros_like(I); V=V.copy(order='C'); N=N.copy(order='C'); o=np.ones(len(V),'f4') if o is None else o
    n=mo.simplify_with_attributes(d,I,V,N,np.array([.9,.9,.9],'f4'),target_index_count=cible*3,target_error=err,options=mo.SIMPLIFY_ERROR_ABSOLUTE); I=d[:n]; u,inv=np.unique(I,return_inverse=True); return V[u],N[u],inv.astype(np.uint32).reshape(-1),o[u]
def tour(prof,n=72,ferme=False):      # solide de revolution : prof = [(x,r)], normales lissees sauf aux aretes doublees
    P=np.array(prof,'f8'); m=len(P); t=np.diff(P,axis=0); ns=np.stack([-t[:,1],t[:,0]],1); L=np.linalg.norm(ns,axis=1,keepdims=True); ns=ns/np.maximum(L,1e-9); V=[];N=[];I=[]
    for s in range(m-1):
        if L[s]<1e-7: continue
        for e in (0,1):
            nn=ns[s].copy(); q=s-1 if e==0 else s+1
            if 0<=q<m-1 and L[q]>1e-7 and ns[q]@ns[s]>.60: nn=ns[s]+ns[q]; nn/=np.linalg.norm(nn)
            a=np.arange(n+1)*TAU/n; V.append(np.stack([np.full(n+1,P[s+e,0]),P[s+e,1]*np.cos(a),P[s+e,1]*np.sin(a)],1)); N.append(np.stack([np.full(n+1,nn[0]),nn[1]*np.cos(a),nn[1]*np.sin(a)],1))
        b=(len(V)-2)*(n+1); k=np.arange(n); q=np.stack([b+k,b+k+1,b+k+n+1,b+k+1,b+k+n+2,b+k+n+1],1); I.append(q.reshape(-1))
    V=np.concatenate(V).astype('f4'); N=np.concatenate(N).astype('f4'); I=np.concatenate(I).astype(np.uint32); T=I.reshape(-1,3); c=np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]); w=(c*N[T[:,0]]).sum(1)<0; T[w]=T[w][:,::-1]; return V,N,T.reshape(-1)
def fut(rj):
    # bord exterieur arrondi, puis paroi interieure ; le fond de jante laisse un grand bord poli
    if rj>.8: p=[(-.075,1.028),(-.030,1.030),(-.012,1.022),(-.003,1.006),(-.003,.990),(-.012,.976),(-.030,.962),(-.060,.950),(-.100,.938),(-.16,.925)]; q=[(-.16,.925),(-.30,.900),(-.55,.880),(-.84,.892),(-.90,.93)]
    else: p=[(-.075,1.028),(-.030,1.030),(-.012,1.022),(-.003,1.006),(-.003,.985),(-.014,.968),(-.040,.955),(-.140,.925),(-.160,.905),(-.200,.890),(-.330,.872),(-.350,.850),(-.358,.72)]; q=[(-.358,.72),(-.40,.70),(-.50,.72),(-.55,.86),(-.84,.89),(-.90,.93)]
    return p,q
def etrier():      # etrier fixe : il ne tourne pas ; place a l'arriere de l'axe
    P=.016; xs=np.arange(-.90,-.38,P); ys=np.arange(-.48,.48,P); zs=np.arange(.30,.92,P); X,Y,Z=np.meshgrid(xs,ys,zs,indexing='ij')
    def ch(x,y,z):
        r=np.hypot(y,z); a=np.arctan2(y,z); d=np.maximum(boite(r-.665,x+.64,.165,.135,.045),(np.abs(a)-.52)*r); d=smax(d,-np.maximum(np.abs(x+.64)-.060,r-.735),.01); d=smax(d,-(boite(r-.66,np.abs(a)-.17,.060,.10,.03)+np.where(x>-.53,0,9)),.02); return smax(d,.49-r,.03)
    V,I,_,_=measure.marching_cubes(ch(X,Y,Z).astype('f4'),0.,spacing=(P,)*3); V=V+[xs[0],ys[0],zs[0]]; e=.003; g=np.stack([ch(*(V+np.eye(3)[i]*e).T)-ch(*(V-np.eye(3)[i]*e).T) for i in range(3)],1); N=g/np.maximum(np.linalg.norm(g,axis=1,keepdims=True),1e-9); I=I.astype(np.uint32); a=np.cross(V[I[:,1]]-V[I[:,0]],V[I[:,2]]-V[I[:,0]])
    if (a*N[I[:,0]]).sum()<0: I=I[:,::-1]
    return allege(V.astype('f4'),N.astype('f4'),I.reshape(-1).copy(),2200,None,.003)
def assemble(L):      # L : (sommets, normales, indices, matiere, occlusion ou None)
    V=[];N=[];C=[];I=[];A=[];b=0
    for v,n,i,c,o in L: V.append(v);N.append(n);C.append(np.full(len(v),c,'f4'));A.append(np.ones(len(v),'f4') if o is None else o);I.append(i+b);b+=len(v)
    return np.concatenate(V),np.concatenate(N),np.concatenate(C),np.concatenate(A),np.concatenate(I).astype(np.uint32)
# matieres : 0 peinture, 1 bord, 2 fut, 3 vis et chrome, 4 cache, 5 disque, 6 etrier, 7 moyeu sombre
def fond_noir(v): return np.clip(1.05+v[:,0]*1.15,.16,1).astype('f4')      # le fut s'assombrit vers l'interieur
def modele(nom,fn,rj,k,xh,nv,cible=11000):
    v,n,i,o=etoile(fn,rj,k,xh,nv); v,n,i,o=allege(v,n,i,cible,o); L=[(v,n,i,0,o)]
    p,q=fut(rj); t=tour(p,120); L.append((*t,1,None)); t=tour(q,84); L.append((*t,2,fond_noir(t[0])))
    L.append((*tour([(xh-.045,.116),(xh-.014,.116),(xh-.004,.108),(xh+.002,.090),(xh+.004,.0)],48),4,None))
    vs=tour([(0,.021),(.034,.021),(.040,.017),(.040,.010),(.028,.008),(.028,.0)],6)
    for a in range(nv):
        t=TAU*(a+.5)/nv; d=np.array([xh-.072,.178*np.cos(t),.178*np.sin(t)],'f4'); L.append((vs[0]+d,vs[1],vs[2],3,np.full(len(vs[0]),.7,'f4')))
    return L
def freins(): return [(*tour([(-.595,.33),(-.595,.72),(-.602,.727),(-.678,.727),(-.685,.72),(-.685,.33)],96),5,None),(*tour([(-.595,.335),(-.545,.325),(-.530,.30),(-.530,.0)],48),7,None)]
if __name__=='__main__':
    O=[]
    for m in MOD: O.append((m[0],*assemble(modele(*m))))
    O.append(('disque',*assemble(freins()))); v,n,i,o=etrier(); O.append(('etrier',v,n,np.full(len(v),6,'f4'),o,i))
    with open(os.path.join(R0,'carte','jantes.bin'),'wb') as f:
        f.write(b'DZJT'+struct.pack('<I',len(O)))
        for nom,V,N,C,A,I in O: f.write(nom.encode().ljust(8,b'\0')+struct.pack('<II',len(V),len(I))+V.astype('<f4').tobytes()+N.astype('<f4').tobytes()+np.stack([C,A],1).astype('<f4').tobytes()+I.astype('<u4').tobytes()); print(nom,len(V),'sommets',len(I)//3,'triangles')
    if 'apercu' in sys.argv: np.save('/tmp/j/jantes.npy',np.array([(o[0],o[1],o[2],o[3],o[5]) for o in O],dtype=object),allow_pickle=True)
