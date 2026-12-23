// Moteur de détourage : fonctions pures sur tableaux typés (testable avec Node).
// Convention des masques : 1 = sujet conservé, 0 = fond retiré.
import { flats, wordLetters } from './letters.js';
import { checkerMap, whiteRim } from './checker.js';
import { edgeAlpha, glow } from './matte.js';

const lum = (r, g, b) => 0.299 * r + 0.587 * g + 0.114 * b;

/** Détecte la couleur du fond à partir des bords : uni, noir ou damier (deux gris). */
export function detectBackground(rgba, w, h) {
  const bins = new Map();
  let total = 0;
  const add = (x, y) => {
    const i = (y * w + x) * 4;
    const k = (rgba[i] >> 4) << 8 | (rgba[i + 1] >> 4) << 4 | rgba[i + 2] >> 4;
    let b = bins.get(k);
    if (!b) bins.set(k, b = [0, 0, 0, 0]);
    b[0]++; b[1] += rgba[i]; b[2] += rgba[i + 1]; b[3] += rgba[i + 2];
    total++;
  };
  const d = Math.max(2, Math.min(16, Math.round(Math.min(w, h) * 0.015)));
  for (let y = 0; y < h; y++) {
    const full = y < d || y >= h - d;
    for (let x = 0; x < w; x++) {
      if (!full && x === d) x = Math.max(d, w - d);
      add(x, y);
    }
  }
  const top = [...bins.values()].sort((p, q) => q[0] - p[0]).slice(0, 24)
    .map(b => ({ n: b[0], c: [b[1] / b[0], b[2] / b[0], b[3] / b[0]] }));
  const dist = (p, q) => Math.hypot(p[0] - q[0], p[1] - q[1], p[2] - q[2]);
  const neutral = c => Math.max(...c) - Math.min(...c) < 16;
  const main = top[0].c;

  // Damier : beaucoup de gris clairs répartis sur au moins deux tons.
  const greys = top.filter(t => neutral(t.c) && lum(...t.c) > 90);
  const greyShare = greys.reduce((s, t) => s + t.n, 0) / total;
  if (neutral(main) && lum(...main) > 90 && greyShare > 0.4) {
    const far = greys.filter(t => dist(t.c, main) > 18 && t.n > total * 0.04);
    if (far.length) {
      const all = greys.filter(t => t.n > total * 0.02).sort((p, q) => lum(...p.c) - lum(...q.c));
      return { type: 'damier', a: all[0].c, b: all[all.length - 1].c, tolerance: 30 };
    }
  }
  let close = 0;
  for (const b of bins.values()) if (dist([b[1] / b[0], b[2] / b[0], b[3] / b[0]], main) < 40) close += b[0];
  if (close < total * 0.35) return { type: 'photo', a: main, b: main, tolerance: 20 }; // décor réel, pas un fond uni
  if (lum(...main) < 24) return { type: 'noir', a: main, b: main, tolerance: 9 };
  const saturated = Math.max(...main) - Math.min(...main) > 60;
  return { type: saturated ? 'couleur' : 'uni', a: main, b: main, tolerance: saturated ? 45 : 18 };
}

/** Flou en boîte séparable sur un plan 8 bits (approche une gaussienne si répété). */
export function boxBlur(src, w, h, r, passes = 2) {
  const tmp = new Uint8Array(src.length), n = 2 * r + 1;
  for (let p = 0; p < passes; p++) {
    for (let y = 0; y < h; y++) {
      const o = y * w;
      let s = 0;
      for (let k = -r; k <= r; k++) s += src[o + Math.min(w - 1, Math.max(0, k))];
      for (let x = 0; x < w; x++) {
        tmp[o + x] = (s + r) / n;
        s += src[o + Math.min(w - 1, x + r + 1)] - src[o + Math.max(0, x - r)];
      }
    }
    const sum = new Int32Array(w);
    for (let k = -r; k <= r; k++) {
      const o = Math.min(h - 1, Math.max(0, k)) * w;
      for (let x = 0; x < w; x++) sum[x] += tmp[o + x];
    }
    for (let y = 0; y < h; y++) {
      const o = y * w, add = Math.min(h - 1, y + r + 1) * w, sub = Math.max(0, y - r) * w;
      for (let x = 0; x < w; x++) {
        src[o + x] = (sum[x] + r) / n;
        sum[x] += tmp[add + x] - tmp[sub + x];
      }
    }
  }
  return src;
}

/** Prépare les plans utilisés ensuite : R, G, B légèrement lissés et distance au fond. */
export function analyse(rgba, w, h, bg) {
  const n = w * h, planes = [0, 1, 2].map(c => {
    const p = new Uint8Array(n);
    for (let i = 0; i < n; i++) p[i] = rgba[i * 4 + c];
    return boxBlur(p, w, h, 1, 2);
  });
  const [R, G, B] = planes, dist = new Uint8Array(n), bright = new Uint8Array(n);
  const [ar, ag, ab] = bg.a, vr = bg.b[0] - ar, vg = bg.b[1] - ag, vb = bg.b[2] - ab;
  const len2 = vr * vr + vg * vg + vb * vb;
  for (let i = 0; i < n; i++) {
    let r = R[i] - ar, g = G[i] - ag, b = B[i] - ab;
    if (len2 > 0) { // distance au segment reliant les deux gris du damier
      const t = Math.min(1.1, Math.max(-0.1, (r * vr + g * vg + b * vb) / len2));
      r -= t * vr; g -= t * vg; b -= t * vb;
    }
    dist[i] = Math.min(255, Math.sqrt(r * r + g * g + b * b) + 0.5);
    bright[i] = Math.max(R[i], G[i], B[i]);
  }
  return { w, h, R, G, B, dist, bright };
}

/** Composantes 4-connexes des pixels où test[i] === value. labels = 0 ailleurs. */
export function components(test, w, h, value, labels) {
  labels = labels || new Int32Array(w * h);
  labels.fill(0);
  let parent = new Int32Array(1 << 16), count = 0;
  const find = a => { while (parent[a] !== a) a = parent[a] = parent[parent[a]]; return a; };
  for (let y = 0, i = 0; y < h; y++) for (let x = 0; x < w; x++, i++) {
    if (test[i] !== value) continue;
    const l = x ? labels[i - 1] : 0, u = y ? labels[i - w] : 0;
    if (l && u) {
      const a = find(l), b = find(u);
      labels[i] = Math.min(a, b);
      if (a !== b) parent[Math.max(a, b)] = Math.min(a, b);
    } else if (l || u) labels[i] = l || u;
    else {
      if (++count >= parent.length) { const p = new Int32Array(parent.length * 2); p.set(parent); parent = p; }
      parent[count] = count; labels[i] = count;
    }
  }
  const remap = new Int32Array(count + 1);
  let m = 0;
  for (let k = 1; k <= count; k++) remap[k] = parent[k] === k ? ++m : remap[find(k)];
  const area = new Int32Array(m + 1), border = new Uint8Array(m + 1);
  for (let y = 0, i = 0; y < h; y++) for (let x = 0; x < w; x++, i++) {
    if (!labels[i]) continue;
    const k = labels[i] = remap[labels[i]];
    area[k]++;
    if (!x || !y || x === w - 1 || y === h - 1) border[k] = 1;
  }
  return { labels, count: m, area, border };
}

/** Distance (chanfrein 3-4, unité = 1/3 px, plafonnée à 255) aux pixels ≠ value. */
export function distanceIn(mask, w, h, value, edgeIsOutside = false) {
  const d = new Uint8Array(w * h), out = edgeIsOutside ? 0 : 255;
  const at = (x, y) => x < 0 || y < 0 || x >= w || y >= h ? out : d[y * w + x];
  for (let y = 0, i = 0; y < h; y++) for (let x = 0; x < w; x++, i++) {
    if (mask[i] !== value) continue;
    d[i] = Math.min(255, at(x - 1, y) + 3, at(x, y - 1) + 3, at(x - 1, y - 1) + 4, at(x + 1, y - 1) + 4);
  }
  for (let y = h - 1, i = w * h - 1; y >= 0; y--) for (let x = w - 1; x >= 0; x--, i--) {
    if (!d[i]) continue;
    d[i] = Math.min(d[i], at(x + 1, y) + 3, at(x, y + 1) + 3, at(x + 1, y + 1) + 4, at(x - 1, y + 1) + 4);
  }
  return d;
}

/** Fond noir : réunit les parties noires séparées par un trait presque invisible (contour d'une ancienne découpe). */
function joinFaintLines(like, bright, w, h, r) {
  const n = w * h, out = distanceIn(like, w, h, 0), wide = new Uint8Array(n);
  for (let i = 0; i < n; i++) wide[i] = like[i] || out[i] <= r ? 1 : 0;
  const d = distanceIn(wide, w, h, 1);
  for (let i = 0; i < n; i++) if (!like[i] && bright[i] <= 46 && d[i] > r) like[i] = 1;
}

