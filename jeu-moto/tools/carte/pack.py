# Fichiers du jeu : ville.bin (tuiles), reseau.bin (rues, relief, montee), loin.bin (ville lointaine), images du plan et des enseignes
from base import *
import pickle,struct,zstandard; from PIL import Image,ImageDraw,ImageFont
O='/home/claude/pc/carte/'; TL,FAR,DECK=pickle.load(open('tl.pkl','rb')); g=pickle.load(open('g1.pkl','rb')); S=pickle.load(open('sol.pkl','rb')); hill=pickle.load(open('hill.pkl','rb')); gz=np.load('grid.npz')
CATS=['bat','trot','mark','rue','grand','pin','palm','shrub','lamp','park','sign','mur','rond','banc','ilot','cap','cont','bal','born']; NX,NZ=int((X1-X0)/T),int((Z1-Z0)/T); cx=zstandard.ZstdCompressor(level=15)
idx=np.zeros((NX*NZ,3),'<u4'); blob=b''; base=16+NX*NZ*12
for (i,j),t in TL.items():
    a=[np.array(t[c],'<f4') for c in CATS]; raw=np.array([len(q) for q in a],'<u4').tobytes()+b''.join(q.tobytes() for q in a); z=cx.compress(raw); idx[j*NX+i]=[base+len(blob),len(z),len(raw)]; blob+=z
open(O+'ville.bin','wb').write(struct.pack('<4sIII',b'DZV1',NX,NZ,len(CATS))+idx.tobytes()+blob); print('ville.bin',round(len(blob)/1e6,1),'Mo')
# reseau : en-tete json + tableaux
import json
N,E=g['N'],g['E']; pts=[];off=[0]
for e in E: pts.append(e[2]); off.append(off[-1]+len(e[2]))
pts=np.vstack(pts).astype('<f4'); en=np.array([[e[0],e[1]] for e in E],'<i4'); ea=np.array([[e[3],e[4],e[5],e[6]] for e in E],'<f4')
AR={'Grande Poste':'البريد المركزي','Émir Abdelkader':'ساحة الأمير عبد القادر','Jardin de l’Horloge':'حديقة الساعة','Place Audin':'ساحة أودان','Didouche Mourad':'ديدوش مراد','Tafourah':'تافورة','L’Agha':'آغا','Sidi M’hamed':'سيدي امحمد','1er Mai':'ساحة أول ماي','Champ de Manœuvres':'حقل المناورات','Le port':'الميناء','Belouizdad':'بلوزداد','Hassiba Ben Bouali':'حسيبة بن بوعلي','El Hamma':'الحامة','Jardin d’essai':'حديقة التجارب','Maqam Echahid':'مقام الشهيد','El Madania':'المدنية','Les Annassers':'العناصر','Les Fusillés':'المعدومين','Hussein Dey':'حسين داي','Kouba':'القبة','Les Sablettes':'الصابلات','Le Caroubier':'الخروبة','Hippodrome':'ميدان سباق الخيل','La promenade':'كورنيش البحر','Oued El Harrach':'وادي الحراش','Pont El Harrach':'جسر الحراش','El Harrach':'الحراش','Mohammadia':'المحمدية','Djamaâ El Djazaïr':'جامع الجزائر','Pins maritimes':'الصنوبر البحري'}
from shapely.geometry import LineString,Point; from shapely.strtree import STRtree
EL=[LineString(e[2]) for e in E]; et=STRtree(EL)
def spot(x,z,ok=(0,2,6,3,8,5)):      # point de livraison : au bord de la chaussee la plus proche
    best=None
    for i in et.query(Point(x,z).buffer(160)):
        if E[i][6] in ok and EL[i].length>18:
            d=EL[i].distance(Point(x,z)); 
            if best is None or d<best[0]: best=(d,int(i))
    if best is None: return None
    l=EL[best[1]]; s=float(np.clip(l.project(Point(x,z)),8,l.length-8)); a=np.array(l.interpolate(s-.5).coords[0]); b=np.array(l.interpolate(s+.5).coords[0]); d=(b-a)/np.hypot(*(b-a)); p=(a+b)/2; h=E[best[1]][4]; r=np.array([-d[1],d[0]]); sg=1 if np.dot(np.array([x,z])-p,r)>=0 else -1; q=p+r*sg*max(0,min(h-1.4,2.2) if h<6 else h-3.2); return [float(q[0]),float(q[1]),best[1]]
