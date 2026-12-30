import numpy as np,cv2
from PIL import Image
U='/home/claude/work/up/'; A=cv2.imread(U+'fa.png'); B=cv2.imread(U+'fb.png'); C,F,G=128,384,384
W=.70; GL=.92      # mur, vitre ; 0 = plan des balcons, 1 = 0,75 m en retrait
def R(l,d): return [(*r,d) for r in l]
def arch(x0,x1,y0,y1,d): return ('a',x0,x1,y0,y1,d)
ST=[]
# 0 art deco
t=[165,515,900,1287]; r=[(292,362,440),(680,750,830),(1072,1145,1222),(1460,1530,1605)]; l=[(500,100,640,1590,.60)]; g=[]
for y,(a,b,c) in zip(t,r):
    l+=[(200,y,382,b,.66),(757,y,922,b,.66),(243,y+8,333,b,GL),(803,y+8,880,b,GL)]; g+=[(243,y+20,333,a),(803,y+20,880,a)]
    l+=[(45,a,492,b,.05),(648,a,1003,b,.05),(45,b,496,c,.0),(645,b,1008,c,.0)]
ST.append(dict(im=A[:,:1024],b=[110,465,855,1242,1620],top=8,x=(45,1010),w=W,gw=.62,l=[(45,8,1010,50,.12),(45,50,1010,110,.5)]+l+[(45,1620,1010,1662,.45),(190,1780,690,2035,.95),('s',160,1665,715,1778,.55,.02),(815,1715,950,2035,.88),(25,1725,78,2035,.85)],g=g+[(205,1810,680,1955)]))
# 1 immeuble populaire
t=[155,530,905,1285]; r=[(300,398,430),(682,783,812),(1068,1168,1205),(1464,1565,1597)]; l=[(0,0,1024,38,.10)]; g=[]
for y,(a,b,c) in zip(t,r):
    for x0,x1 in ((162,320),(432,575),(718,878)): l.append((x0,y,x1,b,.88)); g.append((x0+6,y+45,x1-6,a))
    l+=[(45,a,992,b,.05),(38,b,998,c,.0)]
ST.append(dict(im=A[:,1024:2048],b=[45,430,812,1205,1597],top=0,x=(6,1018),w=W,gw=.62,l=l+[(296,1652,958,1742,.36),(312,1745,570,2040,.82),(640,1745,942,2040,.82),(90,1690,232,2036,.88)],g=g))
# 2 mauresque
l=[(0,0,1024,42,.12),(0,42,1024,100,.45)]; g=[]
for y0,y1,c0,c1,ra,rb,rc in ((225,388,170,455,358,457,496),(595,757,550,825,727,826,866),(968,1130,915,1200,1104,1200,1242),(1330,1498,1285,1575,1478,1575,1612)):
    l+=[(390,y0-120,655,rb,.62),(80,y1,288,y1+82,.52),(762,y1,972,y1+82,.52)]
    for x0,x1 in ((102,172),(194,262),(782,850),(874,944)): l.append(('a',x0,x1,y0,y1,.90)); g.append((x0+4,y0+30,x1-4,y1))
    l+=[('a',447,598,c0,c1,.92),(390,ra,656,rb,.05),(378,rb,668,rc,.0)]; g.append((455,c0+60,592,ra))
ST.append(dict(im=A[:,2048:],b=[105,497,868,1243,1612],top=0,x=(6,1018),w=W,gw=.62,l=l+[('a',62,312,1665,2035,.92),('a',420,622,1672,2030,.86),('a',737,985,1665,2035,.92),(395,1612,650,1660,.45)],g=g+[(66,1810,308,1960),(741,1810,981,1960)]))
# 3 haussmannien a arcades
t=[137,497,850,1228]; r=[(288,387,412),(645,743,768),(1018,1118,1148),(1392,1492,1520)]; l=[(0,0,1024,14,.10),(0,14,1024,50,.40)]; g=[]
for y,(a,b,c) in zip(t,r):
    for s0,s1,w0,w1 in ((108,296,155,248),(402,622,460,570),(732,925,780,880)): l+=[(s0,y,s1,b,.60),(w0,y+12,w1,b,GL)]; g.append((w0,y+20,w1,a))
    l+=[(22,a,982,b,.05),(8,b,992,c,.0)]
