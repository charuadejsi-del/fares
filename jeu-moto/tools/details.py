"""Details tires des photos d'Alger : feuillage, Grande Poste, drapeau, plaques, peinture routiere."""
import numpy as np, os
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi
from textures import ld, sv, normal, OUT, rng
# feuillage : on detoure le ciel bleu puis on assemble une touffe
def key(n,box):
    a=np.asarray(ld(n).crop(box)).astype(np.float32); r,g,b=a[...,0],a[...,1],a[...,2]
    al=np.clip((np.maximum(g,r)*1.03-b+4)/16,0,1)*np.clip((190-b)/25,0,1); i=ndi.distance_transform_edt(al<.9,return_distances=False,return_indices=True)
    return a[i[0],i[1]],al
src=[key('ref_arbre',(655,0,955,185)),key('ref_rue',(330,0,655,230)),key('ref_carrefour',(1290,0,1560,165)),key('ref_carrefour',(20,60,330,235))]
N=512; col=np.zeros((N,N,3)); alp=np.zeros((N,N))
for k in range(60):
    c,al=src[k%4]; h,w=al.shape; s=int(rng.integers(110,150)); y=rng.integers(0,h-s); x=rng.integers(0,w-s)
    pc=c[y:y+s,x:x+s]; pa=al[y:y+s,x:x+s]; q=int(rng.integers(4)); pc=np.rot90(pc,q); pa=np.rot90(pa,q)
    yy,xx=np.mgrid[-1:1:s*1j,-1:1:s*1j]; pa=pa*np.clip((1-np.hypot(xx,yy))*5,0,1)
    an=rng.random()*6.283; rr=np.sqrt(rng.random())*(N/2-s/2-6); cy=int(N/2+rr*np.sin(an)-s/2); cx=int(N/2+rr*np.cos(an)-s/2)
    m=pa[...,None]; col[cy:cy+s,cx:cx+s]=col[cy:cy+s,cx:cx+s]*(1-m)+pc*m; alp[cy:cy+s,cx:cx+s]=np.maximum(alp[cy:cy+s,cx:cx+s]*(1-0*pa),pa)
# bord irregulier
ang=np.linspace(0,6.283,N); yy,xx=np.mgrid[-1:1:N*1j,-1:1:N*1j]; nz=ndi.gaussian_filter(rng.random((N,N)),7); nz=(nz-nz.min())/(nz.max()-nz.min())
alp*=(np.hypot(xx,yy)+(nz-.5)*.7<.9); alp*=(ndi.gaussian_filter(rng.random((N,N)),5)>.488)|(np.hypot(xx,yy)<.45)
i=ndi.distance_transform_edt(alp<.6,return_distances=False,return_indices=True); col=col[i[0],i[1]]
sv(np.dstack([col,alp*255]),'leaves.png')
# Grande Poste : facade centrale et tour
im=ld('ref_poste'); f=im.crop((655,178,1030,582)).resize((1024,1024),Image.LANCZOS); a=np.asarray(f).astype(np.float32); ciel=(a[...,2]>a[...,0]+12)&(np.mgrid[:1024,:1024][0]<70); ciel=ndi.binary_dilation(ciel,iterations=2); i_=ndi.distance_transform_edt(ciel,return_distances=False,return_indices=True); sv(np.dstack([a[i_[0],i_[1]],np.where(ciel,0,255)]),'poste.png'); sv(normal(f,1.6),'poste_n.png')
t=im.crop((1040,150,1108,582)).resize((256,1024),Image.LANCZOS); a=np.asarray(t).astype(np.float32); ciel=ndi.binary_dilation(a[...,2]>a[...,0]+14,iterations=3)&(np.mgrid[:1024,:256][1]>150); i_=ndi.distance_transform_edt(ciel,return_distances=False,return_indices=True); a=a[i_[0],i_[1]]; lum=a.mean(2)
sh=ndi.gaussian_filter(lum,40); a=a*np.clip(205/np.maximum(sh,60),.8,1.9)[...,None]; sv(a,'poste_tour.png')
# drapeau
W,H=384,256; S=4; g=Image.new('RGB',(W*S,H*S),(255,255,255)); d=ImageDraw.Draw(g); d.rectangle((0,0,W*S//2,H*S),fill=(0,98,51))
c=(W*S/2,H*S/2); R=H*S/4; r=R*.8; m=Image.new('L',g.size,0); md=ImageDraw.Draw(m); md.ellipse((c[0]-R,c[1]-R,c[0]+R,c[1]+R),fill=255); ox=c[0]+R*.25+R*.1; md.ellipse((ox-r,c[1]-r,ox+r,c[1]+r),fill=0)
g.paste((210,16,52),(0,0),m); sr=R*.5; sc=(ox+R*.02,c[1]); P=[]
for k in range(10):
    q=np.pi+k*np.pi/5; rr=sr if k%2==0 else sr*.382; P.append((sc[0]+rr*np.cos(q),sc[1]+rr*np.sin(q)))
d=ImageDraw.Draw(g); d.polygon(P,fill=(210,16,52)); g.resize((W,H),Image.LANCZOS).save(OUT+'flag.png')
# peinture routiere usee
q=np.asarray(Image.open(OUT+'noise.png').convert('L')).astype(np.float32)/255; fine=ndi.gaussian_filter(rng.random((512,512)),1.2,mode='wrap'); fine=(fine-fine.mean())/fine.std()
sv(np.repeat(np.clip(235+fine*9-np.clip(.42-q,0,1)*260-np.clip(fine-1.9,0,1)*110,95,255)[...,None],3,2),'mark.png')
# plaques sur la voiture (blanche avant, jaune arriere) et cache sous la plaque de la moto
ft=lambda s: ImageFont.truetype(OUT+'Tajawal-Bold.ttf',s)
c=Image.open(OUT+'car.png').convert('RGB'); d=ImageDraw.Draw(c)
def pl(x0,x1,y0,y1,ox,oy,sx,sy,bg,tx):
    b=[ox+(x0)*sx,oy+(y0)*sy,ox+(x1)*sx,oy+(y1)*sy]; d.rounded_rectangle(b,3,fill=bg,outline=(30,30,30)); d.text(((b[0]+b[2])/2,(b[1]+b[3])/2+3),tx,font=ft(20),fill=(20,20,20),anchor='mm')
pl(357-150,517-150,837-510,876-510,0,512,512/570,512/495,(240,240,236),'04718 119 16'); pl(1024-830,1182-830,847-510,886-510,512,512,512/540,512/495,(236,178,20),'04718 119 16'); c.save(OUT+'car.png')
b=Image.open(OUT+'bike.png').convert('RGB'); d=ImageDraw.Draw(b); sx,sy=1024/1199,1024/1312; d.rectangle((1024+505*sx,1024+722*sy,1024+692*sx,1024+870*sy),fill=(24,24,25)); b.save(OUT+'bike.png')
