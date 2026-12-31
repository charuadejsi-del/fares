# motos : isole les pieces qui peuvent casser (retroviseurs, bulle, optiques, garde-boue, clignotants) dans leurs propres noeuds
# et releve la silhouette par piece, pour savoir laquelle touche l'obstacle. A lancer apres moto.py ; peut etre relance.
import json,struct,sys,os
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','models','')
PIECES=['','retro_g','retro_d','bulle','clig_g','clig_d','opt_g','opt_d','gb','coque_g','coque_d','nez','arriere','pot','feu','jante_av','jante_ar','fourche','guidon','moteur','clig_ag','clig_ad']
BASE={'gb':'fourche'}; BASEK={'cuxi':{'retro_g':'guidon','retro_d':'guidon'},'vmax':{'retro_g':'guidon','retro_d':'guidon','opt_g':'guidon','opt_d':'guidon','clig_g':'guidon','clig_d':'guidon'}}; NB=['corps','fourche','guidon','roue_av','roue_ar']
GEO={'tmax':(.275,-.788,.286,.788),'s1000':(.296,-.734,.317,.700),'cuxi':(.210,-.595,.210,.595),'vmax':(.300,-.850,.336,.850),'r3':(.295,-.751,.313,.629),'r15':(.288,-.707,.306,.588)}      # rayon et z des essieux
def load(f,k=''):
    b=open(f,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; J=json.loads(b[20:20+n]); bn=b[28+n:]
    def acc(i):
        a=J['accessors'][i]; v=J['bufferViews'][a['bufferView']]; dt={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]; k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        return np.frombuffer(bn,dt,a['count']*k,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,k)
    O={k:{} for k in NB}
    for nd in J['nodes']:
        base=nd['name'] if nd['name'] in NB else BASEK.get(k,{}).get(nd['name'],BASE.get(nd['name'],'corps'))
        for p in J['meshes'][nd['mesh']]['primitives']:
            at=p['attributes']; m=J['materials'][p['material']]['name']
            O[base].setdefault(m,[]).append((acc(at['POSITION']),acc(at['NORMAL']),acc(at['TEXCOORD_0']),acc(at['COLOR_0']),acc(p['indices']).reshape(-1,3).astype(np.int64)))
    for b_ in O:
        for m in O[b_]:
            L=O[b_][m]; o=0; q=[[],[],[],[],[]]
            for s in L:
                for k in range(4): q[k].append(s[k])
                q[4].append(s[4]+o); o+=len(s[0])
            O[b_][m]=[np.concatenate(x) for x in q]
    return O
def save(path,parts):
    bin_=bytearray(); acc=[];bv=[];mats=[];meshes=[];nodes=[]
    def add(a,typ,ct,target,mm=False):
        while len(bin_)%4: bin_.append(0)
        b=a.tobytes(); bv.append(dict(buffer=0,byteOffset=len(bin_),byteLength=len(b),target=target)); bin_.extend(b); d=dict(bufferView=len(bv)-1,componentType=ct,count=len(a),type=typ)
        if mm: d['min']=[float(x) for x in a.min(0)]; d['max']=[float(x) for x in a.max(0)]
        if ct==5121: d['normalized']=True
        acc.append(d); return len(acc)-1
    for nm,S in parts.items():
        pr=[]
        for m,(v,n,u,c,i) in S.items():
            used,inv=np.unique(i,return_inverse=True); i=inv.reshape(-1,3)
            at=dict(POSITION=add(v[used].astype('<f4'),'VEC3',5126,34962,True),NORMAL=add(n[used].astype('<f4'),'VEC3',5126,34962),TEXCOORD_0=add(u[used].astype('<f4'),'VEC2',5126,34962),COLOR_0=add(c[used].astype('u1'),'VEC%d'%c.shape[1],5121,34962))
            if m not in mats: mats.append(m)
            pr.append(dict(attributes=at,indices=add(i.astype('<u4').reshape(-1),'SCALAR',5125,34963),material=mats.index(m)))
        if pr: meshes.append(dict(name=nm,primitives=pr)); nodes.append(dict(mesh=len(meshes)-1,name=nm))
    while len(bin_)%4: bin_.append(0)
    j=dict(asset=dict(version='2.0',generator='dzair-moto'),scene=0,scenes=[dict(nodes=list(range(len(nodes))))],nodes=nodes,meshes=meshes,materials=[dict(name=m) for m in mats],accessors=acc,bufferViews=bv,buffers=[dict(byteLength=len(bin_))])
    js=json.dumps(j).encode(); js+=b' '*(-len(js)%4)
    open(path,'wb').write(struct.pack('<III',0x46546C67,2,12+8+len(js)+8+len(bin_))+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(bin_),0x004E4942)+bytes(bin_))
