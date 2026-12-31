import sys; sys.path.insert(0,'/home/claude/work')
from veh import *
OUT='/home/claude/pc/models/'
import ctypes as ct
from meshoptimizer import simplifier as _sm
_f=_sm.lib.meshopt_simplifyWithAttributes; _u=ct.c_void_p; _z=ct.c_size_t
_f.argtypes=[_u,_u,_z,_u,_z,_z,_u,_z,_u,_z,_u,_z,ct.c_float,ct.c_uint,_u]; _f.restype=_z
RUB=(.022,.022,.023)
BODY={'tract':[20],'gclass':[29,30,31],'cliors':[108,115],'fabia':[111],'coaster':[0,5,6],'scania':[12,17],'trailer':[0,2],'ifri':[3,4,5,40,42],'superb':[6],'m800':[22],'jet84':[0,4],'pcv1':[22],'pcv5':[29,34],'renc':[3,4,5],'bri':[0],'patrol':[0],'logan':[0],'golf4':[4],'skoda':[5,6,10],'vanhool':[0,1,2],'ambu':[0],'police':[3,7,8,11],'symbol':[0],'toyota':[0]}
FIX={'bri':{'Wheel':((.014,)*3,.85,0),'M_Rim':((.018,)*3,.35,.5),'Material.052':((.012,)*3,.16,0),'Material.008':((.012,)*3,.7,0)}, # corrections de matiere : couleur lineaire, rugosite, metal
 'skoda':{'tyre':(RUB,.88,0),'plastic':((.012,.012,.013),.5,0),'chair_inner_map':((.03,)*3,.8,0),'inner__map':((.035,)*3,.75,0),'door_inner_map':((.03,)*3,.7,0),'Material.014 doo':((.75,.75,.75),.25,0),'black_rim':((.02,)*3,.35,.3),'BAD_L':((.5,.5,.52),.15,.8),'breaks':((.35,.02,.02),.25,0),'Material.014':((.55,.56,.58),.28,.9)},
 'symbol':{'Material.001':((.8,)*3,.25,0)},
 'toyota':{'black_134':((.02,)*3,.6,0),'mattemetal_079':((.4,)*3,.5,.6),'chrome_134':((.6,)*3,.2,1)},
}
GLASS={'logan':((.03,.035,.035),.45),'golf4':((.02,.024,.024),.62)}
def flat(k,cf,mats,I,V,U,M):
    n=len(M); col=np.zeros((n,3)); rm=np.zeros((n,2)); 
    for i,nm in enumerate(mats):
        s=M==i
        if not s.any(): continue
        d=I[nm]; c=np.array(d['c'][:3],float); r=float(d['r']); m=float(d['m'])
        if nm in cf.get('mat',{}): q=cf['mat'][nm]; col[s]=np.maximum(q[0],.004); rm[s]=[max(q[1],.06),q[2]]; continue
        if d.get('tx_c'):
            im=np.asarray(Image.open(d['tx_c']).convert('RGB'))/255.; uv=U.reshape(-1,3,2)[s].mean(1); h,w=im.shape[:2]
            if (cf.get('pal') and nm.startswith('Atlas')) or nm in cf.get('palm',[]):
                px=im[np.clip(((1-uv[:,1]%1)*h).astype(int),0,h-1),np.clip((uv[:,0]%1*w).astype(int),0,w-1)]; col[s]=lin(px); rm[s]=[.5,0]
                lum=px.max(1); sat=px.max(1)-px.min(1); chrome=(lum>.7)&(sat<.05); rr=rm[s]; rr[chrome]=[.22,.75]; rr[lum<.25]=[.55,0]; rm[s]=rr; continue
            c=lin(im.reshape(-1,3).mean(0))*c
        if cf.get('pal'):      # FBX : metal et rugosite par defaut sans valeur
            m=0; r=.55
            if any(q in nm for q in('hrom','lumin','metal','Silver')) or nm in('mirror','disk','Disk'): m=.95; r=.18 if nm=='mirror' else .28
            if nm.lower().startswith(('tire','tyre')): c=np.array(RUB); r=.88
            if nm.startswith(('Leather','leather','LEather','fabric','fapric','Fabric','Carpet','carpet','csrpet','color','Seat','inner','interior','Int')): r=.85
        if k in('cliors','fabia'):      # Forza : le plastique et le tissu ne sont pas du metal
            if any(q in nm.lower() for q in('plastic','platic','leather','fabric','textile','carpet','rubber','nuba','belt','paint_satin','fba','grille')): m=0; r=max(r,.45)
            if 'tyre' in nm or 'tire' in nm: c=np.array(RUB); r=.88; m=0
        if nm in('5','black_wheel') : c=np.array(RUB); r=.88; m=0
        fx=FIX.get(k,{}).get(nm)
        if fx: c=np.array(fx[0]); r,m=fx[1],fx[2]
        if c.max()<.004: c=np.maximum(c,.010)
        col[s]=c; rm[s]=[max(r,.06),m]
    return col,rm