import random; rg=random.Random(4); P=[]
for n,z,x,y in places:
    q=spot(x,y); 
    if n=='Maqam Echahid': q=spot(g['maqam'][0]+20,g['maqam'][1]-26,(8,))
    P.append(dict(n=AR[n],f=n,x=q[0],z=q[1],m=1,cx=float(x),cz=float(y)))
kinds=['مخبزة','صيدلية','مقهى','مطعم','مكتبة','عيادة','محل','عمارة','فندق','ورشة']; noms=['الياسمين','البهجة','النور','السلام','الأمل','الوفاء','الساحل','القصبة','الرحمة','الزهرة','المنار','الفتح','النسيم','الأندلس','الربيع','الهضبة']
for k,(n,z,x,y) in enumerate(places):      # deux adresses par quartier
    for r in range(3):
        for t_ in range(20):
            a=rg.uniform(0,6.28); d=rg.uniform(120,420); q=spot(x+np.cos(a)*d,y+np.sin(a)*d,(0,2))
            if q and np.hypot(q[0]-x,q[1]-y)<520 and all(np.hypot(q[0]-o['x'],q[1]-o['z'])>70 for o in P): P.append(dict(n=kinds[(k*3+r)%10]+' '+noms[(k*5+r*7)%16],f='',d=AR[n],x=q[0],z=q[1],m=0)); break
# noeuds a feux : croisements d'avenues et entrees de la rocade
deg={}; av={}
for i,e in enumerate(E):
    for q in e[:2]: deg[q]=deg.get(q,0)+1; av[q]=av.get(q,0)+(1 if e[6] in(2,1) else 0)
sig=[int(q) for q in deg if (deg[q]>=4 and av[q]>=3)]; sg2=[int(j[1]) for j in g['J'][1:-1]]; keep=[]
for q in sg2+sig:
    if all(np.hypot(*(N[q]-N[o]))>55 for o in keep): keep.append(q)