/**
 * Noir resté collé au fond (halo, ombre portée, intervalle entre deux lettres), par morceau.
 * open = 1 si on peut l'enlever ; 0 s'il contient un vrai volume sombre, donc un objet : chaussure, cheveux, tissu.
 */
function darkLeftovers(an, wideLabels, removed, ai, panel, inCase) {
  const { w, h, bright } = an, n = w * h, u = Math.sqrt(n) / 1000, rest = new Uint8Array(n);
  for (let i = 0; i < n; i++) rest[i] = bright[i] <= 46 && !removed[wideLabels[i]] && !panel?.[wideLabels[i]] && !inCase?.[i] ? 1 : 0;
  const c = solidZones(rest, w, h, distanceIn(rest, w, h, 1), 1.7 * u), m = c.count + 1, { labels } = c;
  const body = new Int32Array(m), seen = new Float64Array(m), glow = new Float64Array(m), p = ai && aiAt(ai, w, h);
  for (let i = 0; i < n; i++) rest[i] = labels[i] && bright[i] >= 14 ? 1 : 0;
  const d = distanceIn(rest, w, h, 1), limit = 2.5 * u * 3;
  for (let i = 0; i < n; i++) if (labels[i]) { if (d[i] >= limit) body[labels[i]]++; if (p) seen[labels[i]] += p(i); glow[labels[i]] += bright[i]; }
  const open = new Uint8Array(m);
  for (let l = 1; l < m; l++) {
    const s = p ? seen[l] / c.area[l] : 0;
    open[l] = (body[l] < 6 * u * u && s <= 0.6) || (ai?.exact && s < 0.2 && glow[l] / c.area[l] < 24) ? 1 : 0;
  }
  return { labels, open };
}

/** Damier : carrés gris pris dans un bord déchiqueté, hors de tout objet reconnu. Petits, neutres, et touchant le fond retiré. */
function checkerLeftovers(an, wideLabels, removed, ai, bg) {
  const { w, h, R, G, B } = an, n = w * h, rest = new Uint8Array(n), p = aiAt(ai, w, h), low = Math.min(lum(...bg.a), lum(...bg.b)) - 28;
  for (let i = 0; i < n; i++) {
    if (removed[wideLabels[i]]) continue;
    const r = R[i], g = G[i], b = B[i];
    rest[i] = Math.max(r, g, b) - Math.min(r, g, b) <= 36 && lum(r, g, b) >= low && p(i) < 0.25 ? 1 : 0;
  }
  const { labels, count, area } = components(rest, w, h, 1), open = new Uint8Array(count + 1);
  const warm = new Float64Array(count + 1), cold = new Float64Array(count + 1);
  for (let i = 0; i < n; i++) { warm[labels[i]] += R[i] - G[i]; cold[labels[i]] += B[i] - G[i]; }
  // Un carré est petit et ramassé ; une plage ou une étiquette blanche est longue ; un pétale est teinté.
  const u = Math.sqrt(n) / 1000, x0 = new Int32Array(count + 1).fill(w), x1 = new Int32Array(count + 1), y0 = new Int32Array(count + 1).fill(h), y1 = new Int32Array(count + 1);
  for (let i = 0; i < n; i++) { const l = labels[i]; if (!l) continue; const x = i % w, y = i / w | 0; if (x < x0[l]) x0[l] = x; if (x > x1[l]) x1[l] = x; if (y < y0[l]) y0[l] = y; if (y > y1[l]) y1[l] = y; }
  for (let l = 1; l <= count; l++) open[l] = area[l] < n * 0.0015 && Math.max(x1[l] - x0[l], y1[l] - y0[l]) < 42 * u && Math.max(Math.abs(warm[l]), Math.abs(cold[l])) < area[l] * (Math.max(x1[l] - x0[l], y1[l] - y0[l]) < 11 * u && area[l] > (x1[l] - x0[l] + 1) * (y1[l] - y0[l] + 1) * 0.6 ? 26 : 11) ? 1 : 0;
  // De proche en proche : les carrés sont séparés par un peu de peinture.
  const gone = new Uint8Array(n), reach = 4 * u * 3;
  for (let i = 0; i < n; i++) gone[i] = removed[wideLabels[i]];
  for (let turn = 0; turn < 3; turn++) {
    const away = distanceIn(gone, w, h, 0);
    for (let i = 0; i < n; i++) if (labels[i] && open[labels[i]] === 1 && away[i] <= reach) open[labels[i]] = 2;
    for (let i = 0; i < n; i++) if (open[labels[i]] === 2) gone[i] = 1;
  }
  return { labels, open };
}

/** Fond clair : interstices étroits (entre des mèches, des doigts). Retirés seulement si le modèle y voit du fond. */
function paleLeftovers(like, wideLabels, w, h, ai) {
  const n = w * h, rest = new Uint8Array(n), p = aiAt(ai, w, h);
  for (let i = 0; i < n; i++) rest[i] = like[i] && !wideLabels[i] ? 1 : 0;
  const { labels, count, area } = components(rest, w, h, 1), seen = new Float64Array(count + 1), open = new Uint8Array(count + 1);
  for (let i = 0; i < n; i++) if (labels[i]) seen[labels[i]] += p(i);
  for (let l = 1; l <= count; l++) open[l] = seen[l] < area[l] * 0.3 ? 1 : 0;
  return { labels, open };
}

/**
 * Noir du fond enfermé entre des lettres pleines ou dans une lettre (le triangle du A) : trop étroit pour être une zone.
 * On ne retire que ce qui est bordé surtout par des lettres, hors de tout objet ; l'intérieur d'un trait fin (signature) reste.
 */
function letterGaps(an, { label, zones }, mask, p, spared, held) {
  const { w, h, R, G, B, bright } = an, n = w * h, u = Math.sqrt(n) / 1000, letter = new Uint8Array(n), rest = new Uint8Array(n);
  if (!zones.some(z => z?.ok)) return null;
  // Lettres posées sur un noir gardé plus grand qu'elles (bandeau, étiquette) : leurs creux restent de la couleur du bandeau.
  const free = new Int32Array(zones.length), far = Math.max(2, Math.round(3 * u));
  for (let y = far; y < h - far; y += 2) for (let x = far; x < w - far; x++) { const i = y * w + x, l = label[i]; if (l && zones[l].ok) for (const d of [-far, far, -far * w, far * w]) if (label[i + d] !== l) { if (!mask[i + d]) free[l]++; else if (held(i + d) > zones[l].size) free[l]--; } }
  for (let i = 0; i < n; i++) { letter[i] = zones[label[i]]?.ok && free[label[i]] >= 0 ? 1 : 0; rest[i] = mask[i] === 1 && bright[i] <= 46 && p(i) < 0.2 && !spared(i) ? 1 : 0; }
  const c = components(rest, w, h, 1), m = c.count + 1, away = distanceIn(letter, w, h, 0), depth = distanceIn(rest, w, h, 1), reach = 6 * u * 3, step = Math.max(2, Math.round(1.4 * u));
  const edge = new Int32Array(m), near = new Int32Array(m), pale = new Int32Array(m), wide = new Uint8Array(m), out = new Uint8Array(n);
  for (let y = step; y < h - step; y++) for (let x = step; x < w - step; x++) {
    const i = y * w + x, l = c.labels[i];
    if (!l) continue;
    if (depth[i] > wide[l]) wide[l] = depth[i];
    if (depth[i] > 3) continue;
    for (const d of [-1, 1, -w, w]) if (mask[i + d] && !rest[i + d]) { // de quoi est fait le bord : lettre colorée ou liseré clair ?
      const j = i + d * step, top = Math.max(R[j], G[j], B[j]);
      edge[l]++; if (away[i] <= reach) near[l]++;
      if (top >= 120 && top - Math.min(R[j], G[j], B[j]) < top * 0.35) pale[l]++;
      break;
    }
  }
  // Une lettre d'un côté, son liseré clair de l'autre : c'est un trait du dessin, on le garde.
  const joined = new Uint8Array(m); // reste d'un symbole ou d'un panneau gardé
  for (let i = w; i < n - w; i++) if (c.labels[i] && (spared(i - 1) || spared(i + 1) || spared(i - w) || spared(i + w))) joined[c.labels[i]] = 1;
  const line = l => joined[l] || (pale[l] > edge[l] * 0.3 && pale[l] < edge[l] * 0.65);
  for (let i = 0; i < n; i++) { const l = c.labels[i]; if (l && !line(l) && wide[l] >= 0.9 * u * 3 && c.area[l] >= 12 * u * u && near[l] > edge[l] * 0.7) out[i] = 1; }
  return out;
}

/**
 * Signature ou mot au trait clair rempli de noir : un trait interrompu laisse entrer le fond d'un côté seulement.
 * Quand l'essentiel du remplissage est là, on le complète, pour ne pas imprimer un mot à moitié plein.
 */
