# textures des vehicules : masque de peinture (canal alpha), plaques algeriennes, logos effaces, bus d'Alger
from PIL import Image,ImageDraw,ImageFont,ImageFilter
import numpy as np, os
import scipy.ndimage as nd
S='/home/claude/work/veh/'; O='/home/claude/pc/models/tex/'; os.makedirs(O,exist_ok=True); F='/home/claude/pc/assets/Tajawal-Bold.ttf'; D='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def sv(a,n): Image.fromarray(a).save(O+n+'.png',optimize=True); print(n,a.shape,os.path.getsize(O+n+'.png')//1024,'Ko')
def plate(w,h,txt,yellow=False,rot=0):
    im=Image.new('RGB',(w*4,h*4),(236,186,40) if yellow else (238,238,234)); d=ImageDraw.Draw(im); d.rounded_rectangle([6,6,w*4-7,h*4-7],14,outline=(25,25,25),width=6)
    s=int(h*4*.72)
    while True:
        f=ImageFont.truetype(D,s); b=d.textbbox((0,0),txt,font=f)
        if b[2]-b[0]<w*4*.9: break
        s-=2
    d.text((w*2-(b[0]+b[2])/2,h*2-(b[1]+b[3])/2),txt,font=f,fill=(20,20,20)); im=im.resize((w,h),Image.LANCZOS); return im.rotate(rot,expand=True)
def mask(a,m): return np.dstack([a[...,:3],np.clip(m*255,0,255).astype('u1')])
def neutral(a,m):       # remplace la teinte d'origine par une nuance neutre autour de 1 (0.8 = pleine couleur)
    f=a[...,:3].astype(float); l=f@[.3,.59,.11]; med=np.median(l[m>.9]); g=np.clip(l/max(med,1)*204,0,255)[...,None]; return (f*(1-m[...,None])+g*m[...,None]).astype('u1')
# --- Logan ---
im=Image.open(S+'logan/t0.png').convert('RGB'); d=ImageDraw.Draw(im); blue=(0,60,114)
for q in [(520,1340,600,1500)]: pass
a=np.asarray(im).astype(float); r,g,b=a[...,0],a[...,1],a[...,2]
# petites inscriptions du coffre (nom et logo)
im2=im.copy(); d=ImageDraw.Draw(im2); d.rectangle([525,1350,600,1490],fill=blue); d.rectangle([1860,140,1905,185],fill=(150,150,152))
im2.paste(plate(130,24,'02814 118 16',False,90),(1960,1146)); im2.paste(plate(136,28,'02814 118 16',True,90),(1494,1638))
a=np.asarray(im2); f=a.astype(float); m=np.clip((f[...,2]-f[...,0]-45)/40,0,1)*np.clip((f[...,1]-f[...,0]-18)/14,0,1); m0=m; n0=neutral(a,m).astype(float); near=nd.maximum_filter(m,11)>.5; bright=f.mean(2)>90; fix=near&(m<.5)&bright; n0[fix]=204; m=np.where(fix,1.,m); sv(mask(n0.astype('u1'),m),'logan_t0')
rg=np.asarray(Image.open(S+'logan/t1.png')); mt=np.asarray(Image.open(S+'logan/t2.png')).copy(); rg=rg.copy(); nz=nd.maximum_filter(m0,19)>.5; mt[nz]=0; rg[nz]=np.maximum(rg[nz],100); sv(np.dstack([rg,mt,np.zeros_like(rg)])[::2,::2],'logan_t0_m')
Image.open(S+'logan/t3.png').convert('RGB').resize((1024,1024),Image.LANCZOS).save(O+'logan_t0_n.png')
a=np.asarray(Image.open(S+'logan/t4.png').convert('RGB').resize((1024,1024))); sv(mask(a,np.zeros(a.shape[:2])),'logan_t4')
# --- Golf ---
im=Image.open(S+'golf4/t4.png').convert('RGB'); d=ImageDraw.Draw(im); k=512/768
def rc(x0,y0,x1,y1,c): d.rectangle([x0*k,y0*k,x1*k,y1*k],fill=c)
rc(568,224,614,308,(16,16,16)); rc(626,256,642,274,(188,184,186)); rc(258,247,294,284,(40,40,42)); rc(610,505,680,570,(120,120,122)); rc(100,384,240,422,(150,150,150)); rc(2,440,110,478,(150,150,150))
im=im.resize((1024,2048),Image.LANCZOS); a=np.asarray(im); f=a.astype(float); mx=f.max(2); mn=f.min(2); m=np.clip((mx-95)/45,0,1)*np.clip((28-(mx-mn))/14,0,1); m[1410:]=0; sv(mask(neutral(a,m),m),'golf4_t4')
for n in (0,1,2,3,5,8):
    im=Image.open(S+f'golf4/t{n}.png').convert('RGB'); d=ImageDraw.Draw(im)
    if n==8: d.ellipse([208,2,324,118],fill=(120,122,124)); d.ellipse([222,16,310,104],fill=(70,71,73))
    a=np.asarray(im); sv(mask(a,np.zeros(a.shape[:2])),f'golf4_t{n}')
