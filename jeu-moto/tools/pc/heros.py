# Dzair Moto : voitures du joueur en haute definition (python3 heros.py golfr rs5 ...)
# Repart du modele d'origine : toutes les pieces visibles de dehors ET de la place du conducteur, sigles, cadrans, disques, optiques, pneus.
# Ecrit models/h_<voiture>.glb (caisse), models/hv_<voiture>.glb (volant) et models/tex/h_<voiture>_*.png
import sys; sys.path.insert(0,'/home/claude/work')
import veh, lod
from veh import *
from lod import flat, Part, simp, srgb, lin, PLT, AUTO, plates, RUB
SEAT={}
for l in open('/home/claude/pc/src/veh.gd'):
    for m in re_.finditer(r'(\w+) = \{L = [^}]*?seat = Vector3\(([-\d.]+), ([-\d.]+), ([-\d.]+)\), sc = ([\d.]+)',l): SEAT[m[1]]=[float(x) for x in m.groups()[1:]]
LEA='lea';FAB='fab';GRA='gra';LED='led';RED='red';ORA='ora';MAT='mat';HAL='hal'
CODE={LEA:1,FAB:2,GRA:3,LED:5,RED:6,ORA:7,MAT:0,HAL:8}
BLK=((.010,.010,.011),.45,0); PIA=((.006,.006,.007),.06,0); CHR=((.68,.68,.69),.07,1.); ALU=((.42,.42,.43),.28,.9); ACI=((.30,.30,.31),.34,.95); DRK=((.020,.020,.022),.40,.35)
# tex : materiau -> (couleur, normale, alpha, genre). genre : std, cut (decoupe), emi (ecran allume), pneu
H={
 'golfr':dict(bud=330000,plq=((.495,-1),(.499,1)),vire='Body_Plate',tex={'tire':(7,None,None,'pneu'),'Display_1':(10,None,None,'emi'),'Display_2':(11,None,None,'emi'),'Carbon':(8,9,None,'std'),'fabric':(24,25,None,'std'),'rough':(27,28,None,'std')},
   mat={'mirror':((.9,.9,.9),.02,1.),'rotor':ACI,'blue':((.01,.05,.38),.25,0),'black':BLK,'black_T':PIA,'Glow':((.9,.95,1.),.3,0),'Light':((.9,.93,1.),.2,0),'Reflector':((.8,.8,.82),.10,1.),'chrome_reflector_Squ':((.8,.8,.82),.08,1.),'red_glow':((.55,.004,.004),.25,0),'red_reflector':((.45,.004,.004),.12,0),'red_plastic':((.42,.02,.02),.30,0),'plastic_Gr':((.022,.022,.024),.55,0),'speaker_a':((.03,)*3,.5,.4),'Speaker_B':((.02,)*3,.5,0),'triangle_gr':((.03,)*3,.35,.3),'R:Default_002':ALU,'tripes_chrom':CHR,'black_stripes1':BLK},
   code={'Glow':LED,'Light':LED,'red_glow':RED,'red_reflector':RED,'red_plastic':RED,'leather_color':LEA,'Leather_grey':LEA,'leather_motN':LEA,'Leather_Black_S':LEA,'leather_Black_R':LEA,'Leather_D_Grey':LEA,'Carpet':FAB,'seatb':FAB,'plastic_Gr':GRA},volant='_SW_'),
 'rs5':dict(bud=330000,plq=((.4915,-1),(.79,1)),vire='RS5_Texture1',mir=['display','carbon','rs5:inChrome','rs5:til','rs5:in_shine','rs5:red_','rs5:Int1'],tex={'rs5:RS5_Texture2':(1,None,None,'roue'),'rs5:HL_texture1':(3,None,None,'std'),'rs5:Tail4':(11,None,None,'feu'),'display':(7,None,8,'emi'),'carbon':(9,10,None,'std')},ao=('file7',0),
   mat={'rs5:Alloy2':((.22,.22,.23),.28,.60),'rs5:Black_palastic4':((.012,.012,.013),.50,0),'rs5:Break_Rear2':((.35,.35,.36),.30,.9),'rs5:Chrome3':CHR,'rs5:mirror':((.9,.9,.9),.02,1.),'rs5:Exhaust2':((.10,.10,.10),.35,.9),'rs5:Exhaust_Chrome1':((.30,.30,.31),.16,1.),'rs5:Front_Caliper1':((.42,.008,.008),.22,0),'rs5:Halogen_fog2':((.05,)*3,.2,.5),'rs5:Matal_Black2':DRK,'rs5:Matte_Black2':BLK,'rs5:Pianoblack2':PIA,'rs5:Red3':((.5,.004,.004),.2,0),'rs5:Silver2':((.45,.45,.46),.18,.9),'rs5:Tail_Plastic1':((.012,)*3,.25,0),'rs5:LED4':((.92,.95,1.),.2,0),'rs5:Int1':((.016,.016,.018),.62,0),'rs5:inChrome':((.55,.55,.56),.14,1.),'rs5:red_':((.5,.004,.004),.3,0),'rs5:in_shine':((.006,)*3,.08,0),'rs5:til':((.02,)*3,.5,0)},
   code={'rs5:LED4':LED,'rs5:Red3':RED,'rs5:Int1':LEA,'rs5:til':GRA}),
 'golf2':dict(bud=60000,plq=((.42,-1),(.83,1)),vire='LicensePlate',tex={'tire':(None,0,None,'pneu'),'badges':(1,None,2,'cut'),'disk':(3,5,4,'cut'),'light_R':(6,8,None,'std'),'rim':(9,11,10,'cut'),'internal':(12,14,None,'std')},
   mat={'metal':ALU,'breaks':ACI,'chassis':((.012,)*3,.7,0),'plasti':((.022,.022,.023),.52,0),'mirror':((.9,.9,.9),.02,1.),'glass_surr':((.008,)*3,.35,0),'red_mat':((.45,.006,.006),.25,0),'tire':(RUB,.86,0)},code={'plasti':GRA}),
 'symbol':dict(bud=300000,gomme=1,plq=((.485,-1),(.497,1)),vire=r'^Plane\.00[12]$',tex={},mat={'chrome':BLK,'Material.021':((.72,.73,.75),.14,.85),'Material.029':((.11,.11,.12),.18,.80),'Material.014':ACI,'Material.010':ALU,'Material.011':ALU},code={'Material.021':HAL}),
 'p208':dict(bud=330000,gomme=1,tex={},mat={'interior':((.046,.045,.046),.72,0),'black':BLK,'black_matt':((.014,.014,.015),.58,0),'black_shiny':PIA,'tire_mat1':(RUB,.86,0),'brakes1':ACI,'chrome':CHR,'silver':ALU,'silver_d':((.24,.24,.25),.22,.9),'d_red':((.30,.004,.004),.22,0),'material':((.38,.006,.006),.25,0),'r_lights':((.60,.004,.004),.22,0)},code={'r_lights':RED,'d_red':RED,'interior':LEA,'black_matt':GRA,'lights_glass':HAL}),
 'clio5':dict(bud=330000,gomme=1,tex={'rs_line':(None,0,None,'std')},mat={'interior':((.046,.045,.046),.72,0),'black':BLK,'black_matt':((.014,.014,.015),.58,0),'black_shiny':PIA,'tire_mat1':(RUB,.86,0),'brakes1':ACI,'chrome':CHR,'silver':ALU,'silver_d':((.24,.24,.25),.22,.9),'d_red':((.40,.005,.005),.22,0),'material':((.45,.45,.46),.20,.9),'r_lights':((.60,.004,.004),.22,0),'lights':((.92,.95,1.),.2,0),'copper':((.45,.20,.10),.25,.9),'rs_line':((.35,.35,.36),.2,.8)},code={'r_lights':RED,'d_red':RED,'lights':LED,'interior':LEA,'black_matt':GRA}),
}
TEXO='/home/claude/pc/models/tex/'
def gomme_tex():      # pneu commun : flanc grave (haut) et bande de roulement (bas), couleur et relief
    from PIL import ImageDraw, ImageFont, ImageFilter
    W_,H_=2048,512; h=Image.new('L',(W_,H_),110); d=ImageDraw.Draw(h); F=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',74); G=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',40)
    for y,w,v in ((38,4,150),(48,3,80),(58,4,150),(216,3,150),(236,3,80),(246,5,150)): d.rectangle((0,y,W_,y+w),fill=v)
    for x in range(0,W_,16): d.line((x,4,x+10,32),fill=165,width=5)
    for x0,t,f,y in ((90,'DZAIR SPORT',F,78),(760,'225/40 R18 92Y',G,96),(1190,'DZAIR SPORT',F,78),(1800,'TUBELESS',G,96)): d.text((x0,y),t,font=f,fill=215)
    for x in range(660,740,10): d.line((x,90,x+24,150),fill=170,width=3)
    d.rectangle((0,256,W_,512),fill=190)
    for y in (292,340,418,466): d.rectangle((0,y,W_,y+11),fill=10)
    for i in range(32):
        x=i*64
        for a,b,c,e in ((256,292,0,18),(303,340,20,44),(351,418,40,8),(429,466,10,-14),(477,512,0,-18)): d.line((x+c,a,x+e,b),fill=25,width=7)
        d.line((x+32,360,x+24,410),fill=90,width=3); d.line((x+34,262,x+40,286),fill=90,width=3); d.line((x+34,482,x+28,506),fill=90,width=3)
    h=h.filter(ImageFilter.GaussianBlur(1.1)); l=np.asarray(h).astype(float)/255; c=.014+.026*np.clip(l,0,1)**1.3; c[256:]=.010+.024*l[256:]; rng=np.random.default_rng(5); c+=rng.normal(0,.0015,c.shape); im=(srgb(np.clip(c,0,1))*255).astype(np.uint8); Image.fromarray(np.dstack([im]*3)).save(TEXO+'h_pneu.png')
    gx=(np.roll(l,-1,1)-np.roll(l,1,1))*2.6; gy=(np.roll(l,-1,0)-np.roll(l,1,0))*2.6; z=1/np.sqrt(gx*gx+gy*gy+1); Image.fromarray((np.dstack([-gx*z,gy*z,z])*127.5+127.5).astype(np.uint8)).save(TEXO+'h_pneu_n.png')
