/**
 * Faux fond transparent : reconnaît le motif du damier dans l'image d'origine, pas seulement ses deux gris.
 * Fonction pure. Rend { data (0..1), w, h, cell } : part de motif autour de chaque pixel ; null si aucun motif régulier.
 */
import { boxBlur, components } from './engine.js';

export function checkerMap({ data, w, h }, bg) {
  const n = w * h, lum = i => 0.299 * data[i] + 0.587 * data[i + 1] + 0.114 * data[i + 2], of = c => 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2];
  const lo = Math.min(of(bg.a), of(bg.b)), hi = Math.max(of(bg.a), of(bg.b)), mid = (lo + hi) / 2, gap = Math.max(12, hi - lo);
  const v = new Float32Array(n), grey = new Uint8Array(n);
  for (let i = 0; i < n; i++) { const q = i * 4; v[i] = lum(q); grey[i] = Math.max(data[q], data[q + 1], data[q + 2]) - Math.min(data[q], data[q + 1], data[q + 2]) <= 26 && v[i] > lo - gap * 0.45 && v[i] < hi + gap * 0.3 ? 1 : 0; }
  // Taille d'un carreau : nombre de changements de ton le long des bords de l'image.
  const sizes = [];
  const walk = (start, step, count) => { let turns = 0, last = -1; for (let k = 0; k < count; k++) { const i = start + k * step; if (!grey[i] || Math.abs(v[i] - mid) < gap * 0.15) continue; const s = v[i] > mid ? 1 : 0; if (s !== last && last >= 0) turns++; last = s; } if (turns > 7) sizes.push(count / (turns + 1)); };
  for (let k = 1; k < h * 0.05; k++) { walk(k * w, 1, w); walk((h - 1 - k) * w, 1, w); }
  for (let k = 1; k < w * 0.05; k++) { walk(k, w, h); walk(w - 1 - k, w, h); }
  if (sizes.length < 6) return null;
  const cell = sizes.sort((p, q) => p - q)[sizes.length * 0.35 | 0], r = Math.max(2, Math.round(cell * 1.15));
  if (cell > Math.min(w, h) * 0.12) return null;
  // Autour d'un pixel de damier : surtout du gris, les deux tons en parts voisines, et un ton opposé à un carreau de là, dans les deux sens.
  const part = test => { const o = new Uint8Array(n); for (let i = 0; i < n; i++) o[i] = test(i) ? 255 : 0; return boxBlur(o, w, h, r, 1); }, c = Math.max(1, Math.round(cell));
  const all = part(i => grey[i]), dark = part(i => grey[i] && v[i] < mid - gap * 0.12), pale = part(i => grey[i] && v[i] > mid + gap * 0.12), out = new Float32Array(n);
  const flips = (i, j) => j >= 0 && j < n && grey[i] && grey[j] && (v[i] > mid) !== (v[j] > mid), across = part(i => (i % w >= c && flips(i, i - c)) || (i % w < w - c && flips(i, i + c))), down = part(i => flips(i, i - c * w) || flips(i, i + c * w));
  for (let i = 0; i < n; i++) if (grey[i] && all[i] > 90) {
    const both = Math.min(dark[i], pale[i]) / all[i], turn = Math.min(across[i], down[i]) / all[i];
    out[i] = Math.min(1, Math.max(0, (both - 0.12) / 0.12)) * Math.min(1, Math.max(0, (turn - 0.45) / 0.2));
  }
  return { data: out, w, h, cell };
}

/**
 * Liseré blanc posé sur un damier : même blanc que les carreaux clairs. Le long d'un liseré, le bord du dessin est blanc partout ;
 * contre un damier nu, il ne l'est qu'une fois sur deux. Décidé élément par élément (lettre, cadre, étoile), puis tracé régulier.
 * Rend une carte 0..1 à la taille de la source, ou null.
 */
export function whiteRim({ data, w, h }, bg, pattern) {
  const n = w * h, of = c => 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2], lo = Math.min(of(bg.a), of(bg.b)), hi = Math.max(of(bg.a), of(bg.b)), gap = hi - lo;
  if (hi < 215 || gap < 25) return null;
  const art = new Uint8Array(n), white = new Uint8Array(n);
  for (let i = 0; i < n; i++) {
    const q = i * 4, top = Math.max(data[q], data[q + 1], data[q + 2]), low = Math.min(data[q], data[q + 1], data[q + 2]), v = 0.299 * data[q] + 0.587 * data[q + 1] + 0.114 * data[q + 2];
    if (pattern.data[i] < 0.3 && (top - low > 70 || top < lo - gap * 0.7)) art[i] = 1;
    else if (v > hi - gap * 0.4 && top - low < 60) white[i] = 1;
  }
  const c = components(art, w, h, 1), most = Math.min(14, Math.max(4, Math.round(pattern.cell * 1.6))), all = new Int32Array((c.count + 1) * (most + 1)), lit = new Int32Array(all.length);
  // Chaque pixel voisin est rattaché à l'élément le plus proche, anneau par anneau.
  const owner = c.labels.slice(), step = new Uint8Array(n);
  let front = [];
  for (let i = 0; i < n; i++) if (owner[i] && c.area[owner[i]] < 6) owner[i] = 0; else if (owner[i]) front.push(i);
  for (let k = 1; k <= most; k++) {
    const next = [];
    for (const i of front) {
      const x = i % w, near = [x ? i - 1 : -1, x < w - 1 ? i + 1 : -1, i - w, i + w]; if (k % 2 === 0) near.push(x ? i - w - 1 : -1, x < w - 1 ? i - w + 1 : -1, x ? i + w - 1 : -1, x < w - 1 ? i + w + 1 : -1);
      for (const j of near) if (j >= 0 && j < n && !owner[j]) { owner[j] = owner[i]; step[j] = k; next.push(j); const s = owner[i] * (most + 1) + k; all[s]++; if (white[j]) lit[s]++; }
    }
    front = next;
  }
  const thick = new Uint8Array(c.count + 1);
  let any = false;
  for (let l = 1; l <= c.count; l++) {
    const share = k => { const s = l * (most + 1) + k; return all[s] ? lit[s] / all[s] : 0; };
    let k = 2; while (k <= most && share(k) >= 0.74) k++;
    if (k >= 4) { thick[l] = k - 1; any = true; }
  }
  // Un visuel à liseré en a sur la plupart de ses éléments ; quelques taches bordées de blanc par hasard ne comptent pas.
  let some = 0, total = 0;
  for (let l = 1; l <= c.count; l++) if (c.area[l] > pattern.cell * pattern.cell * 0.6) { total++; if (thick[l]) some++; }
  if (!any || some < 4 || some < total * 0.4) return null;
  const map = new Uint8Array(n), out = new Float32Array(n);
  for (let i = 0; i < n; i++) map[i] = step[i] && step[i] <= thick[owner[i]] ? 255 : art[i] && thick[owner[i]] ? 255 : 0;
  boxBlur(map, w, h, 1, 1);
  for (let i = 0; i < n; i++) out[i] = map[i] / 255;
  return { data: out, w, h };
}
