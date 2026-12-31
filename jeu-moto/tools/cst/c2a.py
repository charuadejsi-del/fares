# Constantine 2a : hauteur des tabliers des ponts du modele (faces tournees vers le haut), une grille de 1 m par ouvrage.
from base import *; from glbr import Glb
g = Glb(os.environ.get('CST_GLB', '/home/claude/cst/src/constantine.glb'))
BR = ('el_kantara', 'sidi_mcid', 'sidi_rached', 'salah_bey', 'pont_des_chutes', 'pont_du_diable', 'ponts_secondaires')
rng = np.random.default_rng(1); out = {}
for br in BR:
    Q = []; A = []
    for nd in g.nodes(lambda n: n.startswith(br)):
        for mat, P, I, _ in g.tris(nd):
            a, b, c = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]; n = np.cross(b - a, c - a); ar = np.linalg.norm(n, axis=1) / 2; ok = (ar > 1e-6) & (n[:, 1] / np.maximum(2 * ar, 1e-9) > 0.92)
            a, b, c, ar = a[ok], b[ok], c[ok], ar[ok]; k = np.maximum(1, np.ceil(ar / 0.08)).astype(int); t = np.repeat(np.arange(len(ar)), k); u = rng.random(len(t)); v = rng.random(len(t)); f = u + v > 1; u[f] = 1 - u[f]; v[f] = 1 - v[f]
            Q.append(a[t] + (b[t] - a[t]) * u[:, None] + (c[t] - a[t]) * v[:, None]); A.append(P)
    Q = np.vstack(Q); A = np.vstack(A); i0, j0 = int(Q[:, 2].min() - Z0) - 1, int(Q[:, 0].min() - X0) - 1; H = np.full((int(Q[:, 2].max() - Z0) - i0 + 3, int(Q[:, 0].max() - X0) - j0 + 3), -1e9, 'f4')
    np.maximum.at(H, (np.int32(Q[:, 2] - Z0) - i0, np.int32(Q[:, 0] - X0) - j0), Q[:, 1].astype('f4'))
    c = A[:, [0, 2]].mean(0); _, _, vt = np.linalg.svd(A[::5, [0, 2]] - c, full_matrices=False)      # grand axe de l'ouvrage
    out[br + '_h'] = H; out[br + '_o'] = np.array([i0, j0]); out[br + '_axe'] = np.r_[c, vt[0]]; print(br, H.shape, int((H > -1e8).sum()))
np.savez_compressed(W + 'tabliers.npz', **out)
# emprise au sol des monuments du modele : les rues qui passent dessous sont retirees, les immeubles n'y sont pas poses
import pickle
from shapely.geometry import Polygon; from shapely.ops import unary_union
MON = ('theatre_regional', 'grande_poste', 'grand_hotel_cirta', 'hotel_de_ville', 'palais_culture_al_khalifa', 'gare_de_constantine', 'mosquee_emir_abdelkader', 'universite_emir_abdelkader', 'monument_aux_morts', 'telecabine_stations', 'esplanade_emir_abdelkader', 'monument_aux_morts_esplanade', 'minarets_emir_abdelkader', 'statue_empereur_constantin', 'victoire_ailee')
F = {}
for nd in g.nodes(lambda n: n in MON):
    T = []
    for _, P, I, _ in g.tris(nd):
        for a, b, c in I[::3]:
            t = Polygon([P[a, [0, 2]], P[b, [0, 2]], P[c, [0, 2]]])
            if t.area > 0.05: T.append(t)
    F[nd['name']] = unary_union(T).buffer(0.3).buffer(-0.3)
pickle.dump(F, open(W + 'monuments.pkl', 'wb')); print('emprises de monuments', len(F))