def gomme_uv(V,U,t,wh,ax):      # deroule chaque pneu autour de son axe
    i3=(t[:,None]*3+np.arange(3)); P=V[i3]; z=P.mean(1)[:,2]; x=P.mean(1)[:,0]; j=np.array([np.argmin(np.abs(ax[:,1]-a)+9*(np.sign(ax[:,2])!=np.sign(b))) for a,b in zip(z,x)]); R=ax[j,0][:,None]; dy=P[:,:,1]-R; dz=P[:,:,2]-ax[j,1][:,None]; r=np.hypot(dy,dz); a=np.arctan2(dz*np.sign(x)[:,None],dy)/(2*np.pi); m=a.mean(1,keepdims=True); a0=a[:,:1]; a=a-np.round(a-a0)
    fn=np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]); fn/=np.maximum(1e-12,np.linalg.norm(fn,axis=1,keepdims=True)); fl=(np.abs(fn[:,0])>.5)|(r.mean(1)<R[:,0]*.9); x0=np.array([P[j==q][:,:,0].min() for q in range(len(ax))])[j][:,None]; x1=np.array([P[j==q][:,:,0].max() for q in range(len(ax))])[j][:,None]; rin=np.array([np.quantile(r[j==q],.02) for q in range(len(ax))])[j][:,None]
    v=np.where(fl[:,None],.49-.48*np.clip((r-rin)/(R-rin),0,1),.505+.49*np.clip((P[:,:,0]-x0)/(x1-x0),0,1)); uu=np.where(fl[:,None],-a,-a*3.); U[i3]=np.dstack([uu,1-v]); return U
