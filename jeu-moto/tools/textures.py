"""Dzair Moto : textures, cartes normales, ciels."""
import numpy as np, os
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as ndi
H=os.path.dirname(os.path.abspath(__file__)); SRC=H+'/src_images/'; OUT=H+'/../assets/'
rng=np.random.default_rng(7)
def ld(n,mode='RGB'): return Image.open(SRC+n+('.png' if os.path.exists(SRC+n+'.png') else '.jpg')).convert(mode)
def sv(a,n,q=None): Image.fromarray(np.asarray(a).clip(0,255).astype(np.uint8)).save(OUT+n)
def normal(im,st,wrap='wrap',s=1.0):
    g=np.asarray(im.convert('L')).astype(np.float32)/255; g=ndi.gaussian_filter(g,s,mode=wrap)-ndi.gaussian_filter(g,24,mode=wrap)*.6
    dx=ndi.sobel(g,1,mode=wrap)*st; dy=ndi.sobel(g,0,mode=wrap)*st
    n=np.dstack([-dx,dy,np.ones_like(g)]); n/=np.linalg.norm(n,axis=2,keepdims=True); return (n*.5+.5)*255
def seamless(im,b=90):
    a=np.asarray(im).astype(np.float32)
    for ax in (0,1):
        n=a.shape[ax]; r=np.roll(a,n//2,ax); x=np.abs(np.arange(n)-n/2); w=np.clip(1-x/b,0,1); w=w*w*(3-2*w)
        sh=[1,1,1]; sh[ax]=n; o=np.roll(a,n//4,ax); a=r*(1-w.reshape(sh))+o*w.reshape(sh)
    return Image.fromarray(a.clip(0,255).astype(np.uint8))
for n,st in (('asphalt',2.2),('sidewalk',2.2),('plaster',2.5),('bark',3.5)):
    im=ld(n).resize((1024,1024),Image.LANCZOS)
    im.resize((512,512) if n in('plaster','bark') else (1024,1024),Image.LANCZOS).save(OUT+n+'.png')
    sv(normal(im.resize((512,512),Image.LANCZOS),st),n+'_n.png')
# facades : recadrage sur un nombre entier d'etages ; alpha = masque vitres
def facade(n,box,size,st):
    im=ld(n).crop(box).resize(size,Image.LANCZOS); a=np.asarray(im).astype(np.float32)
    lum=a.mean(2); sat=a.max(2)-a.min(2)
    w=((sat<26)&(lum<150)&(lum>32)).astype(np.float32)
    w=ndi.binary_opening(w>.5,iterations=2); w=ndi.gaussian_filter(w.astype(np.float32),2.0); w=np.clip((w-.35)*2,0,1)
    return im,a,w,normal(im,st,s=1.2)
WIN={'colonial':[( .068+i*.2, .134+i*.2) for i in range(5)]}
im,a,w,n=facade('fac_colonial',(0,268,1254,1083),(1024,1024),2.0)
m=np.zeros((1024,1024),np.float32)
for i in range(5):
    for f in range(3):
        cx=[128,374,627,882,1128][i]/1254*1024; y0=(f*271.7+72)/815*1024; y1=(f*271.7+262)/815*1024
        m[int(y0):int(y1),int(cx-32):int(cx+32)]=1
sv(np.dstack([a,np.clip(ndi.gaussian_filter(m,1.5)*np.clip(1.25-np.clip((90-a.mean(2))/60,0,1)*.4,0,1)*((a[...,2]-a[...,0])<45),0,1)*255]),'fac_colonial.png'); sv(n,'fac_colonial_n.png')
im,a,w,n=facade('fac_modern',(0,305,1254,1162),(1024,1024),2.0)
m=np.zeros((1024,1024),np.float32); sx=1024/1254; sy=1024/857
for f in range(3):
    o=f*285.6
    for x0,x1,y0,y1 in ((205,347,78,240),(927,1065,75,240),(488,600,68,185),(677,790,68,185)): m[int((o+y0)*sy):int((o+y1)*sy),int(x0*sx):int(x1*sx)]=1
gl=((a.max(2)-a.min(2))<40)&(a.mean(2)<165)
sv(np.dstack([a,ndi.gaussian_filter(m*gl,1.2)*255]),'fac_modern.png'); sv(n,'fac_modern_n.png')
im,a,w,n=facade('fac_arcade',(0,0,1254,1250),(1024,1024),2.0)
m=np.zeros((1024,1024),np.float32); s=1024/1254
for cx in (155,392,632,870,1112):
    m[int(210*s):int(520*s),int((cx-50)*s):int((cx+50)*s)]=1
    m[int(985*s):int(1160*s),int((cx-78)*s):int((cx+72)*s)]=1
gl=(a.mean(2)<175)
sv(np.dstack([a,ndi.gaussian_filter(m*gl,1.2)*255]),'fac_arcade.png'); sv(n,'fac_arcade_n.png')
# palme
p=np.asarray(ld('palm_leaf','RGBA')).astype(np.float32); al=p[...,3]
i=ndi.distance_transform_edt(al<200,return_distances=False,return_indices=True); rgb=p[...,:3][i[0],i[1]]
sv(np.asarray(Image.fromarray(np.dstack([rgb,np.clip(ndi.gaussian_filter(al,1.2)*1.7,0,255)]).clip(0,255).astype(np.uint8)).resize((1024,342),Image.LANCZOS)),'palm_leaf.png')
# balustrade fer forge
S=4; W,HH=512*S,256*S; r=Image.new('L',(W,HH),0); d=ImageDraw.Draw(r)
d.rectangle((0,6*S,W,20*S),fill=255); d.rectangle((0,34*S,W,40*S),fill=255); d.rectangle((0,232*S,W,242*S),fill=255)
for k in range(16):
    x=(k*32+16)*S; d.rectangle((x-3*S,34*S,x+3*S,236*S),fill=255)
    if k%4 in(1,): 
        for cy in(90,176): d.ellipse((x-26*S,(cy-34)*S,x+58*S,(cy+34)*S),outline=255,width=5*S)
r=np.asarray(r.resize((512,256),Image.LANCZOS)); sv(np.dstack([np.full((256,512,3),30.),r]),'rail.png')
# ciels : panorama 2:1 (moitie haute = image)
def sky(n,ground,horizon_glow=None):
    a=np.asarray(ld(n).resize((2300,724),Image.LANCZOS)).astype(np.float32); b=252
    t=np.linspace(0,1,b)[None,:,None]; t=t*t*(3-2*t); a[:,:b]=a[:,:b]*t+a[:,-b:]*(1-t); a=a[:,:2048]
    h=512; up=np.asarray(Image.fromarray(a.astype(np.uint8)).resize((2048,h),Image.LANCZOS)).astype(np.float32)
    # adoucir le pole
    y=np.arange(h)[:,None,None]; k=np.clip(1-y/170,0,1); mean=up[:90].mean((0,1)); blur=ndi.gaussian_filter1d(up,60,axis=1,mode='wrap'); up=up*(1-k)+(blur*(1-k)+mean*k)*k
    hz=up[-6:].mean(0,keepdims=True); hz=ndi.gaussian_filter1d(hz,80,axis=1,mode='wrap')
    k=np.linspace(0,1,512)[:,None,None]**.5; dn=hz*(1-k)+np.array(ground)*k
    return np.vstack([up,dn])
d=sky('sky_day',(95,105,110)); hz=np.array([205,224,238.]); y=np.arange(1024)[:,None,None]; k=np.exp(-((y-512)/60.)**2)*.75; sv(d*(1-k)+hz*k,'sky_day.png')
s_=sky('sky_sunset',(70,55,60)); sv(s_,'sky_sunset.png')
g=np.linspace(0,1,512)[:,None,None]; n=np.array([5,8,20.])*(1-g)+np.array([30,38,66.])*g**2; n=np.repeat(n,2048,1)
st=np.zeros((512,2048)); 
for _ in range(1500):
    yy=int(rng.random()**.8*470); st[yy,rng.integers(2048)]=rng.random()**4*230+30
n=n+(st+ndi.gaussian_filter(st,.8)*1.2)[...,None]
yy,xx=np.mgrid[:512,:2048]; r=np.hypot(xx-1500,yy-210); n+= (np.clip(14-r,0,1)*225+np.exp(-r/30)*45)[...,None]
k=np.linspace(0,1,512)[:,None,None]; dn=np.array([30,38,66.])*(1-k)+np.array([12,14,20.])*k; sv(np.vstack([n,np.repeat(dn,2048,1)]),'sky_night.png')
o=ndi.gaussian_filter(rng.random((512,2048)),(18,60),mode='wrap'); o=(o-o.min())/(o.max()-o.min()); o2=ndi.gaussian_filter(rng.random((512,2048)),(5,14),mode='wrap'); o2=(o2-o2.min())/(o2.max()-o2.min())
c=(105+70*o+28*o2)[...,None]*np.array([.93,.97,1.02]); k=np.exp(-((np.arange(512)-512)/90.)**2)[:,None,None]; c=c*(1-k)+np.array([168,174,180.])*k
sv(np.vstack([c,np.repeat(np.linspace(1,.55,512)[:,None,None]*np.array([168,174,180.]),2048,1)]),'sky_rain.png')
# bruit, ombre de contact, halo, vagues
def noise(sz,sc): 
    v=np.zeros((sz,sz)); 
    for s,w in sc: q=ndi.gaussian_filter(rng.random((sz,sz)),s,mode='wrap'); v+=w*(q-q.mean())/q.std()
    v=(v-v.min())/(v.max()-v.min()); return v
sv(np.repeat((noise(512,((34,1),(12,.45),(4,.15)))*255)[...,None],3,2),'noise.png')
wv=Image.fromarray((noise(512,((9,1),(4,.5),(1.8,.22)))*255).astype(np.uint8)); sv(normal(wv,7.0),'water_n.png')
yy,xx=np.mgrid[-1:1:128j,-1:1:128j]; q=np.clip(1-np.maximum(np.abs(xx),np.abs(yy))**3-.0,0,1)*np.clip(1-np.hypot(xx,yy)*.72,0,1)
sv(np.dstack([np.zeros((128,128,3)),np.clip(q*1.5,0,1)*200]),'blob.png')
r=np.clip(1-np.hypot(xx,yy),0,1); sv(np.dstack([np.full((128,128,3),255.),r**2.2*255]),'glow.png')
# couverture et icone
c=ld('cover'); c.resize((1280,853),Image.LANCZOS).save(OUT+'cover.jpg',quality=88)
c.crop((420,190,1120,890)).resize((432,432),Image.LANCZOS).save(OUT+'icon.png')

# les masques vont dans des fichiers a part (Godot modifie les couleurs sous un alpha nul)
for n in('fac_colonial','fac_modern','fac_arcade','car'):
    i=Image.open(OUT+n+'.png')
    if i.mode!='RGBA': continue
    i.getchannel('A').save(OUT+n+'_m.png'); i.convert('RGB').save(OUT+n+'.png')
