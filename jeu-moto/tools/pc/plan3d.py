"""Donnees de la grande carte en relief (src/plan3d.gd), a partir des fichiers du jeu :
carte/plan_sols.png : rouge jardin, vert sable, bleu place ou quai, alpha terre ;
carte/plan3d.bin : batiments et arbres par pave de 1 280 m, rubans des rues par famille, proximite de la cote en mer."""
import json, os, struct, numpy as np, cv2, zstandard
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'carte'); lit = lambda f: open(os.path.join(D, f), 'rb').read(); zd = zstandard.ZstdDecompressor()
X0, Z0, NX, NZ, G, T, TX, TZ = -4480.0, -3200.0, 1221, 801, 8.0, 160.0, 61, 40
# ---- sols
a = cv2.imread(os.path.join(D, 'plan.png'))[:, :, ::-1].astype(np.int16)
REF = dict(mer=(22, 52, 78), terre=(222, 212, 196), parc=(130, 168, 122), sable=(211, 207, 168), place=(186, 172, 152)); noms = list(REF)
d = np.stack([np.abs(a-np.array(REF[k], np.int16)).sum(2) for k in noms], 2); d[:, :, 2] = np.minimum(d[:, :, 2], np.abs(a-np.array((136, 176, 132), np.int16)).sum(2)); cl = d.argmin(2); sur = d.min(2) < 26      # le reste : rues, bords
for i, r_, am in [(4, 11, 400), (3, 5, 900)]:      # bords d'avenues et pixels melanges : ni place, ni plage
    m = ((cl == i) & sur).astype(np.uint8); m = cv2.morphologyEx(m, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (r_, r_))); nb, lb, st, _ = cv2.connectedComponentsWithStats(m); bon = st[:, cv2.CC_STAT_AREA] >= am; bon[0] = False; sur &= ~((cl == i) & ~bon[lb])