function fillLineArt(an, mask, p) {
  const { w, h, bright } = an, n = w * h, u = Math.sqrt(n) / 1000, ink = new Uint8Array(n), kept = new Uint8Array(n);
  for (let i = 0; i < n; i++) { kept[i] = mask[i] ? 1 : 0; ink[i] = mask[i] && bright[i] > 46 ? 1 : 0; }
  const c = components(kept, w, h, 1), m = c.count + 1, thick = distanceIn(ink, w, h, 1), deep = new Uint8Array(m), black = new Int32Array(m), seen = new Float64Array(m);
  for (let i = 0; i < n; i++) { const l = c.labels[i]; if (l) { if (thick[i] > deep[l]) deep[l] = thick[i]; if (!ink[i]) black[l]++; seen[l] += p(i); } }
  const word = new Uint8Array(m), r = Math.round(3.2 * u * 3);
  let any = 0;
  for (let l = 1; l < m; l++) if (c.area[l] > 900 * u * u && deep[l] < 5 * u * 3 && black[l] > c.area[l] * 0.3 && seen[l] < c.area[l] * 0.2) any = word[l] = 1;
  if (!any) return null;
  const near = new Uint8Array(n), body = new Uint8Array(n);
  for (let i = 0; i < n; i++) body[i] = word[c.labels[i]];
  const to = distanceIn(body, w, h, 0);
  for (let i = 0; i < n; i++) near[i] = to[i] <= r ? 1 : 0;
  const back = distanceIn(near, w, h, 1), fill = new Uint8Array(n);
  for (let i = 0; i < n; i++) fill[i] = back[i] > r && !mask[i] ? 1 : 0;
  return fill;
}

/** Masque correspondant aux décisions en cours (0 = retiré, 1 = gardé, 2 = objet protégé, 3 = liseré blanc). */
export function buildMask(seg, w, h) {
  if (seg.fixed) return seg.fixed.slice();
  const { labels, zones, crevices, rescue, gaps, fill, rim } = seg, n = w * h, mask = new Uint8Array(n), drop = new Uint8Array(zones.length);
  for (const z of zones) drop[z.id] = z.id && z.remove ? 1 : 0;
  for (let i = 0; i < n; i++) mask[i] = drop[labels[i]] ? 0 : zones[labels[i]].panel || zones[labels[i]].motif ? 2 : 1;
  if (crevices) openCrevices(mask, crevices, w, h);
  if (rescue) for (let i = 0; i < n; i++) if (rescue[i]) mask[i] = 2;
  if (rim) for (let i = 0; i < n; i++) if (rim[i]) mask[i] = 3;
  if (gaps) for (let i = 0; i < n; i++) if (gaps[i]) mask[i] = 0;
  if (fill) for (let i = 0; i < n; i++) if (fill[i]) mask[i] = 1;
  return mask;
}

/**
 * Noir voulu par le graphiste, reconnu à sa répétition : cases d'un damier (au moins cinq zones jumelles qui se touchent presque)
 * ou signes noirs découpés dans une même plaque de couleur (une lettre n'a que deux creux, une plaque de texte en a beaucoup).
 */
function motifs(zones, u, flat = []) {
  const list = zones.filter(z => z.id && !z.border && z.area > 12 * u * u), count = new Map();
  for (const z of list) if (z.plate) count.set(z.plate, (count.get(z.plate) || 0) + 1);
  for (const [id, many] of count) if (many >= 3) { // un signe peut couper la plaque : ses morceaux de même teinte, côte à côte, sont réunis
    const f = flat[id], box = { x0: f.x0, x1: f.x1, y0: f.y0, y1: f.y1 }, tall = f.y1 - f.y0 + 1; let paint = f.size;
    const parts = new Set([f]);
    for (let grown = true; grown;) { grown = false; for (const g of flat) if (g && !parts.has(g) && [0, 1, 2].every(e => Math.abs(g.tint[e] - f.tint[e]) < 30) && g.y0 > box.y0 - tall * 0.08 && g.y1 < box.y1 + tall * 0.08 && Math.max(g.x0, box.x0) - Math.min(g.x1, box.x1) < tall * 0.4) { parts.add(g); paint += g.size; box.x0 = Math.min(box.x0, g.x0); box.x1 = Math.max(box.x1, g.x1); grown = true; } }
    const signs = list.filter(z => z.x0 >= box.x0 && z.x1 <= box.x1 && z.y0 >= box.y0 && z.y1 <= box.y1);
    // Une plaque est pleine ; une éclaboussure ou un mot attaché laisse beaucoup de vide dans son cadre.
    if (signs.length >= 5 && paint + signs.reduce((t, z) => t + z.area, 0) > (box.x1 - box.x0 + 1) * (box.y1 - box.y0 + 1) * 0.6) for (const z of signs) z.motif = true;
  }
  const size = z => [z.x1 - z.x0 + 1, z.y1 - z.y0 + 1], twin = (a, b) => { const [p, q] = size(a), [r, t] = size(b); return Math.max(p, r) < 1.3 * Math.min(p, r) && Math.max(q, t) < 1.3 * Math.min(q, t) && Math.max(a.area, b.area) < 1.45 * Math.min(a.area, b.area) && Math.hypot((a.x0 + a.x1 - b.x0 - b.x1) / 2, (a.y0 + a.y1 - b.y0 - b.y1) / 2) < 1.75 * Math.hypot(p, q); };
  const tiles = list.filter(z => z.square > 0.62 && z.inside < 0.08 && z.area > 60 * u * u), seen = new Set();
  for (const a of tiles) if (!seen.has(a)) { const team = [a]; seen.add(a); for (const p of team) for (const q of tiles) if (!seen.has(q) && twin(p, q)) { seen.add(q); team.push(q); } if (team.length >= 5) for (const z of team) z.motif = true; }
}

/**
 * Contour noir dessiné entre une lettre et son liseré : bande étroite, longue et souple, dont le noir n'est pas tout à fait celui du fond.
 * Le vide droit entre deux lettres est de largeur constante, et un vrai vide a exactement le noir du fond.
 */
function bands(zones, u) {
  const list = zones.filter(z => z.id && !z.border && z.radius < 9.5 && z.pure < 0.37), band = list.filter(z => z.long >= 4 && z.even < 0.85 && z.share > 0.45 && z.gloom < 0.12 && z.lit > 0.95);
  if (band.length < 6) return; // un seul cas serait un hasard, pas un style de lettrage
  for (const z of band) z.motif = z.unsure = true;
  for (const z of list) if (!z.motif && z.pure < 0.32 && z.long >= 1.8 && z.even < 0.85 && band.some(b => Math.max(b.x0, z.x0) - Math.min(b.x1, z.x1) < 10 * u && Math.max(b.y0, z.y0) - Math.min(b.y1, z.y1) < 10 * u)) z.motif = z.unsure = true;
}

/** Bandeau noir derrière une ligne de texte : les lettres le découpent en au moins six morceaux alignés, d'un noir qui n'est pas celui du fond. Il est gardé d'un seul tenant. */
function bandStrips(zones, u, h) {
  const list = zones.filter(z => z.id && !z.border && !z.remove && z.pure < 0.3 && z.share > 0.12 && z.share < 1.5 && z.y1 - z.y0 < h * 0.045).sort((p, q) => p.x0 - q.x0), rows = [];
  for (const z of list) {
    const row = rows.find(r => z.x0 - r.x1 < 15 * u && Math.max(r.y1, z.y1) - Math.min(r.y0, z.y0) < h * 0.045 && Math.min(r.y1, z.y1) - Math.max(r.y0, z.y0) > 0.4 * (z.y1 - z.y0));
    if (row) { row.x1 = Math.max(row.x1, z.x1); row.y0 = Math.min(row.y0, z.y0); row.y1 = Math.max(row.y1, z.y1); row.many++; } else rows.push({ x0: z.x0, x1: z.x1, y0: z.y0, y1: z.y1, many: 1 });
  }
  return rows.filter(r => r.many >= 6 && r.x1 - r.x0 > 4 * (r.y1 - r.y0));
}

/** Zones à faire confirmer, de la plus grande à la plus petite. */
export const doubts = seg => seg.zones.filter(z => z.id && !z.border && z.doubt).sort((p, q) => q.area - p.area).slice(0, 10);

/** Retire les passages ouverts reliés à une zone déjà retirée. */
function openCrevices(mask, crevices, w, h) {
  const { labels, open } = crevices, n = w * h, state = open.slice(), stack = [];
  for (let i = 0; i < n; i++) {
    if (mask[i]) continue;
    const x = i % w;
    for (const j of [x ? i - 1 : -1, x < w - 1 ? i + 1 : -1, i - w, i + w]) if (j >= 0 && j < n && mask[j] === 1 && state[labels[j]] === 1) { state[labels[j]] = 2; }
  }
  for (let i = 0; i < n; i++) if (state[labels[i]] === 2) mask[i] = 0;
}

/** Lecture du plan de reconnaissance des objets (0..1) à la position d'un pixel final. */
export const aiAt = (ai, w, h) => i => ai.data[(((i / w | 0) * ai.h / h) | 0) * ai.w + ((i % w) * ai.w / w | 0)];

