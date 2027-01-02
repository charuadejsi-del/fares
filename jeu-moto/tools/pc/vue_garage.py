# Vue par la baie du garage : Alger au crepuscule, dessinee par couches (ciel, mer, collines, immeubles, toits proches).
import numpy as np,sys,os
from PIL import Image,ImageDraw,ImageFilter
r=np.random.default_rng(16); W,H=2400,810; hz=int(H*.585)      # horizon
def mix(a,b,t): t=np.asarray(t)[...,None]; return np.asarray(a)*(1-t)+np.asarray(b)*t
yy,xx=np.mgrid[0:H,0:W]; v=yy/hz; u=xx/W
ciel=mix((18,30,66),(70,84,132),np.clip(v*1.15,0,1)**1.3); ciel=ciel+(np.array((255,150,86))-ciel)*(np.clip((v-.45)/.55,0,1)**2.1*(.35+.65*np.exp(-((u-.70)/.30)**2)))[...,None]*.92
def bruit(w,h,e):
    b=np.zeros((h,w)); a=1.
    for k in range(6): n=r.random((max(2,int(h/e*2**k))+2,max(2,int(w/e/2.6*2**k))+2)); b+=a*np.asarray(Image.fromarray((n*255).astype('u1')).resize((w,h),Image.BICUBIC)).astype(float)/255; a*=.55
    return (b-b.min())/(b.max()-b.min())
nu=np.clip((bruit(W,H,420)-.52)*3.,0,1)*np.clip(1.25-np.abs(v-.62)*2.2,0,1); ciel=ciel+(np.array((214,112,96))*(.35+.65*np.exp(-((u-.70)/.35)**2))[...,None]+np.array((52,58,88))*.5-ciel)*(nu*.55)[...,None]
im=ciel.copy()
# mer : reflet du ciel, rides, trainees de lumiere du port
m=yy>=hz; k=(yy-hz)/(H-hz); mer=mix((120,92,104),(22,32,58),np.clip(k*2.6,0,1)**.7); mer+=((bruit(W,H,46)-.5)*26*np.clip(1-k,0,1))[...,None]*np.array((1,.8,.75)); im[m]=mer[m]
im=Image.fromarray(np.clip(im,0,255).astype('u1')); d=ImageDraw.Draw(im,'RGBA')
def colline(x,base,am,g): t=x/W; return base-am*(.55*np.sin(t*3.1+g)+.28*np.sin(t*7.3+g*2.1)+.12*np.sin(t*17+g*3.3)+.5)
def chaud(): q=r.random(); return (255,196,112) if q<.62 else (255,226,176) if q<.86 else (190,220,255)
# cap lointain et ses lumieres
for base,am,g,c,n in [(hz-4,26,.6,(58,58,92),420),(hz+6,46,2.0,(42,44,74),900)]:
    P=[(0,H)]+[(x,colline(x,base,am,g)*1. if x<W*.60 else colline(x,base,am,g)+(x-W*.60)*.10) for x in range(0,W+8,8)]; P=[(x,min(y,hz+3)) for x,y in P[1:]]; d.polygon([(0,hz+3)]+P+[(W,hz+3)],fill=c)
    for i in range(n):
        x=r.integers(0,int(W*.75)); y0=min(colline(x,base,am,g)+(max(0,x-W*.60))*.10,hz); y=y0+(hz+2-y0)*r.random()**.8; 
        if y<hz+2: a=int(90+150*r.random()); d.ellipse([x-1,y-1,x+1,y+1],fill=(*chaud(),a))
# le port : grues, cargos eclaires
for x,l in ((1420,190),(1760,120)): d.polygon([(x,hz+10),(x+l,hz+10),(x+l-10,hz+22),(x+12,hz+22)],fill=(30,26,40)); [d.rectangle([x+14+i*13,hz+2,x+24+i*13,hz+10],fill=(*[(112,44,38),(40,70,110),(120,98,46)][i%3],255)) for i in range(int(l*.06))]; d.rectangle([x+l-32,hz-10,x+l-14,hz+10],fill=(150,142,140)); [d.ellipse([x+l-29+i*6,hz-5,x+l-27+i*6,hz-3],fill=(255,220,150)) for i in range(3)]
for i in range(150):
    x=int(r.integers(0,W)); y=hz+4; l=int(14+70*r.random()); c=chaud()
    for j in range(l): 
        if r.random()<.55: d.line([(x-2+r.integers(0,3),y+j*2),(x+3,y+j*2)],fill=(*c,int(70*(1-j/l))))
