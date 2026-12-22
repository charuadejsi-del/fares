// Moteur de détourage : fonctions pures sur tableaux typés, sans dépendance (testable avec Node).
// Convention des masques : 1 = sujet conservé, 0 = fond retiré.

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

/**
 * Premier détourage : fond relié aux bords + poches enfermées qui sont à coup sûr du fond.
 * k = facteur d'échelle des réglages (1 pour une image agrandie ×4).
 */
export function autoMask(an, bg, tolerance, k) {
  const { w, h, dist, bright, R, G, B } = an, n = w * h, like = new Uint8Array(n);
  for (let i = 0; i < n; i++) like[i] = dist[i] <= tolerance ? 1 : 0;
  const c = components(like, w, h, 1), m = c.count + 1, drop = new Uint8Array(m);
  const sum = new Float64Array(m), lo = new Int32Array(m), hi = new Int32Array(m), radius = new Uint8Array(m);
  const depth = distanceIn(like, w, h, 1);
  const inner = new Int32Array(m), over = new Int32Array(m), gap = new Float64Array(m); // hors bords, où les tons se mélangent
  const la = lum(...bg.a), lb = lum(...bg.b), t1 = la + (lb - la) * 0.35, t2 = la + (lb - la) * 0.65;
  for (let i = 0; i < n; i++) {
    const l = c.labels[i];
    if (!l) continue;
    sum[l] += bright[i];
    if (depth[i] > radius[l]) radius[l] = depth[i];
    const v = lum(R[i], G[i], B[i]);
    if (depth[i] < 9 * k) continue;
    inner[l]++; gap[l] += dist[i];
    if (v > lb + 14) over[l]++; else if (v < t1) lo[l]++; else if (v > t2) hi[l]++;
  }
  for (let l = 1; l < m; l++) {
    const r = radius[l] / 3, a = c.area[l];
    if (c.border[l]) drop[l] = 1;
    // Fond noir : seul un noir pur et large est du fond ; les ombres (cheveux) sont plus grises ou étroites.
    else if (bg.type === 'noir') drop[l] = sum[l] / a < 1.7 + Math.max(...bg.a) && r >= 24 * k ? 1 : 0;
    // Damier : les deux gris doivent être présents, et purs : sinon c'est un blanc ou un gris du dessin.
    else if (bg.type === 'damier') drop[l] = inner[l] >= 60 * k * k && gap[l] < inner[l] * 6 && over[l] < inner[l] * 0.08 && lo[l] > inner[l] * 0.12 && hi[l] > inner[l] * 0.12 ? 1 : 0;
    else if (bg.type === 'couleur') drop[l] = a >= 200 * k * k ? 1 : 0;
    // Fond blanc/gris uni : ambigu (lettres blanches…), laissé au clic de l'utilisateur.
  }
  const mask = like;
  for (let i = 0; i < n; i++) mask[i] = drop[c.labels[i]] ? 0 : 1;
  return mask;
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
export function refine(rgba, an, bg, base, locks, tolerance, k, smooth = 1) {
  const { w, h, dist, bright } = an, n = w * h, dark = bg.type === 'noir';
  const mask = new Uint8Array(n);
  for (let i = 0; i < n; i++) mask[i] = locks && locks[i] ? (locks[i] === 2 ? 1 : 0) : base[i];
  const near = dark ? localBright(an, 15 * k) : null;

  // 1. Le fond avance dans son propre liseré.
  const limit = dark ? 60 : tolerance * 1.7, steps = Math.max(1, Math.round((dark ? 12 : 4) * k));
  let front = [];
  const tryPush = (j, list) => {
    if (!mask[j] || (locks && locks[j] === 2) || dist[j] > limit || (near && near(j) < 120)) return;
    mask[j] = 0; list.push(j);
  };
  const spread = (i, list) => {
    const x = i % w;
    if (x > 0) tryPush(i - 1, list);
    if (x < w - 1) tryPush(i + 1, list);
    if (i >= w) tryPush(i - w, list);
    if (i < n - w) tryPush(i + w, list);
  };
  for (let i = 0; i < n; i++) {
    if (mask[i]) continue;
    const x = i % w;
    if ((x && mask[i - 1]) || (x < w - 1 && mask[i + 1]) || (i >= w && mask[i - w]) || (i < n - w && mask[i + w])) front.push(i);
  }
  for (let s = 0; s < steps && front.length; s++) { const next = []; for (const i of front) spread(i, next); front = next; }

  // 2. Fond noir : retire les traits sombres et fins détachés des contours clairs.
  if (dark) {
    const r = Math.round(7 * k * 3), d = distanceIn(mask, w, h, 1), core = new Uint8Array(n);
    for (let i = 0; i < n; i++) core[i] = d[i] > r ? 1 : 0;
    const back = distanceIn(core, w, h, 0);
    for (let i = 0; i < n; i++) if (mask[i] && bright[i] < 35 && back[i] > r + 3 && !(locks && locks[i] === 2)) mask[i] = 0;
  }

  // 3. Miettes et trous d'épingle.
  let c = components(mask, w, h, 1);
  const minArea = 450 * k * k, keep = new Uint8Array(c.count + 1);
  for (let l = 1; l <= c.count; l++) keep[l] = c.area[l] >= minArea ? 1 : 0;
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
    if (d[i] > depth || ridge || (near && near(i) < 120)) { done[i] = 1; if (d[i] <= depth + 4) ring.push(i); }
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
  for (let i = 0; i < n; i++) out[i * 4 + 3] = alpha[i];
  return { out, mask };
}

const CRC = (() => { const t = new Uint32Array(256); for (let i = 0; i < 256; i++) { let c = i; for (let j = 0; j < 8; j++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1; t[i] = c >>> 0; } return t; })();

/** Inscrit la résolution d'impression (bloc pHYs) dans un PNG. */
export function setPngDpi(png, dpi) {
  const ppm = Math.round(dpi / 0.0254), chunk = new Uint8Array(21), v = new DataView(chunk.buffer);
  v.setUint32(0, 9); chunk.set([112, 72, 89, 115], 4); v.setUint32(8, ppm); v.setUint32(12, ppm); chunk[16] = 1;
  let c = 0xFFFFFFFF;
  for (let i = 4; i < 17; i++) c = CRC[(c ^ chunk[i]) & 255] ^ (c >>> 8);
  v.setUint32(17, (c ^ 0xFFFFFFFF) >>> 0);
  const parts = [png.subarray(0, 33), chunk];
  const dv = new DataView(png.buffer, png.byteOffset, png.byteLength);
  for (let p = 33; p < png.length;) { // recopie sans un éventuel pHYs existant
    const len = dv.getUint32(p) + 12, isPhys = png[p + 4] === 112 && png[p + 5] === 72 && png[p + 6] === 89 && png[p + 7] === 115;
    if (!isPhys) parts.push(png.subarray(p, p + len));
    p += len;
  }
  const res = new Uint8Array(parts.reduce((s, a) => s + a.length, 0));
  let o = 0; for (const a of parts) { res.set(a, o); o += a.length; }
  return res;
}
