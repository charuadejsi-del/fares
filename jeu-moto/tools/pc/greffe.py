# Dzair Moto : habitacle d'un modele fourni par le joueur, pose dans une de ses voitures dont l'interieur etait nu (python3 greffe.py clio5 symbol p208)
# Le modele donneur est d'abord lu par lit.py (Blender) dans /tmp/don/<nom>. Ecrit models/hi_<v>.glb (habitacle), hj_<v>.glb (garniture de la porte du conducteur), hv_<v>.glb (volant),
# models/tex/hi_<v>_*.png et carte/habitacles.json ; retire de h_<v>.glb et hp_<v>.glb l'ancien interieur.
import numpy as np, json, sys, os, re, struct, shutil
sys.path.insert(0, '/home/claude/work'); sys.path.insert(0, '/home/claude/pc/tools/pc')
import trimesh; from trimesh.ray.ray_pyembree import RayMeshIntersector
from PIL import Image
from vitres import charge, PC
SAUVE = '/tmp/hvsauve/'      # modeles d'avant la greffe : toujours repartir d'eux
def srgb(c): c = np.clip(c, 0, 1); return np.where(c < .0031308, c*12.92, 1.055*np.maximum(c, 1e-9)**(1/2.4)-.055)
def inter(T): return RayMeshIntersector(trimesh.Trimesh(T.reshape(-1, 3), np.arange(len(T)*3).reshape(-1, 3), process=False))
CAB = lambda n: re.search(r'chrome|metal|alumin|steel', n) is not None
G = {
 'clio5': dict(don='cliors', s=(.987, 1., 1.), t=(0., -.050, -.012), volant=r'^(STEERING_WHEEL|SHIFTER_)', porte=r'^(DOOR_PANEL_FL|DOOR_OPEN_FL|DOOR_FLShape)', garde=r'^(INTERIOR_SHELL|DOOR_PANEL_|DOOR_OPEN_|DOOR_F[LR]Shape_(plastic_black_textured|leather|paint_satin)|STEERING_COLUMN|PEDAL|SEAT_|HAND_BRAKE|GEAR_|DRIVER_SEATBELT)', jette=r'glass|mirror|lcd_dash|light_shader|livery', haut=1.005,
    teinte={'plastic_coloured_textured_fine1': (.13, .13, .135), 'chrome_coloured_red': (.5, .03, .03)}, cpt=[-.3258, .9060, -.5815, 0., .491, .871, .2535, .098], gps=[.0030, .9088, -.4535, 0., .407, .913, .151, .092], lum=r'decals_interior', cut=r'badge_alpha|decals_|bolts_and|grille_diamond'),
}
sys.path.insert(0, '/tmp/don')
def pieces(V, sel):      # composantes connexes : numero par triangle, boites
    from comp import comps
    i = np.where(sel)[0]; l = comps(V[i]); o = np.full(len(V), -1); o[i] = l; return o
def boule(V, sel, cen, r):      # pieces entierement dans la boule : le volant et ses commandes
    l = pieces(V, sel); k = np.zeros(len(V), bool)
    for a in np.unique(l[l >= 0]):
        t = l == a; P = V[t].reshape(-1, 3); m = (P.min(0)+P.max(0))/2
        if np.linalg.norm(m-cen) < r and np.ptp(P[:, 0]) < .46 and np.ptp(P[:, 2]) < .26: k |= t
    return k
def fonce(im):      # la 3008 donnee est gris clair : garniture anthracite ; traits blancs, boutons, sigle et surpiqures gardent leur contraste
    a = np.asarray(im.convert('RGB')).astype(float)/255; mx, mn_ = a.max(2), a.min(2); sat = (mx-mn_)/np.maximum(mx, .05); l = a.mean(2); creme = (sat > .05) & (sat < .25) & (l > .70) & (a[..., 0] > a[..., 2]); g = .40*l+.42*np.clip((l-.64)/.30, 0, 1)**1.4; g = np.where(creme, .30*l, g); viv = np.clip((sat-.30)/.15, 0, 1)[..., None]; return Image.fromarray((np.clip(g[..., None]*(1-viv)+a*.9*viv, 0, 1)*255).astype(np.uint8))