ax2=np.array(ax[56:-1:2]) ; h=hill
J=dict(x0=X0,z0=Z0,x1=X1,z1=Z1,T=T,G=G,sea=SEA,nx=gz['Hp'].shape[1],nz=gz['Hp'].shape[0],nn=len(N),ne=len(E),np=len(pts),places=P,feux=keep,maqam=[float(v) for v in g['maqam']],k0=g['k0'],k1=g['k1'],jonctions=[[float(j[0]),int(j[1]),int(j[2])] for j in g['J'][1:-1]],hn=len(h['P']),mosq=[OX,OZ],ox=OX,oz=OZ,an=len(ax2),axs=4.0*4,plazas=[[float(a),float(b),float(c)] for a,b,c in plazas],plage=S['beach'],riviere=S['SR'],ponts=[[float(v) for v in np.array(d.exterior.coords)[:4].reshape(-1)] for d in DECK])
Hq=(np.round(gz['Hp']*128)/128).astype('<f4'); Hw=(np.round(gz['Hv']*128)/128).astype('<f4')
parts=[N.astype('<f4').tobytes(),en.tobytes(),ea.tobytes(),np.array(off,'<i4').tobytes(),pts.tobytes(),np.column_stack([h['P'],h['h'],h['ol'],h['or_'],h['s'],h['lm'][-1],h['lm'][1]]).astype('<f4').tobytes(),ax2.astype('<f4').tobytes(),Hq.tobytes(),Hw.tobytes()]
J['parts']=[len(p) for p in parts]; js=json.dumps(J,ensure_ascii=False).encode(); raw=struct.pack('<I',len(js))+js+b''.join(parts); z=cx.compress(raw); open(O+'reseau.bin','wb').write(struct.pack('<4sI',b'DZR1',len(raw))+z); print('reseau.bin',round(len(z)/1e6,2),'Mo, lieux',len(P),'feux',len(keep))
# ville lointaine : un prisme par ilot, morceaux de 1220 m ; uv = (tuile), hauteur
FB={}; BIG=8; hv=lambda x,z:float(gz['Hp'][min(max(int(round((z-Z0)/G)),0),800),min(max(int(round((x-X0)/G)),0),1220)])
def far(I,h,y0,tile):
    c=I.mean(0); k=(int((c[0]+9000)//1500),int((c[1]+9000)//1500)); V=FB.setdefault(k,[])
    n=len(I); u=0
    for a in range(n):
        p,q=I[a],I[(a+1)%n]; L=float(np.hypot(*(q-p))); 
        A=(p[0],y0-6,p[1]);B=(q[0],y0-6,q[1]);C=(q[0],h,q[1]);D=(p[0],h,p[1]); uu=(u,u+L)
        for v,w in ((A,(uu[0],h-y0+6)),(C,(uu[1],0)),(B,(uu[1],h-y0+6)),(A,(uu[0],h-y0+6)),(D,(uu[0],0)),(C,(uu[1],0))): V.extend((*v,*w,tile))
        u+=L
    for a in range(1,n-1):
        for v in (I[0],I[a+1],I[a]): V.extend((v[0],h,v[1],-1,-1,tile))
for I,h,lo in FAR:
    c=I.mean(0); i,j=int((c[0]-X0)//T),int((c[1]-Z0)//T); far(I,h,lo,float(j*NX+i))
import random; r=random.Random(1); ex=0
for zone,gr,Q in blocks:      # au-dela des limites : decor seulement
    c=Q.mean(0)
    if gr or (X0+2<c[0]<X1-2 and Z0+2<c[1]<Z1-2): continue
    if not(X0-900<c[0]<X1+900 and Z0-900<c[1]<Z1+700): continue
    A=np.sum(Q[:,0]*np.roll(Q[:,1],-1)-Q[:,1]*np.roll(Q[:,0],-1)); I=Q if A<0 else Q[::-1]; y=float(rho([c[0]],[c[1]])[0])
    if y<-.5: continue
    far(I,y+r.uniform(13,25),y,-1.0); ex+=1
hd=[];bl=b''
for k,V in FB.items(): a=np.array(V,'<f4'); hd.append((k[0]*1500-9000,k[1]*1500-9000,len(a)//6)); bl+=a.tobytes()
raw=struct.pack('<I',len(hd))+b''.join(struct.pack('<ffI',*h_) for h_ in hd)+bl; z=cx.compress(raw); open(O+'loin.bin','wb').write(struct.pack('<4sI',b'DZL1',len(raw))+z); print('loin.bin',round(len(z)/1e6,2),'Mo triangles',len(bl)//72,'hors carte',ex)
# relief lointain autour de la carte (pas de 56 m) + couleur vue du ciel
zz,xx=np.mgrid[-5600:5601:56,-6800:7601:56]; hh=rho(np.clip(xx,-4900,6200),np.clip(zz,-3590,3650)); 
from scipy.ndimage import gaussian_filter
out=np.maximum(np.maximum(-4480-xx,xx-5280),np.maximum(-3200-zz,zz-3200)); hh=np.where(hh<-.9,-14,hh); hh=np.where((xx<-3200)|(zz>300),hh+np.clip(out,0,3000)*.045*(hh>-10),hh); hh=np.where(out>-60,hh-.0,hh)
open(O+'relief_loin.bin','wb').write(struct.pack('<iiiiii',xx.shape[1],xx.shape[0],-6800,-5600,56,0)+hh.astype('<f4').tobytes())
# plan en couleurs (mini-carte, grand plan, sol vu de loin) : 1 pixel = 4 m
K=.5; im=np.zeros((int(PZ*K),int(PX*K),3),'u1'); im[:]=(77,54,22); f=lambda Q:np.int32(np.round((np.asarray(Q)-[X0,Z0])*K*16)); M=np.load('masks.npz'); ld=cv2.resize(M['land'].astype('u1')*255,(im.shape[1],im.shape[0]),interpolation=cv2.INTER_AREA)[...,None]/255.; im=(im*(1-ld)+np.array([150,172,186])*ld).astype('u1')
for i,a in S['PK']: cv2.fillPoly(im,[f(np.array(a.exterior.coords))],(120,168,128),cv2.LINE_AA,4)
cv2.fillPoly(im,[f(np.array(a.exterior.coords)) for a in getattr(S['hz'],'geoms',[S['hz']])],(120,168,128),cv2.LINE_AA,4)
for a,b in S['prom']: cv2.fillPoly(im,[f(np.vstack([lat(np.arange(a,b,12),-21),lat(np.arange(a,b,12),-91)[::-1]]))],(170,208,214),cv2.LINE_AA,4)
for I,O_,w,gr,zone,ty,W_,wall in S['BL']: cv2.fillPoly(im,[f(I)],(132,176,138) if gr else (196,214,224),cv2.LINE_AA,4)
rd=im.copy()
for e in E:
    c,wd=((84,190,255),7) if e[6]==1 else ((150,216,250),4) if e[6] in(2,6,3,4,7,8) else ((232,240,244),2); 
    cv2.polylines(im,[f(e[2])],False,c,wd,cv2.LINE_AA,4)
cv2.imwrite(O+'plan.png',im); print('plan',im.shape)
# enseignes : 32 lignes, arabe et francais
NM=[('مخبزة','BOULANGERIE'),('مقهى الجزائر','CAFÉ D’ALGER'),('صيدلية','PHARMACIE'),('مكتبة','LIBRAIRIE'),('حلويات','PÂTISSERIE'),('زهور','FLEURISTE'),('مطعم','RESTAURANT'),('مواد غذائية','ÉPICERIE'),('بيتزا','PIZZERIA'),('حلاق','COIFFEUR'),('هاتف نقال','TÉLÉPHONIE'),('ملابس','VÊTEMENTS'),('جزار','BOUCHERIE'),('مجوهرات','BIJOUTERIE'),('نظارات','OPTIQUE'),('أحذية','CHAUSSURES'),('عطور','PARFUMERIE'),('خضر وفواكه','FRUITS & LÉGUMES'),('أثاث','MEUBLES'),('كهرباء','ÉLECTRICITÉ'),('طبيب أسنان','DENTISTE'),('مقهى الأندلس','CAFÉ ANDALOUS'),('مشويات','GRILLADES'),('وكالة سفر','VOYAGES'),('تصوير','PHOTO'),('خياطة','COUTURE'),('مكسرات','FRUITS SECS'),('قطع غيار','PIÈCES AUTO'),('لعب أطفال','JOUETS'),('أدوات مدرسية','PAPETERIE'),('عصير','JUS FRAIS'),('مطعم السمك','POISSONS')]
CO=[(24,82,88),(126,40,26),(18,92,54),(20,46,92),(132,72,34),(64,86,40),(120,26,30),(26,70,96),(20,22,26),(238,232,218),(210,150,40),(60,30,70)]
im=Image.new('RGB',(2048,2048)); d=ImageDraw.Draw(im); F=ImageFont.truetype('/home/claude/pc/assets/Tajawal-Bold.ttf',66); F2=ImageFont.truetype('/home/claude/pc/assets/Tajawal-Bold.ttf',50)
for k,(a,b) in enumerate(NM):
    x,y=(k%2)*1024,(k//2)*128; c=CO[(k*5)%12]; ink=(20,20,22) if sum(c)>450 else (250,246,232); d.rectangle([x,y,x+1023,y+127],fill=tuple(int(v*.7) for v in c)); d.rectangle([x+8,y+8,x+1015,y+119],fill=c); d.rectangle([x+14,y+14,x+1009,y+113],outline=tuple(int(v*.6+90) for v in c),width=2)
    d.text((x+980,y+64),a,font=F,fill=ink,anchor='rm',direction='rtl',language='ar'); d.text((x+44,y+66),b,font=F2,fill=ink,anchor='lm')
im.save(O+'enseignes.png'); im.resize((900,900)).save('/home/claude/work/sh/ens.jpg')
sol=cv2.imread('sol.png'); cv2.imwrite(O+'sol.png',sol)