/** Le modèle se trompe sur les planches chargées, et cela se voit : sa réponse devient floue. On ne l'écoute que s'il est net. */
export function aiIsReliable(ai) {
  if (ai.exact) return true; // objets reconnus un par un (scene.js)
  let clear = 0, blurry = 0;
  for (const v of ai.data) if (v >= 0.9) clear++; else if (v > 0.1) blurry++;
  return clear > ai.data.length * 0.02 && blurry < clear * 0.5;
}

/**
 * Premier détourage : zones trouvées, avec leur décision remove (retirée) et doubt (à faire confirmer).
 * En cas d'hésitation on garde, et on le signale. Voir buildMask pour obtenir le masque.
 * frames : cadres photo (pixels de la source), gardés entiers et bien droits.
 * ai : carte des objets (0..1) ; ground : carte du fond, si le modèle l'a reconnu.
 */
export function segment(an, bg, tolerance, { source = null, ai = null, ground = null, frames = [], rgba = null } = {}) {
  const { w, h, dist, R, G, B } = an, n = w * h, u = Math.sqrt(n) / 1000;
  if (bg.type === 'photo') {
    const fixed = new Uint8Array(n).fill(1);
    if (ai) for (let y = 0, i = 0; y < h; y++) {
      const fy = Math.max(0, Math.min(ai.h - 1.001, (y + 0.5) * ai.h / h - 0.5)), y0 = fy | 0, ty = fy - y0;
      for (let x = 0; x < w; x++, i++) {
        const fx = Math.max(0, Math.min(ai.w - 1.001, (x + 0.5) * ai.w / w - 0.5)), x0 = fx | 0, tx = fx - x0, q = y0 * ai.w + x0, d = ai.data;
        fixed[i] = (d[q] * (1 - tx) + d[q + 1] * tx) * (1 - ty) + (d[q + ai.w] * (1 - tx) + d[q + ai.w + 1] * tx) * ty >= 0.5 ? 1 : 0;
      }
    }
    return { fixed, zones: [], aiUsed: !!ai };
  }
  const like = new Uint8Array(n);
  for (let i = 0; i < n; i++) like[i] = dist[i] <= tolerance ? 1 : 0;
  if (bg.type === 'noir') joinFaintLines(like, an.bright, w, h, Math.round(1.3 * u * 3));
  const depth = distanceIn(like, w, h, 1), ambiguous = bg.type === 'noir' || bg.type === 'uni';
  const c = ambiguous ? solidZones(like, w, h, depth, (bg.type === 'noir' ? 3 : 2) * u) : components(like, w, h, 1);
  const seenAt = ai?.exact ? aiAt(ai, w, h) : null, plates = seenAt && rgba && bg.type === 'noir' ? flats(rgba, w, h, i => seenAt(i) > 0.45, [], u, true) : null;
  const zones = describeZones(an, bg, c, depth, source, plates?.label), m = c.count + 1, { labels } = c;
  const average = map => {
    const p = aiAt(map, w, h), sum = new Float64Array(m);
    for (let i = 0; i < n; i++) if (labels[i]) sum[labels[i]] += p(i);
    return sum.map((v, l) => v / Math.max(1, c.area[l]));
  };
  const exact = !!ai?.exact, held = exact ? average(ai) : null, floor = exact && ground ? average(ground) : null;

  let rim = null; // liseré blanc à garder
  if (bg.type === 'damier') { // les deux gris doivent être présents et purs, sinon c'est un gris du dessin
    const inner = new Int32Array(m), warm = new Float64Array(m), cold = new Float64Array(m), lo = new Int32Array(m), hi = new Int32Array(m), over = new Int32Array(m), gap = new Float64Array(m);
    const la = lum(...bg.a), lb = lum(...bg.b), t1 = la + (lb - la) * 0.35, t2 = la + (lb - la) * 0.65, edge = Math.min(250, 2.6 * u);
    for (let i = 0; i < n; i++) {
      const l = labels[i];
      if (!l || depth[i] < edge) continue;
      const v = lum(R[i], G[i], B[i]);
      inner[l]++; gap[l] += dist[i]; warm[l] += R[i] - G[i]; cold[l] += B[i] - G[i];
      if (v > lb + 14) over[l]++; else if (v < t1) lo[l]++; else if (v > t2) hi[l]++;
    }
    const tw = (bg.a[0] + bg.b[0] - bg.a[1] - bg.b[1]) / 2, tc = (bg.a[2] + bg.b[2] - bg.a[1] - bg.b[1]) / 2;
    const mean = new Float64Array(m);
    for (let i = 0; i < n; i++) if (labels[i]) mean[labels[i]] += dist[i];
    for (const z of zones) { const k = inner[z.id]; z.remove = z.border || (k >= 5 * u * u && gap[z.id] < k * 6 && over[z.id] < k * 0.08 && lo[z.id] > k * 0.12 && hi[z.id] > k * 0.12 && Math.abs(warm[z.id] - k * tw) < k * 6 && Math.abs(cold[z.id] - k * tc) < k * 6); } // un pétale rosé n'est pas du gris
    // Le motif lui-même, vu dans l'image d'origine, tranche : ni un casque gris, ni un damier flou derrière une fumée ne trompent.
    const pattern = source && checkerMap(source, bg), proof = pattern ? average(pattern) : null;
    // Une zone plus petite que deux carreaux ne peut pas montrer de motif : les règles de couleur gardent la main.
    rim = pattern && whiteRim(source, bg, pattern);
    if (proof) for (const z of zones) if (!z.border) {
      const seen = proof[z.id], tile = pattern.cell * w / source.w, cells = z.radius * u / tile;
      z.proof = seen; z.big = cells > 1.6 || (cells > 1 && z.area > 16 * tile * tile);
      if (seen >= 0.38) z.remove = true; else if (z.big) z.remove = false;
    }
    // Éclats de damier pris dans un bord déchiqueté : petits, gris neutres et tout près du fond retiré.
    const gone = new Uint8Array(n);
    for (let i = 0; i < n; i++) gone[i] = labels[i] && zones[labels[i]].remove ? 1 : 0;
    const away = distanceIn(gone, w, h, 0);
    for (let i = 0; i < n; i++) { const z = zones[labels[i]]; if (labels[i] && away[i] < 5 * u * 3) z.close = true; }
    for (const z of zones) if (!z.remove && z.close && !z.big && z.share < 0.25 && over[z.id] <= inner[z.id] * 0.15 && mean[z.id] / z.area < 14) z.remove = true;
    if (floor) for (const z of zones) if (!z.remove && !z.big && floor[z.id] > 0.8 && held[z.id] < 0.2 && mean[z.id] / z.area < 22) z.remove = true;
  } else if (bg.type === 'couleur') for (const z of zones) z.remove = z.border || z.share > 0.016;
  if (exact && !ambiguous) for (const z of zones) if (!z.border && held[z.id] > 0.75 && !(z.proof >= 0.38)) z.remove = false; // même couleur que le fond, mais dans un objet

  let trusted = !!ai && aiIsReliable(ai);
  let ground0 = 0; // confiance de l'IA dans le fond extérieur, pour comparer
  if (floor) { let a = 0, b = 0; for (const z of zones) if (z.id && z.border) { a += floor[z.id] * z.area; b += z.area; } ground0 = b ? a / b : 0; }
  if (ambiguous) {
    const sum = new Float64Array(m), score = z => (z.radius / 6.5) * (z.pure / 0.5);
    if (trusted) {
      const p = aiAt(ai, w, h);
      for (let i = 0; i < n; i++) if (labels[i]) sum[labels[i]] += p(i);
      // Contre-vérification sur les grands intervalles évidents entre objets.
      let sure = 0, wrong = 0;
      if (bg.type === 'noir' && !exact) for (const z of zones) if (!z.border && z.thin < 0.45 && z.spread >= 75 && score(z) >= 2) { sure += z.area; wrong += sum[z.id]; }
      if (wrong > sure * 0.4) trusted = false;
    }
    let own = 0, wide = 0; for (const z of zones) if (z.id && z.border) { own += z.pure * z.area; wide += z.area; }
    const clean = own > wide * 0.5; // le fond extérieur a un noir bien à lui
    if (bg.type === 'noir') motifs(zones, u, plates?.zones);
    if (bg.type === 'noir' && clean) bands(zones, u);
    const word = plates ? wordLetters(plates.zones) : new Set();
    for (const z of zones) {
      if (z.border) { z.remove = true; continue; }
      const seen = z.seen = trusted ? sum[z.id] / Math.max(1, z.area) : -1, outlined = z.thin >= 0.93 || (z.thin >= 0.45 && z.pure < 0.6);
      const q = score(z);
      if (exact && seen > 0.75) z.remove = false; // dans un objet reconnu : on n'y touche pas
      else if (z.motif) { z.remove = false; z.doubt = !!z.unsure && z.share > 0.6; } // case noire d'un damier, texte noir sur une plaque de couleur
      else if (exact && clean && outlined && z.pure > 0.75 && z.radius > 6) { z.remove = true; z.doubt = true; } // exactement le noir du fond, vu entre des mèches
      else if (bg.type === 'noir' && z.soft > 0.5 && ((z.share > 2 && z.thin > 0.25 && z.pure < 0.15) || (clean && z.share > 1.2 && z.radius > 9 && z.pure < (z.share > 3 ? 0.18 : 0.12)))) { z.remove = false; z.panel = true; } // case d'un tableau : son noir n'est pas tout à fait celui du fond
      else if (exact && floor && floor[z.id] > 0.8 && seen < 0.2 && !outlined) z.remove = true;
      else if (exact && bg.type === 'noir' && !outlined && seen < 0.2 && z.radius >= 4.5 && z.soft > 0.6 && (z.gloom < 0.2 || z.lit > 0.75)) { z.remove = true; z.doubt = q < 1.3; } // vide d'une grosse lettre
      else if (outlined) z.remove = false; // logo évidé : l'intérieur fait partie du dessin
      else if (bg.type === 'noir') {
        const inDarkObject = z.gloom > 0.45 && !(seen >= 0 && seen < 0.5); // panneau noir d'une chaussure, creux d'un vêtement
        z.remove = q >= (z.thin < 0.45 ? 1.3 : 2.5) && z.spread >= 75 && !inDarkObject && !(seen > 0.9);
        z.doubt = z.remove ? seen > 0.5 : (q >= 0.9 && z.share >= 0.25) || z.share >= 0.6;
      } else {
        z.remove = seen >= 0 && seen < 0.1 && q >= 1.3;
        z.doubt = !z.remove && q >= 1.3 && !(seen > 0.9);
      }
      // Symbole noir dessiné sur une carte ou un panneau clair : l'IA n'y voit pas le fond, contrairement au vide d'une lettre.
      if (z.remove && !z.motif && !word.has(z.plate) && bg.type === 'noir' && ground0 > 0.3 && floor[z.id] < ground0 * 0.5 && z.gloom < 0.2 && z.lit > (z.pure < 0.25 ? 0.5 : 0.75)) { z.remove = false; z.doubt = z.panel = true; } // un noir qui n'est pas celui du fond demande moins de preuves
      if (z.share < 0.12) z.doubt = false;
    }
  }
  // Intérieur des cases de tableau : un creux noir y appartient à la case. Une case coupée par son texte est réunie.
  let inCase = null;
  const cases = zones.filter(z => z.panel && !z.remove && z.square > 0.5).sort((p, q) => p.x0 - q.x0), strips = bg.type === 'noir' ? bandStrips(zones, u, h) : [];
  if (cases.length || strips.length) {
    inCase = new Uint8Array(n);
    const paint = (x0, y0, x1, y1) => { for (let y = y0; y <= y1; y++) inCase.fill(1, y * w + x0, y * w + x1 + 1); };
    for (const p of strips) paint(p.x0, p.y0, p.x1, p.y1);
    for (const [k, p] of cases.entries()) {
      paint(p.x0, p.y0, p.x1, p.y1);
      const level = q => Math.min(p.y1, q.y1) - Math.max(p.y0, q.y0) > 0.75 * Math.max(p.y1 - p.y0, q.y1 - q.y0), table = cases.filter(level).length >= 3;
      const q = cases.slice(k + 1).find(q => q.x1 > p.x1 && level(q) && q.x0 - p.x1 < (table ? Math.max(15 * u, p.y1 - p.y0) : 15 * u)); // trois cases de même hauteur : c'est un tableau
      if (q) paint(p.x0, Math.max(p.y0, q.y0), q.x1, Math.min(p.y1, q.y1));
    }
    const held = new Int32Array(m);
    for (let i = 0; i < n; i++) if (inCase[i]) held[labels[i]]++;
    for (const z of zones) if (z.remove && !z.border && held[z.id] > z.area * 0.6 && !cases.includes(z)) { z.remove = z.doubt = false; z.panel = true; }
  }
  const drop = new Uint8Array(m);
  for (const z of zones) drop[z.id] = z.id && z.remove ? 1 : 0;
  const panel = zones.some(z => z.panel || z.motif) ? zones.map(z => z.panel || z.motif ? 1 : 0) : null;
  const crevices = bg.type === 'noir' ? darkLeftovers(an, labels, drop, trusted ? ai : null, panel, inCase) : bg.type === 'uni' && trusted ? paleLeftovers(like, labels, w, h, ai) : bg.type === 'damier' && exact ? checkerLeftovers(an, labels, drop, ai, bg) : null;
  const seg = { labels, crevices, zones, rescue: null, gaps: null, fill: null, rim: null, aiUsed: trusted };
  if (rim) { // carte lissée à la taille finale : un liseré sans escalier
    seg.rim = new Uint8Array(n);
    for (let y = 0, i = 0; y < h; y++) { const fy = Math.max(0, Math.min(rim.h - 1.001, (y + 0.5) * rim.h / h - 0.5)), y0 = fy | 0, ty = fy - y0; for (let x = 0; x < w; x++, i++) { const fx = Math.max(0, Math.min(rim.w - 1.001, (x + 0.5) * rim.w / w - 0.5)), x0 = fx | 0, tx = fx - x0, q = y0 * rim.w + x0, d = rim.data; seg.rim[i] = (d[q] * (1 - tx) + d[q + 1] * tx) * (1 - ty) + (d[q + rim.w] * (1 - tx) + d[q + rim.w + 1] * tx) * ty >= 0.5 ? 1 : 0; } }
  }
  // Objet de la couleur du fond, avalé par le fond extérieur (chaussure noire sur noir, chemise blanche sur blanc).
  if (trusted && (ambiguous || exact)) {
    const mask = buildMask(seg, w, h);
    const p = aiAt(ai, w, h), body = new Uint8Array(n), sure = exact ? 0.6 : 0.9;
    if (exact) {
      // L'intérieur d'un objet reconnu est gardé en entier. Au bord, on ne suit l'IA que si l'objet y est sombre (manteau noir sur noir) :
      // autour d'un objet clair, ce serait une frange de fond.
      for (let i = 0; i < n; i++) body[i] = p(i) > sure ? 1 : 0;
      const d = distanceIn(body, w, h, 1), core = new Uint8Array(n), deep = 3.2 * u * 3, near = bg.type === 'noir' ? localBright(an, 4 * u) : null;
      for (let i = 0; i < n; i++) core[i] = d[i] >= deep ? 1 : 0;
      const back = distanceIn(core, w, h, 0), reach = deep + 2 * u * 3;
      for (let i = 0; i < n; i++) body[i] = body[i] && !mask[i] && !(zones[labels[i]].proof >= 0.38) && (core[i] || (back[i] <= reach && (near ? near(i) <= 75 : p(i) > 0.93))) ? 1 : 0;
    } else {
      for (let i = 0; i < n; i++) body[i] = !mask[i] && p(i) > sure ? 1 : 0;
      const d = distanceIn(body, w, h, 1), core = new Uint8Array(n), r = Math.min(250, Math.round(8 * u * 3));
      for (let i = 0; i < n; i++) core[i] = d[i] >= r ? 1 : 0;
      const back = distanceIn(core, w, h, 0);
      for (let i = 0; i < n; i++) body[i] = body[i] && (back[i] <= r + 3 || d[i] >= r) ? 1 : 0;
    }
    if (exact) { // un même noir n'est jamais gardé à moitié : s'il est surtout dans l'objet, il reste entier, sinon il part entier
      const kept = new Int32Array(m);
      for (let i = 0; i < n; i++) if (body[i]) kept[labels[i]]++;
      const all = zones.map(z => !z.id || z.border || !z.remove || !kept[z.id] ? 0 : kept[z.id] > z.area * 0.3 ? 1 : 2);
      for (let i = 0; i < n; i++) { const a = all[labels[i]]; if (a) body[i] = a === 1 ? 1 : 0; }
    }
    seg.rescue = body;
  }
  // IA légère : son contour est trop flou pour être suivi partout, mais là où elle est sûre de voir un objet, une ombre qui n'est pas
  // exactement le noir du fond appartient à cet objet (carrosserie, visage, tissu).
  if (ai && !exact && bg.type === 'noir') {
    const mask = buildMask(seg, w, h), p = aiAt(ai, w, h), tone = new Uint8Array(n), r = Math.max(2, Math.round(3 * u));
    for (let i = 0; i < n; i++) tone[i] = Math.min(255, dist[i] * 20);
    boxBlur(tone, w, h, r, 1);
    const body = seg.rescue || new Uint8Array(n), more = new Uint8Array(n);
    for (let i = 0; i < n; i++) more[i] = !mask[i] && p(i) > 0.9 && tone[i] >= 40 ? 1 : 0;
    // Refermé (sans piqûres), puis débarrassé des filets minces : une ombre d'objet a une vraie surface.
    const swell = (m, v, k) => { const d = distanceIn(m, w, h, v), o = new Uint8Array(n); for (let i = 0; i < n; i++) o[i] = v ? (d[i] > k * 3 ? 1 : 0) : (d[i] <= k * 3 ? 1 : 0); return o; };
    let solid = swell(swell(more, 0, 4 * u), 1, 4 * u); solid = swell(swell(solid, 1, 2.5 * u), 0, 2.5 * u);
    const c = components(solid, w, h, 1);
    for (let i = 0; i < n; i++) if (solid[i] && !mask[i] && p(i) > 0.8 && c.area[c.labels[i]] > 200 * u * u) body[i] = 1;
    seg.rescue = body;
  }
  if (exact && rgba && bg.type === 'noir') {
    const p = aiAt(ai, w, h);
    seg.gaps = letterGaps(an, plates, buildMask(seg, w, h), p, i => panel?.[labels[i]] || inCase?.[i], i => labels[i] && !zones[labels[i]].remove ? zones[labels[i]].area : 0);
    seg.fill = fillLineArt(an, buildMask(seg, w, h), p);
  }
  if (frames.length && source) {
    seg.rescue = seg.rescue || new Uint8Array(n);
    for (const f of frames) for (let y = Math.round(f.y0 * h / source.h), Y = Math.round((f.y1 + 1) * h / source.h); y < Y; y++) seg.rescue.fill(1, y * w + Math.round(f.x0 * w / source.w), y * w + Math.round((f.x1 + 1) * w / source.w));
  }
  return seg;
}

