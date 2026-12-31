# place du conducteur : bassin (x, y, z) releve sur les coupes, taille limitee par le pavillon ; ajoute a INFO (src/veh.gd)
import re,sys; sys.argv=['x','/tmp/x.png']; exec(open('/tmp/seat.py').read().split('K=sys.argv')[0])
H=dict(pic=(.13,.60),sport=(0,.70),rs5=(-.03,.54),golf2=(.02,.55),golfr=(.12,.54),jet84=(-.07,.63),jetgli=(.02,.54),passat=(-.02,.58),tig=(.02,.68),may=(-.22,.73),expert=(-.38,.85),j5=(-.72,1.05),dyna=(-1.87,1.2),renc=(-3.62,1.70),pcv1=(-.06,1.0),pcv5=(.05,1.0),tipo=(-.07,.76),p3008=(.08,.76),p106=(.05,.52),logan=(-.02,.62),golf4=(.02,.50),skoda=(.03,.54),rv=(.03,.54),sav=(.05,.55),vanhool=(-4.6,1.5),ambu=(-.90,1.24),police=(-.33,.95),patrol=(-.03,.88),symbol=(-.06,.67),toyota=(-2.25,1.18))
X=dict(renc=-.62,vanhool=-.62,toyota=-.55,dyna=-.48,expert=-.42,j5=-.45,ambu=-.45,pic=-.34,p106=-.32,golf2=-.34)
H.update(p208=(.10,.62),clio5=(.08,.62),superb=(-.05,.68),fabia=(.14,.60),cliors=(.18,.64),symb2=(0,.60),m800=(.05,.63),gclass=(.02,1.07),coaster=(-2.25,1.2),scania=(-5.5,1.5),tract=(-2.1,1.77)); X.update(m800=.33,coaster=-.55,scania=-.62,tract=-.62)
H['jet84']=(-.07,.58); H['tipo']=(-.07,.65); H['may']=(-.22,.70); H['gend']=H['patrol']
RO=dict(p208=1.36,clio5=1.34,superb=1.42,fabia=1.33,cliors=1.38,symb2=1.35,m800=1.33,pic=1.40,sport=1.57,rs5=1.33,golf2=1.35,golfr=1.38,jet84=1.33,jetgli=1.37,passat=1.42,tig=1.50,may=1.45,tipo=1.42,p3008=1.55,p106=1.27,logan=1.45,golf4=1.30,skoda=1.40,rv=1.40,sav=1.40,police=1.78,symbol=1.42)      # dessous du pavillon, releve sur les coupes
p='/home/claude/pc/src/veh.gd'; s=open(p).read(); s=re.sub(r', seat = Vector3\([^)]*\), sc = [0-9.]+','',s)
for k,(z,y) in H.items():
    x=X.get(k,-.36); y-=.03; sc=min(1.,max(.82,(RO.get(k,9)-.02-y)/.90)); s=re.sub(r'(\t|, )(%s = \{L = [^}]*)\}'%k,r'\1\2, seat = Vector3(%.2f, %.2f, %.2f), sc = %.2f}'%(x,y,z,sc),s,count=1)
open(p,'w').write(s); print(s.count('seat'))
