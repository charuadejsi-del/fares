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