/**
 * Zones de fond possibles, sans passer par les fissures : une zone doit être assez large pour
 * laisser passer un disque de rayon « gap ». Évite que le fond s'infiltre dans un objet mal fermé.
 */
export function solidZones(like, w, h, depth, gap) {
  const n = w * h, core = new Uint8Array(n), limit = Math.min(250, Math.max(3, Math.round(gap * 3)));
  for (let i = 0; i < n; i++) core[i] = depth[i] >= limit ? 1 : 0;
  const c = components(core, w, h, 1), { labels } = c;
  let front = [];
  for (let i = 0; i < n; i++) if (labels[i] && depth[i] < limit + 4) front.push(i);
  for (let s = 0, max = Math.ceil(gap * 1.5) + 1; s < max && front.length; s++) {
    const next = [];
    for (const i of front) {
      const l = labels[i], x = i % w;
      const put = j => { if (like[j] && !labels[j]) { labels[j] = l; c.area[l]++; next.push(j); } };
      if (x) put(i - 1); if (x < w - 1) put(i + 1); if (i >= w) put(i - w); if (i < n - w) put(i + w);
    }
    front = next;
  }
  for (let x = 0; x < w; x++) { c.border[labels[x]] = 1; c.border[labels[n - 1 - x]] = 1; }
  for (let y = 0; y < h; y++) { c.border[labels[y * w]] = 1; c.border[labels[y * w + w - 1]] = 1; }
  c.border[0] = 0;
  return c;
}

