/**
 * Lecture de la scène : les objets reconnus par SAM 3 deviennent des cartes « ceci est un objet / ceci est le fond ».
 * Fonctions pures. scene = { size, items: [{ word, score, box: [x0,y0,x1,y1] en 0..1, mask: Int8Array(size²), logits × 8 }] }
 */
const sigmoid = Float32Array.from({ length: 256 }, (_, i) => 1 / (1 + Math.exp(-(i > 127 ? i - 256 : i) / 8)));
export const probability = v => sigmoid[v & 255];

/** Mots qui désignent la planche entière : inutiles pour séparer un objet du fond. */
const WHOLE = new Set(['background', 'illustration', 'photo', 'picture', 'image', 'poster', 'collage', 'design', 'graphic', 'artwork', 'drawing', 'text', 'word', 'lettering', 'caption', 'number', 'title', 'logo', 'signature']); // logo : le masque comble les vides entre les lettres

/** Part du cadre de l'image couverte par un masque : proche de 1 = l'objet englobe tout, fond compris. */
function frameShare(mask, n) {
  let k = 0;
  for (let i = 0; i < n; i++) k += (mask[i] > 0) + (mask[n * (n - 1) + i] > 0) + (mask[i * n] > 0) + (mask[i * n + n - 1] > 0);
  return k / (4 * n);
}

/** Objets fiables, sans ceux qui englobent toute l'image. */
export function objects(scene, floor = 0.5) {
  return scene.items.filter(o => o.score >= floor && !WHOLE.has(o.word) && frameShare(o.mask, scene.size) < 0.6);
}

/** Réunit plusieurs masques : la valeur la plus sûre l'emporte. */
export function union(scene, items) {
  const n = scene.size, data = new Float32Array(n * n), top = new Int8Array(n * n).fill(-127);
  for (const { mask } of items) for (let i = 0; i < top.length; i++) if (mask[i] > top[i]) top[i] = mask[i];
  for (let i = 0; i < data.length; i++) data[i] = items.length ? probability(top[i]) : 0;
  return { data, w: n, h: n };
}

function boxMean(src, w, h, r) {
  const tmp = new Float32Array(w * h), out = new Float32Array(w * h);
  for (let y = 0; y < h; y++) {
    let s = 0, q = y * w;
    for (let x = -r; x < w; x++) {
      if (x + r < w) s += src[q + x + r];
      if (x - r - 1 >= 0) s -= src[q + x - r - 1];
      if (x >= 0) tmp[q + x] = s / (Math.min(w - 1, x + r) - Math.max(0, x - r) + 1);
    }
  }
  const s = new Float32Array(w);
  for (let y = -r; y < h; y++) {
    if (y + r < h) for (let x = 0, q = (y + r) * w; x < w; x++) s[x] += tmp[q + x];
    if (y - r - 1 >= 0) for (let x = 0, q = (y - r - 1) * w; x < w; x++) s[x] -= tmp[q + x];
    if (y >= 0) { const k = Math.min(h - 1, y + r) - Math.max(0, y - r) + 1; for (let x = 0, q = y * w; x < w; x++) out[q + x] = s[x] / k; }
  }
  return out;
}

export function resize(map, w, h) {
  const out = new Float32Array(w * h), { data: d } = map;
  for (let y = 0, i = 0; y < h; y++) {
    const fy = Math.max(0, Math.min(map.h - 1.001, (y + 0.5) * map.h / h - 0.5)), y0 = fy | 0, ty = fy - y0;
    for (let x = 0; x < w; x++, i++) {
      const fx = Math.max(0, Math.min(map.w - 1.001, (x + 0.5) * map.w / w - 0.5)), x0 = fx | 0, tx = fx - x0, q = y0 * map.w + x0;
      out[i] = (d[q] * (1 - tx) + d[q + 1] * tx) * (1 - ty) + (d[q + map.w] * (1 - tx) + d[q + map.w + 1] * tx) * ty;
    }
  }
  return { data: out, w, h };
}

/**
 * Colle une carte grossière aux contours réels de l'image (filtre guidé). La luminosité est
 * prise en racine carrée : un objet noir sur un fond noir garde ainsi un bord exploitable.
 */
