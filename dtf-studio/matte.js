/**
 * Transparence des bords (trimap puis calcul de l'alpha). Fonctions pures.
 * Sur un fond de couleur connue B, un pixel de bord est un mélange C = a·F + (1 − a)·B : connaissant F (couleur de l'intérieur), a se calcule.
 * Là où F ressemble trop à B (noir sur noir), ce calcul est instable : on garde alors le bord géométrique.
 */
const ramp = (a, b, x) => { const t = Math.max(0, Math.min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
const around = (i, w, h, n) => { const x = i % w; return [x ? i - 1 : -1, x < w - 1 ? i + 1 : -1, i >= w ? i - w : -1, i < n - w ? i + w : -1]; };

/**
 * Affine alpha (bord géométrique, modifié sur place) à partir des couleurs d'origine.
 * out : couleurs déjà nettoyées à l'intérieur ; elles sont prolongées de reach pixels vers l'extérieur. barred(i) : pixel effacé à la demande.
 */
export function edgeAlpha(rgba, out, mask, alpha, w, h, { a: b, b: b2, type }, reach, inner, barred) {
  // Damier : le fond varie entre deux gris. On ne mesure que ce qui s'écarte de cet axe ; un dessin gris garde son bord géométrique.
  let axis = b2.map((v, e) => v - b[e]); const long = Math.hypot(...axis); axis = long > 8 ? axis.map(v => v / long) : null;
  const gain = type === 'noir' || type === 'uni' ? 1.8 : 2.2, mid = gain > 2 ? 0.55 : 0.5; // fond coloré : la compression JPEG y étale les couleurs, le bord est tenu plus serré
  const n = w * h, hit = new Uint8Array(n); // 1 = bord intérieur, 2 = bord extérieur : la zone inconnue du trimap
  let front = [];
  for (let i = 0; i < n; i++) if (mask[i]) for (const j of around(i, w, h, n)) if (j >= 0 && !mask[j]) { front.push(i); hit[i] = 1; break; }
  const seeds = front;
  for (let s = 1; s < inner && front.length; s++) { const next = []; for (const i of front) for (const j of around(i, w, h, n)) if (j >= 0 && mask[j] && !hit[j]) { hit[j] = 1; next.push(j); } front = next; }
  const band = []; // extérieur : la couleur de l'intérieur y est prolongée, pour ne laisser aucune frange du fond
  front = seeds;
  for (let s = 0; s < reach && front.length; s++) {
    const next = [];
    for (const i of front) for (const j of around(i, w, h, n)) if (j >= 0 && !mask[j] && !hit[j] && !barred(j)) { hit[j] = 2; next.push(j); band.push(j); for (let e = 0; e < 3; e++) out[j * 4 + e] = out[i * 4 + e]; }
    front = next;
  }
  let changed = 0;
  const solve = i => {
    const q = i * 4; let dot = 0, len = 0, fa = 0, ca = 0;
    if (axis) for (let e = 0; e < 3; e++) { fa += (out[q + e] - b[e]) * axis[e]; ca += (rgba[q + e] - b[e]) * axis[e]; }
    for (let e = 0; e < 3; e++) { const v = axis ? axis[e] : 0, f = out[q + e] - b[e] - fa * v; dot += (rgba[q + e] - b[e] - ca * v) * f; len += f * f; }
    const sure = ramp(55, 110, Math.sqrt(len));
    if (!sure) return;
    const a = Math.max(0, Math.min(1, (dot / len - mid) * gain + 0.5)) * 255, v = Math.round(alpha[i] + (a - alpha[i]) * sure);
    if (v !== alpha[i]) { alpha[i] = v; changed++; }
  };
  for (let i = 0; i < n; i++) if (hit[i] === 1) solve(i);
  for (const i of band) solve(i);
  return changed;
}

/**
 * Lueur ou fumée posée sur un fond uni : elle naît du fond sans aucun bord franc. Gardée telle quelle, elle emporterait un disque de la couleur du fond.
 * Elle devient réellement translucide : couleur pleine, transparence variable. solid(i) : objet reconnu, jamais touché. Rend le nombre de pixels.
 */
export function glow(rgba, out, mask, alpha, an, b, w, h, scale, solid) {
  const { R, G, B, dist } = an, n = w * h, u = Math.sqrt(n) / 1000, veil = new Uint8Array(n), most = Math.max(2, 9 / scale), g = Math.max(2, Math.round(scale));
  const smooth = i => { const x = i % w; for (const j of [x >= g ? i - g : i, x < w - g ? i + g : i, i >= g * w ? i - g * w : i, i < n - g * w ? i + g * w : i]) if (Math.max(Math.abs(R[i] - R[j]), Math.abs(G[i] - G[j]), Math.abs(B[i] - B[j])) > most * g) return false; return true; };
  let front = [];
  for (let i = 0; i < n; i++) if (mask[i] && !solid(i) && smooth(i)) for (const j of around(i, w, h, n)) if (j >= 0 && !mask[j]) { veil[i] = 1; front.push(i); break; }
  while (front.length) { const next = []; for (const i of front) for (const j of around(i, w, h, n)) if (j >= 0 && mask[j] && !veil[j] && !solid(j) && dist[j] >= dist[i] - 2 && smooth(j)) { veil[j] = 1; next.push(j); } front = next; }
  // Par morceau : assez grand, coloré, et dont le bord avec le fond est fondu presque partout.
  const seen = new Int32Array(n), stack = []; let id = 0, total = 0;
  for (let s = 0; s < n; s++) if (veil[s] && !seen[s]) {
    const part = [s]; seen[s] = ++id; stack.push(s);
    let rich = 0, soft = 0, edge = 0, top = 0; const hist = new Uint32Array(256);
    while (stack.length) { const i = stack.pop(); hist[dist[i]]++; const t = Math.max(R[i], G[i], B[i]); rich += t ? (t - Math.min(R[i], G[i], B[i])) / t : 0; for (const j of around(i, w, h, n)) if (j >= 0 && veil[j] && !seen[j]) { seen[j] = id; stack.push(j); part.push(j); } else if (j >= 0 && !veil[j]) { edge++; if (!mask[j]) soft++; } }
    let k = 0, v = 255; while (v > 0 && (k += hist[v]) < part.length * 0.01) v--; top = v;
    if (part.length < 5000 * u * u || top < 60 || rich < part.length * 0.22 || soft < edge * 0.5) continue;
    for (const i of part) {
      const a = Math.min(1, dist[i] / top), q = i * 4; // même teinte, à pleine force ; bornée pour ne jamais diviser par presque rien
      const f = 1 / Math.max(0.12, a);
      for (let e = 0; e < 3; e++) out[q + e] = b[e] + ([R, G, B][e][i] - b[e]) * f;
      alpha[i] = Math.round(255 * a); total++;
    }
  }
  return total;
}