/**
 * Mesure chaque zone enfermée ressemblant au fond. Unité u = 1/1000 de la taille moyenne de l'image.
 * radius : plus grand cercle inscrit · thin : part du contour qui n'est qu'un trait fin (logo évidé)
 * spread : variété des couleurs autour · gloom : part de matière sombre autour · pure : part strictement identique au fond dans la source · soft : à la compression JPEG près · lit : part du contour touchant une matière claire (une lettre).
 */
export function describeZones(an, bg, c, depth, source, flat = null) {
  const { w, h, R, G, B, dist, bright } = an, n = w * h, m = c.count + 1, u = Math.sqrt(n) / 1000, { labels } = c;
  const zone = Array.from({ length: m }, (_, id) => ({ id, area: c.area[id], border: !!c.border[id], x: 0, y: 0, x0: w, y0: h, x1: 0, y1: 0, radius: 0, thin: 0, spread: 0, gloom: 0, pure: 0, hull: 0, row: -1, col: 0 }));
  const crest = new Float64Array(m), crests = new Int32Array(m), core = new Int32Array(m), same = new Int32Array(m), close = new Int32Array(m), minCore = Math.min(250, 5 * u);
  const ca = bg.a, cb = bg.b;
  for (let y = 0, i = 0; y < h; y++) for (let x = 0; x < w; x++, i++) {
    const l = labels[i];
    if (!l) continue;
    const z = zone[l];
    if (depth[i] > z.radius) { z.radius = depth[i]; z.x = x; z.y = y; }
    if (x && x < w - 1 && y && y < h - 1 && depth[i] >= depth[i - 1] && depth[i] >= depth[i + 1] && depth[i] >= depth[i - w] && depth[i] >= depth[i + w]) { crest[l] += depth[i]; crests[l]++; }
    z.hull += z.row === y ? x - z.col : 1; z.row = y; z.col = x; // surface comblée ligne par ligne
    if (x < z.x0) z.x0 = x; if (x > z.x1) z.x1 = x; if (y < z.y0) z.y0 = y; if (y > z.y1) z.y1 = y;
    if (source && depth[i] >= minCore) {
      const p = ((y * source.h / h | 0) * source.w + (x * source.w / w | 0)) * 4, d = source.data;
      core[l]++;
      if (Math.abs(d[p] - ca[0]) + Math.abs(d[p + 1] - ca[1]) + Math.abs(d[p + 2] - ca[2]) <= 3 || Math.abs(d[p] - cb[0]) + Math.abs(d[p + 1] - cb[1]) + Math.abs(d[p + 2] - cb[2]) <= 3) same[l]++;
      if (Math.max(Math.abs(d[p] - ca[0]), Math.abs(d[p + 1] - ca[1]), Math.abs(d[p + 2] - ca[2])) <= 10) close[l]++;
    }
  }
  // Chaque zone s'étend dans le dessin ; deux fronts qui se rencontrent vite = trait fin entre eux.
  const owner = labels.slice(), reach = Math.max(2, Math.round(3.7 * u)), ringAt = Math.max(2, Math.round(3 * u));
  const lit = new Int32Array(m), glow = bg.type === 'noir' ? localBright(an, 5 * u) : null;
  const perim = new Int32Array(m), meet = new Int32Array(m), acc = new Float64Array(m * 7), gloom = new Int32Array(m);
  const vote = new Int32Array(m), lead = new Int32Array(m), won = new Int32Array(m); // aplat de couleur qui entoure la zone, à la majorité
  let front = [];
  for (let i = 0; i < n; i++) {
    const l = labels[i];
    if (!l) continue;
    const x = i % w;
    if ((x && !labels[i - 1]) || (x < w - 1 && !labels[i + 1]) || (i >= w && !labels[i - w]) || (i < n - w && !labels[i + w])) { front.push(i); perim[l]++; }
  }
  for (let s = 1; s <= reach && front.length; s++) {
    const next = [];
    for (const i of front) {
      const l = owner[i], x = i % w;
      for (let d = 0; d < 4; d++) {
        const j = d === 0 ? (x ? i - 1 : -1) : d === 1 ? (x < w - 1 ? i + 1 : -1) : d === 2 ? i - w : i + w;
        if (j < 0 || j >= n) continue;
        const o = owner[j];
        if (!o) { owner[j] = l; next.push(j); } else if (o !== l && !labels[j] && dist[j] > 110) { meet[l]++; meet[o]++; }
      }
    }
    if (s === ringAt) for (const i of next) {
      const q = owner[i] * 7;
      acc[q]++; acc[q + 1] += R[i]; acc[q + 2] += G[i]; acc[q + 3] += B[i]; acc[q + 4] += R[i] * R[i]; acc[q + 5] += G[i] * G[i]; acc[q + 6] += B[i] * B[i];
      if (bright[i] > 12 && bright[i] <= 70) gloom[owner[i]]++;
      if (glow && glow(i) > 110) lit[owner[i]]++;
      if (flat) { const o = owner[i], f = flat[i]; if (f && lead[o] === f) { vote[o]++; won[o]++; } else if (vote[o]) vote[o]--; else if (f) { lead[o] = f; vote[o] = 1; won[o] = 1; } }
    }
    front = next;
  }
  for (let l = 1; l < m; l++) {
    const z = zone[l], q = l * 7, k = acc[q] || 1;
    z.even = crests[l] ? crest[l] / crests[l] / Math.max(1, z.radius) : 0; z.radius = z.radius / 3 / u; z.long = z.area / Math.max(1, 4 * z.radius * z.radius * u * u); z.thin = Math.min(1, meet[l] / 2 / Math.max(1, perim[l])); z.pure = core[l] ? same[l] / core[l] : 0; z.soft = core[l] ? close[l] / core[l] : 0;
    let v = 0; for (let e = 1; e < 4; e++) v += acc[q + 3 + e] / k - (acc[q + e] / k) ** 2;
    z.spread = Math.sqrt(Math.max(0, v)); z.gloom = gloom[l] / k; z.lit = lit[l] / k; z.share = z.area / n * 1000; z.plate = won[l] > k * 0.5 ? lead[l] : 0;
    z.square = z.hull / ((z.x1 - z.x0 + 1) * (z.y1 - z.y0 + 1)); z.inside = 1 - z.area / Math.max(1, z.hull);
  }
  return zone;
}

