# motos ajoutees en 0.13 (CUXi, VMAX, R3, R15) : separe les parties mobiles, regle les matieres, deux niveaux de detail, silhouette pour les chocs
import sys; sys.path.insert(0,'/home/claude/work'); sys.path.insert(0,'/home/claude/pc/tools/pc')
from moto import *
import pieces as PC
OUTM='/home/claude/pc/models/'
BK=((.006,.006,.007),.35,0,'op')
TC=dict(TM); TC['Filet']=((.70,.54,.31),.3,.4,'op'); TC['Selle']=((.095,.037,.024),.55,0,'op'); TC['Ivoire']=((.80,.80,.78),.4,0,'op'); TC['Magnésium']=((.098,.065,.045),.3,.7,'op'); TC['Cavité']=((.004,.004,.005),.85,0,'op')
TV=dict(TC); TV['Filet']=((.38,.38,.39),.3,.4,'op'); TV['Selle']=((.016,.017,.020),.55,0,'op')
TR={'caucho_brillante':((.012,.012,.013),.62,0,'op'),'plastico_negro':((.018,.018,.020),.42,0,'op'),'ALUMINIO_negro':((.030,.031,.034),.34,.55,'op'),'plastico_negro.001':((.8,)*3,.25,.2,'pt'),'luces_rojas':((.62,.05,.01),.15,0,'rub'),
    'metal_azul':((.004,.030,.16),.24,.35,'op'),'aluminio_blanco':((.60,.61,.63),.24,.8,'op'),'plastico_blanco':((.80,.80,.80),.22,0,'op'),'vidrio':((.03,.034,.05),.05,0,'gl')}
T5={'gold':((.46,.30,.07),.24,.85,'op'),'mirror':((.62,.64,.66),.05,1,'op'),'orangeglass':((.80,.22,.01),.15,0,'op'),'material':((.5,.02,.02),.4,0,'op'),'yellow':((.7,.5,.02),.4,0,'op'),'carbon':((.012,.012,.013),.3,.2,'op'),'redglass':((.55,.008,.008),.12,0,'rub'),
    'black':((.014,.014,.015),.46,0,'op'),'brakedisk':((.34,.34,.35),.32,.9,'op'),'carpaint':((.8,)*3,.25,.2,'pt'),'carpaint_second':((.085,.087,.092),.24,.3,'op'),'chrome':((.70,.71,.73),.14,.95,'op'),'clearglass':((.03,.034,.04),.05,0,'gl'),
    'gray':((.30,.30,.31),.40,.7,'op'),'mattemetal':((.33,.33,.34),.38,.75,'op'),'tire':((.018,.018,.019),.86,0,'op'),'white':((.80,.80,.80),.3,0,'op')}