def comps(V,T):      # composante de chaque triangle, sommets confondus soudes
    _,w=np.unique(np.round(V/.0005).astype(int),axis=0,return_inverse=True); W=w.ravel()[T]; n=W.max()+1; e=np.concatenate([W[:,[0,1]],W[:,[1,2]]])
    return connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(n,n)),directed=False)[1][W[:,0]]
def classe(k,base,m,a,b,n):      # piece d'une composante : boite a..b
    c=(a+b)/2; g='_g' if c[0]<0 else '_d'
    if k in('cuxi','vmax','r3','r15'): return classe2(k,base,m,a,b,c,g)
    if base=='fourche': return 'gb' if (m=='t_livree' if k=='s1000' else b[2]-a[2]>.4 and b[0]-a[0]<.2) else None
    if base!='corps': return None
    if k=='tmax':
        if m=='gl': return 'bulle'
        if min(abs(a[0]),abs(b[0]))>.17 and a[0]*b[0]>0 and b[1]>1.10 and b[2]<-.59: return 'retro'+g
        if m=='led' and a[1]<.9 and a[2]<-.68 and a[0]*b[0]>0: return 'opt'+g
    else:
        if min(abs(a[0]),abs(b[0]))>.25 and a[1]>1.0 and b[2]<-.48: return 'retro'+g
        if m=='gl' and b[1]>1.05: return 'bulle'
        if m in('t_feux','gl') and c[2]<-.6 and b[1]<.90 and min(abs(a[0]),abs(b[0]))>.03 and a[0]*b[0]>0: return 'opt'+g
        if m in('gl','t_mech') and a[0]*b[0]>0 and max(b-a)<.11 and b[1]<.57 and a[1]>.505 and abs(c[2]+.515)<.05 and abs(c[0])>.2: return 'clig'+g
        if m in('gl','t_mech') and a[0]*b[0]>0 and max(b-a)<.11 and a[1]>.80 and b[1]<.87 and a[2]>.88 and abs(c[0])>.06: return 'clig_a'+g[1]
    return None
def classe2(k,base,m,a,b,c,g):
    un=a[0]*b[0]>0; e=b-a
    if base=='fourche': return 'gb' if e[2]>.30 and e[0]>.09 and e[0]<.30 and e[1]>.10 and (m=='pt' or k=='r15' and m!='rub') else None
    if k in('cuxi','vmax'):
        if base=='guidon':
            if un and abs(c[0])>.17 and b[1]>1.05 and a[1]>.985: return 'retro'+g
            if k=='vmax' and b[1]<.93 and a[1]>.73 and un and abs(c[0])>.12 and m!='ecran': return 'clig'+g
            if k=='vmax' and m in('led','gl') and b[1]<.93: return 'opt_g' if c[1]>.83 else 'opt_d'
        if base=='corps' and k=='cuxi':
            if m=='led' and c[2]<-.6: return 'opt_g' if c[1]>.62 else 'opt_d'
        return None
    if base!='corps': return None
    if m=='gl' and b[1]>1.0: return 'bulle'
    if un and min(abs(a[0]),abs(b[0]))>.075 and b[1]>.985 and a[1]>.86 and b[2]<-.54: return 'retro'+g
    if un and max(e)<.14 and c[2]<-.42 and abs(c[0])>.19 and .55<c[1]<.76: return 'clig'+g
    if un and max(e)<.14 and c[2]>.80 and abs(c[0])>.09 and .6<c[1]<.9: return 'clig_a'+g[1]
    return None
