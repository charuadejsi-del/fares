/**
 * Finition d'un visuel détouré : relief des lettres, liseré des cadres photo, contour autocollant.
 * Fonctions pures. Rien n'est inventé ni redessiné : photos, visages et textes restent ceux de l'image.
 */
import { boxBlur, components, distanceIn } from './engine.js';

/** Aplats de couleur vive (lettres, chiffres), hors personnages et logos. Rend des étiquettes et la liste des zones. */
function flats(px, w, h, skip, frames, u) {
  const framed = i => { const x = i % w, y = i / w | 0; return frames.some(f => x >= f.x0 && x < f.x1 && y >= f.y0 && y < f.y1); };
  const n = w * h, label = new Int32Array(n), zones = [null], stack = new Int32Array(n), step = Math.max(3, Math.round(1.4 * u));
  const calm = i => { for (const j of [i - 2, i + 2, i - 2 * w, i + 2 * w]) if (j < 0 || j >= n || Math.max(Math.abs(px[i * 4] - px[j * 4]), Math.abs(px[i * 4 + 1] - px[j * 4 + 1]), Math.abs(px[i * 4 + 2] - px[j * 4 + 2])) > 14) return false; return true; };
  for (let y = step; y < h - step; y += step) for (let x = step; x < w - step; x += step) {
    const s = y * w + x;
    if (label[s] || px[s * 4 + 3] < 250 || skip(s) || !calm(s)) continue;
    const r = px[s * 4], g = px[s * 4 + 1], b = px[s * 4 + 2], top = Math.max(r, g, b), sat = (top - Math.min(r, g, b)) / Math.max(1, top);
    if (top < 70 || sat < 0.45 || (top < 150 && framed(s))) continue; // dans une photo sombre, un flou n'est pas une lettre
    const id = zones.length; let size = 0, k = 0, x0 = w, x1 = 0, y0 = h, y1 = 0; stack[k++] = s; label[s] = id;
    const add = j => { if (!label[j] && px[j * 4 + 3] >= 250 && Math.max(Math.abs(px[j * 4] - r), Math.abs(px[j * 4 + 1] - g), Math.abs(px[j * 4 + 2] - b)) <= 46) { label[j] = id; stack[k++] = j; } };
    let quiet = 0; const sum = [0, 0, 0], sq = [0, 0, 0];
    while (k) {
      const i = stack[--k], X = i % w, Y = i / w | 0; size++;
      if (X < x0) x0 = X; if (X > x1) x1 = X; if (Y < y0) y0 = Y; if (Y > y1) y1 = Y;
      if ((X & 3) === 0 && (Y & 3) === 0 && calm(i)) quiet += 16;
      for (let e = 0; e < 3; e++) { const c = px[i * 4 + e]; sum[e] += c; sq[e] += c * c; }
      if (X) add(i - 1); if (X < w - 1) add(i + 1); if (Y) add(i - w); if (Y < h - 1) add(i + w);
    }
    const spread = Math.sqrt(Math.max(...sum.map((v, e) => sq[e] / size - (v / size) ** 2)));
    zones.push({ id, size, spread, x0, x1, y0, y1, ok: size > 180 * u * u && quiet > size * 0.6 && spread < 15.6 }); // une lettre est d'une seule couleur ; l'herbe, non
  }
  return { label, zones };
}

/** Relief brillant : la lettre est éclairée comme si elle était bombée, lumière en haut à gauche. */
function emboss(px, w, h, skip, frames, u) {
  const { label, zones } = flats(px, w, h, skip, frames, u), n = w * h, inside = new Uint8Array(n);
  let any = 0;
  for (let i = 0; i < n; i++) if (zones[label[i]]?.ok) { inside[i] = 1; any++; }
  if (!any) return 0;
  // Petits trous de compression refermés, puis bords égalisés : un relief sans cratère.
  const c = components(inside, w, h, 0), soft = new Uint8Array(n);
  for (let i = 0; i < n; i++) if (!inside[i] && c.area[c.labels[i]] < 70 * u * u && !c.border[c.labels[i]] && px[i * 4 + 3] === 255) inside[i] = 1;
  for (let i = 0; i < n; i++) soft[i] = inside[i] ? 255 : 0;
  boxBlur(soft, w, h, Math.max(1, Math.round(0.8 * u)), 2);
  for (let i = 0; i < n; i++) inside[i] = soft[i] > 127 && px[i * 4 + 3] === 255 ? 1 : 0;
  const d = distanceIn(inside, w, h, 1, true), R = Math.min(80, 9 * u), high = new Uint8Array(n);
  for (let i = 0; i < n; i++) if (d[i]) { const t = 1 - Math.min(1, d[i] / 3 / R); high[i] = Math.round(255 * Math.sqrt(1 - t * t)); }
  boxBlur(high, w, h, Math.max(1, Math.round(1.1 * u)), 2);
  const lx = -0.46, ly = -0.68, lz = 0.57, k = R / 255 / 2;
  for (let y = 1; y < h - 1; y++) for (let x = 1; x < w - 1; x++) {
    const i = y * w + x;
    if (!inside[i]) continue;
    const s = 2, xa = Math.max(0, x - s), xb = Math.min(w - 1, x + s), ya = Math.max(0, y - s), yb = Math.min(h - 1, y + s);
    const nx = -(high[y * w + xb] - high[y * w + xa]) * k / s * 1.3, ny = -(high[yb * w + x] - high[ya * w + x]) * k / s * 1.3, q = 1 / Math.sqrt(nx * nx + ny * ny + 1);
    const lit = Math.max(0, (nx * lx + ny * ly + lz) * q), hz = Math.max(0, (nx * lx * 0.56 + ny * ly * 0.56 + (lz + 1) * 0.56) * q);
    const slope = Math.min(1, (nx * nx + ny * ny) * 6), shade = 1 + (lit / lz - 1) * 0.78, shine = 235 * hz ** 34 * slope, glow = Math.max(0, shade - 1) * 70;
    // Une couleur déjà foncée (bleu marine) est ménagée : à l'impression, elle virerait au noir.
    const dim = Math.max(0, 1 - Math.max(px[i * 4], px[i * 4 + 1], px[i * 4 + 2]) / 170), low = 0.42 + 0.75 * dim;
    for (let e = 0; e < 3; e++) px[i * 4 + e] = Math.min(255, px[i * 4 + e] * Math.max(low, Math.min(1.5, shade)) * (1 + 0.5 * dim) + shine * (1 - 0.4 * dim) + glow);
  }
  return zones.filter(z => z?.ok).length;
}