ST.append(dict(im=B[:,:1024],b=[50,412,768,1148,1520],top=0,x=(4,1018),w=W,gw=.40,l=l+[('a',78,310,1622,2035,.98),('a',388,640,1622,2035,.98),('a',706,945,1622,2035,.98)],g=g+[(80,1805,308,1960),(390,1805,638,1960),(708,1805,943,1960)]))
# 4 haussmannien, boutique
t=[148,503,858,1232]; r=[(290,385,412),(650,745,780),(1022,1118,1152),(1393,1490,1522)]; l=[(0,2,1024,34,.10),(0,34,1024,75,.42)]; g=[]
for y,(a,b,c) in zip(t,r):
    for s0,s1,w0,w1 in ((134,284,173,243),(440,600,478,558),(727,903,785,862)): l+=[(s0,y,s1,b,.60),(w0,y+10,w1,b,GL)]; g.append((w0,y+20,w1,a))
    l+=[(42,a,996,b,.05),(34,b,1003,c,.0)]
ST.append(dict(im=B[:,1024:2048],b=[75,412,780,1152,1522],top=2,x=(4,1018),w=W,gw=.62,l=l+[(157,1578,256,1665,.85),(463,1578,572,1665,.85),(783,1578,885,1665,.85),(0,1668,1024,1692,.40),(75,1790,338,1970,.95),(440,1765,600,1970,.95),(715,1790,965,1970,.95),('s',40,1695,355,1788,.50,.02),('s',698,1695,1000,1788,.50,.02)],g=g+[(78,1800,335,1965),(445,1820,598,1965),(718,1800,962,1965)]))
# 5 oeil-de-boeuf
l=[(0,0,1024,16,.10),(0,16,1024,48,.45)]; g=[]
for y,a,b,c,bal in ((238,325,418,440,((90,315),(360,692),(738,963))),(517,672,765,795,((70,323),(375,677),(730,982))),(877,1036,1130,1165,((45,1000),)),(1240,1403,1498,1528,((63,993),))):
    for s0,s1,w0,w1 in ((120,295,167,250),(435,620,485,573),(757,937,803,888)): l+=[(s0,y,s1,b,.60),(w0,y+12,w1,b,GL)]; g.append((w0,y+20,w1,a))
    for x0,x1 in bal: l+=[(x0,a,x1,b,.05),(x0-8,b,x1+8,c,.0)]