def simp(p,idx,attr,wt,err,target):
    d=np.zeros(len(idx),np.uint32); 
    if attr is None: n=mo.simplify(d,idx.astype(np.uint32),p.astype('f4'),target_index_count=int(target),target_error=err,options=mo.SIMPLIFY_ERROR_ABSOLUTE|mo.SIMPLIFY_PRUNE)
    else: n=mo.simplify_with_attributes(d,idx.astype(np.uint32),p.astype('f4'),attr.astype('f4'),np.array(wt,'f4'),target_index_count=int(target),target_error=err,options=mo.SIMPLIFY_ERROR_ABSOLUTE|mo.SIMPLIFY_PRUNE)
    return d[:n]
EMB={'symbol':(.09,),'sav':(.09,),'rv':(.09,),'police':(.14,),'ambu':(.16,),'skoda':(.07,),'logan':(.07,),'golf4':(.07,)}
def emblem(k,V,M,mats,wh):
    T=V.reshape(-1,3,3); keep=np.ones(len(T),bool)
    return keep      # 0.13 : tous les logos d'origine restent
    if k not in EMB: return keep
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    f,inv=weld(V,3e-4); w=inv.reshape(-1,3); n=len(f); _,l=connected_components(coo_matrix((np.ones(len(w)*2),(np.r_[w[:,0],w[:,1]],np.r_[w[:,1],w[:,2]])),(n,n)),False); P=V[f]
    a=np.full((l.max()+1,3),1e9); b=-a; np.minimum.at(a,l,P); np.maximum.at(b,l,P); sz=b-a; c=(a+b)/2; z0,z1=V[:,2].min(),V[:,2].max(); r=EMB[k][0]
    bad=(np.abs(c[:,0])<.03)&(sz[:,0]<2.3*r)&(sz[:,1]<2.3*r)&(sz[:,0]>.025)&(sz[:,1]>.025)&(c[:,1]>.45)&(c[:,1]<1.15)&((c[:,2]<z0+.55)|(c[:,2]>z1-.42))
    keep=~bad[l[w[:,0]]]; print('   emblemes',bad.sum(),'pieces',(~keep).sum(),'tri'); return keep
PLT={'rv':((.37,-1),(.70,1)),'sav':((.40,-1),(.52,1)),'skoda':((.40,-1),(.80,1)),'police':((.42,-1),),'ambu':((.52,-1),(.60,1))}
def plates(k,V):
    if k not in PLT or not PLT[k]: return None
    I=RayMeshIntersector(trimesh.Trimesh(V,np.arange(len(V)).reshape(-1,3),process=False)); o=[]
    for y,sg in PLT[k]:
        pts=[]
        for yy in (y-.045,y+.045):
            h=I.intersects_location(np.array([[x,yy,sg*9.] for x in (-.18,-.1,.1,.18)]),np.array([[0,0,-sg*1.]]*4),multiple_hits=False)[0]; pts.append(sg*(sg*h[:,2]).max() if len(h) else 0)
        z0,z1=pts[0]+sg*.012,pts[1]+sg*.012; hw=.26; hh=.055; m=(z1-z0)/.09; zb,zt=(z0+z1)/2-m*hh,(z0+z1)/2+m*hh
        c=np.array([[-hw,y-hh,zb],[hw,y-hh,zb],[hw,y+hh,zt],[-hw,y+hh,zt]]); v0=0 if sg<0 else .5; u=np.array([[1,v0+.5],[0,v0+.5],[0,v0],[1,v0]]) if sg<0 else np.array([[0,v0+.5],[1,v0+.5],[1,v0],[0,v0]]); t=[0,1,2,0,2,3] if sg>0 else [0,2,1,0,3,2]
        n=np.cross(c[t[1]]-c[t[0]],c[t[2]]-c[t[0]]); n/=np.linalg.norm(n); o.append((c[t],np.tile(n,(6,1)),u[t]))
    return [np.concatenate([q[i] for q in o]) for i in range(3)]