def c_logan(V, N, M, O, j, c): g = M == j['mats'].index('interior'); v = boule(V, g, np.array(G['symbol']['cv']), .12); return g, v, g & np.isin(O, [i for i, n in enumerate(j['objs']) if n == 'door_FL'])
def c_3008(V, N, M, O, j, c):
    g = M == j['mats'].index('Material.011'); v = boule(V, g, np.array(G['p208']['cv']), .13); p = g & (V[:, :, 0].max(1) < -.53) & (c[:, 2] > -.80) & (c[:, 2] < .32) & (c[:, 1] > .36) & (c[:, 1] < 1.02); return g, v, p & ~G['p208']['sieges'](V, c)
G['symbol'] = dict(don='logan', s=(1.045, 1., 1.), t=(0., -.022, .030), choix=c_logan, sieges=lambda V, c: (np.abs(np.abs(c[:, 0])-.37) < .20) & (c[:, 2] > -.02) & (c[:, 2] < .30), cv=(-.329, .923, -.565), haut=.985, zc=-.45, pbr=1, cut=r'^$', bord=.930, mont=.90, sill=.97, cpt=[-.3323, .9655, -.7900, 0., .25, .968, .285, .104], gps=[.0190, .8580, -.7440, .01, .36, .933, .176, .094], volc='clio5', regle={'interior': dict(grain=1., rmin=.50)})
G['p208'] = dict(don='p3008', s=(.93, .93, .93), t=(0., -.062, .030), choix=c_3008, sieges=lambda V, c: (np.abs(np.abs(c[:, 0])-.345) < .215) & (c[:, 2] > -.36) & (c[:, 2] < .44) & (c[:, 1] > .45), cv=(-.344, .910, -.342), haut=1.005, zc=-.36, bord=.935, mont=.90, sill=.96, cpt=[-.3371, .9960, -.6940, 0., .255, .967, .272, .076], gps=[-.0302, 1.0126, -.5060, -.148, .195, .970, .212, .104], retouche=fonce, dv=(0., -.050, .015), volc='sdf', hc=.03, bas=.47, garde_axe=1, regle={'Material.011': dict(grain=1., ro=.58)})
def lit(n):
    z = np.load(f'/tmp/don/{n}/g.npz'); j = json.load(open(f'/tmp/don/{n}/i.json')); return z['V'].reshape(-1, 3, 3), z['N'].reshape(-1, 3, 3), z['U'].reshape(-1, 3, 2), z['M'], z['O'], j
def ecrase(fn, src, dehors):      # dehors(c, T, groupe) -> triangles a retirer
    b = bytearray(open(src, 'rb').read()); j, acc = charge(src); base = 20+struct.unpack('<I', b[12:16])[0]+8; n = 0
    for p in j['meshes'][0]['primitives']:
        g = j['materials'][p['material']]['name']; P = acc(p['attributes']['POSITION']).astype(float); I = acc(p['indices']).reshape(-1, 3).astype(int); T = P[I]; k = dehors(T, g)
        if k is None or not k.any(): continue
        A = j['accessors'][p['indices']]; B = j['bufferViews'][A['bufferView']]; d = base+B.get('byteOffset', 0)+A.get('byteOffset', 0); M = np.frombuffer(b, {5123: np.uint16, 5125: np.uint32}[A['componentType']], A['count'], d).reshape(-1, 3).copy(); M[k] = M[k][:, :1]; s = M.tobytes(); b[d:d+len(s)] = s; n += int(k.sum())
    open(fn, 'wb').write(bytes(b)); return n