for x in (207,526,843): l.append(('c',x,178,54,.90)); g.append((x-40,140,x+40,216))
ST.append(dict(im=B[:,2048:],b=[48,440,795,1165,1528],top=5,x=(4,1018),w=W,gw=.52,l=l+[(78,1675,325,2040,.84),(413,1675,642,2040,.84),(730,1675,966,2040,.84)],g=g+[(92,1735,314,1965),(470,1735,588,1965),(740,1735,950,1965)]))
alb=np.zeros((2048,6*1024,3),'u1'); nr=np.zeros((2048,6*1024,3),'u1'); hm=np.zeros((1024,6*512,3),'u1')
for k,s in enumerate(ST):
    im=s['im'].astype('f4'); D=np.full((2048,1024),s['w'],'f4'); D[s['b'][4]:]=s['gw']; Mk=np.zeros((2048,1024),'f4')
    for r in s['l']:
        if r[0]=='a':
            _,x0,x1,y0,y1,d=r; q=np.zeros((2048,1024),'u1'); R0=(x1-x0)//2; cv2.ellipse(q,((x0+x1)//2,y0+R0),(R0,R0),0,180,360,1,-1); cv2.rectangle(q,(x0,y0+R0),(x1,y1),1,-1); D[q>0]=d
        elif r[0]=='c': q=np.zeros((2048,1024),'u1'); cv2.circle(q,(r[1],r[2]),r[3],1,-1); D[q>0]=r[4]
        elif r[0]=='s': _,x0,y0,x1,y1,d0,d1=r; D[y0:y1,x0:x1]=np.linspace(d0,d1,y1-y0)[:,None]
        else: x0,y0,x1,y1,d=r; D[y0:y1,x0:x1]=d
    lum=im.mean(2)/255; 
    for x0,y0,x1,y1 in s['g']: Mk[y0:y1,x0:x1]=np.clip((.62-lum[y0:y1,x0:x1])/.22,0,1)
    # correction : perspective claire uniforme, exposition proche d'un facade a l'autre
    sc=196/np.percentile(lum*255,82); im=np.clip(im*sc,0,255)
    X0,X1=s['x']; b=s['b']; seg=[(s['top'],b[0],C)]+[(b[i],b[i+1],F) for i in range(4)]+[(b[4],2044,G)]
    f=lambda a,n:np.concatenate([cv2.resize(a[y0:y1,X0:X1],(n,h*n//1024),interpolation=cv2.INTER_AREA if n<1024 else cv2.INTER_LANCZOS4) for y0,y1,h in seg],0)
    im2=np.clip(f(im,1024),0,255); D2=np.concatenate([cv2.resize(D[y0:y1,X0:X1],(1024,h),interpolation=cv2.INTER_NEAREST) for y0,y1,h in seg],0); M2=np.clip(f(Mk,1024),0,1)
    D2[:,:12]=np.minimum(D2[:,:12],.34); D2[:,-12:]=np.minimum(D2[:,-12:],.34)
    # raccord horizontal des bords (les facades se repetent)
    for q in range(16): a=.5*(1-q/16); L=im2[:,q].copy(); r_=im2[:,-1-q].copy(); im2[:,q]=L*(1-a)+r_*a; im2[:,-1-q]=r_*(1-a)+L*a
    alb[:,k*1024:(k+1)*1024]=im2.astype('u1')
    lg=cv2.cvtColor(im2.astype('u1'),cv2.COLOR_BGR2GRAY).astype('f4'); det=lg-cv2.GaussianBlur(lg,(0,0),6); hgt=-cv2.GaussianBlur(D2,(0,0),1.3)*26+cv2.GaussianBlur(det,(0,0),.8)*.055
    gx=cv2.Sobel(hgt,cv2.CV_32F,1,0,ksize=3)/4; gy=cv2.Sobel(hgt,cv2.CV_32F,0,1,ksize=3)/4; n=np.dstack([-gx,gy,np.ones_like(gx)]); n[:,:,:2]=np.clip(n[:,:,:2],-1.6,1.6); n/=np.linalg.norm(n,axis=2,keepdims=True); n=n*.5+.5
    nr[:,k*1024:(k+1)*1024]=np.uint8(n[:,:,::-1]*255)
    d=cv2.resize(D2,(512,1024),interpolation=cv2.INTER_NEAREST); m=cv2.resize(M2,(512,1024),interpolation=cv2.INTER_AREA); hm[:,k*512:(k+1)*512]=np.dstack([np.zeros_like(d),m*255,d*255]).astype('u1')
O='/home/claude/pc/carte/'; cv2.imwrite(O+'imm.png',alb); cv2.imwrite(O+'imm_n.png',nr); cv2.imwrite(O+'imm_h.png',hm)
v=np.vstack([cv2.resize(alb,(1500,500)),cv2.resize(cv2.cvtColor(hm[:,:,2],cv2.COLOR_GRAY2BGR),(1500,500)),cv2.resize(nr,(1500,500))]); cv2.imwrite('/home/claude/work/sh/imm.jpg',v)