AUTO={'gclass':None,'tract':((.50,-1),),'cliors':(),'superb':(),'fabia':(),'symb2':((.42,-1),(.62,1)),'m800':((.42,-1),(.60,1)),'p208':(),'clio5':(),'scania':((.50,-1),(.62,1)),'pic':((.42,-1),(.40,1)),'sport':(),'rs5':((.42,-1),(.48,1)),'golf2':((.42,-1),(.62,1)),'golfr':((.42,-1),(.45,1)),'jetgli':((.42,-1),(.50,1)),'passat':((.42,-1),(.50,1)),'tig':((.45,-1),(.55,1)),'may':((.30,-1),(.75,1)),'expert':(),'j5':((.45,-1),(.62,1)),'dyna':((.55,-1),),'tipo':(),'p3008':((.42,-1),(.50,1)),'p106':((.42,-1),(.62,1)),'renc':((.55,-1),)}
for _k in ('pic','sport','rs5','golf2','golfr','jetgli','passat','tig','expert','tipo','p3008','p106','j5'): EMB[_k]=(.075,)
class Part:
    def __init__(s,V,N,U,tri,tex,cid):
        s.tex=tex; i3=(tri[:,None]*3+np.arange(3)).reshape(-1); P=V[i3]; s.Nc=N[i3]; f,inv=weld(P,2e-4)
        s.P=P[f]; s.inv=inv; s.uv=U[i3]
        if tex:
            key=np.c_[inv,np.round(s.uv*4096).astype(np.int64)]; _,f2,inv2=np.unique(key,axis=0,return_index=True,return_inverse=True); s.vp=P[f2]; s.vu=s.uv[f2]; s.idx=inv2.reshape(-1); s.v2w=inv[f2]
        else: s.vp=s.P; s.idx=inv; s.v2w=np.arange(len(s.P))
        from scipy.sparse import coo_matrix
        from scipy.sparse.csgraph import connected_components
        w=inv.reshape(-1,3); n=len(s.P); _,l=connected_components(coo_matrix((np.ones(len(w)*2),(np.r_[w[:,0],w[:,1]],np.r_[w[:,1],w[:,2]])),(n,n)),False)
        a=np.full((l.max()+1,3),1e9); b=-a; np.minimum.at(a,l,s.P); np.maximum.at(b,l,s.P); s.csz=np.linalg.norm(b-a,axis=1)[l]
        t=s.idx.reshape(-1,3); s.idx=t[(t[:,0]!=t[:,1])&(t[:,1]!=t[:,2])&(t[:,0]!=t[:,2])].reshape(-1)
        o=np.argsort(inv,kind='stable'); s.no=s.Nc[o]; s.st=np.searchsorted(inv[o],np.arange(len(s.P)+1))
    def lod(s,err,mn=0):
        ix=s.idx
        if mn>0 and len(ix): t=ix.reshape(-1,3); ix=t[s.csz[s.v2w[t[:,0]]]>mn].reshape(-1)
        if len(ix)==0: return ix
        return simp(s.vp,ix,s.vu if s.tex else None,[err*8,err*8] if s.tex else None,err,3)
    def corners(s,ix):
        t=ix.reshape(-1,3); p=s.vp[t]; fn=np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]); fn/=np.maximum(1e-12,np.linalg.norm(fn,axis=1,keepdims=True)); w=s.v2w[t].reshape(-1); f3=np.repeat(fn,3,0)
        best=np.full(len(w),-2.); nn=f3.copy(); a=s.st[w]; c=s.st[w+1]-a
        for q in range(int(min(c.max(),24))):
            ok=c>q; n=np.zeros_like(f3); n[ok]=s.no[a[ok]+q]; d=(n*f3).sum(1); b=ok&(d>best+1e-6); best[b]=d[b]; nn[b]=n[b]
        bad=best<.35; nn[bad]=f3[bad]; mx=np.cos(np.radians(27)); sn=np.sin(np.radians(27)); q=best<mx; tg=nn-(nn*f3).sum(1,keepdims=True)*f3; tg/=np.maximum(1e-9,np.linalg.norm(tg,axis=1,keepdims=True)); nn[q]=(f3*mx+tg*sn)[q]; nn[bad]=f3[bad]; nn/=np.maximum(1e-9,np.linalg.norm(nn,axis=1,keepdims=True)); return p.reshape(-1,3),nn,(s.vu[t].reshape(-1,2) if s.tex else None)