export function snap(map, source) {
  const { w, h, data: d } = source, n = w * h, p = resize(map, w, h).data, g = new Float32Array(n);
  for (let i = 0; i < n; i++) g[i] = Math.sqrt((0.3 * d[i * 4] + 0.59 * d[i * 4 + 1] + 0.11 * d[i * 4 + 2]) / 255);
  const r = Math.max(2, Math.round(1.5 * Math.max(w, h) / map.w)), mul = (a, b) => { const o = new Float32Array(n); for (let i = 0; i < n; i++) o[i] = a[i] * b[i]; return boxMean(o, w, h, r); };
  const mg = boxMean(g, w, h, r), mp = boxMean(p, w, h, r), gg = mul(g, g), gp = mul(g, p), a = new Float32Array(n), b = new Float32Array(n);
  for (let i = 0; i < n; i++) { a[i] = (gp[i] - mg[i] * mp[i]) / (gg[i] - mg[i] * mg[i] + 2e-4); b[i] = mp[i] - a[i] * mg[i]; }
  const ma = boxMean(a, w, h, r), mb = boxMean(b, w, h, r), out = new Float32Array(n);
  for (let i = 0; i < n; i++) out[i] = Math.max(0, Math.min(1, ma[i] * g[i] + mb[i]));
  return { data: out, w, h };
}

/** Carte des objets et carte du fond, calées sur les contours de l'image d'origine. */
export function readScene(scene, source, extra = []) {
  const list = [...new Set([...objects(scene), ...extra])], back = scene.items.filter(o => o.word === 'background' && o.score >= 0.6);
  return { objects: list, seen: list.length ? { ...snap(union(scene, list), source), exact: true } : null, ground: back.length ? resize(union(scene, back), source.w, source.h) : null };
}

/** Couleurs simples, à partir de la teinte, de la saturation et de la valeur. */
function isColour(name, r, g, b) {
  const v = Math.max(r, g, b) / 255, c = v - Math.min(r, g, b) / 255, s = v ? c / v : 0, R = r / 255, G = g / 255;
  const hue = !c ? 0 : v === R ? 60 * (((G - b / 255) / c + 6) % 6) : v === G ? 60 * ((b / 255 - R) / c + 2) : 60 * ((R - G) / c + 4);
  const vivid = s > 0.35 && v > 0.25, between = (a, z) => vivid && hue >= a && hue < z;
  switch (name) {
    case 'black': return v < 0.28;
    case 'white': return v > 0.72 && s < 0.18;
    case 'grey': return s < 0.18 && v >= 0.28 && v <= 0.75;
    case 'red': return vivid && (hue < 14 || hue >= 345);
    case 'orange': return between(14, 42) && v > 0.6;
    case 'brown': return s > 0.25 && hue >= 8 && hue < 45 && v < 0.62 && v > 0.15;
    case 'yellow': return between(42, 70);
    case 'gold': return s > 0.3 && hue >= 30 && hue < 58 && v > 0.35;
    case 'green': return between(70, 165);
    case 'blue': return between(165, 255);
    case 'purple': return between(255, 300);
    case 'pink': return s > 0.18 && v > 0.55 && hue >= 300 && hue < 350;
    case 'beige': return s > 0.08 && s < 0.4 && v > 0.65 && hue >= 20 && hue < 55;
    default: return true;
  }
}

/** Objets visés par une étape : bon nom, puis bonne couleur et bonne position si elles sont précisées. */
export function choose(scene, words, { colour, place } = {}, source, floor = 0.4) {
  const n = scene.size;
  let list = scene.items.filter(o => words.includes(o.word) && o.score >= floor);
  if (colour && list.length) {
    const share = list.map(({ mask }) => {
      let k = 0, hit = 0;
      for (let i = 0; i < mask.length; i += 3) if (mask[i] > 0) {
        const p = (((i / n | 0) + 0.5) * source.h / n | 0) * source.w + ((i % n + 0.5) * source.w / n | 0);
        k++; if (isColour(colour, source.data[p * 4], source.data[p * 4 + 1], source.data[p * 4 + 2])) hit++;
      }
      return k ? hit / k : 0;
    }), top = Math.max(...share), limit = Math.max(0.12, Math.min(0.4, top * 0.7));
    list = list.filter((_, i) => share[i] >= limit);
  }
  if (place && list.length > 1) {
    const at = o => place === 'left' || place === 'right' ? (o.box[0] + o.box[2]) / 2 : (o.box[1] + o.box[3]) / 2, sign = place === 'right' || place === 'bottom' ? 1 : -1;
    if (place === 'middle') { const d = o => Math.hypot((o.box[0] + o.box[2]) / 2 - 0.5, (o.box[1] + o.box[3]) / 2 - 0.5), best = Math.min(...list.map(d)); list = list.filter(o => d(o) <= best + 0.08); }
    else { const side = list.filter(o => (at(o) - 0.5) * sign > 0.05); list = side.length ? side : [list.reduce((a, b) => (at(b) - at(a)) * sign > 0 ? b : a)]; }
  }
  return list;
}