def tris(f, sauf=()):
    j, acc = charge(f); o, g = [], []
    for p in j['meshes'][0]['primitives']:
        nm = j['materials'][p['material']]['name']
        if nm in sauf: continue
        I = acc(p['indices']).reshape(-1, 3).astype(int); T = acc(p['attributes']['POSITION']).astype(float)[I]; o.append(T); g += [nm]*len(T)
    return np.concatenate(o), np.array(g)
def vus(T, yeux, n=900000, seed=1):      # triangles vus depuis des points de l'habitacle
    I = inter(T); rng = np.random.default_rng(seed); k = np.zeros(len(T), bool)
    for e in yeux: d = rng.normal(size=(n, 3)); d /= np.linalg.norm(d, axis=1)[:, None]; h = I.intersects_first(np.repeat(np.array(e, float)[None], n, 0), d); k[np.unique(h[h >= 0])] = True
    return k
def ombre(P, N, occ, n=72):
    I = inter(occ); sc = I._scene; rng = np.random.default_rng(3); A = np.zeros(len(P))
    for q in range(n): d = rng.normal(size=(len(P), 3)); d /= np.linalg.norm(d, axis=1)[:, None]; d = d+N*1.02; d /= np.linalg.norm(d, axis=1)[:, None]; o = P+N*.003+d*.0015; D = sc.run((o).astype('f4'), d.astype('f4'), query='DISTANCE')/I._scale; A += np.clip(D/.40, 0, 1)**.7
    return A/n
def ecrit(f, S):      # S : [(nom, V, N, U, AO)] triangles
    B = b''; bv, ac, pr, ma = [], [], [], []
    for nom, V, N, U, A in S:
        key = np.c_[np.round(V*5e4), np.round(N*200), np.round(U*8192)].astype(np.int64); _, f_, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); C = np.full((len(f_), 4), 255, np.uint8); C[:, 3] = np.clip(A[f_]*255, 0, 255); at = {}
        for a, t, ty, ct, nn in ((V[f_], '<f4', 'VEC3', 5126, 'POSITION'), (N[f_], '<f4', 'VEC3', 5126, 'NORMAL'), (U[f_]*[1, -1]+[0, 1], '<f4', 'VEC2', 5126, 'TEXCOORD_0'), (C, 'u1', 'VEC4', 5121, 'COLOR_0'), (inv.reshape(-1), '<u4', 'SCALAR', 5125, '')):
            a = np.ascontiguousarray(a).astype(t); d = a.tobytes(); bv.append(dict(buffer=0, byteOffset=len(B), byteLength=len(d), target=34962 if nn else 34963)); q = dict(bufferView=len(bv)-1, componentType=ct, count=len(a), type=ty)
            if nn == 'POSITION': q.update(min=a.min(0).tolist(), max=a.max(0).tolist())
            if nn == 'COLOR_0': q['normalized'] = True
            ac.append(q); B += d+b'\0'*(-len(d) % 4)
            if nn: at[nn] = len(ac)-1
            else: pr.append(dict(attributes=at, indices=len(ac)-1, material=len(ma)))
        ma.append(dict(name=nom))
    j = dict(asset=dict(version='2.0', generator='dzair-moto'), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name='v')], meshes=[dict(name='v', primitives=pr)], materials=ma, accessors=ac, bufferViews=bv, buffers=[dict(byteLength=len(B))]); s = json.dumps(j).encode(); s += b' '*(-len(s) % 4)
    open(f, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28+len(s)+len(B))+struct.pack('<I4s', len(s), b'JSON')+s+struct.pack('<I4s', len(B), b'BIN\0')+B)