def build(k,only=None):
    cf=C[k]; z=np.load(W+k+'/step.npz'); inf=json.load(open(W+k+'/info.json')); mats=inf['mats']; I=inf['info']; V=z['V'].astype(float);N=z['N'].astype(float);U=z['U'].astype(float);M=z['M'];isg=z['isg'];wh=z['wh'];ax=z['ax'];outer=z['outer']
    T0=V.reshape(-1,3,3)
    if cf.get('bud') and AUTO.get(k) is not None:      # plaques d'origine : retirees, les notres au meme endroit
        q=np.isin(M,[i for i,n in enumerate(mats) if n in cf.get('plate',[]) or 'plate' in n.lower() and 'red' not in n.lower()]); PLT[k]=[]
        for sg in (-1,1):
            z_=T0[:,:,2].mean(1); w=q&(z_*sg>V[:,2].max()*.6)
            if w.any(): y=T0[w][:,:,1]; PLT[k].append(((y.min()+y.max())/2,sg))
        if not all(any(b==a for _,b in PLT[k]) for a in (-1,1)):      # plaque sans matiere propre : piece rectangulaire centree
            from scipy.sparse import coo_matrix
            from scipy.sparse.csgraph import connected_components
            f,inv=weld(V,3e-4); w=inv.reshape(-1,3); n=len(f); _,l=connected_components(coo_matrix((np.ones(len(w)*2),(np.r_[w[:,0],w[:,1]],np.r_[w[:,1],w[:,2]])),(n,n)),False); P=V[f]; a=np.full((l.max()+1,3),1e9); b=-a; np.minimum.at(a,l,P); np.maximum.at(b,l,P); sz=b-a; c=(a+b)/2
            ok=(np.abs(c[:,0])<.05)&(sz[:,0]>.27)&(sz[:,0]<.58)&(sz[:,1]>.07)&(sz[:,1]<.21)&(sz[:,2]<.12)&(c[:,1]>.25)&(c[:,1]<1.15)
            for sg in (-1,1):
                if any(b_==sg for _,b_ in PLT[k]): continue
                e_=V[:,2].max() if sg>0 else -V[:,2].min(); i=np.where(ok&(c[:,2]*sg>e_-.42))[0]
                if len(i): i=i[np.argsort(-(c[i,2]*sg))]; j=i[np.argmax(sz[i,0]*sz[i,1])]; PLT[k].append((c[j,1],sg)); q|=np.isin(l[w[:,0]],i[np.abs(c[i,1]-c[j,1])<.05]); print('   plaque trouvee',np.round(sz[j],2),np.round(c[j],2))
        PLT[k]+=[a for a in AUTO[k] if not any(b[1]==a[1] for b in PLT[k])]
        print('   plaques',np.round([p[0] for p in PLT[k]],2)); s3=np.repeat(~q,3); V=V[s3];N=N[s3];U=U[s3];M=M[~q];wh=wh[~q];outer=outer[~q]
    kp=emblem(k,V,M,mats,wh); s3=np.repeat(kp,3); V=V[s3];N=N[s3];U=U[s3];M=M[kp];wh=wh[kp];outer=outer[kp]
    col,rm=flat(k,cf,mats,I,V,U,M); T=V.reshape(-1,3,3);
    if k=='skoda': q=(M==mats.index('Material.014'))&(T[:,:,2].max(1)<-1.7)&(wh==0); col[q]=.012; rm[q]=[.4,0]
    tex=cf.get('tex',{}); g=isg[M]
    if k=='golf4': tex={n:int(I[n]['tx_c'].split('/t')[1][:-4]) for n in mats if I[n].get('tx_c') and n not in cf['glass'] and n!='Extra20131Mtl'}
    grp=np.full(len(M),'op',object)
    for n in cf.get('paint',[]): grp[M==mats.index(n)]='pt'
    for n,t in tex.items():
        if n in mats: grp[M==mats.index(n)]='t%d'%t
    grp[g]='gl'
    # couleur par sommet pour les textures secondaires des versions lointaines
    cv=np.repeat(col,3,0)
    for n,t in tex.items():
        if n not in mats or t in BODY.get(k,[]): continue
        x=M==mats.index(n); im=Image.open(I[n]['tx_c']).convert('RGB'); im.thumbnail((256,256)); im=np.asarray(im)/255.; u=U.reshape(-1,3,2)[x].reshape(-1,2); h,w=im.shape[:2]
        cv[np.repeat(x,3)]=lin(im[np.clip(((1-u[:,1]%1)*h).astype(int),0,h-1),np.clip((u[:,0]%1*w).astype(int),0,w-1)])
    cq=np.round(col*50).astype(int)@np.array([1,60,3600])+np.round(rm*20).astype(int)@np.array([216000,216000*21])
    def mk(far):
        parts=[]
        for gr in np.unique(grp):
            for w in (0,1) if far==2 else (0,1,2):
                s=(grp==gr)&((wh==1) if w==1 else (wh==0)&(outer==(w==0)))
                if not s.any(): continue
                if gr in('op','gl'):
                    for c in np.unique(cq[s]): t=np.where(s&(cq==c))[0]; parts.append((gr,w,Part(V,N,U,t,False,0),col[t[0]],rm[t[0]],float(I[mats[M[t[0]]]]['a']),mats[M[t[0]]]))
                elif far and gr[0]=='t' and int(gr[1:]) not in BODY.get(k,[]):
                    t=np.where(s)[0]; P=Part(V,N,U,t,False,0); i3=(t[:,None]*3+np.arange(3)).reshape(-1); P.vc=np.zeros((len(P.P),3)); q=np.zeros(len(P.P)); np.add.at(P.vc,P.inv,cv[i3]); np.add.at(q,P.inv,1); P.vc/=q[:,None]; parts.append(('op',w,P,np.ones(3)*.1,np.array([.6,0.]),1.,mats[M[t[0]]]))
                else: t=np.where(s)[0]; parts.append((gr,w,Part(V,N,U,t,gr[0]=='t',0),np.ones(3)*.8,rm[t[0]],1.,mats[M[t[0]]]))
        return parts
    parts=mk(0); print('##',k,'pieces',len(parts),'groupes',sorted(set(p[0] for p in parts)))
    def ek(gr,w,L):
        return {'pt':.45,'gl':.9,'op':1.}.get(gr,.5 if gr[0]=='t' and int(gr[1:]) in BODY.get(k,[]) else 1.)*(5. if w==2 else 1.)
    HV=k in('toyota','dyna','renc','pcv1','pcv5','coaster','scania','trailer','ifri','tract')
    def mn(gr,w,L):
        if w==1: return ((0,.07,.22) if not HV else (.03,.10,.26))[L]
        return ((0 if not HV else .015,.05 if not HV else .09,.16 if not HV else .3)[L] if w!=2 else (.06 if not HV else .3,.25 if not HV else .5,9)[L])
    for L,bud in enumerate(cf['bud']):
        if L: parts=mk(L)
        bud=max(bud,(60000,18000,5000)[L]) if k not in('logan','golf4','jet84','golf2','p106') else bud; nw=sum(len(p[2].lod(1e-5,mn(p[0],1,L)))//3 for p in parts if p[1]==1); bw=min(nw,int(bud*(.30,.30,.34)[L])); E={}
        for W_,B_ in ((1,bw),(0,bud-bw)):      # les roues ont leur propre budget : elles restent rondes, la carrosserie garde ses galbes
            lo,hi=1e-5,((.02,.03,.05) if W_ else (.03,.035,.07))[L]
            for it in range(11):
                e=math.sqrt(lo*hi); n=sum(len(p[2].lod(e*ek(p[0],p[1],L),mn(p[0],p[1],L)))//3 for p in parts if (p[1]==1)==bool(W_))
                if n>B_: lo=e
                else: hi=e
            E[W_]=hi
        out={}; nt=0; e=E[0]
        for gr,w,P,c,r,a,nm in parts:
            ix=P.lod(E[int(w==1)]*ek(gr,w,L),mn(gr,w,L))
            if len(ix)==0: continue
            p,n,u=P.corners(ix); m=len(p); uv2=np.zeros((m,2))
            if w==1:
                zc=p.reshape(-1,3,3).mean(1)[:,2]; j=np.abs(zc[:,None]-ax[None,:,1]).argmin(1); uv2=np.repeat(np.c_[ax[j,0],ax[j,1]],3,0)
            G=gr; cc=np.ones((m,4)); cc[:,:3]=srgb(c)
            if hasattr(P,'vc'): cc[:,:3]=srgb(P.vc[P.v2w[ix]])
            if gr=='gl':
                base=GLASS.get(k); red=c[0]>.3 and c[1]<.3*c[0]; tint=c if (red or c[2]>.3 and c[0]<.3*c[2] or c[0]>.5 and c[1]<.45) else np.array([.02,.026,.026]); cc[:,:3]=srgb(tint); cc[:,3]=.78 if red or tint is c else (.45 if a>.05 and a<.6 or a==1 else .42)
                if base: cc[:,:3]=srgb(base[0]); cc[:,3]=base[1]
                if L==2: G='op'; cc[:,3]=1; r=np.array([.1,0.])
            if u is None: u=np.repeat(np.array([[r[0],r[1]]]),m,0)
            else: u=np.c_[u[:,0],1-u[:,1]]
            out.setdefault(G,[]).append((p,n,u,uv2,cc)); nt+=m//3
        if L<2:
            pq=plates(k,V)
            if pq: out['plate']=[(pq[0],pq[1],pq[2],np.zeros((len(pq[0]),2)),np.ones((len(pq[0]),4)))]
        S=[]
        for G in sorted(out,key=lambda x:(x=='gl',x)):
            p,n,u,u2,cc=[np.concatenate([q[i] for q in out[G]]) for i in range(5)]
            key=np.c_[np.round(p*1e4),np.round(n*200),np.round(u*8192),np.round(u2*100),np.round(cc*255)].astype(np.int32); _,f,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); i=inv.reshape(-1,3)[:,::-1] if False else inv.reshape(-1,3)
            S.append(dict(name=G,v=p[f],n=n[f],uv=u[f],uv2=u2[f],c=cc[f],i=i))
        os.makedirs(OUT,exist_ok=True); glb(OUT+f'{k}_{L}.glb',S,k); print(f'   L{L} erreur {E[0]*1000:.1f} mm, roues {E[1]*1000:.1f} mm tri {nt} sommets {sum(len(s["v"]) for s in S)} surfaces',[(s['name'],len(s['i'])) for s in S],os.path.getsize(OUT+f'{k}_{L}.glb')//1024,'Ko')
    json.dump(dict(ax=[[float(x) for x in a] for a in ax],tex=sorted(set(tex.values()))),open(OUT+f'{k}.json','w'))
if __name__=='__main__':
    for k in sys.argv[1:]: build(k)
