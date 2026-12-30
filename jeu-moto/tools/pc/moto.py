# motos : separe corps / fourche / guidon / roues, met les matieres en ordre, deux niveaux de detail, un GLB a cinq noeuds
import sys; sys.path.insert(0,'/home/claude/work')
from lod import *
import lod
D0='/home/claude/work/moto/'; OUTM='/home/claude/pc/models/'
def glbn(path,parts):      # {noeud: surfaces}
    bin_=bytearray(); acc=[];bv=[];mats=[];meshes=[];nodes=[]
    def add(a,typ,ct,target,mm=False):
        while len(bin_)%4: bin_.append(0)
        b=a.tobytes(); bv.append(dict(buffer=0,byteOffset=len(bin_),byteLength=len(b),target=target)); bin_.extend(b); d=dict(bufferView=len(bv)-1,componentType=ct,count=len(a),type=typ)
        if mm: d['min']=[float(x) for x in a.min(0)]; d['max']=[float(x) for x in a.max(0)]
        if ct==5121: d['normalized']=True
        acc.append(d); return len(acc)-1
    for nm,S in parts.items():
        pr=[]
        for s in S:
            at=dict(POSITION=add(s['v'].astype('<f4'),'VEC3',5126,34962,True),NORMAL=add(s['n'].astype('<f4'),'VEC3',5126,34962),TEXCOORD_0=add(s['uv'].astype('<f4'),'VEC2',5126,34962),COLOR_0=add(np.clip(s['c']*255+.5,0,255).astype('u1'),'VEC4',5121,34962))
            if s['name'] not in mats: mats.append(s['name'])
            pr.append(dict(attributes=at,indices=add(s['i'].astype('<u4').reshape(-1),'SCALAR',5125,34963),material=mats.index(s['name'])))
        meshes.append(dict(name=nm,primitives=pr)); nodes.append(dict(mesh=len(meshes)-1,name=nm))
    while len(bin_)%4: bin_.append(0)
    j=dict(asset=dict(version='2.0',generator='dzair-moto'),scene=0,scenes=[dict(nodes=list(range(len(nodes))))],nodes=nodes,meshes=meshes,materials=[dict(name=m) for m in mats],accessors=acc,bufferViews=bv,buffers=[dict(byteLength=len(bin_))]); js=json.dumps(j).encode(); js+=b' '*((4-len(js)%4)%4)
    open(path,'wb').write(struct.pack('<III',0x46546C67,2,12+8+len(js)+8+len(bin_))+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(bin_),0x004E4942)+bytes(bin_))