def carte(h, sens, T, lo, hi, n):      # hauteur de la peau exterieure : sens 'y' vue de dessus (x, z), 'x' vue de cote (y, z)
    I = inter(T); a = np.linspace(lo[0], hi[0], n[0]); b = np.linspace(lo[1], hi[1], n[1]); A, Z = np.meshgrid(a, b, indexing='ij'); m = A.size
    o = np.c_[A.ravel(), np.full(m, 3.), Z.ravel()] if sens == 'y' else np.c_[np.full(m, 3.), A.ravel(), Z.ravel()]; d = np.tile([0, -1., 0] if sens == 'y' else [-1., 0, 0], (m, 1)); r = I.intersects_location(o, d, multiple_hits=False); H = np.full(m, np.nan); H[r[1]] = r[0][:, 1 if sens == 'y' else 0]; H = H.reshape(A.shape); from scipy.ndimage import distance_transform_edt; i = distance_transform_edt(np.isnan(H), return_distances=False, return_indices=True); H = H[tuple(i)]
    from scipy.interpolate import RegularGridInterpolator; return RegularGridInterpolator((a, b), H, bounds_error=False, fill_value=None)
def fait(v):
    q = G[v]; V, N, U, M, O, j = lit(q['don']); s, t = np.array(q['s']), np.array(q['t']); V = V*s+t; N = N/s; N /= np.maximum(1e-9, np.linalg.norm(N, axis=2))[:, :, None]; on = np.array(j['objs']); mn = np.array(j['mats']); c = V.mean(1)
    OB = lambda r: np.array([re.search(r, x) is not None for x in on])[O]; MA = lambda r: np.array([re.search(r, x) is not None for x in mn])[M]
    for f in ('h_', 'hp_'):
        if not os.path.exists(SAUVE+f+v+'.glb'): shutil.copy(PC+f'models/{f}{v}.glb', SAUVE+f+v+'.glb')
    seat = [float(x) for x in re.search(r'\b'+v+r' = \{L = [^}]*?seat = Vector3\(([-\d.]+), ([-\d.]+), ([-\d.]+)\), sc = ([\d.]+)', open(PC+'src/veh.gd').read()).groups()]
    if 'choix' in q: gar, vol, por = q['choix'](V, N, M, O, j, c)
    else: gar, vol, por = OB(q['garde']), OB(q['volant']), OB(q['porte'])
    jt = MA(q['jette']) if q.get('jette') else np.zeros(len(M), bool); haut = (c[:, 1] > q['haut']) & ~((c[:, 2] < q.get('zc', -.33)) & (np.abs(c[:, 0]) < .56) & (c[:, 1] < q['haut']+.13)) & ~vol & ~(OB(r'SEAT') if 'choix' not in q else q['sieges'](V, c)); mx = V[:, :, 1].max(1); haut |= (mx > q['haut']+np.where(np.abs(c[:, 0]) > .54, q.get('hc', .13), .13)) & ~(OB(r'SEAT') if 'choix' not in q else q['sieges'](V, c)); gar = (gar & ~jt & ~haut & ~vol); por = por & gar; vol = vol & ~jt
    # peau exterieure de la voiture : l'habitacle reste dessous
    E, eg = tris(SAUVE+f'h_{v}.glb', ('plate',)); Ep, epg = tris(SAUVE+f'hp_{v}.glb', ('plate',)); ext = np.concatenate([E[np.isin(eg, ['gl', 'pt'])], Ep[np.isin(epg, ['gl', 'pt'])]]); Hy = carte(0, 'y', ext, (-.8, -1.4), (.8, 1.6), (161, 301)); Hx = carte(0, 'x', np.concatenate([ext, ext*[-1, 1, 1]])[:, ::1], (.25, -1.2), (1.45, 1.5), (121, 271))
    def serre(P):      # sommets ramenes sous le pare-brise et a l'interieur des flancs
        P = P.copy(); y = Hy(np.c_[np.clip(P[:, 0], -.8, .8), P[:, 2]]); k = P[:, 2] < -.35; P[k, 1] = np.minimum(P[k, 1], y[k]-.014); x = Hx(np.c_[P[:, 1], P[:, 2]])-.030; P[:, 0] = np.clip(P[:, 0], -x, x); return P
    if q.get('volc') and vol.any():      # volant pris dans un autre modele, pose au meme endroit et dans le meme axe
        pass
    if vol.any() and (q.get('rv') or q.get('dv')):
        P = V[vol].reshape(-1, 3); m = (P.min(0)+P.max(0))/2; V[vol] = (V[vol]-m)*q.get('rv', 1.)+m+np.array(q.get('dv', (0, 0, 0)))
    V[gar] = serre(V[gar].reshape(-1, 3)).reshape(-1, 3, 3)
    # materiaux : ceux qui n'ont pas de texture sont regroupes par aspect
    J = {}; grp = np.zeros(len(M), int)-1; k = 0; noms = []
    for i, m in enumerate(mn):
        u = (M == i) & (gar | vol)
        if not u.any(): continue
        r = j['info'][m]; met = CAB(m); e = dict(c=[round(float(x), 4) for x in q.get('teinte', {}).get(m, r['c'])], ro=round(float(np.clip(r['ro'], .10 if met else .30, .95)), 3), me=1. if met else 0., src=m)
        if r.get('tr') and 'logan' in q['don'] : e['ro'] = 1.; e['me'] = 1.
        for a, suf in (('tc', ''), ('tn', '_n'), ('tr', '_r'), ('tm', '_m')):
            if r.get(a) and (a in ('tc', 'tn') or q.get('pbr')):
                im = Image.open(f"/tmp/don/{q['don']}/"+r[a]); nt = f'hi_{v}_{k}{suf}'
                if a == 'tc' and re.search(q.get('cut', r'^$'), m): im = im.convert('RGBA'); e['cut'] = 1
                elif a != 'tc' or im.mode == 'RGBA': im = im.convert('RGB')
                if a == 'tc' and q.get('retouche'): im = q['retouche'](im)
                if max(im.size) > 2048: im = im.resize((2048, 2048), Image.LANCZOS)
                im.save(PC+f'models/tex/{nt}.png'); e[a] = nt
        if 'tc' in e: e['c'] = [1., 1., 1.]
        if re.search(q.get('lum', r'^$'), m): e['lum'] = 1
        for o_, f_ in q.get('regle', {}).items():
            if re.search(o_, m): e.update(f_)
        J['i%d' % k] = e; grp[u] = k; k += 1
    occ = np.concatenate([V[gar], E[eg != 'gl'], Ep[epg != 'gl']]); res = {}
    cen = None
    if vol.any():
        P = V[vol].reshape(-1, 3); w = MA(q.get('jante', r'leather')) & vol & OB(r'WHEEL') if 'choix' not in q else vol; P = V[w].reshape(-1, 3); cen = (P.min(0)+P.max(0))/2; r = np.linalg.norm(P-cen, axis=1); R = P[r > np.quantile(r, .8)]; cen = (R.min(0)+R.max(0))/2; ew, ev = np.linalg.eigh(np.cov((R-R.mean(0)).T)); axe = ev[:, 0]*np.sign(ev[2, 0]); print('   volant', int(vol.sum()), 'triangles, centre', cen.round(4), 'axe', axe.round(3), 'rayon', round(float(np.ptp(R[:, 0])/2), 3))
    for pre, sel in (('hi_', gar & ~por), ('hj_', por), ('hv_', vol)):
        if not sel.any(): continue
        S = []
        for i in np.unique(grp[sel]): u = sel & (grp == i); P = V[u].reshape(-1, 3); n_ = N[u].reshape(-1, 3); S.append(('i%d' % i, P-(cen if pre == 'hv_' else 0), n_, U[u].reshape(-1, 2), ombre(P, n_, occ if pre != 'hv_' else np.concatenate([occ, V[vol]]))))
        if pre == 'hv_' and q.get('volc'): continue
        ecrit(PC+f'models/{pre}{v}.glb', S); print('  ', pre+v, int(sel.sum()), 'triangles', len(S), 'matieres')
    # ancien interieur : tout ce qui se voit du dedans, sous la ligne des vitres, sauf la tole et le verre
    yx = [(seat[0], seat[1]+.64*seat[3], seat[2]-.02), (-seat[0], 1.1, .05), (0, 1.0, -.25), (0, 1.05, .55), (-.45, .95, .75), (.45, .95, .75), (-.35, .75, -.25), (.35, .75, -.25), (0, .85, .1), (-.55, .9, -.15), (.55, .9, -.15), (-.55, .9, .75), (.55, .9, .75)]
    fl = q.get('sill', .955); nt = 0; A, ag = E.copy(), eg; Bp, bg = Ep.copy(), epg; dead = np.zeros(len(E), bool); deadp = np.zeros(len(Ep), bool)
    for tour in range(5):
        X = np.concatenate([E[~dead], Ep[~deadp]]); g = np.r_[eg[~dead], epg[~deadp]]; k = vus(X, yx, 500000, tour); cc = X.mean(1); hx = np.abs(cc[:, 0]); k &= ~np.isin(g, ['gl', 'pt', 'plate']) & (X[:, :, 1].max(1) < np.where(hx < .60, fl+.10*(cc[:, 2] < -.45)+.16*(cc[:, 2] > .15), np.where(cc[:, 2] < -.50, q.get('mont', .87), q.get('bord', .915)))) & (cc[:, 2] > -1.05) & (cc[:, 2] < q.get('arr', 1.30)) & (hx < .80) & (cc[:, 1] > q.get('bas', .18)) & ((cc[:, 2] > -.74) | (cc[:, 1] > .74) | ('bas' not in q)); n = int(k.sum()); na = int((~dead).sum()); ia = np.where(~dead)[0]; ib = np.where(~deadp)[0]; dead[ia[k[:na]]] = True; deadp[ib[k[na:]]] = True; nt += n
        if n < 30: break
    it = {}
    def ote(D, gs):
        o = [0]
        def f(T, g):
            if g == 'plate': return None
            a = o[0]; o[0] += len(T); return D[a:a+len(T)]
        return f
    a = ecrase(PC+f'models/h_{v}.glb', SAUVE+f'h_{v}.glb', ote(dead, eg)); b = ecrase(PC+f'models/hp_{v}.glb', SAUVE+f'hp_{v}.glb', ote(deadp, epg)); print('   ancien interieur :', a, '+', b, 'triangles retires')
    fn = PC+'carte/habitacles.json'; T = json.load(open(fn)) if os.path.exists(fn) else {}; T[v] = dict(mat=J, cpt=q.get('cpt'), gps=q.get('gps'), volant=[round(float(x), 4) for x in cen], axe=[round(float(x), 4) for x in axe]) if cen is not None else dict(mat=J, cpt=q.get('cpt'), gps=q.get('gps')); json.dump(T, open(fn, 'w'), indent=1)
