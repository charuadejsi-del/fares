import numpy as np
def rot(ax,a):
    c,s=np.cos(a),np.sin(a); R=np.zeros(a.shape+(3,3)); i,j,k=ax,(ax+1)%3,(ax+2)%3; R[...,i,i]=1; R[...,j,j]=c; R[...,k,k]=c; R[...,j,k]=-s; R[...,k,j]=s; return R
def load(p,pas=4):
    L=open(p).read().split('MOTION'); N=[];st=[];off=[];par=[];ch=[]; cur=-1; end=False
    for l in L[0].split('\n'):
        w=l.split()
        if not w: continue
        if w[0] in('ROOT','JOINT'): N.append(w[1]); par.append(cur); off.append(None); ch.append([]); st.append(cur); cur=len(N)-1
        elif w[0]=='End': end=True
        elif w[0]=='OFFSET' and not end: off[cur]=[float(x) for x in w[1:4]]
        elif w[0]=='CHANNELS': ch[cur]=w[2:]
        elif w[0]=='}':
            if end: end=False
            else: cur=st.pop()
    M=np.array([[float(x) for x in l.split()] for l in L[1].strip().split('\n')[2:]]); T0=M[0]; M=M[1::pas]; off=np.array(off)
    def fk(M):
        n=len(M); R=np.zeros((n,len(N),3,3)); P=np.zeros((n,len(N),3)); k=0
        for j in range(len(N)):
            r=np.broadcast_to(np.eye(3),(n,3,3)).copy(); t=np.broadcast_to(off[j],(n,3)).copy()
            for c in ch[j]:
                v=M[:,k]; k+=1
                if c.endswith('position'): t[:,'XYZ'.index(c[0])]=v
                else: r=r@rot('XYZ'.index(c[0]),np.radians(v))
            if par[j]<0: R[:,j]=r; P[:,j]=t
            else: q=par[j]; R[:,j]=R[:,q]@r; P[:,j]=P[:,q]+np.einsum('nij,nj->ni',R[:,q],t)
        return R,P
    return N,par,fk(M),fk(np.concatenate([[T0*0]],0)),fk(T0[None])
