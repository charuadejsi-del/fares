/**
 * Cadres photo : rectangles droits posés sur un fond uni, même quand la photo est presque aussi sombre que le fond.
 * seen : carte des objets reconnus (0..1). Un personnage devant un cadre en cache le bord : cette partie ne compte pas.
 * Fonction pure. Rend une liste { x0, y0, x1, y1 } en pixels de la source, bornes comprises.
 */
export function findFrames({ data, w, h }, bg, seen = null) {
  if (bg.type !== 'noir' && bg.type !== 'uni') return [];
  const n = w * h, v = new Float32Array(n), [r, g, b] = bg.a;
  for (let i = 0; i < n; i++) v[i] = Math.max(Math.abs(data[i * 4] - r), Math.abs(data[i * 4 + 1] - g), Math.abs(data[i * 4 + 2] - b));
  const CALM = 4.5, STEP = 3.5, get = (x, y) => v[y * w + x];

  /** Indicateur de bord : fond calme d'un côté, image de l'autre, moyenné le long du bord. along = 1 : bord vertical. */
  const edges = (vertical, sign) => {
    const out = new Uint8Array(n), A = vertical ? w : h, B = vertical ? h : w, at = vertical ? (a, c) => v[c * w + a] : (a, c) => v[a * w + c];
    for (let a = 4; a < A - 4; a++) {
      let far = 0, near = 0; // sommes glissantes sur 7 pixels le long du bord
      const band = c => { let o = 0, i = 0; for (let k = 2; k <= 4; k++) o += at(a - sign * k, c); for (let k = 1; k <= 4; k++) i += at(a + sign * k, c); return [o / 3, i / 4]; };
      const list = Array.from({ length: B }, (_, c) => band(c));
      for (let c = 0; c < B; c++) {
        if (c < 7) { far = near = 0; for (let k = Math.max(0, c - 3); k <= Math.min(B - 1, c + 3); k++) { far += list[k][0]; near += list[k][1]; } far /= Math.min(7, c + 4); near /= Math.min(7, c + 4); }
        else { far = near = 0; for (let k = c - 3; k <= Math.min(B - 1, c + 3); k++) { far += list[k][0]; near += list[k][1]; } const m = Math.min(7, B - c + 3); far /= m; near /= m; }
        if (far <= CALM && near >= far + STEP) out[vertical ? c * w + a : a * w + c] = 1;
      }
    }
    return out;
  };
  const maps = { L: edges(true, 1), R: edges(true, -1), T: edges(false, 1), B: edges(false, -1) };

  /** Positions où un bord droit assez long existe ; sums : cumul le long du bord, à ± 1 pixel. */
  const lines = (map, vertical) => {
    const A = vertical ? w : h, B = vertical ? h : w, sums = [], strong = [];
    for (let a = 0; a < A; a++) {
      const s = new Uint32Array(B + 1);
      for (let c = 0; c < B; c++) { let hit = 0; for (let k = Math.max(0, a - 1); k <= Math.min(A - 1, a + 1); k++) hit |= map[vertical ? c * w + k : k * w + c]; s[c + 1] = s[c] + hit; }
      sums.push(s);
      const span = Math.round(B * 0.07); let best = 0;
      for (let c = 0; c + span <= B; c += 4) best = Math.max(best, s[c + span] - s[c]);
      strong.push(best >= span * 0.8 ? s[B] : 0);
    }
    const keep = [];
    for (let a = 0; a < A; a++) if (strong[a] && !keep.some(k => Math.abs(k - a) <= 2 && strong[k] >= strong[a])) { for (let k = keep.length - 1; k >= 0; k--) if (Math.abs(keep[k] - a) <= 2) keep.splice(k, 1); keep.push(a); }
    return { keep: keep.sort((p, q) => strong[q] - strong[p]).slice(0, 40), sums };
  };
  const hidden = vertical => {
    const A = vertical ? w : h, B = vertical ? h : w;
    return Array.from({ length: A }, (_, a) => { const s = new Uint32Array(B + 1); for (let c = 0; c < B; c++) s[c + 1] = s[c] + (seen && seen.data[vertical ? c * w + a : a * w + c] > 0.4 ? 1 : 0); return s; });
  };
  const L = lines(maps.L, true), R = lines(maps.R, true), T = lines(maps.T, false), B = lines(maps.B, false);
  const HV = hidden(true), HH = hidden(false);
  const share = (line, at, from, to) => {
    const all = to - from + 1, gone = (line === L || line === R ? HV : HH)[at], cut = gone[to + 1] - gone[from], hit = line.sums[at][to + 1] - line.sums[at][from];
    return all - cut < all * 0.2 ? 0.1 : Math.min(1, hit / (all - cut));
  };
  /** Une photo a des passages doux et beaucoup de teintes ; un bloc de texte, des bords vifs et quelques aplats. */
  const isPhoto = (x0, y0, x1, y1) => {
    const tint = new Map(); let k = 0, sharp = 0, calm = 0, light = 0;
    for (let y = y0 + 3; y < y1 - 3; y++) for (let x = x0 + 3; x < x1 - 3; x++) {
      const i = y * w + x, q = i * 4;
      if (seen && seen.data[i] > 0.4) continue; // on juge la photo, pas le personnage posé devant
      k++;
      if (v[i] <= 3) calm++;
      if (Math.max(Math.abs(v[i + 1] - v[i]), Math.abs(v[i + w] - v[i])) > 60) sharp++;
      if (v[i] > 70) { light++; const c = (data[q] / 24 | 0) * 121 + (data[q + 1] / 24 | 0) * 11 + (data[q + 2] / 24 | 0); tint.set(c, (tint.get(c) || 0) + 1); }
    }
    const top = [...tint.values()].sort((p, q) => q - p).slice(0, 3).reduce((p, q) => p + q, 0);
    return !k || calm < k * 0.12 && sharp < k * 0.15 && top < Math.max(k * 0.08, light * 0.7);
  };
  /** Une gouttière de fond traverse le rectangle : ce sont deux cadres, pas un. */
  const split = (x0, y0, x1, y1) => {
    for (const vertical of [true, false]) {
      const [a0, a1, c0, c1] = vertical ? [x0, x1, y0, y1] : [y0, y1, x0, x1];
      for (let a = a0 + 6, run = 0; a <= a1 - 6; a++) {
        let calm = 0; for (let c = c0; c <= c1; c += 2) if ((vertical ? get(a, c) : get(c, a)) <= CALM) calm++;
        run = calm / ((c1 - c0) / 2 + 1) > 0.7 ? run + 1 : 0;
        if (run >= 3) return true;
      }
    }
    return false;
  };
  /** Une photo remplit ses coins ; une plaque arrondie ou deux plaques voisines y laissent voir le fond. */
  const cornered = (x0, y0, x1, y1) => {
    let shown = 0, full = 0;
    for (const [cx, cy, sx, sy] of [[x0, y0, 1, 1], [x1, y0, -1, 1], [x0, y1, 1, -1], [x1, y1, -1, -1]]) {
      let sum = 0, hid = 0;
      for (let a = 2; a < 7; a++) for (let b = 2; b < 7; b++) { const i = (cy + sy * b) * w + cx + sx * a; sum += v[i]; if (seen && seen.data[i] > 0.4) hid++; }
      if (hid > 8) continue;
      shown++; if (sum / 25 > CALM + 1.5) full++;
    }
    return full >= shown * 0.75;
  };
  const found = [];
  for (const x0 of L.keep) for (const x1 of R.keep) {
    if (x1 - x0 < w * 0.08) continue;
    for (const y0 of T.keep) {
      const top = share(T, y0, x0, x1);
      if (top < 0.1) continue;
      for (const y1 of B.keep) {
        if (y1 - y0 < h * 0.06 || (x1 - x0) * (y1 - y0) < n * 0.03) continue; // plus petit, c'est une lettre
        const s = [top, share(B, y1, x0, x1), share(L, x0, y0, y1), share(R, x1, y0, y1)].sort((p, q) => q - p);
        if (s[3] >= 0.7 && s[0] + s[1] + s[2] >= 2.4) // chaque bord visible est franc
          found.push({ x0, y0, x1, y1, score: s[0] + s[1] + s[2] + s[3], area: (x1 - x0) * (y1 - y0) });
      }
    }
  }
  const kept = [];
  for (const f of found.sort((p, q) => p.area - q.area || q.score - p.score)) {
    const clash = kept.find(k => { const x = Math.min(f.x1, k.x1) - Math.max(f.x0, k.x0), y = Math.min(f.y1, k.y1) - Math.max(f.y0, k.y0); return x > 0 && y > 0 && x * y > 0.1 * Math.min(f.area, k.area); });
    if (clash && !(f.score > clash.score + 0.25 && !split(f.x0, f.y0, f.x1, f.y1))) continue;
    if (split(f.x0, f.y0, f.x1, f.y1) || !isPhoto(f.x0, f.y0, f.x1, f.y1) || !cornered(f.x0, f.y0, f.x1, f.y1)) continue;
    if (clash) kept.splice(kept.indexOf(clash), 1);
    kept.push(f);
  }
  /** Bord exact : là où la luminosité passe la moitié entre le fond et la photo, sur la partie visible. */
  const settle = (at, sign, from, to, vertical) => {
    const free = []; for (let c = from; c <= to; c++) if (!(seen && seen.data[vertical ? c * w + at : at * w + c] > 0.4)) free.push(c);
    if (free.length < 8) return at;
    const mean = a => { a = Math.max(0, Math.min((vertical ? w : h) - 1, a)); let s = 0; for (const c of free) s += vertical ? get(a, c) : get(c, a); return s / free.length; };
    const far = (mean(at - 6 * sign) + mean(at - 5 * sign)) / 2, near = (mean(at + 5 * sign) + mean(at + 6 * sign)) / 2;
    for (let k = -4; k <= 4; k++) if (mean(at + k * sign) >= (far + near) / 2) return at + k * sign;
    return at;
  };
  return kept.map(({ x0, y0, x1, y1, score }) => ({ x0: settle(x0, 1, y0 + 4, y1 - 4, true), x1: settle(x1, -1, y0 + 4, y1 - 4, true), y0: settle(y0, 1, x0 + 4, x1 - 4, false), y1: settle(y1, -1, x0 + 4, x1 - 4, false), score }));
}