def visible_hd(V,gl):      # de dehors (26 directions serrees) et depuis la tete du conducteur, a travers les vitres
    T=V.reshape(-1,3,3); lo=V.min(0); hi=V.max(0); c=(lo+hi)/2; R=np.linalg.norm(hi-lo)/2; keep=np.zeros(len(T),bool); rng=np.random.default_rng(1); fn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); av=np.zeros(len(T),np.int32); ar=np.zeros(len(T),np.int32); outer=None
    for ps in range(2):
        ids=np.arange(len(T)) if ps==0 else np.where(~gl)[0]
        I=RayMeshIntersector(trimesh.Trimesh(T[ids].reshape(-1,3),np.arange(len(ids)*3).reshape(-1,3),process=False))
        for el in (-6,2,10,20,32,48,72):
            for az in np.arange(0,360,12 if el<40 else 40)+el:
                a,e=np.radians([az,el]); d=np.array([math.cos(a)*math.cos(e),math.sin(e),math.sin(a)*math.cos(e)]); r=np.cross(d,[0,1,0]); r/=np.linalg.norm(r); u=np.cross(r,d); n=360000
                o=c+d*R*2+r[None]*rng.uniform(-R,R,(n,1))+u[None]*rng.uniform(-R*.6,R*.6,(n,1)); h=I.intersects_first(o,np.repeat(-d[None],n,0)); hh=ids[h[h>=0]]; keep[hh]=True; fr=fn[hh]@d>0; np.add.at(av,hh[fr],1); np.add.at(ar,hh[~fr],1)
        if ps==0: outer=keep.copy(); continue
        s=SEAT[K_]; eye=np.array([s[0],s[1]+.64*s[3],s[2]-.02])
        for dx in (0,-.06,.06):      # 3 millions de rayons dans toutes les directions autour de la tete
            n=1000000; d=rng.normal(size=(n,3)); d/=np.linalg.norm(d,axis=1)[:,None]; o=np.repeat((eye+[dx,0,0])[None],n,0); h=I.intersects_first(o,d); q=h>=0; hh=ids[h[q]]; keep[hh]=True; fr=(fn[hh]*-d[q]).sum(1)>0; np.add.at(av,hh[fr],1); np.add.at(ar,hh[~fr],1)
    cen=T.mean(1); q=np.floor((cen-lo)/.012).astype(np.int64); m=q.max(0)+3; key=(q[:,0]*m[1]+q[:,1])*m[2]+q[:,2]; ks=np.unique(key[keep]); ko=np.unique(key[outer]); return keep|np.isin(key,ks), outer|np.isin(key,ko), turned(V,av,ar)
