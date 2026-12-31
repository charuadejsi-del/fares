# photo ancienne servant d'indice (mission 17) : capture du jeu, enseigne d'epoque, sepia, grain, taches
import sys,numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
im=Image.open(sys.argv[1]).convert('RGB'); d=ImageDraw.Draw(im); q=lambda x,y:(500+x/4,370+y/4)
d.polygon([q(120,115),q(755,172),q(755,272),q(182,240)],fill=(105,22,14))
t=Image.new('RGBA',(170,40),(0,0,0,0)); ImageDraw.Draw(t).text((2,6),'ATELIER MOTOS',font=ImageFont.truetype('assets/Tajawal-Bold.ttf',19),fill=(230,220,200,255)); t=t.rotate(-4.6,expand=True,resample=Image.BICUBIC); im.paste(t,(541,398),t)
im=im.crop((160,250,1120,847)).resize((936,582),Image.LANCZOS); g=np.asarray(im.convert('L')).astype(np.float32)/255; g=np.clip((g-.06)*1.08,0,1)**.92; rg=np.random.default_rng(3); h,w=g.shape
g=g+rg.normal(0,.035,g.shape); y,x=np.mgrid[0:h,0:w]; v=1-.42*(((x/w-.5)*2)**2+((y/h-.5)*2)**2)**1.2*.6; g=np.clip(g*v+.05,0,1)
tache=np.asarray(Image.fromarray((rg.random((9,14))*255).astype(np.uint8)).resize((w,h),Image.BICUBIC)).astype(np.float32)/255; g=np.clip(g+np.clip(tache-.72,0,1)*.5,0,1)
c=np.stack([np.interp(g,[0,.5,1],[.16,.62,.97]),np.interp(g,[0,.5,1],[.10,.49,.90]),np.interp(g,[0,.5,1],[.06,.33,.74])],-1)
Image.fromarray((c*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.7)).save('assets/vieil_atelier.jpg',quality=88)