/** Filet clair au bord des cadres ; il passe derrière les personnages qui débordent du cadre. */
function outlineFrames(px, w, h, frames, object, u, [r, g, b]) {
  const t = Math.max(2, Math.round(2.1 * u)), out = Math.round(4 * u);
  for (const f of frames) {
    const x0 = Math.round(f.x0), x1 = Math.round(f.x1) - 1, y0 = Math.round(f.y0), y1 = Math.round(f.y1) - 1;
    const beyond = (x, y) => x >= 0 && y >= 0 && x < w && y < h && object(y * w + x) > 0.5;
    for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
      const dl = x - x0, dr = x1 - x, dt = y - y0, db = y1 - y, m = Math.min(dl, dr, dt, db);
      if (m >= t) { if (dl >= t && dr >= t && dt >= t && db >= t) x = Math.max(x, x1 - t); continue; }
      const cover = m === dl ? beyond(x0 - out, y) : m === dr ? beyond(x1 + out, y) : m === dt ? beyond(x, y0 - out) : beyond(x, y1 + out);
      if (cover && object(y * w + x) > 0.5) continue;
      const inner = Math.min(y1 - t, Math.max(y0 + t, y)) * w + Math.min(x1 - t, Math.max(x0 + t, x));
      if (px[inner * 4 + 3] < 128) continue; // partie du cadre effacée sur demande
      const i = (y * w + x) * 4; px[i] = r; px[i + 1] = g; px[i + 2] = b; px[i + 3] = 255;
    }
  }
}

/** Contour régulier autour de tout le visuel ; les fentes trop étroites pour être imprimées sont comblées. */
function sticker(px, w, h, radius, colour) {
  const n = w * h, mask = new Uint8Array(n);
  for (let i = 0; i < n; i++) mask[i] = px[i * 4 + 3] > 127 ? 1 : 0;
  const c = components(mask, w, h, 1); // une miette isolée ne mérite pas de contour
  for (let i = 0; i < n; i++) if (mask[i] && c.area[c.labels[i]] < radius * radius * 1.2) { mask[i] = 0; px[i * 4 + 3] = 0; }
  const d = distanceIn(mask, w, h, 0), ring = new Uint8Array(n);
  for (let i = 0; i < n; i++) ring[i] = mask[i] || d[i] <= radius * 3 ? 255 : 0;
  boxBlur(ring, w, h, Math.max(1, Math.round(radius / 5)), 2);
  const slope = Math.max(1, radius / 5) * 1.6;
  for (let i = 0; i < n; i++) {
    const back = mask[i] ? 255 : Math.max(0, Math.min(255, (ring[i] - 128) * slope + 128)), a = px[i * 4 + 3], q = i * 4;
    if (a === 255 || !back) continue;
    const total = a + back * (255 - a) / 255;
    for (let e = 0; e < 3; e++) px[q + e] = total ? (px[q + e] * a + colour[e] * back * (255 - a) / 255) / total : 0;
    px[q + 3] = total;
  }
}

const BLACK = [8, 8, 9], WHITE = [255, 255, 255];
/**
 * contour : '' | 'black' | 'white' | 'both' · mm : épaisseur à 300 DPI · relief, line : oui ou non
 * frames : cadres en pixels de l'image finale · objects, logos : cartes 0..1 à la taille de la source
 */
export function finish(rgba, w, h, { contour = '', mm = 2, relief = false, line = false, frames = [], objects = null, logos = null } = {}) {
  const px = new Uint8ClampedArray(rgba), u = Math.sqrt(w * h) / 1000, read = map => map ? i => map.data[(((i / w | 0) * map.h / h) | 0) * map.w + ((i % w) * map.w / w | 0)] : () => 0;
  const object = read(objects), logo = read(logos), radius = Math.max(2, Math.min(80, mm / 25.4 * 300));
  const lettered = relief ? emboss(px, w, h, i => object(i) > 0.45 || logo(i) > 0.45, frames, u) : 0;
  if (line && frames.length) outlineFrames(px, w, h, frames, object, u, contour === 'white' ? BLACK : WHITE);
  if (contour === 'both') { sticker(px, w, h, radius * 0.5, WHITE); sticker(px, w, h, radius * 0.5, BLACK); }
  else if (contour) sticker(px, w, h, radius, contour === 'white' ? WHITE : BLACK);
  return { rgba: px, lettered };
}