def ombre(P,N,occ):      # occlusion par sommet : 40 rayons dans l'hemisphere, portee 45 cm
    I=RayMeshIntersector(trimesh.Trimesh(occ,np.arange(len(occ)).reshape(-1,3),process=False)); sc=I._scene; rng=np.random.default_rng(3); A=np.zeros(len(P)); n=80
    for q in range(n):
        d=rng.normal(size=(len(P),3)); d/=np.linalg.norm(d,axis=1)[:,None]; d=d+N*1.02; d/=np.linalg.norm(d,axis=1)[:,None]; o=P+N*.0035+d*.0015; sf=I._scale; D=sc.run(o.astype('f4'),d.astype('f4'),query='DISTANCE')/sf; A+=np.clip(D/.45,0,1)**.7
    return A/n
def sauve_tex(k,i,cf):
    col,nrm,al,g=cf; I=json.load(open(W+k+'/info.json'))['info']; nm='h_%s_%d'%(k,i)
    def im(j): return Image.open(W+k+'/t%d.png'%j)
    a=im(col).convert('RGB') if col is not None else Image.new('RGB',(8,8),(40,40,41) if g=='pneu' else (150,150,152))
    if max(a.size)>2048: a=a.resize((2048,2048),Image.LANCZOS)
    if al is not None:
        b=im(al); b=(b.getchannel('A') if b.mode=='RGBA' and b.getchannel('A').getextrema()[0]<250 else b.convert('L')).resize(a.size,Image.LANCZOS); a=a.copy(); a.putalpha(b)
    a.save(TEXO+nm+'.png')
    if nrm is not None: im(nrm).convert('RGB').save(TEXO+nm+'_n.png')
    elif g=='pneu':      # relief du pneu tire de la photo : flancs graves, sculptures profondes
        l=np.asarray(a.convert('L').resize((1024,1024),Image.LANCZOS)).astype(float)/255; gx=(np.roll(l,-1,1)-np.roll(l,1,1))*5; gy=(np.roll(l,-1,0)-np.roll(l,1,0))*5; z=np.ones_like(l); s=np.sqrt(gx*gx+gy*gy+1); Image.fromarray((np.dstack([-gx/s,gy/s,z/s])*127.5+127.5).astype(np.uint8)).save(TEXO+nm+'_n.png')
def volant(k,V,M,O,mats,objs,wh):      # triangles du volant : par nom de piece, sinon pieces posees dans l'anneau devant le conducteur
    T=V.reshape(-1,3,3); c=T.mean(1); rx=H[k].get('volant')
    if rx: q=np.isin(O,[i for i,n in enumerate(objs) if re_.search(rx,n) and 'alette' not in n])
    else:
        s=SEAT[k]; from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
        f,inv=weld(V,1e-5 if k=='rs5' else 2e-4); w=inv.reshape(-1,3); n=len(f); _,l=connected_components(coo_matrix((np.ones(len(w)*2),(np.r_[w[:,0],w[:,1]],np.r_[w[:,1],w[:,2]])),(n,n)),False); P=V[f]; a=np.full((l.max()+1,3),1e9); b=-a; np.minimum.at(a,l,P); np.maximum.at(b,l,P); sz=b-a; m=(a+b)/2
        an=np.where((sz[:,0]>.30)&(sz[:,0]<.45)&(sz[:,1]>.20)&(sz[:,1]<.40)&(sz[:,2]<.30)&(np.abs(m[:,0]-s[0])<.10)&(m[:,2]<s[2]-.15)&(m[:,2]>s[2]-.80)&(m[:,1]>s[1]+.05))[0]
        if not len(an): print('   volant introuvable'); return None
        j=an[np.argmax(sz[an,0]*sz[an,1])]; r=sz[j,0]/2
        ok=(np.linalg.norm((m-m[j])[:,:2],axis=1)<r*.75)&(np.abs(m[:,2]-m[j,2])<.10)&(sz.max(1)<r*2.05)&(a[:,0]>m[j,0]-r*1.03)&(b[:,0]<m[j,0]+r*1.03)&(a[:,2]>a[j,2]-.05)&(b[:,2]<b[j,2]+.05); q=ok[l[w[:,0]]]
    q&=wh==0; P=T[q].reshape(-1,3)
    if len(P)<300: print('   volant trop petit',len(P)); return None
    # axe : plan de l'anneau exterieur
    m=(P.min(0)+P.max(0))/2; r=np.linalg.norm(P-m,axis=1); R=P[r>np.quantile(r,.80)]; m=(R.min(0)+R.max(0))/2; ew,ev=np.linalg.eigh(np.cov((R-R.mean(0)).T)); ax=ev[:,0]*np.sign(ev[2,0]); print('   volant',q.sum(),'tri, centre',np.round(m,3),'axe',np.round(ax,3),'rayon',round(float(np.ptp(R[:,0])/2),3)); return q,m,ax
