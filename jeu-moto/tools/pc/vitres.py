# Dzair Moto : bord noir (serigraphie) de la lunette arriere des voitures du joueur (python3 vitres.py)
# Lit la vitre de models/h_<voiture>.glb, suit son contour, et ecrit carte/vitres.bin : bandes noires collees derriere le verre.
import json, struct, numpy as np, sys
PC = '/home/claude/pc/'; LARG = {'haut': .050, 'cote': .060, 'bas': .100}
def charge(f):
    b = open(f, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20+n]); B = b[20+n+8:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; T = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}[a['componentType']]; c = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        o = v.get('byteOffset', 0)+a.get('byteOffset', 0); st = v.get('byteStride', 0); sz = np.dtype(T).itemsize*c
        if st and st != sz: return np.stack([np.frombuffer(B, T, c, o+k*st) for k in range(a['count'])])
        return np.frombuffer(B, T, a['count']*c, o).reshape(-1, c) if c > 1 else np.frombuffer(B, T, a['count'], o)
    return j, acc
def vitre(f):
    j, acc = charge(f)
    for m in j['meshes']:
        for p in m['primitives']:
            if j['materials'][p['material']]['name'] == 'gl':
                P = acc(p['attributes']['POSITION']).astype(float); I = acc(p['indices']).reshape(-1, 3).astype(int); C = acc(p['attributes']['COLOR_0']).astype(float); return P, I, (C/255 if C.max() > 1.5 else C)
def composantes(F, n):
    pa = np.arange(n)
    def r(a):
        while pa[a] != a: pa[a] = pa[pa[a]]; a = pa[a]
        return a
    for a, b, c in F:
        x, y, z = r(a), r(b), r(c); pa[y] = x; pa[r(z)] = x
    return np.array([r(a) for a in F[:, 0]])
def proche(p, T):      # point le plus proche sur des triangles
    a, b, c = T[:, 0], T[:, 1], T[:, 2]; ab = b-a; ac = c-a; n = np.cross(ab, ac); nn = (n*n).sum(1)+1e-18; ap = p-a; d = (ap*n).sum(1)/nn; q = p-d[:, None]*n
    v0 = ab; v1 = ac; v2 = q-a; d00 = (v0*v0).sum(1); d01 = (v0*v1).sum(1); d11 = (v1*v1).sum(1); d20 = (v2*v0).sum(1); d21 = (v2*v1).sum(1); de = d00*d11-d01*d01+1e-18; v = (d11*d20-d01*d21)/de; w = (d00*d21-d01*d20)/de; u = 1-v-w
    ok = (u >= -1e-4) & (v >= -1e-4) & (w >= -1e-4); best = np.where(ok[:, None], q, 1e9); db = ((best-p)**2).sum(1)
    for s, e in ((a, b), (b, c), (c, a)):
        t = np.clip((((p-s)*(e-s)).sum(1))/(((e-s)**2).sum(1)+1e-18), 0, 1); z = s+t[:, None]*(e-s); dz = ((z-p)**2).sum(1); g = dz < db; db = np.where(g, dz, db); best[g] = z[g]
    i = int(db.argmin()); return best[i], n[i]/np.sqrt(nn[i])
def lunette(f, dbg=False):
    P, I, C = vitre(f); W = np.round(P/.0008).astype(int); _, inv = np.unique(W, axis=0, return_inverse=True); inv = inv.reshape(-1); F = inv[I]; F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])] if False else F
    U = np.zeros((inv.max()+1, 3)); U[inv] = P; T = U[F]; n = np.cross(T[:, 1]-T[:, 0], T[:, 2]-T[:, 0]); A = np.linalg.norm(n, axis=1)/2; ok = A > 1e-9; F = F[ok]; T = T[ok]; n = n[ok]/(2*A[ok])[:, None]; A = A[ok]; ca = C[I[ok][:, 0]]
    c = T.mean(1); ar = (c[:, 2] > .9) & (c[:, 1] > .80) & (abs(n[:, 2]) > .25) & (ca[:, 3] < .75)
    F2, T2, n2, A2, c2 = F[ar], T[ar], n[ar], A[ar], c[ar]
    if len(F2) == 0: return None
    g = composantes(F2, len(U)); L = []
    for k in np.unique(g):
        s = g == k; L.append((A2[s].sum(), k, s, c2[s].mean(0)))
    L.sort(key=lambda q: -q[0])
    if dbg: print(f.split('/')[-1], [(round(q[0], 3), int(q[2].sum()), q[3].round(2).tolist()) for q in L[:6]])
    return U, F2, T2, n2, A2, L