#        couleur lineaire, rugosite, metal, groupe
TM={'Aluminium':((.50,.52,.54),.28,.85,'op'),'Acier graphite':((.07,.082,.098),.30,.8,'op'),'Cavité':((.004,.004,.005),.85,0,'op'),'Chrome':((.80,.83,.87),.14,.95,'op'),'Disque':((.30,.31,.33),.34,.9,'op'),'Filet':((.02,.13,.50),.28,.3,'op'),'Gomme':((.010,.010,.011),.62,0,'op'),'Laque noire':((.007,.008,.011),.10,0,'op'),'Noir satiné':((.018,.020,.024),.42,.1,'op'),'Pneumatique':((.020,.020,.021),.86,0,'op'),'Titane':((.42,.22,.07),.26,.85,'op'),'Ambre':((.85,.20,.01),.2,0,'op'),'Cadran':((.01,.03,.05),.1,0,'ecran'),'Flanc':((.055,.065,.080),.30,.5,'op'),'LED':((.8,.92,1.),.15,0,'led'),'Rubis':((.5,.005,.01),.15,0,'rub'),'Carrosserie':((.8,.8,.8),.25,.2,'pt'),'Fumé':((.02,.026,.036),.06,0,'gl'),'Selle':((.016,.017,.019),.62,0,'op'),'Ivoire':((.75,.52,.06),.4,0,'op')}
SX={'mat_mechanics059_001':'mech','mat_gear059':'mech2','mat_light059':'feux','mat_chain_1_001':'chaine','mat_livery_0_059_001':'livree','mat_gauge059':'cadran','mat_cockpit059_001':'poste','mat_rim059_001':'jante','mat_muffler059_001':'pot','mat_mirrorview':'miroir','mat_exmanifold059_059':'collect','mat_brake059':'disque','mat_fronttyre001':'pneu','mat_backtyre001':'pneu2','mat_glassdecal059':'x'}
def run(k):
    z=np.load(D0+k+'/raw.npz'); I=json.load(open(D0+k+'/info.json')); V=z['V'].astype(float);N=z['N'].astype(float);U=z['U'].astype(float);M=z['M'];O=z['O'];C=z['C']; mt=I['mats']; ob=I['objs']; mn=np.array(mt)[M]
    if k=='s1000':      # la bequille soulevait l'arriere : moto remise a plat
        a=math.atan2(.038,1.434); c,s=math.cos(a),math.sin(a); R=np.array([[1,0,0],[0,c,-s],[0,s,c]]); V=V@R.T; N=N@R.T; ty=V.reshape(-1,3,3)[np.isin(mn,['mat_fronttyre001','mat_backtyre001'])]; V[:,1]-=ty[:,:,1].min()
    T=V.reshape(-1,3,3); lo=np.full((C.max()+1,3),9.); hi=-lo; 
    for i in range(3): np.minimum.at(lo,C,T[:,i]); np.maximum.at(hi,C,T[:,i])
    cen=(lo+hi)/2; siz=hi-lo; part=np.zeros(len(M),int)      # 0 corps 1 fourche 2 guidon 3 roue avant 4 roue arriere
    def tyre(nm): t=T[nm].reshape(-1,3); a,b=t.min(0),t.max(0); return (a[1]+b[1])/2,(a[2]+b[2])/2,(b[1]-a[1])/2
    if k=='tmax':
        on=np.array([o.split(' • ')[0] for o in ob])[O]; fz=cen[C][:,2]; ax=np.abs(cen[C][:,0]); y=cen[C][:,1]
        part[on=='Roue avant']=3; part[on=='Roue arrière']=4; part[np.isin(on,['Fourche','Freinage'])&(fz<-.3)]=1
        part[(on=='Poste de conduite')&(ax>.17)&(fz>-.47)&(y<1.09)]=2
        front=tyre((on=='Roue avant')&(mn=='Pneumatique')); rear=tyre((on=='Roue arrière')&(mn=='Pneumatique'))
    else:
        front=tyre(mn=='mat_fronttyre001'); rear=tyre(mn=='mat_backtyre001'); y=cen[C]; ex=siz[C]
        for p,(cy,cz,r),w in ((3,front,.085),(4,rear,.16)):
            d=np.hypot(T[:,:,1]-cy,T[:,:,2]-cz).max(1); m=np.zeros(C.max()+1); np.maximum.at(m,C,d); ins=(m[C]<r*1.01)&(np.abs(lo[C][:,0])<w)&(np.abs(hi[C][:,0])<w); part[ins&np.isin(mn,['mat_fronttyre001','mat_backtyre001','mat_rim059_001','mat_brake059'])]=p
            part[ins&(mn=='mat_mechanics059_001')&(np.abs(y[:,0])<.02)&(np.hypot(y[:,1]-cy,y[:,2]-cz)<.05)]=p; 
            if p==4: part[ins&(mn=='mat_gear059')]=p
        dl=np.array([0,.9135,.4067]); pa=np.array([0,.85,-.50]); w=y-pa; w=w-np.outer(w@dl,dl); w[:,0]=0; da=np.linalg.norm(w,axis=1)
        part[(part==0)&np.isin(mn,['mat_mechanics059_001','mat_glassdecal059'])&(da<.13)&(np.abs(y[:,0])>.05)&(np.abs(y[:,0])<.15)&(ex[:,0]<.10)&(y[:,2]<-.45)]=1
        part[(mn=='mat_livery_0_059_001')&(y[:,1]<.62)&(y[:,2]<-.55)&(ex[:,0]<.30)&(np.abs(y[:,0])<.05)]=1
        part[(mn=='mat_cockpit059_001')&(np.abs(y[:,0])>.13)&(y[:,1]>.80)&(y[:,2]>-.56)&(y[:,2]<-.33)]=2
    print('##',k,'avant (y,z,r)',np.round(front,3),'arriere',np.round(rear,3),'parts',np.bincount(part,minlength=5),'taille',(V.max(0)-V.min(0)).round(2))
    NM=['corps','fourche','guidon','roue_av','roue_ar']; keep=np.ones(len(M),bool); s=siz[C].max(1); keep&=s>.0045
    if k=='s1000': keep&=mn!='mat_glassdecal059'
    L_=[]
    for p in range(5):
        for m in np.unique(M[(part==p)&keep]):
            t=np.where((part==p)&(M==m)&keep)[0]; n=mt[m]
            if k=='tmax': c,r,me,g=TM[n]; L_.append((p,g,Part(V,N,U,t,False,0),c,r,me))
            elif 'lass' in n: L_.append((p,'gl',Part(V,N,U,t,False,0),(.03,.034,.04),.05,0))
            else: L_.append((p,'t_'+SX[n],Part(V,N,U,t,True,0),(1,1,1),.5,0))
    for l,bud in enumerate(((120000,30000) if k=='tmax' else (110000,34000))):
        lo_,hi_=1e-6,.02
        for it in range(12):
            e=math.sqrt(lo_*hi_); n=sum(len(q[2].lod(e*(.6 if q[0]>2 else 1.),(0,.010)[l]))//3 for q in L_)
            if n>bud: lo_=e
            else: hi_=e
        P_={}; nt=0
        for p,g,Q,c,r,me in L_:
            ix=Q.lod(hi_*(.6 if p>2 else 1.),(0,.010)[l])
            if len(ix)==0: continue
            v,n,u=Q.corners(ix); m=len(v); nt+=m//3; cc=np.ones((m,4)); cc[:,:3]=srgb(np.array(c)); 
            if g=='gl': cc[:,3]=.62 if k=='tmax' else .38
            uv=np.repeat([[r,me]],m,0) if u is None else np.c_[u[:,0],1-u[:,1]]; P_.setdefault(NM[p],{}).setdefault(g,[]).append((v,n,uv,cc))
        X={}
        for nm in NM:
            S=[]
            for g in sorted(P_.get(nm,{}),key=lambda x:(x=='gl',x)):
                v,n,u,cc=[np.concatenate([q[i] for q in P_[nm][g]]) for i in range(4)]
                if nm=='roue_av': v=v-[0,front[0],front[1]]
                if nm=='roue_ar': v=v-[0,rear[0],rear[1]]
                kk=np.c_[np.round(v*1e5),np.round(n*200),np.round(u*8192),np.round(cc*255)].astype(np.int64); _,f,iv=np.unique(kk,axis=0,return_index=True,return_inverse=True); S.append(dict(name=g,v=v[f],n=n[f],uv=u[f],c=cc[f],i=iv.reshape(-1,3)))
            X[nm]=S
        glbn(OUTM+f'm_{k}_{l}.glb',X); print('   L%d erreur %.2f mm tri %d'%(l,hi_*1000,nt),os.path.getsize(OUTM+f'm_{k}_{l}.glb')//1024,'Ko',{n:[s['name'] for s in S] for n,S in X.items()})
    if k=='s1000':
        O_=OUTM+'tex/'; S_=D0+'s1000/'
        def sv(im,n): im.save(O_+n+'.png',optimize=True)
        for a,n,sz,nn in (('livery059_001_d','livree',2048,None),('mechanics059_001_d','mech',1024,'mechanics059_n'),('gear059_d','mech2',256,None),('lights059_d','feux',512,None),('chain1_001_d','chaine',256,None),('gauge059_d','cadran',512,None),('cockpit059_001_d','poste',1024,None),('rim059_001_d','jante',512,None),('muffler059_001_d','pot',512,None),('mirrorview_d','miroir',64,None),('exmanifold059_001_d','collect',512,None),('brake059_d','disque',512,None),('fronttyre001_d','pneu',512,'fronttyre001_n'),('backtyre001_d','pneu2',512,'backtyre001_n')):
            im=Image.open(S_+a+'.png').convert('RGBA')
            if n!='disque': im=im.convert('RGB')
            sv(im.resize((sz,sz),Image.LANCZOS),'s1000_'+n)
            if nn: sv(Image.open(S_+nn+'.png').convert('RGB').resize((sz,sz),Image.LANCZOS),'s1000_'+n+'_n')
if __name__=="__main__":
    for k in sys.argv[1:]: run(k)
