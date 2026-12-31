# Ferronneries des balcons (4 motifs, alpha) : 2,4 m de large, 1 rangee = hauteur du garde-corps
import numpy as np, math
from PIL import Image, ImageDraw
S=4; W,H=1024*S,256*S; PX=W/2.4      # pixels par metre en largeur
im=Image.new('L',(W,H*4),0); d=ImageDraw.Draw(im)
def ln(p,w,row): d.line([(x*PX, row*H+(1-y)*H) for x,y in p],fill=255,width=int(w*PX),joint='curve')
def bar(x,w,row,y0=0,y1=1): d.rectangle([x*PX-w*PX/2,row*H+(1-y1)*H,x*PX+w*PX/2,row*H+(1-y0)*H],fill=255)
def hb(y,w,row): h=w*H/.9; d.rectangle([0,row*H+(1-y)*H-h/2,W,row*H+(1-y)*H+h/2],fill=255)
def ring(x,y,r,w,row):
    a=np.linspace(0,2*math.pi,60); ln([(x+r*math.cos(t),y+r/.9*math.sin(t)) for t in a],w,row)
def dot(x,y,r,row): cx,cy=x*PX,row*H+(1-y)*H; d.ellipse([cx-r*PX,cy-r*H/.9,cx+r*PX,cy+r*H/.9],fill=255)
def spiral(x,y,r,a0,turn,sg,w,row,tail=None):
    P=[(x+(r*(1-.78*t))*math.cos(a0+sg*t*turn),y+(r*(1-.78*t))/.9*math.sin(a0+sg*t*turn)) for t in np.linspace(0,1,50)]
    if tail: P=[tail]+P
    ln(P,w,row); dot(*P[-1],w*.9,row)
# 0 art deco : tubes horizontaux, montants et cercles
for y in (.06,.30,.54,.78): hb(y,.022,0)
for i in range(7): bar(i*.4,.022,0)
for i in range(3): x=.4+i*.8; ring(x,.42,.12,.018,0); bar(x,.018,0,.1,.75)
# 1 barreaux droits
hb(.05,.03,1); hb(.90,.018,1)
for i in range(21): bar(i*.12,.016,1)
# 2 volutes haussmanniennes
hb(.05,.03,2); hb(.20,.014,2); hb(.86,.014,2)
for i in range(7): bar(i*.4,.022,2); dot(i*.4,.53,.028,2)
for i in range(6):
    x=.2+i*.4
    for s in (-1,1):
        spiral(x+s*.085,.68,.075,math.pi/2*(1-s)+0*s,4.2,s,.014,2); spiral(x+s*.085,.38,.075,math.pi/2*(1-s),4.2,-s,.014,2)
        ln([(x+s*.16,.68),(x+s*.13,.53),(x+s*.16,.38)],.014,2)
    ring(x,.53,.045,.014,2); dot(x,.53,.02,2); bar(x,.014,2,.60,.86); bar(x,.014,2,.20,.46)
    for k in range(4): ring(x-.15+k*.1,.125,.032,.010,2)
    for k in range(4): dot(x-.15+k*.1,.93,.014,2)
# 3 lances et coeurs
hb(.05,.03,3); hb(.80,.014,3)
for i in range(13): bar(i*.2,.016,3)
for i in range(12):
    x=.1+i*.2; bar(x,.012,3,.05,.30); bar(x,.012,3,.62,.80); dot(x,.33,.018,3)
    for s in (-1,1): spiral(x+s*.040,.56,.036,math.pi/2*(1-s),3.9,s,.011,3); ln([(x+s*.076,.56),(x+s*.045,.44),(x,.36)],.011,3)
    ring(x,.895,.042,.011,3)
a=im.resize((1024,1024),Image.LANCZOS); Image.merge('RGBA',[Image.new('L',a.size,255)]*3+[a]).save('/home/claude/pc/assets/ferron.png')
v=Image.new('RGB',a.size,(205,195,175)); v.paste((25,28,30),mask=a); v.save('/home/claude/work/ferron_v.png')