/** Baguette magique : zone contiguë semblable au point cliqué, encore visible. */
export function floodSimilar(an, mask, x, y, tolerance, bgTolerance) {
  const { w, h, R, G, B, dist } = an, seed = y * w + x, hit = [];
  if (!mask[seed]) return hit;
  const r0 = R[seed], g0 = G[seed], b0 = B[seed], t2 = tolerance * tolerance, onBg = dist[seed] <= bgTolerance;
  const seen = new Uint8Array(w * h), ok = i => {
    if (seen[i] || !mask[i]) return false;
    if (onBg) return dist[i] <= bgTolerance;
    const r = R[i] - r0, g = G[i] - g0, b = B[i] - b0;
    return r * r + g * g + b * b <= t2;
  };
  const stack = [seed]; seen[seed] = 1;
  while (stack.length) {
    const i = stack.pop(), px = i % w;
    hit.push(i);
    if (px > 0 && ok(i - 1)) { seen[i - 1] = 1; stack.push(i - 1); }
    if (px < w - 1 && ok(i + 1)) { seen[i + 1] = 1; stack.push(i + 1); }
    if (i >= w && ok(i - w)) { seen[i - w] = 1; stack.push(i - w); }
    if (i < w * (h - 1) && ok(i + w)) { seen[i + w] = 1; stack.push(i + w); }
  }
  return hit;
}

/** Zone retirée contenant le point ; null si elle touche le bord (c'est le fond extérieur). */
export function removedPocket(mask, w, h, x, y) {
  const seed = y * w + x;
  if (mask[seed]) return null;
  const seen = new Uint8Array(w * h), stack = [seed], hit = []; seen[seed] = 1;
  while (stack.length) {
    const i = stack.pop(), px = i % w;
    if (px === 0 || px === w - 1 || i < w || i >= w * (h - 1)) return null;
    hit.push(i);
    for (const j of [i - 1, i + 1, i - w, i + w]) if (!seen[j] && !mask[j]) { seen[j] = 1; stack.push(j); }
  }
  return hit;
}

/** Maximum local de « bright », calculé sur une grille grossière (suffisant pour décider clair/sombre). */
function localBright(an, radius) {
  const { w, h, bright } = an, s = Math.max(1, Math.round(radius / 3));
  const gw = Math.ceil(w / s), gh = Math.ceil(h / s), g = new Uint8Array(gw * gh), o = new Uint8Array(gw * gh);
  for (let y = 0, i = 0; y < h; y++) { const gy = (y / s | 0) * gw; for (let x = 0; x < w; x++, i++) { const q = gy + (x / s | 0); if (bright[i] > g[q]) g[q] = bright[i]; } }
  for (let y = 0; y < gh; y++) for (let x = 0; x < gw; x++) {
    let m = 0;
    for (let v = Math.max(0, y - 3); v <= Math.min(gh - 1, y + 3); v++) for (let u = Math.max(0, x - 3); u <= Math.min(gw - 1, x + 3); u++) if (g[v * gw + u] > m) m = g[v * gw + u];
    o[y * gw + x] = m;
  }
  return i => o[((i / w | 0) / s | 0) * gw + ((i % w) / s | 0)];
}

/**
 * Finition : retire le liseré du fond, les miettes, lisse le contour et remplace la couleur
 * des bords par celle de l'intérieur. locks : 1 = effacé par l'utilisateur, 2 = restauré.
 */
