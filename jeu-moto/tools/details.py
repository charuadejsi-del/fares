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
col=255*(col/255)**.74*np.array([1.0,1.05,.88]); sv(np.dstack([col,alp*255]),'leaves.png')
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
# cache sous la plaque de la moto
b=Image.open(OUT+'bike.png').convert('RGB'); d=ImageDraw.Draw(b); sx,sy=1024/1199,1024/1312; d.rectangle((1024+505*sx,1024+722*sy,1024+692*sx,1024+870*sy),fill=(24,24,25)); b.save(OUT+'bike.png')

# mur de soutenement en pierre de taille (raccord parfait dans les deux sens)
def wrapn(sz, sig, seed):
    q = ndi.gaussian_filter(np.random.default_rng(seed).random((sz, sz)), sig, mode='wrap'); return (q - q.mean()) / q.std()
def stone():
    N = 512; rs = np.random.default_rng(21); col = np.zeros((N, N, 3), np.float32); hg = np.zeros((N, N), np.float32); ch = N // 8
    for c in range(8):
        ws = []
        while sum(ws) < N - 150: ws.append(int(rs.integers(84, 150)))
        ws.append(N - sum(ws)); x = int(rs.integers(0, 90))
        for w in ws:
            tint = np.array([203, 188, 158.]) * rs.uniform(.84, 1.06) + rs.normal(0, 2.2, 3); xs = (x + np.arange(w)) % N; y0 = c * ch
            yy, xx = np.mgrid[0:ch, 0:w]; d = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, ch - 1 - yy)).astype(np.float32)
            body = np.clip((d - 2.5) / 5.0, 0, 1); col[y0:y0 + ch, xs] = tint * (.52 + .48 * body[..., None]) + np.array([118, 104, 86.]) * (1 - body[..., None]) * .0
            hg[y0:y0 + ch, xs] = body * (1 + rs.uniform(-.15, .15)); x += w
    n = wrapn(N, 14, 1) * .5 + wrapn(N, 4, 2) * .3 + wrapn(N, 1.2, 3) * .25; col *= (1 + .09 * n)[..., None]
    pit = wrapn(N, 1.0, 5) > 2.1; col[pit] *= .72; streak = np.clip(wrapn(N, 30, 8), 0, 3)[..., None]; col = col * (1 - .06 * streak)
    sv(col, 'stone.png'); sv(normal(Image.fromarray((np.clip(hg * .8 + n * .06 + .1, 0, 1) * 255).astype(np.uint8)), 3.2), 'stone_n.png')
def ground():
    N = 512; a = wrapn(N, 26, 11); b = wrapn(N, 7, 12); c = wrapn(N, 1.3, 13); d = wrapn(N, 3, 14)
    straw = np.array([176, 160, 104.]); olive = np.array([98, 112, 58.]); earth = np.array([138, 112, 84.])
    m1 = np.clip(.5 + .55 * a + .3 * b, 0, 1)[..., None]; m2 = np.clip(.25 + .5 * d - .3 * a, 0, 1)[..., None]
    col = (olive * m1 + straw * (1 - m1)) * (1 - m2 * .55) + earth * m2 * .55; col *= (1 + .16 * c + .07 * b)[..., None]
    sv(col, 'ground.png'); sv(normal(Image.fromarray((np.clip(.5 + c * .16 + b * .1, 0, 1) * 255).astype(np.uint8)), 2.0), 'ground_n.png')
stone(); ground()
