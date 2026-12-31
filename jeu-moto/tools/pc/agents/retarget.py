# captures CMU (mocap.cs.cmu.edu, usage libre) -> squelette du pilote : rotations locales par os, position du bassin
import sys,json; sys.path.insert(0,'/home/claude/work/leve'); from bvh import *; from scipy.spatial.transform import Rotation as Ro; from scipy.signal import savgol_filter
B=json.load(open('/tmp/rider_rest.json')); NM=[b['n'].replace('Bip01 ','').replace('Bip01','Racine') for b in B]; PA=[b['p'] for b in B]; O=np.array([b['o'] for b in B]); G=np.array([b['b'] for b in B]).reshape(-1,3,3); ix={n:i for i,n in enumerate(NM)}
S={'Pelvis':'Hips','Spine':'LowerBack','Spine1':'Spine','Spine2':'Spine1','Neck':'Neck','Head':'Head'}
for a,b in (('L','Left'),('R','Right')): S.update({a+' Clavicle':b+'Shoulder',a+' UpperArm':b+'Arm',a+' Forearm':b+'ForeArm',a+' Hand':b+'Hand',a+' Thigh':b+'UpLeg',a+' Calf':b+'Leg',a+' Foot':b+'Foot',a+' Toe0':b+'ToeBase'})
SUIV={'UpperArm':'Forearm','Forearm':'Hand','Thigh':'Calf','Calf':'Foot'}
def arc(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); v=np.cross(a,b); c=a@b; K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K/(1+c)
def clip(f,t0,t1,fps=30):
    N,par,(R,P),(R0,P0),_=load(f'/home/claude/rb/cmu/data/{f}.bvh',120//fps); j={n:i for i,n in enumerate(N)}; a,b=int(t0*fps),int(t1*fps); n=b-a+1; R=R[a:b+1];P=P[a:b+1]
    h=P[-1,j['Hips'],1]-min(P[-1,j['LeftFoot'],1],P[-1,j['RightFoot'],1]); k=(O[ix['Pelvis']][1]-O[ix['L Foot']][1])/h
    fw=np.cross(P[-1,j['LeftUpLeg']]-P[-1,j['RightUpLeg']],[0,1,0]); y=np.arctan2(fw[0],fw[2]); Y=rot(1,np.array(-y)); R=Y@R; P=P@Y.T
    H=P[:,j['Hips']]*k; H=H-H[-1]*[1,0,1]
    GT=np.zeros((n,len(NM),3,3)); L=np.zeros((n,len(NM),4)); LR=[Ro.from_matrix(G[PA[i]].T@G[i]).as_quat() if PA[i]>=0 else Ro.from_matrix(G[i]).as_quat() for i in range(len(NM))]; pos=np.zeros((n,len(NM),3))
    for i,nm in enumerate(NM):
        if nm in S:
            Q=np.eye(3); q=nm.split(' ')[-1]
            if q in SUIV: s2=nm.replace(q,SUIV[q]); Q=arc(O[ix[s2]]-O[i],P0[0,j[S[s2]]]-P0[0,j[S[nm]]])
            if q=='Hand': Q=arc(O[i]-O[PA[i]],P0[0,i2]-P0[0,par[i2]]) if (i2:=j[S[nm]])>=0 else Q
            GT[:,i]=R[:,j[S[nm]]]@Q@G[i]
        else: GT[:,i]=(GT[:,PA[i]]@Ro.from_quat(LR[i]).as_matrix()) if PA[i]>=0 else G[i]
        L[:,i]=Ro.from_matrix((np.swapaxes(GT[:,PA[i]],1,2)@GT[:,i]) if PA[i]>=0 else GT[:,i]).as_quat()
        if PA[i]<0: pos[:,i]=H
        else: pos[:,i]=pos[:,PA[i]]+np.einsum('nij,j->ni',GT[:,PA[i]],G[PA[i]].T@(O[i]-O[PA[i]]))
    # le corps reste pose au sol : point le plus bas (mains, genoux, pieds, dos) ramene au contact, lisse
    ep={'Pelvis':.115,'Spine1':.12,'Spine2':.13,'Head':.13,'L Calf':.055,'R Calf':.055,'L Foot':.085,'R Foot':.085,'L Toe0':.012,'R Toe0':.012,'L Hand':.035,'R Hand':.035,'L Forearm':.045,'R Forearm':.045,'L UpperArm':.06,'R UpperArm':.06}
    bas=np.min([pos[:,ix[q],1]-e for q,e in ep.items()],0); bas=savgol_filter(bas,min(15,n//2*2-1),2); H[:,1]-=bas; pos[:,:,1]-=bas[:,None]
    return dict(fps=fps,n=n,L=L,H=H,pos=pos)
if __name__=='__main__':
    OUT={}
    for nm,f,a,b in (('dos','140/140_09',.95,5.75),('ventre','139/139_16',1.15,4.75)):
        c=clip(f,a,b); OUT[nm]=c; T=c['pos'][0]; tete=T[ix['Head']]-T[ix['Pelvis']]; print(nm,'images',c['n'],'bassin',c['H'][0].round(2),c['H'][-1].round(2),'tete vers',tete.round(2),'angle',round(np.degrees(np.arctan2(tete[0],tete[2]))))
        open(f'/tmp/clip_{nm}.json','w').write(json.dumps(dict(fps=c['fps'],n=int(c['n']),os={NM[i]:c['L'][:,i].round(5).reshape(-1).tolist() for i in range(len(NM)) if NM[i] in S},pos=c['H'].round(4).reshape(-1).tolist(),tete=float(np.arctan2(tete[0],tete[2])))))
    import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt; fig,ax=plt.subplots(2,1,figsize=(26,8))
    for a,(nm,c) in zip(ax,OUT.items()):
        for i in range(0,c['n'],6):
            p=c['pos'][i]; x=i*.16
            for q in range(len(NM)):
                if PA[q]>=0 and NM[q] in S and NM[PA[q]] in S: a.plot([x+p[q,2],x+p[PA[q],2]],[p[q,1],p[PA[q],1]],'r' if NM[q].startswith('R') else 'k',lw=1.5)
        a.axhline(0,c='b',lw=.5); a.set_aspect('equal'); a.set_title(nm)
    plt.tight_layout(); plt.savefig('/tmp/ret.png',dpi=60)
