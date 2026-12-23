/** Encre des mots : signature en blanc plein, contours d'origine des lettres retirés. Fonctions pures. */
import { boxBlur, components, distanceIn } from './engine.js';

const top = (px, q) => Math.max(px[q], px[q + 1], px[q + 2]);
const pale = (px, q) => { const m = top(px, q); return m > 150 && m - Math.min(px[q], px[q + 1], px[q + 2]) < m * 0.3; };

/** Masque agrandi (ou réduit si r < 0) de r pixels. */
function grow(mask, w, h, r) {
  const out = new Uint8Array(mask.length), d = distanceIn(mask, w, h, r > 0 ? 0 : 1);
  for (let i = 0; i < out.length; i++) out[i] = r > 0 ? (mask[i] || d[i] <= r * 3 ? 1 : 0) : (mask[i] && d[i] > -r * 3 ? 1 : 0);
  return out;
}
/** Bord lissé : couverture 0..255. */
function soften(mask, w, h, r) {
  const o = new Uint8Array(mask.length);
  for (let i = 0; i < o.length; i++) o[i] = mask[i] ? 255 : 0;
  boxBlur(o, w, h, Math.max(1, Math.round(r)), 2);
  const gain = Math.max(1, r) * 1.3;
  for (let i = 0; i < o.length; i++) o[i] = Math.max(0, Math.min(255, (o[i] - 128) * gain + 128));
  return o;
}

/**
 * Signature en blanc plein. Au trait clair rempli de noir, ce sont les traits noirs qui deviennent blancs
 * et leur liseré qui disparaît : le mot reste lisible. D'une seule couleur, elle n'est blanchie que sur demande (all).
 * @returns nombre de signatures blanchies
 */
export function whiteSignature(px, w, h, isSign, u, all = false) {
  const n = w * h, kept = new Uint8Array(n);
  for (let i = 0; i < n; i++) kept[i] = px[i * 4 + 3] > 127 ? 1 : 0;
  const c = components(kept, w, h, 1), m = c.count + 1, inside = new Int32Array(m), light = new Int32Array(m), dark = new Int32Array(m);
  let some = false;
  for (let i = 0; i < n; i++) {
    const l = c.labels[i];
    if (!l) continue;
    if (isSign(i)) { inside[l]++; some = true; }
    if (pale(px, i * 4)) light[l]++; else if (top(px, i * 4) <= 90) dark[l]++;
  }
  if (!some) return 0;
  const kind = new Uint8Array(m); // 1 : trait clair rempli de noir · 2 : une seule couleur
  let done = 0;
  for (let l = 1; l < m; l++) if (inside[l] > c.area[l] * 0.5 && c.area[l] > 25 * u * u) {
    kind[l] = light[l] > c.area[l] * 0.15 && dark[l] > c.area[l] * 0.2 ? 1 : all ? 2 : 0;
    if (kind[l]) done++;
  }
  if (!done) return 0;
  const line = new Uint8Array(n), fill = new Uint8Array(n);
  for (let i = 0; i < n; i++) {
    const k = kind[c.labels[i]];
    if (k === 1) { if (top(px, i * 4) > 150) line[i] = 1; else fill[i] = 1; }
    else if (k === 2) { px[i * 4] = px[i * 4 + 1] = px[i * 4 + 2] = 255; }
  }
  // Traits noirs, sans les bavures plus fines qu'un trait.
  const core = grow(grow(fill, w, h, -0.8 * u), w, h, 0.95 * u);
  for (let i = 0; i < n; i++) core[i] &= fill[i];
  const s = components(core, w, h, 1);
  for (let i = 0; i < n; i++) if (core[i] && s.area[s.labels[i]] < 14 * u * u) core[i] = 0;
  // Un trait clair loin de tout remplissage est la plume elle-même : on le garde.
  const away = distanceIn(core, w, h, 0), lone = new Uint8Array(n);
  for (let i = 0; i < n; i++) lone[i] = line[i] && away[i] > 3.6 * u * 3 ? 1 : 0;
  const near = grow(lone, w, h, 3.8 * u);
  for (let i = 0; i < n; i++) lone[i] = near[i] && line[i] ? 1 : 0;
  const a = grow(core, w, h, 0.55 * u), b = grow(lone, w, h, 0.7 * u);
  for (let i = 0; i < n; i++) a[i] |= b[i];
  const ink = soften(a, w, h, 0.45 * u), edge = new Uint8Array(n);
  for (let i = 0; i < n; i++) edge[i] = kind[c.labels[i]] === 1 ? 1 : 0;
  const zone = grow(edge, w, h, 2 * u);
  for (let i = 0; i < n; i++) if (zone[i] && (edge[i] || !kept[i])) { const q = i * 4; px[q] = px[q + 1] = px[q + 2] = 255; px[q + 3] = ink[i]; }
  return done;
}

