/**
 * Finition d'un visuel détouré : relief des lettres, liseré des cadres photo, contour autocollant.
 * Fonctions pures. Rien n'est inventé ni redessiné : photos, visages et textes restent ceux de l'image.
 */
import { boxBlur, components, distanceIn } from './engine.js';
import { flats } from './letters.js';
import { stripOutline, whiteSignature } from './ink.js';
import { clarity as sharpen, vivid as enliven } from './colour.js';

/** Une lettre fait partie d'un mot : au moins trois voisines de même couleur et de même hauteur, assez grandes pour un relief. Une tache ou une carte, non. */
function inWords(zones, least) {
  const list = zones.filter(z => z?.ok && z.y1 - z.y0 >= least).map(z => ({ z, h: z.y1 - z.y0 + 1, w: z.x1 - z.x0 + 1, x: (z.x0 + z.x1) / 2, y: (z.y0 + z.y1) / 2, team: 0 }));
  const near = (a, b) => Math.abs(a.h - b.h) < 0.3 * Math.max(a.h, b.h) && Math.abs(a.y - b.y) < 0.7 * a.h && Math.abs(a.x - b.x) < (a.w + b.w) / 2 + 1.3 * a.h && [0, 1, 2].every(e => Math.abs(a.z.tint[e] - b.z.tint[e]) < 45);
  let teams = 0;
  for (const a of list) if (!a.team) { const stack = [a]; a.team = ++teams; while (stack.length) { const c = stack.pop(); for (const b of list) if (!b.team && near(c, b)) { b.team = teams; stack.push(b); } } }
  const size = new Int32Array(teams + 1); for (const a of list) size[a.team]++;
  // Beaucoup de voisines de même teinte mais en dégradé : le mot a déjà son propre effet, on n'en traite pas la moitié.
  const other = new Int32Array(teams + 1);
  for (const z of zones) if (z && !z.ok && z.size > least * least * 0.12 && z.y1 - z.y0 > least * 0.6) {
    const a = list.find(a => Math.max(z.x0 - a.z.x1, a.z.x0 - z.x1) < a.h * 0.6 && Math.min(z.y1, a.z.y1) - Math.max(z.y0, a.z.y0) > a.h * 0.25 && [0, 1, 2].every(e => Math.abs(z.tint[e] - a.z.tint[e]) < 70));
    if (a) other[a.team]++;
  }
  for (let t = 1; t <= teams; t++) if (other[t] >= size[t] * 0.35) size[t] = 0;
  return new Set(list.filter(a => size[a.team] >= 3).map(a => a.z.id));
}

