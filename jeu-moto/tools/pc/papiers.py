# papiers de la moto et billets du jeu : documents imaginaires, dessines (aucun modele officiel)
import os
from PIL import Image, ImageDraw, ImageFont
R=os.path.dirname(os.path.abspath(__file__))+'/../../'; F=lambda s: ImageFont.truetype(R+'assets/Tajawal-Bold.ttf',s)
try:
    import arabic_reshaper; from bidi.algorithm import get_display; ar=lambda t: get_display(arabic_reshaper.reshape(t))
except ImportError: ar=lambda t: t
W,H=256,768
im=Image.new('RGB',(W,H),(222,212,178)); d=ImageDraw.Draw(im)
for y in range(0,H,6): d.line([(0,y),(W,y)],fill=(214,204,168))
d.rectangle([8,8,W-9,374],outline=(110,96,60),width=3); d.rectangle([16,16,W-17,62],fill=(62,84,60)); d.text((W/2,39),'DZAIR MOTO',font=F(26),fill=(240,236,214),anchor='mm')
d.rectangle([20,78,96,176],fill=(150,160,168)); d.ellipse([42,90,74,126],fill=(92,72,58)); d.pieslice([30,122,86,196],180,360,fill=(40,52,74)); d.rectangle([20,176,96,200],fill=(222,212,178))
for i,w in enumerate([120,96,128,80,112]): d.rectangle([108,84+i*20,108+w,92+i*20],fill=(96,88,70))
for i in range(6): d.line([(20,218+i*22),(W-22,218+i*22)],fill=(150,138,104),width=2); d.rectangle([20,206+i*22,20+[60,90,70,110,50,84][i],213+i*22],fill=(84,78,64))
d.ellipse([164,300,232,366],outline=(60,60,140),width=4); d.ellipse([176,312,220,354],outline=(60,60,140),width=2)
d.rectangle([8,392,W-9,H-9],outline=(110,96,60),width=3)
for i in range(14): d.line([(20,420+i*24),(W-22,420+i*24)],fill=(168,156,120),width=2)
im.save(R+'models/tex/papiers.png')
im=Image.new('RGB',(256,1024),(120,150,140)); d=ImageDraw.Draw(im)
for k in (0,512):
    for y in range(0,512,4): c=int(18*(1+__import__('math').sin(y/17))); d.line([(0,k+y),(256,k+y)],fill=(96+c,134+c//2,128+c))
    d.rectangle([10,k+10,245,k+501],outline=(40,70,66),width=4); d.ellipse([58,k+176,198,k+336],outline=(36,62,60),width=5); d.ellipse([82,k+204,174,k+308],fill=(168,182,160))
    t=Image.new('RGBA',(300,70),(0,0,0,0)); ImageDraw.Draw(t).text((150,35),'1000  DZAIR',font=F(44),fill=(24,46,44,255),anchor='mm'); t=t.rotate(90,expand=True); im.paste(t,(16,k+106),t)
im.save(R+'models/tex/billets.png')