/**
 * Vraie photo : quels objets forment le sujet ? Ceux que le modèle de premier plan voit nettement,
 * plus tout ce qui est posé dessus (lunettes, chapeau, bijoux…), même de la couleur du décor.
 */
export function subject(scene, front) {
  const n = scene.size, list = objects(scene), size = o => { let k = 0; for (const v of o.mask) k += v > 0; return k; };
  if (!list.length) return [];
  if (!front) { const best = list.reduce((a, b) => (b.word === 'person' ? 2 : 1) * size(b) > (a.word === 'person' ? 2 : 1) * size(a) ? b : a), on = best.mask; return list.filter(o => o === best || overlap(o.mask, on) > 0.5); }
  const p = resize(front, n, n).data;
  const chosen = list.filter(({ mask }) => { let k = 0, s = 0; for (let i = 0; i < mask.length; i++) if (mask[i] > 0) { k++; s += p[i]; } return k && s / k > 0.6; });
  const all = new Int8Array(n * n).fill(-127);
  for (const { mask } of chosen) for (let i = 0; i < all.length; i++) if (mask[i] > all[i]) all[i] = mask[i];
  return list.filter(o => chosen.includes(o) || overlap(o.mask, all) > 0.6);
}
function overlap(mask, on) { let k = 0, s = 0; for (let i = 0; i < mask.length; i++) if (mask[i] > 0) { k++; if (on[i] > 0) s++; } return k ? s / k : 0; }

/** Morceaux d'un même tenant d'une carte binaire. */
function pieces(map, w, h) {
  const label = new Int32Array(w * h), list = [];
  for (let s = 0; s < map.length; s++) {
    if (!map[s] || label[s]) continue;
    const id = list.length + 1, all = [s]; label[s] = id;
    for (let k = 0; k < all.length; k++) { const i = all[k], x = i % w; for (const j of [x ? i - 1 : -1, x < w - 1 ? i + 1 : -1, i - w, i + w]) if (j >= 0 && j < map.length && map[j] && !label[j]) { label[j] = id; all.push(j); } }
    list.push(all);
  }
  return list;
}

/**
 * Zone à effacer, à la taille de la source : les objets demandés et leur liseré, sans mordre sur les voisins.
 * printed : textes et logos. Un morceau entouré par un objet (numéro d'un maillot, mot d'un autocollant) est épargné,
 * car l'effacer percerait l'objet ; sauf s'il n'y a rien d'autre à effacer.
 */
export function eraser(scene, { gone = [], printed = [], keep = [] }, source) {
  const { w, h } = source, every = [...gone, ...printed], map = new Uint8Array(w * h);
  const near = objects(scene).filter(o => !every.some(d => d === o || overlap(o.mask, d.mask) > 0.8)), stop = [...new Set([...near, ...keep])];
  const s = stop.length ? snap(union(scene, stop), source).data : null, unit = Math.sqrt(w * h) * 0.009;
  const mark = items => { const m = new Uint8Array(w * h), g = snap(union(scene, items), source).data; for (let i = 0; i < m.length; i++) m[i] = g[i] > 0.35 && !(s && !printed.length && s[i] > g[i] + 0.1) ? 1 : 0; return m; };
  if (gone.length) map.set(mark(gone));
  let spared = 0;
  if (printed.length) {
    const m = mark(printed), list = pieces(m, w, h), reach = Math.max(2, Math.round(unit)), free = [], held = [];
    for (const all of list) {
      let ring = 0, inside = 0;
      for (const i of all) {
        const x = i % w, y = i / w | 0;
        for (const [dx, dy] of [[-reach, 0], [reach, 0], [0, -reach], [0, reach]]) { const X = x + dx, Y = y + dy; if (X < 0 || Y < 0 || X >= w || Y >= h || m[Y * w + X]) continue; ring++; if (s && s[Y * w + X] > 0.5) inside++; }
      }
      (ring && inside / ring > 0.6 ? held : free).push(all);
    }
    const big = list => list.reduce((n, a) => n + a.length, 0), chosen = big(free) > w * h * 1e-4 ? free : [...free, ...held];
    if (chosen === free && big(held) > w * h * 1e-4) spared = held.length;
    for (const all of chosen) for (const i of all) map[i] = 1;
  }
  let front = [];
  for (let i = 0; i < map.length; i++) if (map[i]) front.push(i);
  for (let step = Math.round(unit); step > 0 && front.length; step--) {
    const next = [];
    for (const i of front) {
      const x = i % w;
      for (const j of [x ? i - 1 : -1, x < w - 1 ? i + 1 : -1, i - w, i + w]) if (j >= 0 && j < map.length && !map[j] && !(s && s[j] > 0.35)) { map[j] = 1; next.push(j); }
    }
    front = next;
  }
  return { data: map, w, h, spared };
}