/** Relief brillant : la lettre est éclairée comme si elle était bombée, lumière en haut à gauche. */
function emboss(px, w, h, skip, frames, u, digit) {
  const { label, zones } = flats(px, w, h, skip, frames, u), n = w * h, inside = new Uint8Array(n), word = inWords(zones, h * 0.038), hit = new Int32Array(zones.length);
  for (let i = 0; i < n; i += 3) if (label[i] && digit(i) > 0.5) hit[label[i]] += 3;
  for (const z of zones) if (z?.ok && !word.has(z.id) && hit[z.id] < z.size * 0.6) z.ok = false;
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

/** Lignes de petit texte : au moins quatre signes de même hauteur à la suite. Rend les liens entre signes voisins. */
function textRows(c, w, h) {
  const m = c.count + 1, x0 = new Int32Array(m).fill(w), x1 = new Int32Array(m), y0 = new Int32Array(m).fill(h), y1 = new Int32Array(m);
  for (let i = 0; i < c.labels.length; i++) { const l = c.labels[i]; if (!l) continue; const x = i % w, y = i / w | 0; if (x < x0[l]) x0[l] = x; if (x > x1[l]) x1[l] = x; if (y < y0[l]) y0[l] = y; if (y > y1[l]) y1[l] = y; }
  const list = [];
  for (let l = 1; l < m; l++) { const tall = y1[l] - y0[l] + 1, wide = x1[l] - x0[l] + 1; if (tall > h * 0.004 && tall < h * 0.036 && wide < tall * 2.2 && c.area[l] > tall * wide * 0.12) list.push({ l, tall, x: (x0[l] + x1[l]) / 2, y: (y0[l] + y1[l]) / 2, next: null, prev: null }); }
  list.sort((p, q) => p.x - q.x);
  for (let i = 0; i < list.length; i++) for (let k = i + 1; k < list.length; k++) {
    const p = list[i], q = list[k], tall = Math.max(p.tall, q.tall);
    if (x0[q.l] - x1[p.l] > tall * 1.1 && q.x - p.x > tall * 3) break;
    if (q.prev || x0[q.l] - x1[p.l] > tall * 1.1 || Math.min(p.tall, q.tall) < tall * 0.68 || Math.abs(p.y - q.y) > tall * 0.4) continue;
    p.next = q; q.prev = p; break;
  }
  const links = [];
  for (const p of list) if (!p.prev && p.next) { const row = []; for (let q = p; q; q = q.next) row.push(q); if (row.length >= 4) for (let k = 1; k < row.length; k++) { const a = row[k - 1], b = row[k]; links.push([Math.round(a.x), y0[a.l], y1[a.l], Math.round(b.x), y0[b.l], y1[b.l]]); } }
  return links;
}

/** Contour régulier autour de tout le visuel ; les fentes trop étroites pour être imprimées sont comblées. */
function sticker(px, w, h, radius, colour) {
  const n = w * h, mask = new Uint8Array(n);
  for (let i = 0; i < n; i++) mask[i] = px[i * 4 + 3] > 127 ? 1 : 0;
  // Miettes : une poussière isolée part ; un point, une virgule ou une éclaboussure reste.
  const c = components(mask, w, h, 1), big = new Uint8Array(n), dust = radius * radius * 0.35;
  for (let i = 0; i < n; i++) big[i] = mask[i] && c.area[c.labels[i]] >= dust ? 1 : 0;
  const near = distanceIn(big, w, h, 0), stay = new Uint8Array(c.count + 1);
  for (let i = 0; i < n; i++) if (mask[i] && !big[i] && near[i] <= radius * 1.4 * 3 && c.area[c.labels[i]] > dust * 0.12) stay[c.labels[i]] = 1;
  for (let i = 0; i < n; i++) if (mask[i] && !big[i] && !stay[c.labels[i]]) { mask[i] = 0; px[i * 4 + 3] = 0; }
  const d = distanceIn(mask, w, h, 0), ring = new Uint8Array(n);
  for (let i = 0; i < n; i++) ring[i] = mask[i] || d[i] <= radius * 3 ? 255 : 0;
  const plate = new Uint8Array(n);
  for (const [x0, a0, b0, x1, a1, b1] of textRows(c, w, h)) for (let x = Math.max(0, x0); x <= Math.min(w - 1, x1); x++) { // plaque derrière les petits textes
    const t = (x - x0) / Math.max(1, x1 - x0), top = Math.max(0, Math.round(a0 + (a1 - a0) * t - radius * 0.6)), end = Math.min(h - 1, Math.round(b0 + (b1 - b0) * t + radius * 0.6));
    for (let y = top; y <= end; y++) ring[y * w + x] = plate[y * w + x] = 255;
  }
  // Petits jours entre les lettres d'un mot : trop étroits pour être échenillés, ils deviennent la plaque du mot.
  const gone = components(ring, w, h, 0), hole = distanceIn(ring, w, h, 0), deep = new Uint8Array(gone.count + 1);
  const rim = new Int32Array(gone.count + 1), text = new Int32Array(gone.count + 1); // un vide enfermé contre un petit texte appartient au panneau
  for (let i = w; i < n - w; i++) {
    const l = gone.labels[i];
    if (!l) continue;
    if (hole[i] > deep[l]) deep[l] = hole[i];
    for (const j of [i - 1, i + 1, i - w, i + w]) if (ring[j]) { rim[l]++; if (plate[j]) text[l]++; }
  }
  const shut = new Uint8Array(gone.count + 1);
  for (let l = 1; l <= gone.count; l++) shut[l] = !gone.border[l] && (deep[l] < radius * 0.75 * 3 || (gone.area[l] < n * 0.02 && text[l] > rim[l] * 0.1)) ? 1 : 0;
  for (let i = 0; i < n; i++) if (shut[gone.labels[i]]) ring[i] = 255;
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
 * signature : '' | 'auto' (au trait clair rempli de noir) | 'all' · stripWhite, stripBlack : contours d'origine des lettres à retirer · vivid, clarity : force des couleurs et des textures (0 à 1)
 * frames : cadres en pixels de l'image finale · objects, logos, signs, digits : cartes 0..1 à la taille de la source
 */
export function finish(rgba, w, h, { contour = '', mm = 1.25, relief = false, line = false, signature = '', stripWhite = false, stripBlack = false, vivid = 0, clarity = 0, frames = [], objects = null, logos = null, signs = null, digits = null, cache = {} } = {}) {
  const px = new Uint8ClampedArray(rgba), u = Math.sqrt(w * h) / 1000, read = map => map ? i => map.data[(((i / w | 0) * map.h / h) | 0) * map.w + ((i % w) * map.w / w | 0)] : () => 0;
  const object = read(objects), logo = read(logos), radius = Math.max(2, Math.min(80, mm / 25.4 * 300));
  const sign = read(signs), skip = i => object(i) > 0.45 || logo(i) > 0.45, spare = i => skip(i) || sign(i) > 0.5;
  // L'encre d'origine change rarement : elle est gardée d'une finition à l'autre.
  const key = [vivid, clarity, signature, stripWhite, stripBlack].join();
  if (cache.key !== key || cache.of !== rgba) {
    if (vivid) enliven(px, +vivid);
    if (clarity) sharpen(px, w, h, clarity);
    const signed = signature && signs ? whiteSignature(px, w, h, i => sign(i) > 0.5, u, signature === 'all') : 0;
    const white = stripWhite ? stripOutline(px, w, h, spare, frames, u, 'white') : 0, black = stripBlack ? stripOutline(px, w, h, spare, frames, u, 'black') : 0;
    Object.assign(cache, { key, of: rgba, px: vivid || clarity || signed || white || black ? px.slice() : null, signed, white, black });
  } else if (cache.px) px.set(cache.px);
  const { signed, white, black } = cache;
  const lettered = relief ? emboss(px, w, h, skip, frames, u, read(digits)) : 0;
  if (line && frames.length) outlineFrames(px, w, h, frames, object, u, contour === 'white' ? BLACK : WHITE);
  if (contour === 'both') { sticker(px, w, h, radius * 0.5, WHITE); sticker(px, w, h, radius * 0.5, BLACK); }
  else if (contour) sticker(px, w, h, radius, contour === 'white' ? WHITE : BLACK);
  return { rgba: px, lettered, signed, white, black };
}