def double_vitre(T,g):      # certains modeles ont une vitre epaisse, dont le tri des faces visibles n'a garde que des morceaux : on ne conserve que la feuille exterieure
    t=np.where(g&(T.mean(1)[:,1]>.88))[0]; o=np.zeros(len(T),bool)
    if len(t)<10: return o
    P=T[t]; c=P.mean(1); f=np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]); f/=np.linalg.norm(f,axis=1)[:,None]+1e-12; s=np.sign((f*(c-np.c_[np.zeros(len(c)),np.full(len(c),.72),c[:,2]*.72])).sum(1)); f*=np.where(s==0,1,s)[:,None]
    I=RayMeshIntersector(trimesh.Trimesh(P.reshape(-1,3),np.arange(len(P)*3).reshape(-1,3),process=False)); nb=np.zeros(len(P),int)
    for w in ((1/3,1/3,1/3),(.8,.1,.1),(.1,.8,.1),(.1,.1,.8)):
        x=(P*np.array(w)[None,:,None]).sum(1)+f*4e-4; lo,i,r=I.intersects_location(x,f,multiple_hits=True); d=np.linalg.norm(lo-x[i],axis=1); k=(d<.03)&(np.abs((f[i]*f[r]).sum(1))>.85)&(r!=i); nb[np.unique(i[k])]+=1
    o[t[nb>=2]]=True; print('   feuilles interieures retirees :',int(o.sum()),'/',len(t)); return o