/** Un trou fermé que l'autre modèle voit au premier plan est un contenu (café dans une tasse), pas du fond. */
function fillContents(ai, front) {
  const { data, w, h } = ai, hole = new Uint8Array(w * h), f = resize(front, w, h).data;
  for (let i = 0; i < hole.length; i++) hole[i] = data[i] < 0.5 ? 1 : 0;
  for (const all of pieces(hole, w, h)) {
    let edge = false, sum = 0;
    for (const i of all) { const x = i % w; if (!x || x === w - 1 || i < w || i >= w * (h - 1)) { edge = true; break; } sum += f[i]; }
    if (!edge && sum / all.length > 0.7) for (const i of all) data[i] = 1;
  }
}

/** Certaines choses se trouvent mieux sous un autre nom. */
const ALIAS = { text: ['lettering', 'caption'], trousers: ['trousers', 'clothing'], logo: ['logo', 'shield'] };
export const names = what => ALIAS[what] || [what];

/**
 * Traduit la demande en cartes, à la taille de la source.
 * front : carte du sujet par un second modèle, pour les vraies photos.
 * @returns ai : objets · ground : fond · order : 1 = à effacer · report : étapes avec le nombre d'objets trouvés
 */
export function plan(scene, steps, { source, photo = false, front = null }) {
  const { w, h } = source, picked = steps.map(t => choose(scene, names(t.what), t, source));
  const report = steps.map((t, i) => ({ ...t, found: picked[i].length })), flat = t => ['text', 'logo', 'signature'].includes(t.what);
  const of = test => [...new Set(steps.flatMap((t, i) => test(t) ? picked[i] : []))], keep = of(t => t.do === 'keep'), only = of(t => t.do === 'only');
  const gone = of(t => t.do === 'remove' && !flat(t)), printed = of(t => t.do === 'remove' && flat(t));
  let ai = null, ground = null, order = null;
  if (photo) {
    const list = only.length ? only : [...new Set([...subject(scene, front), ...keep])];
    if (list.length) ai = { ...snap(union(scene, list), source), exact: true };
    if (ai && front && only.length) fillContents(ai, front);
    if (ai && front && !only.length) { // ce qui n'a pas de nom, mais que l'autre modèle voit nettement
      const f = resize(front, w, h).data;
      for (let i = 0; i < f.length; i++) if (f[i] > 0.9 && f[i] > ai.data[i]) ai.data[i] = f[i];
    }
  } else { const r = readScene(scene, source, [...keep, ...only].filter(o => o.word !== 'signature')); // le masque d'une signature comble le vide entre ses traits
    ai = r.seen; ground = r.ground; }
  if (only.length || gone.length || printed.length) {
    order = gone.length || printed.length ? eraser(scene, { gone, printed, keep }, source) : { data: new Uint8Array(w * h), w, h };
    if (only.length) { const o = photo && ai ? ai.data : snap(union(scene, only), source).data; for (let i = 0; i < o.length; i++) if (o[i] < 0.42) order.data[i] = 1; }
    if (order.spared) report.forEach(r => { if (r.do === 'remove' && flat(r)) r.spared = order.spared; });
  }
  return { ai, ground, order, report };
}

/** Un cadre photo compte comme un objet : rien n'y est pris pour du fond. */
export function addFrames(ai, frames) {
  if (ai) for (const f of frames) for (let y = f.y0; y <= f.y1; y++) ai.data.fill(1, y * ai.w + f.x0, y * ai.w + f.x1 + 1);
  return ai;
}

/** Écussons et logos, à laisser à plat ; un chiffre ou un mot pris pour un logo n'en est pas un. */
export function emblems(scene) {
  const text = scene.items.filter(o => ['number', 'lettering', 'caption'].includes(o.word) && o.score > 0.4);
  return scene.items.filter(o => (o.word === 'shield' || o.word === 'logo') && o.score > 0.4 && !text.some(t => overlap(o.mask, t.mask) > 0.6));
}

/** Chiffres isolés, comme un numéro de joueur : carte à la taille de la source, ou null. */
export function digits(scene, { w, h }) {
  const list = scene.items.filter(o => o.word === 'number' && o.score > 0.6);
  return list.length ? resize(union(scene, list), w, h) : null;
}

/** Signatures vues par l'IA : carte à la taille de la source, ou null. */
export function signatures(scene, { w, h }) {
  const list = scene.items.filter(o => o.word === 'signature' && o.score > 0.5);
  return list.length ? resize(union(scene, list), w, h) : null;
}