im=im.filter(ImageFilter.GaussianBlur(1.1)); d=ImageDraw.Draw(im,'RGBA')
# immeubles blancs etages sur la pente, du fond vers l'avant
def immeuble(x,y,w,h,t,det):
    c=np.array((96,92,112))*(1-t)+np.array((60,58,76))*t; s=c*(.62+.3*r.random()); cote=int(w*(.24+.2*r.random())); d.rectangle([x,y-h,x+w,y+400],fill=tuple(int(q) for q in s)); d.rectangle([x+w-cote,y-h,x+w,y+400],fill=tuple(int(q*.62) for q in s)); d.rectangle([x-1,y-h-2,x+w+1,y-h+1],fill=tuple(int(q*1.25) for q in s))
    pas=max(7,int(8+9*det)); pw=max(2,int(pas*.40)); ph=max(3,int(pas*.58))
    for j in range(int(h/pas*1.1)):
        for i in range(int((w-cote-4)/pas)):
            X=x+4+i*pas; Y=y-h+6+j*pas*1.18; on=r.random()<.30; q=chaud() if on else tuple(int(z*.50) for z in s); d.rectangle([X,Y,X+pw,Y+ph],fill=(*q,255 if not on else int(150+105*r.random())))
            if det>.5 and r.random()<.35: d.rectangle([X-1,Y+ph+1,X+pw+2,Y+ph+3],fill=tuple(int(z*.8) for z in s))
    if r.random()<.55: X=x+int(w*r.random()*.7); d.rectangle([X,y-h-int(6+6*det),X+int(6+5*det),y-h],fill=tuple(int(q*.8) for q in s))
    if r.random()<.5: X=x+int(w*(.2+.6*r.random())); R=2+3*det; d.ellipse([X-R,y-h-2*R-3,X+R,y-h-3],fill=(150,148,160)); d.line([(X,y-h-2),(X,y-h-3-R)],fill=(70,70,86),width=1)
    if r.random()<.25: X=x+int(w*r.random()); d.line([(X,y-h),(X,y-h-int(12+14*det))],fill=(40,40,56),width=1)
for ra in range(9):
    t=ra/8; n=int(64-34*t); im=im.filter(ImageFilter.GaussianBlur(.35)); d=ImageDraw.Draw(im,'RGBA')
    for i in range(n):
        x=int((i+r.random()*.7)*W/n-20); cote=abs(x/W-.56)/.56; y=hz+16+ra*26-(cote**1.7)*(150-ra*9)*(1.15 if x<W*.56 else .8)
        if cote<.20-.035*ra*1.1 and ra<5: continue
        immeuble(x,int(y),int((20+22*r.random())*(1+t*1.5)),int((26+46*r.random())*(1+t*1.0)),t,t)
# lampadaires et palmiers proches
for i in range(70): x=int(r.integers(0,W)); y=int(hz+70+(H-hz-90)*r.random()); R=int(2+2*r.random()); d.ellipse([x-R*4,y-R*4,x+R*4,y+R*4],fill=(255,178,90,26)); d.ellipse([x-R,y-R,x+R,y+R],fill=(255,226,170,235))
g=np.asarray(im.filter(ImageFilter.GaussianBlur(9))).astype(float); a=np.asarray(im).astype(float); a=np.clip(255-(255-a)*(255-g*.38)/255,0,255); im=Image.fromarray(a.astype('u1')).filter(ImageFilter.GaussianBlur(.9))
o=sys.argv[1] if len(sys.argv)>1 else os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','assets','garage_vue.jpg'); im.save(o,quality=90)
