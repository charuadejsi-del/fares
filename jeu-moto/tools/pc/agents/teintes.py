# vetements d'autres couleurs pour les habitants : la peau (mains, avant-bras) est protegee. Sortie : models/peds/t_<qui>.png (meme decoupage que l'atlas d'origine)
import numpy as np
from PIL import Image
from scipy import ndimage as nd
D='models/peds/'
# qui : modele, teinte cible (0-1), saturation, luminosite, part de la teinte cible
T={'hichem':('m07',.58,.55,.62),'kader':('m13',.62,.30,.42),'nmer':('m08',.62,.18,.34),'zaki':('m10',.03,.55,.46),'nabil':('m08',.36,.45,1.0),'reda':('m10',.60,.95,1.0),'anis':('m20',.60,.50,1.55),'walid':('m07',.62,.32,.95),'farid':('b07',.57,.22,.97),'mehdi':('m05',.60,.38,.95),'adel':('m13',.98,.42,.95),'client':('m02',.55,.34,.92),'cliente':('f09',.93,.36,1.12),'vieux':('m15',.10,.16,.82),'hadja':('f10',.63,.42,1.7),'jeune':('m20',.36,.42,1.35)}
import sys
for q,(m,h,s,v) in T.items():
    if len(sys.argv)>1 and q not in sys.argv[1:]: continue
    im=Image.open(D+m+'_color.png').convert('RGB'); im=im.resize((1024,1024),Image.LANCZOS) if im.width>1024 else im
    a=np.asarray(im.convert('HSV')).astype(np.float32)/255; H,S,V=a[...,0],a[...,1],a[...,2]
    peau=((H<.095)|(H>.985))&(S>.24)&(S<.72)&(V>.40)
    peau=nd.binary_opening(peau,iterations=2); lab,n=nd.label(peau); 
    if n: t=nd.sum(peau,lab,range(1,n+1)); peau=np.isin(lab,1+np.nonzero(t>700)[0])
    yy,xx=np.mgrid[0:peau.shape[0],0:peau.shape[1]]/float(peau.shape[0]); coin=(xx<.18)|((xx>.32)&(xx<.5)); peau&=coin&((yy<.36) if m in('f09','f10') else (yy>(.68 if m in('m08','m20') else .835)))      # les mains sont dans les coins de l'atlas
    k=1-np.clip(nd.gaussian_filter(nd.binary_dilation(peau,iterations=3).astype(np.float32),2),0,1)
    o=a.copy(); o[...,0]=h; o[...,1]=np.clip(s*(0.55+0.9*S),0,1); o[...,2]=np.clip(V*v,0,1)
    A=np.asarray(im).astype(np.float32); B=np.asarray(Image.fromarray((o*255).astype(np.uint8),'HSV').convert('RGB')).astype(np.float32)
    # motif d'origine garde pour moitie sur le chandail a losanges
    f=k[...,None]*(.75 if m=='m13' else .9); Image.fromarray((A*(1-f)+B*f).astype(np.uint8)).save(D+'t_'+q+'.png',optimize=True); print(q,round(float(peau.mean()),3))
