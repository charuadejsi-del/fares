/**
 * Fidélité de l'agrandissement : réduit à la taille d'origine, le résultat doit redonner l'image d'origine.
 * L'IA d'agrandissement s'en écarte (textures lissées, petits textes déformés, teintes décalées) : l'écart est mesuré puis rendu.
 * Un petit écart est du bruit de compression JPEG : il n'est pas réintroduit. Le JPEG abîme plus la couleur que la lumière, d'où deux seuils,
 * choisis en réduisant six affiches puis en mesurant la reconstruction (PSNR, SSIM, erreur de couleur). Fonctions pures.
 */

/** Moyenne de chaque pixel d'origine dans l'image agrandie (3 plans entrelacés). */
export function shrink(big, W, H, w, h) {
  const out = new Float32Array(w * h * 3), row = new Float32Array(w * 3), fx = W / w, fy = H / h;
  const xs = Array.from({ length: w }, (_, x) => span(x * fx, (x + 1) * fx, W)), ys = Array.from({ length: h }, (_, y) => span(y * fy, (y + 1) * fy, H));
  for (let y = 0; y < h; y++) {
    row.fill(0);
    const [y0, wy] = ys[y];
    for (let j = 0; j < wy.length; j++) {
      const line = (y0 + j) * W, k = wy[j];
      for (let x = 0, o = 0; x < w; x++, o += 3) {
        const [x0, wx] = xs[x]; let r = 0, g = 0, b = 0;
        for (let i = 0, p = (line + x0) * 4; i < wx.length; i++, p += 4) { r += big[p] * wx[i]; g += big[p + 1] * wx[i]; b += big[p + 2] * wx[i]; }
        row[o] += r * k; row[o + 1] += g * k; row[o + 2] += b * k;
      }
    }
    out.set(row, y * w * 3);
  }
  return out;
}
function span(a, b, most) {
  const first = Math.floor(a + 1e-6), last = Math.min(most, Math.ceil(b - 1e-6)), list = [];
  for (let i = first; i < last; i++) list.push((Math.min(b, i + 1) - Math.max(a, i)) / (b - a));
  return [first, list];
}
/** Poids d'une interpolation cubique : quatre voisins par position. */
function cubic(from, to) {
  const at = new Int32Array(to * 4), k = new Float32Array(to * 4), A = -0.5, f = t => { t = Math.abs(t); return t < 1 ? ((A + 2) * t - (A + 3)) * t * t + 1 : t < 2 ? ((A * t - 5 * A) * t + 8 * A) * t - 4 * A : 0; };
  for (let i = 0; i < to; i++) { const c = (i + 0.5) * from / to - 0.5, q = Math.floor(c); for (let j = 0; j < 4; j++) { at[i * 4 + j] = Math.max(0, Math.min(from - 1, q - 1 + j)); k[i * 4 + j] = f(c - (q - 1 + j)); } }
  return { at, k };
}

/** Recale big (modifié sur place) sur src. Rend l'écart moyen avant et après, en niveaux sur 255. */
export function faithful(big, W, H, src, w, h, light = 4, tint = 16) {
  const low = shrink(big, W, H, w, h), n = w * h; let before = 0, after = 0;
  const soft = (v, limit) => v > limit ? v - limit : v < -limit ? v + limit : 0;
  for (let i = 0, o = 0; i < n; i++, o += 3) {
    const r = src[i * 4] - low[o], g = src[i * 4 + 1] - low[o + 1], b = src[i * 4 + 2] - low[o + 2], y = 0.299 * r + 0.587 * g + 0.114 * b, back = soft(y, light);
    before += Math.abs(r) + Math.abs(g) + Math.abs(b);
    low[o] = back + soft(r - y, tint); low[o + 1] = back + soft(g - y, tint); low[o + 2] = back + soft(b - y, tint);
    after += Math.abs(r - low[o]) + Math.abs(g - low[o + 1]) + Math.abs(b - low[o + 2]);
  }
  const X = cubic(w, W), Y = cubic(h, H), rows = new Map();
  const wide = y => { // ligne d'écarts étirée en largeur ; quatre lignes au plus en mémoire
    let line = rows.get(y);
    if (line) return line;
    if (rows.size > 5) rows.delete(rows.keys().next().value);
    line = new Float32Array(W * 3);
    for (let x = 0, o = 0; x < W; x++, o += 3) for (let j = x * 4; j < x * 4 + 4; j++) { const p = (y * w + X.at[j]) * 3, k = X.k[j]; line[o] += low[p] * k; line[o + 1] += low[p + 1] * k; line[o + 2] += low[p + 2] * k; }
    rows.set(y, line);
    return line;
  };
  for (let y = 0; y < H; y++) {
    const j = y * 4, a = wide(Y.at[j]), b = wide(Y.at[j + 1]), c = wide(Y.at[j + 2]), d = wide(Y.at[j + 3]), ka = Y.k[j], kb = Y.k[j + 1], kc = Y.k[j + 2], kd = Y.k[j + 3];
    for (let x = 0, p = y * W * 4, o = 0; x < W; x++, p += 4, o += 3) for (let e = 0; e < 3; e++) big[p + e] += a[o + e] * ka + b[o + e] * kb + c[o + e] * kc + d[o + e] * kd; // Uint8Clamped : arrondi et borné
  }
  return { before: before / n / 3, after: after / n / 3 };
}
