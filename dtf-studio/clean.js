/**
 * Nettoyage avant impression, toujours réversible : il travaille sur une copie du détourage. Fonction pure.
 * level : '' (rien) · 'residue' (restes et particules non imprimables) · 'strong' (aussi les débris de texture détachés du dessin)
 * edges : 'natural' (transparences d'origine) · 'clean' (voile presque invisible retiré, presque opaque rendu opaque) · 'solid' (aucun pixel semi-transparent)
 * mm : diamètre de la plus petite particule imprimable · dpi : résolution réelle à la taille d'impression
 */
import { components, distanceIn } from './engine.js';

export function tidy(px, w, h, { level = '', edges = 'natural', mm = 0.4, dpi = 300, object = () => 0, spare = () => false } = {}) {
  const n = w * h, made = { specks: 0, debris: 0, softened: 0 };
  if (edges !== 'natural') for (let p = 3; p < n * 4; p += 4) {
    const a = px[p];
    if (!a || a === 255) continue;
    const v = edges === 'solid' ? (a >= 128 ? 255 : 0) : a < 20 ? 0 : a > 235 ? 255 : Math.round((a - 20) / 215 * 255);
    if (v !== a) { px[p] = v; made.softened++; }
  }
  if (!level) return made;
  const mask = new Uint8Array(n);
  for (let i = 0; i < n; i++) mask[i] = px[i * 4 + 3] > 40 ? 1 : 0;
  const c = components(mask, w, h, 1), m = c.count + 1, u = Math.sqrt(n) / 1000, least = Math.PI * (mm / 25.4 * dpi / 2) ** 2, drop = new Uint8Array(m);
  // Trop petit pour tenir sur le tissu, et loin de tout : un point sur un « i » ou une virgule reste avec sa lettre.
  const main = new Uint8Array(n); for (let i = 0; i < n; i++) main[i] = c.labels[i] && c.area[c.labels[i]] >= least * 2.5 ? 1 : 0;
  const away = distanceIn(main, w, h, 0), near = new Uint8Array(m), held = new Uint8Array(m), reach = Math.min(250, 5 * u * 3);
  for (let i = 0; i < n; i++) { const l = c.labels[i]; if (l) { if (away[i] <= reach) near[l] = 1; if (spare(i)) held[l] = 1; } }
  for (let l = 1; l < m; l++) if (c.area[l] < least && !near[l] && !held[l]) { drop[l] = 1; made.specks++; }
  if (level === 'strong') {
    // Débris : morceau détaché, déchiqueté et terne. Une lettre, un pétale, une étoile ou une goutte sont pleins, nets ou colorés.
    const rim = new Int32Array(m), seen = new Float64Array(m), rich = new Float64Array(m), light = new Float64Array(m), x0 = new Int32Array(m).fill(w), x1 = new Int32Array(m), y0 = new Int32Array(m).fill(h), y1 = new Int32Array(m);
    for (let y = 0, i = 0; y < h; y++) for (let x = 0; x < w; x++, i++) {
      const l = c.labels[i]; if (!l) continue;
      if (!x || !y || x === w - 1 || y === h - 1 || !mask[i - 1] || !mask[i + 1] || !mask[i - w] || !mask[i + w]) rim[l]++;
      const q = i * 4, top = Math.max(px[q], px[q + 1], px[q + 2]); seen[l] += object(i); light[l] += top; rich[l] += top ? (top - Math.min(px[q], px[q + 1], px[q + 2])) / top : 0;
      if (x < x0[l]) x0[l] = x; if (x > x1[l]) x1[l] = x; if (y < y0[l]) y0[l] = y; if (y > y1[l]) y1[l] = y;
    }
    // Un signe de texte a des voisins de même hauteur sur sa ligne.
    const small = [];
    for (let l = 1; l < m; l++) if (!drop[l] && c.area[l] < 2600 * u * u) small.push(l);
    const tall = l => y1[l] - y0[l] + 1, inText = l => small.filter(k => k !== l && Math.abs(tall(k) - tall(l)) < 0.22 * tall(l) && Math.abs(y0[k] + y1[k] - y0[l] - y1[l]) < 0.5 * tall(l) && Math.max(x0[k], x0[l]) - Math.min(x1[k], x1[l]) < 2.2 * tall(l)).length >= 2;
    // Un ornement est symétrique ; une salissure ne l'est jamais.
    const even = l => { let both = 0, one = 0; for (let y = y0[l]; y <= y1[l]; y += 2) for (let x = x0[l]; x <= x1[l]; x += 2) { const a = c.labels[y * w + x] === l, b = c.labels[y * w + x0[l] + x1[l] - x] === l; if (a && b) both++; if (a || b) one++; } return both > one * 0.55; };
    for (const l of small) {
      const a = c.area[l], ragged = rim[l] * rim[l] / (4 * Math.PI * a), full = a / ((x1[l] - x0[l] + 1) * tall(l));
      if (!held[l] && seen[l] < a * 0.3 && ragged > 2.4 && full < 0.62 && light[l] < a * 110 && rich[l] < a * 0.45 && !inText(l) && !even(l)) { drop[l] = 1; made.debris++; }
    }
  }
  if (made.specks || made.debris) for (let i = 0; i < n; i++) if (drop[c.labels[i]]) px[i * 4 + 3] = 0;
  return made;
}