def bande(f, dbg=False):
    from scipy import ndimage as nd
    U, F, T, n, A, L = lunette(f); s = L[0][2]; T, n, A = T[s], n[s], A[s]; n = n*np.sign(n[:, 2])[:, None]
    d = (n*A[:, None]).sum(0); d[0] = 0; d /= np.linalg.norm(d); r = np.array([1., 0, 0]); u = np.cross(d, r)      # plan moyen de la lunette : r a droite, u vers le haut
    if u[1] < 0: u = -u
    X = T@r; Y = T@u; Z = T@d; h = .003; x0, x1, y0, y1 = X.min()-.06, X.max()+.06, Y.min()-.06, Y.max()+.06; W, H = int((x1-x0)/h), int((y1-y0)/h); D = np.full((H, W), -1e9)
    for k in range(len(T)):
        px, py = (X[k]-x0)/h, (Y[k]-y0)/h; a0, a1, b0, b1 = max(0, int(px.min())-1), min(W-1, int(px.max())+2), max(0, int(py.min())-1), min(H-1, int(py.max())+2); gx, gy = np.meshgrid(np.arange(a0, a1+1), np.arange(b0, b1+1)); de = (px[1]-px[0])*(py[2]-py[0])-(px[2]-px[0])*(py[1]-py[0])
        if abs(de) < 1e-6: continue
        a = ((px[1]-gx)*(py[2]-gy)-(px[2]-gx)*(py[1]-gy))/de; b = ((px[2]-gx)*(py[0]-gy)-(px[0]-gx)*(py[2]-gy))/de; c = 1-a-b; z = a*Z[k][0]+b*Z[k][1]+c*Z[k][2]; g = (a > -.02) & (b > -.02) & (c > -.02); q = D[b0:b1+1, a0:a1+1]; g &= z > q; q[g] = z[g]
    m = D > -1e8; m = nd.binary_closing(m, iterations=5); m = nd.binary_fill_holes(m); lab, nb = nd.label(m); m = lab == (1+np.argmax(nd.sum(m, lab, range(1, nb+1)))); m = nd.binary_opening(m, iterations=4)
    bon = (D > -1e8) & m; ix = nd.distance_transform_edt(~bon, return_distances=False, return_indices=True); D = D[ix[0], ix[1]]; D = nd.gaussian_filter(nd.median_filter(D, 7), 2.5); e = nd.distance_transform_edt(m)*h-nd.distance_transform_edt(~m)*h
    # largeur du bord : mesuree par le cote le plus proche (haut, bas, flancs)
    yy, xx = np.nonzero(m); haut = np.full(W, -1); bas = np.full(W, H)
    for a in range(W):
        z = np.nonzero(m[:, a])[0]
        if len(z): haut[a], bas[a] = z[-1], z[0]
    pas = 4; V, N, UV, I, id_ = [], [], [], [], {}; gyD, gxD = np.gradient(D, h)
    def som(a, b):
        if (a, b) not in id_:
            p = r*(x0+a*h)+u*(y0+b*h)+d*(D[b, a]-.0022); nn = d-r*gxD[b, a]-u*gyD[b, a]; nn /= np.linalg.norm(nn)
            db = (b-bas[a])*h if bas[a] < H else 9.; dh = (haut[a]-b)*h if haut[a] >= 0 else 9.; id_[(a, b)] = len(V); V.append(p); N.append(nn); UV.append((e[b, a], min(db, 9.), min(dh, 9.)))
        return id_[(a, b)]
    for b in range(0, H-pas, pas):
        for a in range(0, W-pas, pas):
            q = e[b:b+pas+1:pas, a:a+pas+1:pas]
            if q.max() < -.006: continue
            k = [som(a, b), som(a+pas, b), som(a+pas, b+pas), som(a, b+pas)]
            for x, y, z in ((k[0], k[1], k[2]), (k[0], k[2], k[3])):
                nr = np.cross(V[y]-V[x], V[z]-V[x]); I.append((x, y, z) if nr@N[x] < 0 else (x, z, y))      # Godot : sens horaire vu de face
    V, N, UV, I = np.array(V, np.float32), np.array(N, np.float32), np.array(UV, np.float32), np.array(I, np.int32)
    if dbg: print(f.split('/')[-1], 'lunette %.2f x %.2f m, %.2f m2' % (np.ptp(xx)*h, np.ptp(yy)*h, m.sum()*h*h), 'bande', len(V), len(I), V.min(0).round(2), V.max(0).round(2))
    return V, N, UV, I, m
if __name__ == '__main__':
    o = b'DZVT'; L = ['golfr', 'rs5', 'p208', 'clio5', 'symbol', 'golf2']; o += struct.pack('<I', len(L)); im = []
    for v in L:
        V, N, UV, I, m = bande(PC+f'models/h_{v}.glb', True); im.append(m[::-1]); o += struct.pack('<I', len(v))+v.encode().ljust(8, b' ')+struct.pack('<II', len(V), len(I))+V.tobytes()+N.tobytes()+UV.tobytes()+I.tobytes()
    open(PC+'carte/vitres.bin', 'wb').write(o); print(len(o), 'octets')
    if len(sys.argv) > 1:
        from PIL import Image; W = max(x.shape[1] for x in im); g = np.zeros((sum(x.shape[0]+6 for x in im), W), np.uint8); y = 0
        for x in im: g[y:y+x.shape[0], :x.shape[1]] = x*255; y += x.shape[0]+6
        Image.fromarray(g).save(sys.argv[1])
