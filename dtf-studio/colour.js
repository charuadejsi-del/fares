/**
 * Couleurs pour l'impression : tons moyens éclaircis, couleurs ternes ravivées, noirs et blancs conservés.
 * Courbe mesurée sur des visuels finis par un professionnel : +15 % sur une image claire, bien plus sur une image sombre.
 */
const step = (a, b, x) => { const t = Math.max(0, Math.min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t); };

/** Clarté et vivacité de ce qui sera imprimé (hors noir). */
export function mood(px) {
  const light = new Uint32Array(256), rich = new Uint32Array(101);
  let n = 0, k = 0;
  for (let i = 0; i < px.length; i += 4 * 7) {
    if (px[i + 3] < 200) continue;
    const t = Math.max(px[i], px[i + 1], px[i + 2]);
    if (t <= 24) continue;
    light[t]++; n++;
    const s = (t - Math.min(px[i], px[i + 1], px[i + 2])) / t;
    if (t > 40 && s > 0.12) { rich[Math.round(s * 100)]++; k++; }
  }
  const middle = (h, total) => { let sum = 0, i = 0; while (i < h.length - 1 && (sum += h[i]) < total / 2) i++; return i; };
  return { light: n ? middle(light, n) : 128, rich: k ? middle(rich, k) / 100 : 1 };
}

/** @param strength 1 = réglage mesuré, 0 = rien. Modifie px sur place. */
export function vivid(px, strength = 1) {
  const { light, rich } = mood(px), gamma = 1 - strength * (0.12 + 0.28 * (1 - step(60, 170, light))), boost = strength * (0.15 + 0.75 * (1 - step(0.4, 0.85, rich)));
  const lift = new Float32Array(256);
  for (let v = 1; v < 256; v++) lift[v] = 1 + ((255 * (v / 255) ** gamma) / v - 1) * step(14, 78, v); // les noirs restent profonds
  for (let i = 0; i < px.length; i += 4) {
    if (!px[i + 3]) continue;
    const r = px[i], g = px[i + 1], b = px[i + 2], t = Math.max(r, g, b), s = t ? (t - Math.min(r, g, b)) / t : 0, up = lift[t];
    // Gris et peaux ménagés, sans seuil net : un seuil laisserait des plaques sur un bras ou un visage.
    const q = r === t && g >= b && r > b ? (g - b) / (r - b) : 0, skin = step(0.02, 0.16, q) * (1 - step(0.62, 0.82, q)) * step(0.08, 0.2, s) * (1 - step(0.55, 0.9, s));
    const more = 1 + boost * (1 - 0.92 * skin) * step(0.08, 0.3, s) * step(30, 90, t) * (1 - s), top = t * up;
    px[i] = top - (t - r) * up * more; px[i + 1] = top - (t - g) * up * more; px[i + 2] = top - (t - b) * up * more;
  }
  return { gamma, boost };
}

/**
 * Contraste local : fait ressortir textures et reflets sans halo. L'image est séparée en grandes masses et détails par un filtre guidé,
 * qui respecte les bords francs ; seuls les détails sont renforcés. Les peaux sont ménagées, les noirs et les blancs ne sont pas bouchés.
 */
export function clarity(px, w, h, strength) {
  if (!strength) return;
  const s = Math.max(1, Math.round(Math.sqrt(w * h) / 1000)), gw = Math.ceil(w / s), gh = Math.ceil(h / s), n = gw * gh, L = new Float32Array(n), r = 9, e = (0.09 * 255) ** 2;
  for (let y = 0; y < gh; y++) for (let x = 0; x < gw; x++) { const q = (Math.min(h - 1, y * s + (s >> 1)) * w + Math.min(w - 1, x * s + (s >> 1))) * 4; L[y * gw + x] = px[q + 3] > 40 ? 0.299 * px[q] + 0.587 * px[q + 1] + 0.114 * px[q + 2] : -1; }
  const known = new Float32Array(n), v = new Float32Array(n), v2 = new Float32Array(n);
  for (let i = 0; i < n; i++) if (L[i] >= 0) { known[i] = 1; v[i] = L[i]; v2[i] = L[i] * L[i]; }
  const k = mean(known, gw, gh, r), m = mean(v, gw, gh, r), m2 = mean(v2, gw, gh, r), a = new Float32Array(n), b = new Float32Array(n);
  for (let i = 0; i < n; i++) if (k[i] > 0) { const avg = m[i] / k[i], va = Math.max(0, m2[i] / k[i] - avg * avg); a[i] = va / (va + e); b[i] = avg * (1 - a[i]); }
  const A = mean(a, gw, gh, r), B = mean(b, gw, gh, r), full = mean(new Float32Array(n).fill(1), gw, gh, r);
  for (let y = 0; y < h; y++) {
    const fy = Math.min(gh - 1.001, Math.max(0, (y - (s >> 1)) / s)), Y = fy | 0, ty = fy - Y;
    for (let x = 0; x < w; x++) {
      const p = (y * w + x) * 4; if (!px[p + 3]) continue;
      const fx = Math.min(gw - 1.001, Math.max(0, (x - (s >> 1)) / s)), q = Y * gw + (fx | 0), tx = fx - (fx | 0);
      const at = M => (M[q] * (1 - tx) + M[q + 1] * tx) * (1 - ty) + (M[q + gw] * (1 - tx) + M[q + gw + 1] * tx) * ty;
      const R = px[p], G = px[p + 1], U = px[p + 2], l = 0.299 * R + 0.587 * G + 0.114 * U, f = at(full), d = l - (at(A) * l + at(B)) / f;
      const t = Math.max(R, G, U), sat = t ? (t - Math.min(R, G, U)) / t : 0, hue = R === t && G >= U && R > U ? (G - U) / (R - U) : 0, skin = step(0.02, 0.16, hue) * (1 - step(0.62, 0.82, hue)) * step(0.08, 0.2, sat) * (1 - step(0.55, 0.9, sat));
      // Près du noir et du blanc, l'effet s'éteint : ni ombre bouchée, ni reflet brûlé.
      const room = d > 0 ? 1 - step(200, 252, t) : step(6, 60, l), core = Math.sign(d) * Math.max(0, Math.abs(d) - 3), gain = Math.max(-26, Math.min(26, core * strength * (1 - 0.75 * skin))) * room; // sous 3 niveaux, c'est du grain, pas une texture
      px[p] = R + gain; px[p + 1] = G + gain; px[p + 2] = U + gain;
    }
  }
}
function mean(src, w, h, r) { // moyenne glissante, bords compris
  const tmp = new Float32Array(src.length), out = new Float32Array(src.length), k = 1 / (2 * r + 1);
  for (let y = 0; y < h; y++) { let s = 0; const o = y * w; for (let x = -r; x < w; x++) { if (x + r < w) s += src[o + x + r]; if (x - r - 1 >= 0) s -= src[o + x - r - 1]; if (x >= 0) tmp[o + x] = s * k; } }
  const s = new Float32Array(w);
  for (let y = -r; y < h; y++) { if (y + r < h) for (let x = 0, o = (y + r) * w; x < w; x++) s[x] += tmp[o + x]; if (y - r - 1 >= 0) for (let x = 0, o = (y - r - 1) * w; x < w; x++) s[x] -= tmp[o + x]; if (y >= 0) for (let x = 0, o = y * w; x < w; x++) out[o + x] = s[x] * k; }
  return out;
}
