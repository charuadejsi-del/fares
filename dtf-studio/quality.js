/**
 * Contrôle qualité automatique : chaque ligne est mesurée sur l'image finale, jamais supposée. Fonctions pures.
 * Une ligne : { id, state: 'ok' | 'look' | 'info', value, box? } ; box (pixels de l'image finale) montre où regarder.
 */
import { components, distanceIn } from './engine.js';
import { shrink } from './restore.js';

const lum = (r, g, b) => 0.299 * r + 0.587 * g + 0.114 * b;

/**
 * cut : détourage sans finition · out : résultat final · big : image agrandie avant détourage · source : image d'origine { data, w, h }
 * dressedBlack : textile noir, les noirs manquent exprès · object(i) : probabilité d'objet reconnu, ou null · erased(i) : effacé à la demande · keepBg : fond gardé volontairement · tile : pas des tuiles de l'IA en pixels finals, 0 sans IA
 */
export function inspect({ cut, out, big, w, h, source, bg, object = null, erased = () => false, keepBg = false, tile = 0, dressedBlack = false, ai = '' }) {
  const n = w * h, u = Math.sqrt(n) / 1000, list = [], add = (id, state, value, box) => list.push({ id, state, value, box });
  let clear = 0, semi = 0; for (let p = 3; p < n * 4; p += 4) { const a = out[p]; if (a === 0) clear++; else if (a > 12 && a < 243) semi++; }
  if (keepBg) add('kept', 'info'); else add('alpha', clear > n * 0.005 ? 'ok' : 'look', clear / n);
  const ratio = Math.abs(w / h / (source.w / source.h) - 1); add('ratio', ratio < 0.002 ? 'ok' : 'look', ratio);
  if (!keepBg && clear) {
    add('semi', semi < n * 0.03 ? 'ok' : 'look', semi / n);
    // Fond résiduel : pixels opaques de la couleur du fond, collés au bord d'une matière claire (halo).
    if (bg.type !== 'photo' && bg.type !== 'transparent') {
      const solid = new Uint8Array(n); for (let i = 0; i < n; i++) solid[i] = cut[i * 4 + 3] > 127 ? 1 : 0;
      const d = distanceIn(solid, w, h, 1), far = Math.max(3, Math.round(3 * u)); let edge = 0, halo = 0;
      for (let y = far; y < h - far; y++) for (let x = far; x < w - far; x++) {
        const i = y * w + x; if (d[i] !== 3) continue;
        const q = i * 4, own = Math.max(Math.abs(cut[q] - bg.a[0]), Math.abs(cut[q + 1] - bg.a[1]), Math.abs(cut[q + 2] - bg.a[2])); let inner = 0;
        for (const s of [-far, far, -far * w, far * w]) if (solid[i + s]) { const p = (i + s) * 4; inner = Math.max(inner, Math.abs(cut[p] - bg.a[0]), Math.abs(cut[p + 1] - bg.a[1]), Math.abs(cut[p + 2] - bg.a[2])); }
        if (inner > 110) { edge++; if (own < 34) halo++; }
      }
      if (edge > 200) add('halo', halo < edge * 0.09 ? 'ok' : 'look', halo / edge);
    }
    // Trous : cœur d'un objet reconnu devenu transparent.
    if (object) {
      const hole = new Uint8Array(n); let core = 0;
      for (let i = 0; i < n; i++) if (object(i) > 0.9) { core++; if (cut[i * 4 + 3] < 40 && !erased(i)) hole[i] = 1; }
      const c = components(hole, w, h, 1); let most = 0, sum = 0; for (let l = 1; l <= c.count; l++) if (c.area[l] > 60 * u * u) { sum += c.area[l]; if (!most || c.area[l] > c.area[most]) most = l; }
      if (core > n * 0.002) add('holes', sum < core * 0.004 ? 'ok' : 'look', sum / core, most ? boxOf(c.labels, most, w, h) : undefined);
    }
    // Petits éléments nets de l'image d'origine : lettres, points, pétales. Sont-ils toujours là ?
    if (bg.type !== 'photo' && bg.type !== 'transparent') {
      const { data, w: sw, h: sh } = source, m = sw * sh, sharp = new Uint8Array(m), away = i => Math.min(...[bg.a, bg.b].map(k => Math.max(Math.abs(data[i * 4] - k[0]), Math.abs(data[i * 4 + 1] - k[1]), Math.abs(data[i * 4 + 2] - k[2]))));
      for (let i = 0; i < m; i++) sharp[i] = away(i) > 90 ? 1 : 0;
      const c = components(sharp, sw, sh, 1), kept = new Int32Array(c.count + 1), gone = new Uint8Array(c.count + 1), fx = w / sw, fy = h / sh;
      for (let i = 0; i < m; i++) { const l = c.labels[i]; if (!l) continue; const j = Math.min(h - 1, Math.round(((i / sw | 0) + 0.5) * fy)) * w + Math.min(w - 1, Math.round((i % sw + 0.5) * fx)); if (out[j * 4 + 3] > 100) kept[l]++; if (erased(j)) gone[l] = 1; }
      let all = 0, lost = 0, worst = 0; for (let l = 1; l <= c.count; l++) if (c.area[l] >= 6 && !gone[l]) { all++; if (kept[l] < c.area[l] * 0.3) { lost++; if (!worst || c.area[l] > c.area[worst]) worst = l; } }
      if (all) { const b = worst ? boxOf(c.labels, worst, sw, sh) : null; add('small', lost <= Math.max(2, all * 0.015) ? 'ok' : 'look', [all - lost, all], b ? { x0: b.x0 * fx, x1: b.x1 * fx, y0: b.y0 * fy, y1: b.y1 * fy } : undefined); }
    }
  }
  if (!keepBg && bg.type === 'noir' && !object && !dressedBlack) add('light', 'look');
  // Agrandissement : réduit à la taille d'origine, redonne-t-il l'original ? Zone la plus éloignée comprise.
  if (w > source.w * 1.05) {
    const low = shrink(big, w, h, source.w, source.h), { data, w: sw, h: sh } = source, g = Math.max(8, Math.round(Math.sqrt(sw * sh) / 40)), gw = Math.ceil(sw / g), cell = new Float32Array(gw * Math.ceil(sh / g)), many = new Int32Array(cell.length);
    for (let i = 0, o = 0; i < sw * sh; i++, o += 3) { const k = ((i / sw | 0) / g | 0) * gw + ((i % sw) / g | 0); cell[k] += Math.abs(lum(low[o] - data[i * 4], low[o + 1] - data[i * 4 + 1], low[o + 2] - data[i * 4 + 2])); many[k]++; }
    let top = 0, sum = 0; for (let k = 0; k < cell.length; k++) { cell[k] /= Math.max(1, many[k]); sum += cell[k]; if (cell[k] > cell[top]) top = k; }
    add('faithful', cell[top] < 14 ? 'ok' : 'look', [sum / cell.length / 255, cell[top] / 255], { x0: (top % gw) * g * w / sw, x1: ((top % gw) + 1) * g * w / sw, y0: (top / gw | 0) * g * h / sh, y1: ((top / gw | 0) + 1) * g * h / sh });
    add('upscale', ai ? 'ok' : 'info', ai);
  }
  // Raccords : une couture marque toute la colonne. On compte les lignes où le pixel saute à cet endroit précis,
  // et on compare à des colonnes distantes de 8 pixels d'origine : la grille du JPEG, elle, marque toutes celles-là.
  if (tile) {
    const f = w / source.w, jumps = X => { let k = 0; for (let y = 1; y < h; y += 2) { const p = (y * w + X) * 4 + 1, d = s => Math.abs(big[p + s * 4] - big[p + s * 4 - 4]); if (d(0) > Math.max(d(-2), d(2)) + 2) k++; } return k; };
    let on = 0, off = 0; for (let x = tile; x < w - 20 * f; x += tile) { const X = Math.round(x); on += jumps(X); for (const s of [-16, -8, 8, 16]) off += jumps(Math.round(x + s * f)) / 4; }
    const value = (on + h * 0.01) / (off + h * 0.01); add('seams', value < 1.6 ? 'ok' : 'look', value);
  }
  // Couleurs : zones brûlées ou bouchées par rapport au détourage.
  let seen = 0, burnt = 0, shut = 0, moved = 0;
  for (let i = 0; i < n; i += 5) { const p = i * 4; if (cut[p + 3] < 250) continue; seen++; const a = Math.min(cut[p], cut[p + 1], cut[p + 2]), b = Math.min(out[p], out[p + 1], out[p + 2]), c = Math.max(cut[p], cut[p + 1], cut[p + 2]), e = Math.max(out[p], out[p + 1], out[p + 2]); if (b >= 252 && a < 236 && a > 120) burnt++; if (e <= 8 && c > 34) shut++; moved += Math.abs(lum(out[p] - cut[p], out[p + 1] - cut[p + 1], out[p + 2] - cut[p + 2])); }
  if (seen) add('tones', burnt + shut < seen * 0.02 ? 'ok' : 'look', [burnt / seen, shut / seen, moved / seen / 255]);
  return list;
}

function boxOf(labels, l, w, h) { let x0 = w, x1 = 0, y0 = h, y1 = 0; for (let i = 0; i < labels.length; i++) if (labels[i] === l) { const x = i % w, y = i / w | 0; if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; } return { x0, x1, y0, y1 }; }

/** Relit le PNG produit : vraie transparence, dimensions, 300 DPI, profil sRGB. */
export function readPng(png) {
  const v = new DataView(png.buffer, png.byteOffset, png.byteLength), out = { w: v.getUint32(16), h: v.getUint32(20), bits: png[24], alpha: png[25] === 6, dpi: 0, srgb: false };
  for (let p = 8; p < png.length;) { const len = v.getUint32(p), type = String.fromCharCode(...png.subarray(p + 4, p + 8)); if (type === 'pHYs' && png[p + 16] === 1) out.dpi = Math.round(v.getUint32(p + 8) * 0.0254); if (type === 'sRGB') out.srgb = true; if (type === 'IDAT') break; p += len + 12; }
  return out;
}