def lisse(V,N,U,t,ang=38.):      # vitres : toutes les facettes tournees vers l'exterieur puis normales adoucies, sinon chaque triangle renvoie son propre morceau de ciel
    V=V.reshape(-1,3,3).copy(); N=N.reshape(-1,3,3).copy(); U=U.reshape(-1,3,U.shape[-1]).copy(); P=V[t]; f=np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]); c=P.mean(1); o=(f*(c-np.c_[np.zeros(len(c)),np.full(len(c),.72),c[:,2]*.72])).sum(1)<0
    for A in (V,N,U): A[t[o],1],A[t[o],2]=A[t[o],2].copy(),A[t[o],1].copy()
    P=V[t]; f=np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]); ar=np.linalg.norm(f,axis=1)+1e-12; fn=f/ar[:,None]; print('   vitres retournees :',int(o.sum()),'/',len(t))
    q=np.round(P.reshape(-1,3)/1.5e-3).astype(np.int64); _,inv=np.unique(q,axis=0,return_inverse=True); inv=inv.ravel(); od=np.argsort(inv,kind='stable'); lim=np.r_[0,np.flatnonzero(np.diff(inv[od]))+1,len(od)]; co=math.cos(math.radians(ang)); R=np.zeros((len(inv),3))
    for a,b in zip(lim[:-1],lim[1:]): j=od[a:b]; F=fn[j//3]; w=ar[j//3]; R[j]=((F@F.T>co)*w[None,:])@F
    N[t]=(R/(np.linalg.norm(R,axis=1,keepdims=True)+1e-12)).reshape(-1,3,3); return V.reshape(-1,3),N.reshape(-1,3),U.reshape(-1,U.shape[-1])
def plaques(k,V):      # posees devant tout ce qui depasse, inclinaison limitee : jamais a moitie enfoncees
    I=RayMeshIntersector(trimesh.Trimesh(V,np.arange(len(V)).reshape(-1,3),process=False)); o=[]; hw=.26; hh=.055
    for y,sg in PLT[k]:
        X,Y=np.meshgrid(np.linspace(-.255,.255,27),np.linspace(-hh,hh,9)); O_=np.c_[X.ravel(),y+Y.ravel(),np.full(X.size,sg*9.)]; h=I.intersects_location(O_,np.tile([0,0,-sg*1.],(X.size,1)),multiple_hits=False); Z=np.full(X.size,np.nan); Z[h[1]]=h[0][:,2]*sg; ok=~np.isnan(Z); yy=Y.ravel()[ok]; z=Z[ok]; lig=np.array([np.median(z[yy==v]) for v in np.unique(yy)]); m=np.clip(np.polyfit(np.unique(yy),lig,1)[0],-.22,.22); d=(z-m*yy).max()+.004
        zb,zt=sg*(d-m*hh),sg*(d+m*hh); c=np.array([[-hw,y-hh,zb],[hw,y-hh,zb],[hw,y+hh,zt],[-hw,y+hh,zt]]); v0=0 if sg<0 else .5; u=np.array([[1,v0+.5],[0,v0+.5],[0,v0],[1,v0]]) if sg<0 else np.array([[0,v0+.5],[1,v0+.5],[1,v0],[0,v0]]); t=[0,1,2,0,2,3] if sg>0 else [0,2,1,0,3,2]
        n=np.cross(c[t[1]]-c[t[0]],c[t[2]]-c[t[0]]); n/=np.linalg.norm(n); o.append((c[t],np.tile(n,(6,1)),u[t])); print('   plaque y %.3f z %.3f pente %.2f'%(y,sg*d,m))
    return [np.concatenate([q[i] for q in o]) for i in range(3)] if o else None
def fait(k):
    global K_; K_=k; h=H[k]; cf=C[k]; stp=W+k+'/hero.npz'
    if not os.path.exists(stp) or 'neuf' in sys.argv:
        sv=np.savez; veh.visible=visible_hd; pr=veh.pre; veh.pre=lambda V,N,U,M,O,sc,err=.0006: pr(V,N,U,M,O,sc,.00012); np.savez=lambda p,**q: sv(stp,**q); ob=None
        d0=cf.get('drop'); veh.run(k); np.savez=sv; veh.pre=pr
    z=np.load(stp); inf=json.load(open(W+k+'/info.json')); mats=inf['mats']; I=inf['info']; V=z['V'].astype(float);N=z['N'].astype(float);U=z['U'].astype(float);M=z['M'];O=z['O'];isg=z['isg'];wh=z['wh'];ax=z['ax'];outer=z['outer']; T0=V.reshape(-1,3,3)
    if h.get('mir'):      # conduite a droite dans le modele : l'habitacle est retourne, les ecrans sont deplaces sans etre inverses
        q=np.isin(M,[mats.index(n) for n in h['mir'] if n in mats]); i3=(np.where(q)[0][:,None]*3+np.arange(3)); dsp=M==mats.index('display') if 'display' in mats else np.zeros(len(M),bool)
        a=i3[~dsp[q]]; VV=V[a]*[-1,1,1]; NN=N[a]*[-1,1,1]; UU=U[a]; V[a]=VV[:,[0,2,1]]; N[a]=NN[:,[0,2,1]]; U[a]=UU[:,[0,2,1]]
        if dsp.any():
            from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
            t=np.where(dsp)[0]; P=V.reshape(-1,3,3)[t]; f,inv=weld(P.reshape(-1,3),2e-3); w=inv.reshape(-1,3); _,l=connected_components(coo_matrix((np.ones(len(w)*2),(np.r_[w[:,0],w[:,1]],np.r_[w[:,1],w[:,2]])),(len(f),len(f))),False); lt=l[w[:,0]]
            for c in np.unique(lt): j=t[lt==c]; x=V.reshape(-1,3,3)[j][:,:,0]; dx=-(x.min()+x.max()); V[(j[:,None]*3+np.arange(3)).ravel(),0]+=dx
        T0=V.reshape(-1,3,3)
    # plaques d'origine retirees, les notres au meme endroit
    q=np.isin(M,[i for i,n in enumerate(mats) if n in cf.get('plate',[]) or 'plate' in n.lower() and 'red' not in n.lower()]); lod.build.__globals__['PLT'][k]=[]; P_=[]
    for sg in (-1,1):
        z_=T0[:,:,2].mean(1); w=q&(z_*sg>V[:,2].max()*.6)
        if w.any(): y=T0[w][:,:,1]; P_.append(((y.min()+y.max())/2,sg))
    P_+=[a for a in (AUTO.get(k) or ()) if not any(b[1]==a[1] for b in P_)]; P_=list(h.get('plq',P_)); PLT[k]=P_
    if h.get('vire'):      # plaques de demonstration du modele, remplacees par les notres
        c=T0.mean(1); on=np.isin(O,[i for i,n in enumerate(inf['objs']) if re_.search(h['vire'],n)])
        for y,sg in P_: q|=on&(np.abs(c[:,0])<.29)&(np.abs(c[:,1]-y)<.085)&(c[:,2]*sg>1.5)
    q|=double_vitre(T0,isg[M])
    if k=='symbol': c_=T0.mean(1); q|=np.isin(M,[mats.index('Material.017'),mats.index('Material.007')])&(c_[:,2]>-.56)&(c_[:,2]<-.34)&(c_[:,1]>.80)&(c_[:,1]<1.20)&(c_[:,0]<.05)&(c_[:,0]>-.70)      # moyeu et branches fixes, tres grossiers : volant de la Clio a la place
    s3=np.repeat(~q,3); V=V[s3];N=N[s3];U=U[s3];M=M[~q];O=O[~q];wh=wh[~q];outer=outer[~q]
    cf=dict(cf); cf['mat']={**cf.get('mat',{}),**h['mat']}; col,rm=flat(k,cf,mats,I,V,U,M); g=isg[M]; code=np.zeros(len(M))
    for n,c in h['code'].items():
        if n in mats: code[M==mats.index(n)]=CODE[c]
    jr=(wh==1)&(col.max(1)<.06)&~np.isin(M,[i for i,n in enumerate(mats) if re_.search('ire|yre',n)]); col[jr]=np.maximum(col[jr],.105); rm[jr]=[.28,.50]      # jantes noires : metal laque, le dessin se lit
    jm=(wh==1)&(rm[:,1]>.5); rm[jm,1]=.50; col[jm]=np.maximum(col[jm]*1.35,.10); rm[~jm&(rm[:,1]>.84),1]=.84
    # sans matiere nommee (Symbol) : rouge vif = feu, le tissu et le plastique mats prennent un grain
    grp=np.full(len(M),'op',object)
    for n in cf.get('paint',[]): grp[M==mats.index(n)]='pt'
    tx=[]
    for i,(n,t) in enumerate(h['tex'].items()):
        if n in mats: grp[M==mats.index(n)]='h%d'%i; tx.append((i,t)); sauve_tex(k,i,t)
    if h.get('gomme'):      # pneu lisse dans le modele : texture commune
        c=V.reshape(-1,3,3); R_=np.array([ax[np.argmin(np.abs(ax[:,1]-a)),0] for a in c.mean(1)[:,2]]) if 0 else ax[np.abs(c.mean(1)[:,2][:,None]-ax[None,:,1]).argmin(1),0]; rr=np.hypot(c[:,:,1]-R_[:,None],c[:,:,2]-ax[np.abs(c.mean(1)[:,2][:,None]-ax[None,:,1]).argmin(1),1][:,None]).max(1)/R_
        mp=[m_ for m_ in np.unique(M[wh==1]) if np.quantile(rr[(wh==1)&(M==m_)],.98)>.97]; q=(wh==1)&np.isin(M,mp)&(rr>.74); jn=(wh==1)&np.isin(M,mp)&~q; col[jn]=np.maximum(col[jn],.20); rm[jn]=[.30,.50]; print('   pneu :',[mats[m_] for m_ in mp],q.sum()); gomme_tex(); U=gomme_uv(V,U,np.where(q)[0],wh,ax); grp[q]='h90'; tx.append((90,(None,None,None,'gomme')))
    grp[g]='gl'; cz=V.reshape(-1,3,3).mean(1); opt=g&(cz[:,1]<.98)&(np.abs(cz[:,2])>V[:,2].max()-.78)&~((cz[:,1]>.90)&(np.abs(cz[:,0])<.45)); cab=np.zeros(len(M),int)      # cabochons : 1 clair, 2 fume, 3 rouge, 4 orange
    al=np.array([float(I[n]['a']) for n in mats])[M]; cab[opt]=np.where(al[opt]>.3,2,1)
    if k=='symbol': jc=(M==mats.index('chrome'))&(cz[:,1]>.72)&(cz[:,2]<-1.9); col[jc]=CHR[0]; rm[jc]=CHR[1:]; cab[opt]=np.where(cab[opt]==2,1,cab[opt])
    rf=~g&(wh==0)&(cz[:,1]>.55)&(cz[:,1]<.98)&(np.abs(cz[:,2])>V[:,2].max()-.80)&(np.abs(cz[:,0])>.40)&(rm[:,1]>.5)&(grp=='op'); rm[rf]=[.16,.55]; col[rf]=np.maximum(col[rf],.45)      # reflecteurs des optiques : argentes meme sans rien a refleter
    if k=='golf2': ar_=opt&(cz[:,2]>1.4); cab[ar_]=np.where(cz[ar_,1]<.832,3,np.where(np.abs(cz[ar_,0])>.66,4,1))
    vo=volant(k,V,M,O,mats,inf['objs'],wh); part=np.zeros(len(M),int)
    if vo: part[vo[0]]=1
    V,N,U=lisse(V,N,U,np.where(g)[0])
    occ=V.reshape(-1,3,3)[~g].reshape(-1,3); cq0=cab; cq=(np.round(col*60).astype(int)@np.array([1,70,4900])+np.round(rm*20).astype(int)@np.array([343000,343000*21]))*10+code.astype(int)+np.int64(10)**13*cab
    def pieces(w1):
        o=[]
        for gr in np.unique(grp):
            for w in (0,1):
                for pa in (0,1):
                    s=(grp==gr)&(wh==w)&(part==pa)
                    if not s.any(): continue
                    for c in (np.unique(cq[s]) if gr in('op','gl') else [None]): t=np.where(s if c is None else s&(cq==c))[0]; o.append((gr,w,pa,Part(V,N,U,t,gr[0]=='h',0),col[t[0]],rm[t[0]],float(I[mats[M[t[0]]]]['a']),int(code[t[0]]),outer[t].mean(),int(cab[t[0]])))
        return o
    Ps=pieces(0); lo,hi=1e-6,.004; n=0
    for it in range(12):
        e=math.sqrt(lo*hi); n=sum(len(p[3].lod(e*(.5 if p[0]=='pt' else 1. if p[8]>.5 else 1.6)))//3 for p in Ps)
        if n>h['bud']: lo=e
        else: hi=e
    out=[{},{}]; nt=0
    for gr,w,pa,P,c,r,a,cd,ou,cb in Ps:
        ix=P.lod(hi*(.5 if gr=='pt' else 1. if ou>.5 else 1.6))
        if len(ix)==0: continue
        p,n_,u=P.corners(ix); m=len(p); uv2=np.zeros((m,2)); nt+=m//3
        if w==1: zc=p.reshape(-1,3,3).mean(1)[:,2]; j=np.abs(zc[:,None]-ax[None,:,1]).argmin(1); uv2=np.repeat(np.c_[ax[j,0],ax[j,1]],3,0)
        else: uv2[:,1]=cd
        cc=np.ones((m,4)); cc[:,:3]=srgb(c)
        if gr=='gl':
            red=c[0]>.15 and c[1]<.18*c[0] or cb==3; ora=c[0]>.5 and c[1]<.45 and not red or cb==4; c=np.array([.36,.002,.004]) if red and not ora else np.array([.36,.002,.004]) if cb==3 else np.array([.62,.20,0.]) if cb==4 else c; tint=c if red or ora else np.array([.012,.016,.016]); cc[:,:3]=srgb(tint); cc[:,3]=.88 if red else .66 if ora else .07 if cb==1 else .30 if cb==2 else (.55 if a>.3 and a<1 else .16); uv2[:,1]=6 if red else 7 if ora else 8 if cd==8 else 0
        u=np.repeat(np.array([[r[0],r[1]]]),m,0) if u is None else np.c_[u[:,0],1-u[:,1]]
        if pa==1: p=p-vo[1]
        out[pa].setdefault(gr,[]).append((p,n_,u,uv2,cc))
    pq=plaques(k,V)
    if pq: out[0]['plate']=[(pq[0],pq[1],pq[2],np.zeros((len(pq[0]),2)),np.ones((len(pq[0]),4)))]
    for pa in (0,1):
        if not out[pa]: continue
        S=[]
        for G in sorted(out[pa],key=lambda x:(x=='gl',x)):
            p,n_,u,u2,cc=[np.concatenate([q[i] for q in out[pa][G]]) for i in range(5)]; key=np.c_[np.round(p*2e4),np.round(n_*300),np.round(u*8192),np.round(u2*100),np.round(cc*255)].astype(np.int32); _,f,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); s=dict(name=G,v=p[f],n=n_[f],uv=u[f],uv2=u2[f],c=cc[f],i=inv.reshape(-1,3))
            if G not in('gl','plate'): s['c'][:,3]=np.clip(ombre(s['v']+(vo[1] if pa else 0),s['n'],occ),0,1)
            S.append(s)
        o=lod.OUT+('hv_' if pa else 'h_')+k+'.glb'; glb(o,S,k); print('##',k,'volant' if pa else 'caisse',sum(len(s['i']) for s in S),'tri,',sum(len(s['v']) for s in S),'sommets',[(s['name'],len(s['i'])) for s in S],os.path.getsize(o)//1024,'Ko, erreur %.2f mm'%(hi*1000))
    jf='/home/claude/pc/carte/heros.json'; J=json.load(open(jf)) if os.path.exists(jf) else {}; es_=J.get(k,{}).get('essuie'); re_ro=J.get(k,{}).get('retro'); J[k]=dict(tex={str(i):t[3] for i,t in tx},nrm=[i for i,t in tx if t[1] is not None or t[3] in('pneu','gomme')],volant=[round(float(x),4) for x in vo[1]] if vo else [],axe=[round(float(x),4) for x in vo[2]] if vo else [])
    if k=='symbol': J[k].update(volant=[-.3800,1.000,-.4000],axe=J['clio5']['axe']); import shutil; shutil.copy('/home/claude/pc/models/hv_clio5.glb','/home/claude/pc/models/hv_symbol.glb')
    if re_ro: J[k]['retro']=re_ro      # glaces des retroviseurs, tools/pc/retro.py
    if es_: J[k]['essuie']=es_      # mesures de tools/pc/essuie.py
    json.dump(J,open(jf,'w'),indent=1)
if __name__=='__main__':
    for k in sys.argv[1:]:
        if k in H: fait(k)
