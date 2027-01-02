import sys,json,numpy as np
from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
def comps(V,tol=2e-4):
    P=V.reshape(-1,3); _,inv=np.unique(np.round(P/tol).astype(np.int64),axis=0,return_inverse=True); w=inv.reshape(-1,3); n=w.max()+1; _,l=connected_components(coo_matrix((np.ones(len(w)*2),(np.r_[w[:,0],w[:,1]],np.r_[w[:,1],w[:,2]])),(n,n)),False); return l[w[:,0]]
if __name__=='__main__':
    n,mat=sys.argv[1],sys.argv[2]; z=np.load(f'/tmp/don/{n}/g.npz'); j=json.load(open(f'/tmp/don/{n}/i.json')); V=z['V'].reshape(-1,3,3); q=np.isin(z['M'],[j['mats'].index(m) for m in mat.split(',')]); i=np.where(q)[0]; l=comps(V[i])
    for k in np.unique(l):
        t=i[l==k]; P=V[t].reshape(-1,3); a,b=P.min(0),P.max(0)
        if len(t)>=int(sys.argv[3]) and a[2]<.3: print(len(t),a.round(2),b.round(2),sorted({j['objs'][o] for o in np.unique(z['O'][t])})[:3],sorted({j['mats'][o] for o in np.unique(z['M'][t])})[:4])