sur = cv2.erode(sur.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
_, lab = cv2.distanceTransformWithLabels((~sur).astype(np.uint8), cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL); val = np.zeros(lab.max()+1, np.uint8); val[lab[sur]] = cl[sur]; cl = cv2.medianBlur(val[lab].astype(np.uint8), 5); h, w = cl.shape
fl = lambda i: cv2.GaussianBlur((cl == i).astype(np.float32), (0, 0), 0.9); mer = (cl == 0).astype(np.uint8); dc = cv2.distanceTransform(mer, cv2.DIST_L2, 5)*2.0; s = np.exp(-dc/250.); terre = 1-fl(0); cote = np.sqrt(cv2.resize(cv2.GaussianBlur(s.astype(np.float32), (0, 0), 3), (w//4, h//4), interpolation=cv2.INTER_AREA))*255
o = np.dstack([fl(4), fl(3), fl(2), terre]); cv2.imwrite(os.path.join(D, 'plan_sols.png'), np.clip(o*255, 0, 255).astype(np.uint8), [cv2.IMWRITE_PNG_COMPRESSION, 9])
# ---- batiments, arbres
CATS = ['bat', 'trot', 'mark', 'rue', 'grand', 'pin', 'palm', 'shrub', 'lamp', 'park', 'sign', 'mur', 'rond', 'banc', 'ilot', 'cap', 'cont', 'bal', 'born']; PAV = 8; vb = lit('ville.bin'); idx = np.frombuffer(vb[16:16+TX*TZ*12], '<u4').reshape(-1, 3); B, A = {}, {}
for k in range(TX*TZ):
    p0, n, m = map(int, idx[k])
    if p0 == 0: continue
    b = zd.decompress(vb[p0:p0+n], max_output_size=m); c = np.frombuffer(b[:len(CATS)*4], '<u4'); p = len(CATS)*4; i, j = k % TX, k//TX; g = (i//PAV, j//PAV); org = np.array([X0+i*T, Z0+j*T])
    for cat, q in zip(CATS, c):
        q = int(q)
        if q and cat == 'bat': t = np.frombuffer(b[p:p+4*q], '<f4').reshape(-1, 20)[:, :16].copy(); t[:, 3] += org[0]; t[:, 11] += org[1]; B.setdefault(g, []).append(t)
        if q and cat in ('pin', 'palm'):
            t = np.frombuffer(b[p:p+4*q], '<f4').reshape(-1, 12)
            jj = np.clip(((t[:, 11]+org[1]-Z0)/2).astype(int), 0, h-1); ii = np.clip(((t[:, 3]+org[0]-X0)/2).astype(int), 0, w-1); t = t[cl[jj, ii] != 0]      # pas d'arbre dans l'eau
            z_ = np.zeros(len(t)); u = np.ones(len(t)); al = (np.abs(t[:, 3]*7.31+t[:, 11]*3.77) % 1.0); r, hh, y0 = (3.6+1.6*al, 4.2+1.6*al, 5.0) if cat == 'pin' else (2.9+.6*al, 1.6+.5*al, 7.5+1.5*al); co = np.array((.20, .36, .22) if cat == 'pin' else (.36, .50, .27))
            A.setdefault(g, []).append(np.column_stack([r, z_, z_, t[:, 3]+org[0], z_, hh, z_, t[:, 7]+y0, z_, z_, r, t[:, 11]+org[1], co[0]*(.85+.3*al), co[1]*(.85+.3*al), co[2]*(.85+.3*al), u]).astype('<f4'))
        p += 4*q
# ---- rues
raw = zd.decompress(lit('reseau.bin')[8:], max_output_size=1 << 28); nj = struct.unpack('<I', raw[:4])[0]; J = json.loads(raw[4:4+nj]); q = 4+nj; P = []
for n in J['parts']: P.append(raw[q:q+n]); q += n
ea = np.frombuffer(P[2], '<f4').reshape(-1, 4); eo = np.frombuffer(P[3], '<i4'); pts = np.frombuffer(P[4], '<f4').reshape(-1, 2); sens = np.frombuffer(P[10], '<i4'); ty = ea[:, 3].astype(int)
long = np.array([np.hypot(*np.diff(pts[eo[e]:eo[e+1]], axis=0).T).sum() for e in range(len(ea))]); print({t: (int((ty == t).sum()), round(float(long[ty == t].sum()/1000), 1), round(float(ea[ty == t][:, 1].mean()), 1)) for t in sorted(set(ty))})
def ruban(E, lg=0):      # lg : demi-largeur imposee (bouts ronds)
    V, I, n0 = [], [], 0
    for e in E:
        p = pts[eo[e]:eo[e+1]].astype(float); s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]; keep = np.r_[True, np.diff(s) > .05]; p, s = p[keep], s[keep]
        if len(p) < 2 or s[-1] < .5: continue
        n = max(2, int(s[-1]//14)+2); ss = np.unique(np.r_[np.linspace(0, s[-1], n), s]); r = np.column_stack([np.interp(ss, s, p[:, 0]), np.interp(ss, s, p[:, 1])]); dr = np.gradient(r, axis=0); dr /= np.maximum(np.hypot(*dr.T), 1e-6)[:, None]; nx, nz = -dr[:, 1], dr[:, 0]; hw = lg or ea[e, 1]; ca = (r[0].copy(), -dr[0]), (r[-1].copy(), dr[-1])
        if not lg: r = np.vstack([r[0]-dr[0]*hw*.5, r, r[-1]+dr[-1]*hw*.5]); nx = np.r_[nx[0], nx, nx[-1]]; nz = np.r_[nz[0], nz, nz[-1]]
        m = len(r)
        for sd in (-1., 1.): V.append(np.column_stack([r[:, 0], np.full(m, hw*sd), r[:, 1], nx*sd, nz*sd]))
        i = np.arange(m-1); I.append((np.column_stack([i, i+1, i+m, i+1, i+m+1, i+m])+n0).ravel()); n0 += 2*m
        if lg:
            for c, d_ in ca:
                an = np.arctan2(d_[1], d_[0])+np.linspace(-np.pi/2, np.pi/2, 7); V.append(np.vstack([[c[0], hw, c[1], 0, 0]]+[[c[0], hw, c[1], np.cos(z), np.sin(z)] for z in an])); I.append(np.array([[n0, n0+1+z, n0+2+z] for z in range(6)]).ravel()); n0 += 8
    return np.vstack(V).astype('<f4'), np.concatenate(I).astype('<i4')
ouv = np.abs(sens) <= 1 if len(sens) else np.ones(len(ea), bool); FAM = [[e for e in range(len(ea)) if ty[e] not in (1, 2, 6)], [e for e in range(len(ea)) if ty[e] in (2, 6)], [e for e in range(len(ea)) if ty[e] == 1]]
J2 = dict(bat=[], arbre=[], rue=[]); out = []
for g, L in sorted(B.items()): t = np.vstack(L).astype('<f4'); J2['bat'].append([*g, len(t)]); out.append(t.tobytes())
for g, L in sorted(A.items()): t = np.vstack(L).astype('<f4'); J2['arbre'].append([*g, len(t)]); out.append(t.tobytes())
for E, lg in zip(FAM, (0, 6.2, 12.5)): v, i = ruban(E, lg); J2['rue'].append([len(v), len(i)]); out += [v[:, :3].tobytes(), v[:, 3:].tobytes(), i.tobytes()]
J2['cote'] = [w//4, h//4]; out.append(np.clip(cote, 0, 255).astype(np.uint8).tobytes()); j = json.dumps(J2).encode(); raw = struct.pack('<I', len(j))+j+b''.join(out); z = zstandard.ZstdCompressor(19).compress(raw); open(os.path.join(D, 'plan3d.bin'), 'wb').write(b'DZP1'+struct.pack('<I', len(raw))+z)
print('batiments', sum(x[2] for x in J2['bat']), 'arbres', sum(x[2] for x in J2['arbre']), 'rues', J2['rue'], len(raw)//1024, 'Ko ->', len(z)//1024, 'Ko ; sols', os.path.getsize(os.path.join(D, 'plan_sols.png'))//1024, 'Ko')