TAB=dict(cuxi=TC,vmax=TV,r3=TR,r15=T5); BUD=dict(cuxi=(90000,26000),vmax=(130000,34000),r3=(60000,26000),r15=(130000,34000))
R1='roue_av';R2='roue_ar'; NM=['corps','fourche','guidon',R1,R2]
def run2(k):
    z=np.load(D0+k+'/raw.npz'); I=json.load(open(D0+k+'/info.json')); V=z['V'].astype(float);N=z['N'].astype(float);U=z['U'].astype(float);M=z['M'];O=z['O'];C=z['C']; mt=I['mats']; ob=I['objs']; mn=np.array(mt)[M]; tab=TAB[k]
    keep=~np.char.startswith(mn.astype(str),'LicPlate')
    if k in('cuxi','vmax'):
        on=np.array([o.split(' • ')[0] for o in ob])[O]
    else: on=np.full(len(M),'',object)
    T=V.reshape(-1,3,3); nc=C.max()+1; lo=np.full((nc,3),9.); hi=-lo
    for i in range(3): np.minimum.at(lo,C,T[:,i]); np.maximum.at(hi,C,T[:,i])
    cen=((lo+hi)/2)[C]; siz=(hi-lo)[C]; part=np.zeros(len(M),int); x,y,zz=np.abs(cen[:,0]),cen[:,1],cen[:,2]
    def ty(s): t=T[s].reshape(-1,3); a,b=t.min(0),t.max(0); return ((a[1]+b[1])/2,(a[2]+b[2])/2,(b[1]-a[1])/2)
    if k in('cuxi','vmax'):
        F=ty((on=='Roue avant')&(mn=='Pneumatique')); A=ty((on=='Roue arrière')&(mn=='Pneumatique'))
        part[on=='Roue avant']=3; part[on=='Roue arrière']=4; part[np.isin(on,['Fourche','Freinage'])&(zz<-.3)]=1; part[on=='Poste de conduite']=2
        if k=='vmax': part[on=='Optique']=2
        else: part[(on=='Tablier')&(lo[C][:,1]>.90)]=2      # facade du guidon
        tilt=0
    else:
        tn='caucho_brillante' if k=='r3' else 'tire'; big=(mn==tn)&(siz[:,1]>.45)&(siz[:,0]<.25); F=ty(big&(zz<0)); A=ty(big&(zz>0))
        for p,(cy,cz,r),w in ((3,F,.115),(4,A,.135)):
            d=np.hypot(T[:,:,1]-cy,T[:,:,2]-cz).max(1); m=np.zeros(nc); np.maximum.at(m,C,d); m=m[C]; ins=(m<r*1.02)&(np.maximum(np.abs(lo[C][:,0]),np.abs(hi[C][:,0]))<w)
            cn=(np.hypot(cen[:,1]-cy,cen[:,2]-cz)<r*.12)&((np.minimum(siz[:,1],siz[:,2])>r*.35)|(siz[:,1]<.09)); sym=np.maximum(siz[:,1],siz[:,2])>r*.25      # jante, disque, moyeu : centres sur l'essieu ; etrier exclu
            part[ins&(cn|(mn==tn))]=p; part[ins&~cn&(m<r*.80)&(part==0)&(siz[:,1]<.05)&(np.maximum(np.abs(lo[C][:,0]),np.abs(hi[C][:,0]))<.07)]=p
        # fourche : pieces allongees pres de l'axe
        fz_=(part==0)&(zz<-.40)&(x>.05)&(x<.16)&(siz[:,0]<.09)&(siz[:,1]>.18)&(siz[:,2]>.05)&(siz[:,2]<.40)
        print('   tubes',len(np.unique(C[fz_])),[ (mt[M[C==c][0]][:10],lo[c].round(2).tolist(),hi[c].round(2).tolist()) for c in np.unique(C[fz_])][:12]); part[fz_]=1
        part[(part==0)&(np.hypot(cen[:,1]-F[0],cen[:,2]-F[1])<F[2]*1.25)&(y<F[0]*2+.09)&(zz<F[1]+.34)&(siz[:,2]<.55)&(siz[:,1]<.45)&(siz[:,0]<.36)&(np.maximum(np.abs(lo[C][:,0]),np.abs(hi[C][:,0]))<.17)&((lo[C][:,2]<F[1]+.20))]=1      # garde-boue, etrier, axe
        part[(part==0)&(x>.13)&(y>.78)&(y<1.0)&(zz>-.58)&(zz<-.26)&(siz.max(1)<.32)&(np.maximum(np.abs(lo[C][:,0]),np.abs(hi[C][:,0]))>.20)]=2
    if k=='r3':
        part[np.isin(C,[15,99,108,109,116,118,111,112])]=1; part[np.isin(C,[0,149,2,50,33,71,74,83])]=2; part[np.isin(C,[36])|(mn=='metal_azul')&(zz<0)&(part!=2)]=3
        dy=A[0]-A[2]; V[:,1]-=np.clip((V[:,2]-F[1])/(A[1]-F[1]),0,1.3)*dy; A=(A[2],A[1],A[2])
    print('##',k,'avant (y,z,r)',np.round(F,3),'arriere',np.round(A,3),'parts',np.bincount(part,minlength=5),'taille',(V.max(0)-V.min(0)).round(2))
    # inclinaison de la colonne : axe principal des tubes de fourche
    s=(part==1)&(x>.05)&(siz[:,0]<.09)&(siz[:,1]>.18); s=s if s.any() else part==1; P=T[s].reshape(-1,3)[:,1:]; q=np.linalg.svd(P-P.mean(0),full_matrices=False)[2][0]; q=q*np.sign(q[0]); q=np.array({'r3':(.9063,.4226),'r15':(.9026,.4305)}.get(k,q)); print('   colonne',q.round(4),'chasse z(y=0)',round(F[1]-q[1]/q[0]*F[0],3), 'poignees',[ (mt[M[C==c][0]][:10],lo[c].round(3).tolist(),hi[c].round(3).tolist()) for c in np.unique(C[(part==2)&(x>.2)&(siz[:,0]>.08)&(siz[:,1]<.07)])][:10])
    keep&=siz.max(1)>.0035; L_=[]
    for p in range(5):
        for m in np.unique(M[(part==p)&keep]):
            t=np.where((part==p)&(M==m)&keep)[0]; c,r,me,g=tab[mt[m]]
            if g=='gl' and k in('r3','r15') and T[t][:,:,1].max()<.9: g='op'
            L_.append((p,g,Part(V,N,U,t,False,0),c,r,me,mt[m]))
            if g=='gl':      # optiques transparentes : seule la bulle reste en verre
                pass
    for l,bud in enumerate(BUD[k]):
        lo_,hi_=1e-6,.02
        for it in range(12):
            e=math.sqrt(lo_*hi_); n=sum(len(q[2].lod(e*(.6 if q[0]>2 else 1.),(0,.010)[l]))//3 for q in L_)
            if n>bud: lo_=e
            else: hi_=e
        P_={}; nt=0
        for p,g,Q,c,r,me,nom in L_:
            ix=Q.lod(hi_*(.6 if p>2 else 1.),(0,.010)[l])
            if len(ix)==0: continue
            v,n,u=Q.corners(ix); m=len(v); nt+=m//3; cc=np.ones((m,4)); cc[:,:3]=srgb(np.array(c))
            if g=='gl': cc[:,3]=.45
            P_.setdefault(NM[p],{}).setdefault(g,[]).append((v,n,np.repeat([[r,me]],m,0),cc))
        X={}
        for nm in NM:
            S=[]
            for g in sorted(P_.get(nm,{}),key=lambda x:(x=='gl',x)):
                v,n,u,cc=[np.concatenate([q[i] for q in P_[nm][g]]) for i in range(4)]
                if nm==R1: v=v-[0,F[0],F[1]]
                if nm==R2: v=v-[0,A[0],A[1]]
                kk=np.c_[np.round(v*1e5),np.round(n*200),np.round(u*8192),np.round(cc*255)].astype(np.int64); _,f,iv=np.unique(kk,axis=0,return_index=True,return_inverse=True); S.append(dict(name=g,v=v[f],n=n[f],uv=u[f],c=cc[f],i=iv.reshape(-1,3)))
            X[nm]=S
        glbn(OUTM+f'm_{k}_{l}.glb',X); print('   L%d erreur %.2f mm tri %d'%(l,hi_*1000,nt),os.path.getsize(OUTM+f'm_{k}_{l}.glb')//1024,'Ko',{n:[s['name'] for s in S] for n,S in X.items()})
    PC.GEO[k]=(F[0],F[1],A[0],A[1]); G=json.load(open(D0+'geo.json')) if os.path.exists(D0+'geo.json') else {}; G[k]=[F,A,q.tolist()]; json.dump(G,open(D0+'geo.json','w'))
for k in sys.argv[1:]: run2(k)