/**
 * Retire le contour blanc ou noir dessiné autour des lettres et chiffres en couleur. La place libérée prend
 * ce qu'il y a derrière : la transparence, ou la photo prolongée.
 * Un contour est fin et entoure la lettre ; une bande ou une étiquette posée derrière le texte n'en est pas un.
 * skip : objets, logos et signatures, jamais touchés.
 * @returns nombre de lettres concernées
 */
export function stripOutline(px, w, h, skip, frames, u, colour) {
  const n = w * h, white = colour === 'white', edge = new Uint8Array(n), body = new Uint8Array(n);
  const photo = new Uint8Array(n), framed = i => photo[i] === 1;
  for (const f of frames) for (let y = Math.max(0, Math.round(f.y0)); y < Math.min(h, f.y1); y++) photo.fill(1, y * w + Math.max(0, Math.round(f.x0)), y * w + Math.min(w, Math.round(f.x1)));
  const vivid = q => { const t = top(px, q); return t > 70 && t - Math.min(px[q], px[q + 1], px[q + 2]) > t * 0.35; };
  for (let i = 0; i < n; i++) if (px[i * 4 + 3] > 127 && !skip(i) && (white ? pale(px, i * 4) : top(px, i * 4) <= 36)) edge[i] = 1;
  /** Lettres parmi les morceaux d'un masque : une couleur vive dominante, bordée presque partout par le contour. */
  const letters = rest => {
    const part = components(rest, w, h, 1), m = part.count + 1, sum = new Float64Array(m * 3), live = new Int32Array(m), around = new Int32Array(m), open = new Int32Array(m), same = new Int32Array(m);
    for (let i = 0; i < n; i++) {
      const l = part.labels[i];
      if (!l) continue;
      for (let e = 0; e < 3; e++) sum[l * 3 + e] += px[i * 4 + e];
      if (vivid(i * 4)) live[l]++;
      const x = i % w; for (const j of [x ? i - 1 : -1, x < w - 1 ? i + 1 : -1, i - w, i + w]) if (j < 0 || j >= n) open[l]++; else if (!rest[j] && !skip(j)) {
        const k = j + 2 * (j - i); // au-delà du pixel mêlé
        if (edge[j] || (k >= 0 && k < n && edge[k])) around[l]++; else open[l]++;
      }
    }
    for (let i = 0; i < n; i++) { const l = part.labels[i]; if (l && [0, 1, 2].every(e => Math.abs(px[i * 4 + e] - sum[l * 3 + e] / part.area[l]) < 75)) same[l]++; }
    const ok = new Uint8Array(m);
    let any = 0;
    for (let l = 1; l < m; l++) { const a = part.area[l]; if (a > 150 * u * u && a < 60000 * u * u && live[l] > a * 0.6 && same[l] > a * 0.6 && around[l] > (around[l] + open[l]) * 0.7) any = ok[l] = 1; }
    if (any) for (let i = 0; i < n; i++) if (ok[part.labels[i]]) body[i] = 1;
  };
  const rest = new Uint8Array(n);
  for (let i = 0; i < n; i++) rest[i] = px[i * 4 + 3] > 127 && !edge[i] && !skip(i) ? 1 : 0;
  letters(rest); // lettre et ses traits, d'un seul tenant
  for (let i = 0; i < n; i++) if (rest[i] && !vivid(i * 4)) rest[i] = 0;
  letters(rest); // couleur seule, quand le contour est interrompu
  // Le contour lui-même : fin, sauf sur une photo sombre où il se confond avec elle.
  const line = components(edge, w, h, 1), thick = distanceIn(edge, w, h, 1), deep = new Uint8Array(line.count + 1), far = distanceIn(body, w, h, 0), wide = Math.min(250, 16 * u * 3), ring = new Uint8Array(n);
  for (let i = 0; i < n; i++) if (thick[i] > deep[line.labels[i]] && !framed(i)) deep[line.labels[i]] = thick[i];
  for (let i = 0; i < n; i++) if (edge[i] && far[i] <= (framed(i) ? 7 * u * 3 : wide) && deep[line.labels[i]] <= 8 * u * 3) ring[i] = 1;
  const word = components(body, w, h, 1), touched = new Set();
  for (let i = 2 * w; i < n - 2 * w; i++) if (body[i]) for (const d of [-1, 1, -w, w]) if (!body[i + d] && (ring[i + d] || ring[i + 2 * d])) { touched.add(word.labels[i]); break; }
  if (!touched.size) return 0;
  for (let i = 0; i < n; i++) body[i] = touched.has(word.labels[i]) ? 1 : 0;
  // Pixels mêlés, de part et d'autre du contour : repris avec lui.
  const by = distanceIn(ring, w, h, 0), blend = 1.5 * u * 3, old = px.slice(), core = grow(body, w, h, -1.3 * u);
  for (let i = 0; i < n; i++) if (!ring[i] && !body[i] && old[i * 4 + 3] && by[i] <= blend && !skip(i)) ring[i] = 1;
  const spread = (seed, room, reach) => { // plus proche voisin, de proche en proche
    const from = new Int32Array(n).fill(-1);
    let front = [];
    for (let i = 0; i < n; i++) if (seed(i)) from[i] = i;
    for (let i = w; i < n - w; i++) if (from[i] === i && (room(i - 1) || room(i + 1) || room(i - w) || room(i + w))) front.push(i);
    for (let s = 0; s < reach && front.length; s++) {
      const next = [];
      for (const i of front) for (const j of [i - 1, i + 1, i - w, i + w]) if (j >= 0 && j < n && from[j] < 0 && photo[j] === photo[i] && room(j)) { from[j] = from[i]; next.push(j); }
      front = next;
    }
    return from;
  };
  // Derrière le contour : la transparence si c'est ce qui l'entoure surtout, sinon ce qui le touche.
  const knot = components(ring, w, h, 1), clear = new Int32Array(knot.count + 1), full = new Int32Array(knot.count + 1);
  for (let i = w; i < n - w; i++) if (ring[i]) if (!photo[i]) for (const j of [i - 1, i + 1, i - w, i + w]) if (!ring[j] && !body[j] && !skip(j)) { if (old[j * 4 + 3] < 128) clear[knot.labels[i]]++; else full[knot.labels[i]]++; }
  const back = spread(i => !ring[i] && !body[i] && !skip(i) && (!photo[i] || old[i * 4 + 3] > 127), i => ring[i], 99), ink = spread(i => core[i], i => ring[i] || body[i], Math.ceil(4 * u));
  const trim = grow(body, w, h, -0.3 * u), near = grow(core, w, h, 2 * u);
  for (let i = 0; i < n; i++) trim[i] &= near[i]; // sans les ponts entre deux lettres
  const cover = soften(trim, w, h, 0.4 * u);
  for (let i = 0; i < n; i++) if (ring[i] || (body[i] && !core[i] && by[i] <= 2 * blend)) {
    const q = i * 4, a = ink[i] < 0 ? (body[i] ? 1 : 0) : cover[i] / 255, c = (ink[i] < 0 ? i : ink[i]) * 4;
    let f = back[i]; if (f < 0 && body[i]) for (const j of [i - 1, i + 1, i - w, i + w]) if (back[j] >= 0) f = back[j];
    if (ring[i] && !photo[i] && clear[knot.labels[i]] > full[knot.labels[i]]) f = -1;
    const b = f < 0 ? 0 : old[f * 4 + 3] / 255, total = a + b * (1 - a);
    for (let e = 0; e < 3; e++) px[q + e] = total ? (old[c + e] * a + (f < 0 ? 0 : old[f * 4 + e]) * b * (1 - a)) / total : 0;
    px[q + 3] = Math.round(total * 255);
  }
  return touched.size;
}