export function refine(rgba, an, bg, base, locks, tolerance, k, { smooth = 1, ai = null, blackCloth = false, ordered = false, soft = true } = {}) {
  const { w, h, dist, bright } = an, n = w * h, dark = bg.type === 'noir';
  const mask = new Uint8Array(n);
  for (let i = 0; i < n; i++) mask[i] = locks && locks[i] ? (locks[i] === 2 ? 1 : 0) : base[i] ? 1 : 0;
  const near = dark || blackCloth ? localBright(an, 8 * k) : null;

  const u = Math.sqrt(n) / 1000, free = i => mask[i] && !(locks && locks[i] === 2) && base[i] < 2;
  const spread = (i, list, ok) => {
    const x = i % w;
    for (let d = 0; d < 4; d++) {
      const j = d === 0 ? (x ? i - 1 : -1) : d === 1 ? (x < w - 1 ? i + 1 : -1) : d === 2 ? i - w : i + w;
      if (j >= 0 && j < n && free(j) && ok(j)) { mask[j] = 0; list.push(j); }
    }
  };
  const edge = () => {
    const f = [];
    for (let i = 0; i < n; i++) {
      if (mask[i]) continue;
      const x = i % w;
      if ((x && mask[i - 1]) || (x < w - 1 && mask[i + 1]) || (i >= w && mask[i - w]) || (i < n - w && mask[i + w])) f.push(i);
    }
    return f;
  };
  const advance = (steps, ok) => { let front = edge(); for (let s = 0; s < steps && front.length; s++) { const next = []; for (const i of front) spread(i, next, ok); front = next; } };

  // 1. Fond noir : mince voile sombre resté contre les objets clairs.
  if (dark) {
    const p = ai && aiAt(ai, w, h);
    advance(Math.round(2.2 * u), i => bright[i] <= 46 && near(i) > 110 && !(p && p(i) > 0.5));
    // Éclats noirs accrochés au bord.
    const bit = new Uint8Array(n);
    for (let i = 0; i < n; i++) bit[i] = free(i) && bright[i] <= 46 ? 1 : 0;
    const b = components(bit, w, h, 1), side = new Int32Array(b.count + 1), open = new Int32Array(b.count + 1);
    for (let i = 0; i < n; i++) {
      const l = b.labels[i], x = i % w;
      if (!l) continue;
      for (let d = 0; d < 4; d++) {
        const j = d === 0 ? (x ? i - 1 : -1) : d === 1 ? (x < w - 1 ? i + 1 : -1) : d === 2 ? i - w : i + w;
        if (j < 0 || j >= n || b.labels[j] === l) continue;
        side[l]++; if (!mask[j]) open[l]++;
      }
    }
    // Un éclat est surtout entouré de fond ; une bouche ou une semelle est surtout entourée de dessin.
    for (let i = 0; i < n; i++) { const l = b.labels[i]; if (l && b.area[l] < 130 * u * u && open[l] > side[l] * 0.45 && !(p && p(i) > 0.5)) mask[i] = 0; }
  }
  // 2. Le liseré : pixels mélangés au fond, juste contre lui.
  if (bg.type !== 'photo') {
    const limit = tolerance * 1.7;
    advance(Math.max(1, Math.round((dark ? 3 : 4) * k)), dark ? i => near(i) > 110 && bright[i] < near(i) * 0.4 : i => dist[i] <= limit);
  }

  // Pointes sombres et fines qui dépassent du sujet.
  if (dark) {
    const r = Math.round(1.5 * u * 3), core = new Uint8Array(n);
    let d = distanceIn(mask, w, h, 1);
    for (let i = 0; i < n; i++) core[i] = d[i] > r ? 1 : 0;
    d = distanceIn(core, w, h, 0);
    for (let i = 0; i < n; i++) if (free(i) && bright[i] <= 46 && d[i] > r + 3) mask[i] = 0;
  }
  // Textile noir : le tissu remplace les grands aplats noirs. Ombres, textes et traits fins restent imprimés.
  if (blackCloth) {
    const r = Math.min(250, Math.round(2.5 * u * 3)), flat = new Uint8Array(n);
    for (let i = 0; i < n; i++) flat[i] = mask[i] && bright[i] <= 14 ? 1 : 0;
    let d = distanceIn(flat, w, h, 1);
    for (let i = 0; i < n; i++) flat[i] = d[i] > r ? 1 : 0;
    d = distanceIn(flat, w, h, 0);
    for (let i = 0; i < n; i++) if (bright[i] <= 20 && d[i] <= r + 3 && !(locks && locks[i] === 2)) mask[i] = 0;
  }

  // 3. Miettes et trous d'épingle.
  let c = components(mask, w, h, 1);
  const minArea = 450 * k * k, keep = new Uint8Array(c.count + 1);
  for (let l = 1; l <= c.count; l++) keep[l] = c.area[l] >= minArea ? 1 : 0;
  { // Point, tiret, apostrophe : petit mais net, et tout près d'une lettre.
    const vast = new Uint8Array(n), clear = new Int32Array(c.count + 1), close = new Uint8Array(c.count + 1);
    for (let i = 0; i < n; i++) { const l = c.labels[i]; if (keep[l]) vast[i] = 1; else if (l && (dark ? bright[i] > 120 : dist[i] > tolerance * 1.7 + 20 && (bg.type !== 'damier' || bright[i] - Math.min(an.R[i], an.G[i], an.B[i]) > 40))) clear[l]++; }
    const gap = distanceIn(vast, w, h, 0), reach = Math.min(250, 12 * u * 3);
    for (let i = 0; i < n; i++) { const l = c.labels[i]; if (l && !keep[l] && gap[i] <= reach) close[l] = 1; }
    // Jamais jugé sur sa seule taille : un signe net reste, même s'il a perdu ses bords ; le calcul de l'alpha les lui rend. Isolé, il doit être franchement net.
    for (let l = 1; l <= c.count; l++) if (!keep[l] && clear[l] > c.area[l] * (close[l] ? 0.45 : 0.6) && clear[l] >= Math.max(4, (close[l] ? 6 : 12) * k * k)) keep[l] = 1;
  }
  if (dark) { // éclats sombres isolés, invisibles sur le fond d'origine
    const lit = new Int32Array(c.count + 1);
    for (let i = 0; i < n; i++) if (bright[i] > 60) lit[c.labels[i]]++;
    for (let l = 1; l <= c.count; l++) if (lit[l] < c.area[l] * 0.15 && c.area[l] < n * 0.002) keep[l] = 0;
  }
  if (bg.type === 'damier') { // traits de grille : gris, très fins, droits, et loin de toute lettre grise ou noire
    const m = c.count + 1, x0 = new Int32Array(m).fill(w), x1 = new Int32Array(m), y0 = new Int32Array(m).fill(h), y1 = new Int32Array(m), tint = new Float64Array(m), thin = new Uint8Array(m), text = new Uint8Array(n);
    for (let i = 0; i < n; i++) { const l = c.labels[i]; if (!l) continue; const x = i % w, y = i / w | 0; if (x < x0[l]) x0[l] = x; if (x > x1[l]) x1[l] = x; if (y < y0[l]) y0[l] = y; if (y > y1[l]) y1[l] = y; tint[l] += bright[i] - Math.min(an.R[i], an.G[i], an.B[i]); }
    for (let l = 1; l < m; l++) thin[l] = tint[l] < c.area[l] * 45 && Math.min(x1[l] - x0[l], y1[l] - y0[l]) < 3 * u && Math.max(x1[l] - x0[l], y1[l] - y0[l]) < 200 * u ? 1 : 0;
    for (let i = 0; i < n; i++) { const l = c.labels[i]; if (l && keep[l] && !thin[l] && tint[l] < c.area[l] * 45 && c.area[l] > 40 * u * u && c.area[l] < n * 0.002 && base[i] !== 3) text[i] = 1; }
    const from = distanceIn(text, w, h, 0), far = new Uint8Array(m).fill(1), reach = Math.min(250, 8 * u * 3);
    for (let i = 0; i < n; i++) if (thin[c.labels[i]] && from[i] <= reach) far[c.labels[i]] = 0;
    for (let l = 1; l < m; l++) if (thin[l] && far[l]) keep[l] = 0;
  }
  if (ordered) { // miettes laissées autour de ce qui vient d'être effacé
    const beside = new Uint8Array(c.count + 1);
    for (let i = 0; i < n; i++) if (mask[i] && ((i % w && locks[i - 1] === 1) || (i % w < w - 1 && locks[i + 1] === 1) || (i >= w && locks[i - w] === 1) || (i < n - w && locks[i + w] === 1))) beside[c.labels[i]] = 1;
    for (let l = 1; l <= c.count; l++) if (beside[l] && c.area[l] < n * 0.0008) keep[l] = 0;
  }
  if (locks) for (let i = 0; i < n; i++) if (locks[i] === 2) keep[c.labels[i]] = 1;
  keep[0] = 0;
  for (let i = 0; i < n; i++) if (mask[i] && !keep[c.labels[i]]) mask[i] = 0;
  c = components(mask, w, h, 0, c.labels);
  for (let i = 0; i < n; i++) if (!mask[i] && c.area[c.labels[i]] < 40 * k * k && !c.border[c.labels[i]] && !(locks && locks[i] === 1)) mask[i] = 1;

  // 4. Contour lissé et anticrénelé, rentré d'environ un demi-pixel.
  const alpha = new Uint8Array(n);
  for (let i = 0; i < n; i++) alpha[i] = mask[i] ? 255 : 0;
  boxBlur(alpha, w, h, Math.max(1, Math.round((1 + smooth) * k)), 2);
  for (let i = 0; i < n; i++) alpha[i] = Math.max(0, Math.min(255, (alpha[i] - 128) * 3.1));

  // 5. Couleur des bords reprise à l'intérieur du sujet.
  const out = new Uint8ClampedArray(rgba), d = distanceIn(mask, w, h, 1), depth = Math.max(3, Math.round(4 * k * 3));
  const done = new Uint8Array(n);
  let ring = [];
  for (let i = 0; i < n; i++) {
    if (!mask[i]) continue;
    const x = i % w;
    const ridge = d[i] > 3 && d[i] >= (x ? d[i - 1] : 0) && d[i] >= (x < w - 1 ? d[i + 1] : 0) && d[i] >= (i >= w ? d[i - w] : 0) && d[i] >= (i < n - w ? d[i + w] : 0);
    if (d[i] > depth || ridge || (near && near(i) < 110)) { done[i] = 1; if (d[i] <= depth + 4) ring.push(i); }
  }
  for (let s = 0; s < Math.ceil(12 * k) && ring.length; s++) {
    const next = [];
    for (const i of ring) {
      const x = i % w;
      for (const j of [x ? i - 1 : -1, x < w - 1 ? i + 1 : -1, i - w, i + w]) {
        if (j < 0 || j >= n || done[j]) continue;
        done[j] = 1; next.push(j);
        out[j * 4] = out[i * 4]; out[j * 4 + 1] = out[i * 4 + 1]; out[j * 4 + 2] = out[i * 4 + 2];
      }
    }
    ring = next;
  }
  // Liseré retrouvé sur un damier : blanc pur, sans reste de carreau gris. La lettre qu'il entoure n'est pas touchée.
  for (let i = 0; i < n; i++) if (base[i] === 3) { const q = i * 4, top = Math.max(rgba[q], rgba[q + 1], rgba[q + 2]), low = Math.min(rgba[q], rgba[q + 1], rgba[q + 2]); if (top - low < 48 && top > 120) out[q] = out[q + 1] = out[q + 2] = 252; else { out[q] = rgba[q]; out[q + 1] = rgba[q + 1]; out[q + 2] = rgba[q + 2]; } }
  // 6. Transparence exacte des bords et des lueurs, quand la couleur du fond est connue.
  let veiled = 0;
  if (soft && !blackCloth && bg.type !== 'photo' && bg.type !== 'transparent') {
    const reach = Math.max(2, Math.round(4 * k)) + 1, held = ai?.exact ? aiAt(ai, w, h) : null;
    edgeAlpha(rgba, out, mask, alpha, w, h, bg, reach, reach + 1, i => locks && locks[i] === 1);
    if ((held && bg.type !== 'damier') || bg.type === 'couleur') veiled = glow(rgba, out, mask, alpha, an, bg.a, w, h, 4 * k, i => base[i] > 1 || (locks && locks[i] === 2) || (held && held(i) > 0.1));
  }
  for (let i = 0; i < n; i++) out[i * 4 + 3] = alpha[i];
  return { out, mask, veiled };
}

const CRC = (() => { const t = new Uint32Array(256); for (let i = 0; i < 256; i++) { let c = i; for (let j = 0; j < 8; j++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1; t[i] = c >>> 0; } return t; })();

/** Inscrit dans un PNG la résolution d'impression (pHYs) et le profil de couleur standard (sRGB). */
export function setPngDpi(png, dpi) {
  const chunk = (type, data) => {
    const c = new Uint8Array(data.length + 12), v = new DataView(c.buffer); let s = 0xFFFFFFFF;
    v.setUint32(0, data.length); c.set([...type].map(k => k.charCodeAt(0)), 4); c.set(data, 8);
    for (let i = 4; i < c.length - 4; i++) s = CRC[(s ^ c[i]) & 255] ^ (s >>> 8);
    v.setUint32(c.length - 4, (s ^ 0xFFFFFFFF) >>> 0);
    return c;
  };
  const size = new Uint8Array(9), v = new DataView(size.buffer), ppm = Math.round(dpi / 0.0254); v.setUint32(0, ppm); v.setUint32(4, ppm); size[8] = 1;
  const parts = [png.subarray(0, 33), chunk('sRGB', new Uint8Array(1)), chunk('pHYs', size)], dv = new DataView(png.buffer, png.byteOffset, png.byteLength);
  for (let p = 33; p < png.length;) { // recopie, sans doublon ni profil contraire
    const len = dv.getUint32(p) + 12, type = String.fromCharCode(...png.subarray(p + 4, p + 8));
    if (!['pHYs', 'sRGB', 'gAMA', 'cHRM', 'iCCP'].includes(type)) parts.push(png.subarray(p, p + len));
    p += len;
  }
  const res = new Uint8Array(parts.reduce((s, a) => s + a.length, 0));
  let o = 0; for (const a of parts) { res.set(a, o); o += a.length; }
  return res;
}
