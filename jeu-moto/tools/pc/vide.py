# Dzair Moto : retire de models/h_<voiture>.glb ce qui reste de l'ancienne planche de bord devant la nouvelle (models/hi_<voiture>.glb) : python3 vide.py p208 clio5 symbol golf2
# On regarde depuis les sieges ; tout triangle d'origine vu entre l'oeil et la nouvelle planche, dans la zone de la planche, est ecrase (ses trois indices deviennent egaux).
import numpy as np, sys, struct, json, numba as nb
sys.path.insert(0, '/home/claude/pc/tools/pc'); from vitres import charge, PC
from planches import S
@nb.njit
def ras(T, W, H, Z, ID):
    for t in range(len(T)):
        a, b, c = T[t, 0], T[t, 1], T[t, 2]
        if a[2] <= .05 or b[2] <= .05 or c[2] <= .05: continue
        x0 = max(0, int(min(a[0], b[0], c[0]))); x1 = min(W-1, int(max(a[0], b[0], c[0]))+1); y0 = max(0, int(min(a[1], b[1], c[1]))); y1 = min(H-1, int(max(a[1], b[1], c[1]))+1); D = (b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if abs(D) < 1e-9: continue
        for y in range(y0, y1+1):
            for x in range(x0, x1+1):
                u = ((b[0]-x-.5)*(c[1]-y-.5)-(c[0]-x-.5)*(b[1]-y-.5))/D; v = ((c[0]-x-.5)*(a[1]-y-.5)-(a[0]-x-.5)*(c[1]-y-.5))/D; w = 1-u-v
                if u < 0 or v < 0 or w < 0: continue
                iz = u/a[2]+v/b[2]+w/c[2]
                if iz > Z[y, x]: Z[y, x] = iz; ID[y, x] = t
def vue(T, E, az, el, W=1400, H=1000, fov=86):
    a, e = np.radians(az), np.radians(el); f = np.array([np.sin(a)*np.cos(e), np.sin(e), -np.cos(a)*np.cos(e)]); r = np.cross(f, [0, 1, 0]); r /= np.linalg.norm(r); u = np.cross(r, f); k = H/2/np.tan(np.radians(fov/2)); q = T-E; z = q@f; zz = np.where(np.abs(z) < 1e-6, 1e-6, z)
    Z = np.zeros((H, W)); ID = np.full((H, W), -1); ras(np.stack([W/2+k*(q@r)/zz, H/2-k*(q@u)/zz, z], -1), W, H, Z, ID); yy, xx = np.mgrid[0:H, 0:W]; d = f+((xx+.5-W/2)/k)[..., None]*r-((yy+.5-H/2)/k)[..., None]*u; return Z, ID, E+d/np.maximum(Z, 1e-9)[..., None]
OEIL = {'symbol': (-.36, 1.19, -.06), 'clio5': (-.36, 1.127, .08), 'p208': (-.36, 1.134, .10), 'golf2': (-.34, 1.11, .02)}
def fait(v):
    fn = PC+f'models/h_{v}.glb'; j, acc = charge(fn); b = bytearray(open(fn, 'rb').read()); base = 20+struct.unpack('<I', b[12:16])[0]+8; G = []
    for m in j['meshes']:
        for p in m['primitives']:
            if j['materials'][p['material']]['name'] in ('gl', 'plate', 'pt'): continue
            P = acc(p['attributes']['POSITION']).astype(float); I = acc(p['indices']).reshape(-1, 3).astype(int); G.append((p['indices'], P[I]))
    T = np.concatenate([g[1] for g in G]); viv = (T[:, 0] != T[:, 1]).any(1); ji, ai = charge(PC+f'models/hi_{v}.glb'); N = []
    for m in ji['meshes']:
        for p in m['primitives']: N.append(ai(p['attributes']['POSITION']).astype(float)[ai(p['indices']).reshape(-1, 3).astype(int)])
    N = np.concatenate(N); q = S[v]; xw = q['cad'][0][0]/1000; zf = max(p[0] for p in q['prof'])/1000; zc = max(p[0] for p in q['cons'])/1000; x0, x1 = q['cx'][0]/1000, q['cx'][1]/1000; O = np.array(OEIL[v]); tot = np.zeros(len(T), bool)
    V = [(O, 0, -18), (O, 42, -28), (O, -32, -22), (O+[.36, .05, .05], 0, -24), (O+[.72, 0, 0], -20, -22), (O+[0, .12, .1], 20, -40), (O+[-.02, -.12, -.1], 25, -15)]
    for tour in range(14):
        idx = np.where(viv & ~tot)[0]; pris = np.zeros(len(T), bool)
        for E, az, el in V:
            Z, ID, P = vue(T[idx], E, az, el); Zn, _, _ = vue(N, E, az, el); x, y, z = P[..., 0], P[..., 1], P[..., 2]; pl = (np.abs(x) < .655) & (y > .70) & (y < 1.075) & (z < zf+.16); co = (x > x0-.05) & (x < x1+.05) & (y > .36) & (y < .86) & (z < zc); col = (np.abs(x-xw) < .085) & (y < .93) & (z > zf+.005)
            m = (ID >= 0) & (Zn > 0) & (Z > Zn*1.001) & (pl | co) & ~col; pris[idx[np.unique(ID[m])]] = True
        big = (T.max(1)-T.min(1)).max(1) > .9; pris &= ~big; print(v, 'tour', tour, int(pris.sum()), end=' ; '); tot |= pris
        if pris.sum() < 4: break
    o = 0
    for a, t in G:
        k = np.where(tot[o:o+len(t)])[0]; A = j['accessors'][a]; B = j['bufferViews'][A['bufferView']]; d = base+B.get('byteOffset', 0)+A.get('byteOffset', 0); ty = {5123: np.uint16, 5125: np.uint32}[A['componentType']]; M = np.frombuffer(b, ty, A['count'], d).reshape(-1, 3).copy(); M[k] = M[k][:, :1]; s = M.tobytes(); b[d:d+len(s)] = s; o += len(t)
    open(fn, 'wb').write(bytes(b)); print('\n', v, int(tot.sum()), 'triangles retires')
if __name__ == '__main__':
    for v in sys.argv[1:]: fait(v)