def zone(k,base,m,P):      # piece fixe : par zone
    x,y,z=P.T; o=np.full(len(P),'',object)
    if base in('fourche','guidon'): o[:]=base; return o
    if base=='roue_av': o[:]='jante_av'; return o
    if base=='roue_ar': o[:]='jante_ar'; return o
    o[:]=np.where(x<0,'coque_g','coque_d'); o[(y<.45)&(np.abs(z)<.45)]='moteur'; o[z<-.55]='nez'; o[z>.60]='arriere'
    pot=(m=='t_pot') if k=='s1000' else (np.abs(x)>.20)&(y<.58)&(z>.30) if k=='vmax' else (x>.10)&(y<.63 if k=='tmax' else y<.55)&(z>.28 if k=='tmax' else z>.35); o[pot]='pot'; o[(m in('rub','t_feux'))&(z>0)]='feu'; return o
def run(k):
    fr,fz,rr,rz=GEO[k]
    for lod in (0,1):
        O=load(R+'m_%s_%d.glb'%(k,lod),k); out={b:{} for b in NB}; sil=[]
        for base in NB:
            for m,(V,N,U,C,T) in O[base].items():
                l=comps(V,T); nm=np.full(len(T),base,object)
                for c in np.unique(l):
                    q=l==c; p=V[T[q]].reshape(-1,3); s=classe(k,base,m,p.min(0),p.max(0),q.sum())
                    if s: nm[q]=s
                for s in np.unique(nm): out.setdefault(s,{})[m]=(V,N,U,C,T[nm==s])
                off=np.array([0,fr,fz]) if base=='roue_av' else np.array([0,rr,rz]) if base=='roue_ar' else np.zeros(3)
                for s in np.unique(nm):
                    ix=np.unique(T[nm==s]); P=V[ix]+off; z_=zone(k,base,m,P) if s==base else np.full(len(P),s,object); sil.append((P,N[ix],z_))
        save(R+'m_%s_%d.glb'%(k,lod),{a:b for a,b in out.items() if b}); print(k,lod,{a:sum(len(x[4]) for x in b.values()) for a,b in out.items() if b})
        if lod==1:
            P=np.concatenate([s[0] for s in sil]); N=np.concatenate([s[1] for s in sil]); Z=np.concatenate([s[2] for s in sil]); B=np.clip((P[:,1]/.1).astype(int),0,13); rec=[]
            for a in range(32):
                t=2*np.pi*a/32; d=np.array([np.sin(t),0,-np.cos(t)]); S=P@d
                for b in range(14):
                    q=np.where(B==b)[0]
                    if not len(q): continue
                    top=S[q].max()
                    for z in np.unique(Z[q]):
                        w=q[Z[q]==z]; i=w[S[w].argmax()]
                        if S[i]>top-.30: rec.append([a,b,PIECES.index(z),*P[i],*N[i]])
            np.array(rec,'<f4').tofile(R+'../carte/m_%s.bin'%k); print('silhouette',len(rec))
            for a,nm_ in ((24,'gauche'),(8,'droite'),(0,'avant'),(16,'arriere')): print('  ',nm_,[(b*10,PIECES[int(r[2])]) for b in range(14) for r in [max([r for r in rec if r[0]==a and r[1]==b],key=lambda r:r[3]*np.sin(2*np.pi*a/32)-r[5]*np.cos(2*np.pi*a/32),default=None)] if r])
if __name__=='__main__':
    for k in (sys.argv[1:] or GEO): run(k)