def ajoute(v, L):      # vraies pieces (grilles a lamelles, touches) posees sur celles que le modele n'avait qu'en peinture : [(forme, centre mm, bascule, lacet, echelle)]
    import planches as pl
    MM = dict(pl.MV); MM[pl.SATIN] = ((.50, .50, .52), .28, .9, 0); MM[pl.PLAST] = ((.10, .10, .105), .5, 0, 0); MM[pl.NOIR] = ((.03, .03, .032), .18, 0, 0); MM[pl.CREUX] = ((.015, .015, .016), .8, 0, 0); MM[pl.ROUGE] = ((.75, .05, .04), .4, 0, 0); fn = PC+'carte/habitacles.json'; T = json.load(open(fn)); D = T[v]['mat']; j, acc = charge(PC+f'models/hi_{v}.glb'); S = []; B = {}
    for p in j['meshes'][0]['primitives']:
        I = acc(p['indices']).reshape(-1).astype(int); at = p['attributes']; S.append((j['materials'][p['material']]['name'], acc(at['POSITION']).astype(float)[I], acc(at['NORMAL']).astype(float)[I], acc(at['TEXCOORD_0']).astype(float)[I]*[1, -1]+[0, 1], acc(at['COLOR_0']).astype(float)[I][:, 3]/255))
    for (g, b), c, tx, ty, e in L:
        _, R = pl.repere(np.zeros(3), c, tx, ty); V, N, ao, I, m = pl.maille(g, [-x for x in b], b, .9, 26000); V = (V*np.array(e))@R.T.T if False else (V*np.array(e))@R+np.array(c, float); N = N@R
        for z in np.unique(m): t = I[m == z].reshape(-1); B.setdefault(z, []).append((V[t]/1000, N[t], ao[t]))
    for k_, (z, l) in enumerate(sorted(B.items())): col, ro, me, _ = MM[z]; nm = 'i%d' % (60+k_); D[nm] = dict(c=[round(float(x), 4) for x in (np.array(col)**2.2)], ro=ro, me=me, src='piece'); P, n, a = [np.concatenate([q[i] for q in l]) for i in range(3)]; S.append((nm, P, n, np.zeros((len(P), 2)), a))
    ecrit(PC+f'models/hi_{v}.glb', S); json.dump(T, open(fn, 'w'), indent=1); print('   pieces ajoutees :', sum(len(x[1])//3 for x in S[-len(B):]), 'triangles')
def autre_volant(v):      # le volant Renault de la Clio dans la Symbol (celui du modele portait le sigle Dacia) : memes matieres, sans le macaron rouge
    src = G[v]['volc']; q = G[src]; V, N, U, M, O, j = lit(q['don']); on = np.array(j['objs']); mn = np.array(j['mats']); fn = PC+'carte/habitacles.json'; T = json.load(open(fn)); H = T[src]; D = T[v]; ca, cb = np.array(H['axe']), np.array(D['axe']); k = np.array([re.search(r'^STEERING_WHEEL', x) is not None for x in on])[O] & ~np.array([re.search(r'parallax', x) is not None for x in mn])[M]; V = V[k]*q['s']+q['t']-H['volant']; N = N[k]; U = U[k]; M = M[k]
    a = np.arctan2(cb[1], cb[2])-np.arctan2(ca[1], ca[2]); c, s = np.cos(-a), np.sin(-a); R = np.array([[1, 0, 0], [0, c, -s], [0, s, c]]); V = V@R.T; N = N@R.T; S = []; occ = V
    for i in np.unique(M):
        m = mn[i]; e = next(dict(x) for x in H['mat'].values() if x['src'] == m); nm = 'i%d' % (40+len(S))
        if m == 'plastic_coloured_textured_fine': e['c'] = [.012, .012, .013]
        t = M == i; P = V[t].reshape(-1, 3); n = N[t].reshape(-1, 3); D['mat'][nm] = e; S.append((nm, P, n, U[t].reshape(-1, 2), ombre(P, n, occ)))
    ecrit(PC+f'models/hv_{v}.glb', S); json.dump(T, open(fn, 'w'), indent=1); print('   volant de', src, 'pose dans', v, len(V), 'triangles')
if __name__ == '__main__':
    for v in sys.argv[1:]:
        fait(v)
        if G[v].get('volc') in G: autre_volant(v)
        if v == 'p208': import planches as pl; ajoute(v, [(pl.aerateur(128, 30), (-88, 929, -481), 16, 4, (1, 1, 1)), (pl.aerateur(112, 30), (46, 929, -466), 16, 4, (1, 1, 1)), (pl.aerateur(62, 36), (-590, 938, -505), 14, -14, (1, 1, 1)), (pl.aerateur(66, 38), (602, 930, -545), 14, 14, (1, 1, 1)), (pl.climat('piano'), (30, 838, -452), 24, 3, (1, 1, 1))])