a=np.asarray(plate(1024,128,'05317 105 16')); sv(mask(a,np.zeros(a.shape[:2])),'golf4_t6')
# --- bus : livree conservee, textes d'Alger ---
im=Image.open(S+'vanhool/t0.png').convert('RGB'); d=ImageDraw.Draw(im); c=im.getpixel((470,500)); d.rectangle([485,490,530,535],fill=c); a=np.asarray(im.resize((1024,1024),Image.LANCZOS)); sv(mask(a,np.zeros(a.shape[:2])),'vanhool_t0')
im=Image.open(S+'vanhool/t1.png').convert('RGB'); d=ImageDraw.Draw(im); d.rectangle([90,60,1190,220],fill=(255,255,255))
f=ImageFont.truetype(F,92); t='النقل الحضري لمدينة الجزائر'; b=d.textbbox((0,0),t,font=f,direction='rtl'); d.text((640-(b[0]+b[2])/2,140-(b[1]+b[3])/2),t,font=f,fill=(0,0,0),direction='rtl'); a=np.asarray(im.resize((1024,1024),Image.LANCZOS)); sv(mask(a,np.zeros(a.shape[:2])),'vanhool_t1')
im=Image.open(S+'vanhool/t2.png').convert('RGB'); d=ImageDraw.Draw(im); d.rectangle([470,480,1240,740],fill=(0,0,0)); f=ImageFont.truetype(F,96)
for i,t in enumerate(['ساحة الشهداء','مقام الشهيد']): b=d.textbbox((0,0),t,font=f,direction='rtl'); d.text((860-(b[0]+b[2])/2,555+i*110-(b[1]+b[3])/2),t,font=f,fill=(255,140,40),direction='rtl')
a=np.array(im); a[::4]=a[::4]//3; sv(mask(np.asarray(Image.fromarray(a).resize((512,512),Image.LANCZOS)),np.zeros((512,512))),'vanhool_t2')
for k,ns,sz in [('ambu',(0,1),1024),('skoda',(5,6,10),1024),('toyota',(0,),256),('police',(3,7,8,11),1024),('police',(0,4,9),1024),('symbol',(0,),256)]:
    for n in ns:
        im=Image.open(S+f'{k}/t{n}.png').convert('RGBA'); bg=Image.new('RGBA',im.size,(245,245,245,255)); bg.alpha_composite(im); im=bg.convert('RGB'); s=(sz,sz) if k!='police' or n in(0,4,9) else (1024,1024); a=np.asarray(im.resize(s,Image.LANCZOS)); sv(mask(a,np.zeros(a.shape[:2])),f'{k}_t{n}')

for i,(a1) in enumerate(['04417 121 16']): sv(mask(np.vstack([np.asarray(plate(1024,216,a1)),np.asarray(plate(1024,216,a1,True))]),np.zeros((432,1024))),'plate')
