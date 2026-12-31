# INFO de src/veh.gd : longueur, essieux, rayon et demi-largeur (sans retroviseurs) mesures sur les modeles prepares
import json,struct,numpy as np,re,sys
sys.path.insert(0,'/home/claude/work')
from veh import C
M='/home/claude/pc/models/'; NEW='pic sport rs5 golf2 golfr jet84 jetgli passat tig may expert j5 dyna renc pcv1 pcv5 tipo p3008 p106 p208 clio5 superb fabia cliors symb2 m800 gclass coaster scania tract trailer'.split()
def pos(k,l=1):
    b=open(M+f'{k}_{l}.glb','rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); o=20+n+8; P=[]
    for p in j['meshes'][0]['primitives']:
        a=j['accessors'][p['attributes']['POSITION']]; v=j['bufferViews'][a['bufferView']]; P.append(np.frombuffer(b,'<f4',a['count']*3,o+v['byteOffset']+a.get('byteOffset',0)).reshape(-1,3))
    return np.concatenate(P)
o=[]
for k in NEW:
    P=pos(k); ax=json.load(open(M+k+'.json'))['ax']; z=sorted(a[1] for a in ax); r=float(np.median([a[0] for a in ax])); q=P[(P[:,1]<.75)&(P[:,1]>.2)]; hw=float(np.percentile(np.abs(q[:,0]),99.5)); L=np.ptp(P[:,2]); hw={'trailer':1.28,'tract':1.25,'scania':1.25,'coaster':1.12}.get(k,hw); yt=P[:,1].max()
    o.append(f"	{k} = {{L = {C[k]['L']}, zf = {z[0]:.2f}, zr = {z[-1]:.2f}, r = {r:.2f}, hw = {hw:.2f}}}"); print(k,'long',round(L,2),'z',P[:,2].min().round(2),P[:,2].max().round(2),'haut',yt.round(2),'hw',round(hw,2),'essieux',np.round(z,2)[[0,-1]],'r',round(r,2))
p='/home/claude/pc/src/veh.gd'; s=open(p).read()
if '	pic = {' in s: s=re.sub(r"\n	pic = \{.*?\}\}\n",'\n@@\n',s,flags=re.S).replace('@@',',\n'.join(o)+'}')
else: s=s.replace("hw = 1.05}}","hw = 1.05},\n"+',\n'.join(o)+'}')
open(p,'w').write(s)
