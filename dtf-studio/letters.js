/** Repère les lettres et chiffres en couleur unie. Fonctions pures, communes au détourage et à la finition. */

/** Aplats de couleur vive (lettres, chiffres), hors personnages et logos. Rend des étiquettes et la liste des zones. white : lettres blanches et crème aussi. */
export function flats(px, w, h, skip, frames, u, white = false) {
  const framed = i => { const x = i % w, y = i / w | 0; return frames.some(f => x >= f.x0 && x < f.x1 && y >= f.y0 && y < f.y1); };
  const n = w * h, label = new Int32Array(n), zones = [null], stack = new Int32Array(n), step = Math.max(3, Math.round(1.4 * u)), far = Math.max(2, Math.round(2 * u));
  const calm = i => { for (const j of [i - 2, i + 2, i - 2 * w, i + 2 * w]) if (j < 0 || j >= n || Math.max(Math.abs(px[i * 4] - px[j * 4]), Math.abs(px[i * 4 + 1] - px[j * 4 + 1]), Math.abs(px[i * 4 + 2] - px[j * 4 + 2])) > 14) return false; return true; };
  for (let y = step; y < h - step; y += step) for (let x = step; x < w - step; x += step) {
    const s = y * w + x;
    if (label[s] || px[s * 4 + 3] < 250 || skip(s) || !calm(s)) continue;
    const r = px[s * 4], g = px[s * 4 + 1], b = px[s * 4 + 2], top = Math.max(r, g, b), sat = (top - Math.min(r, g, b)) / Math.max(1, top);
    if (top < 70 || (sat < 0.45 && !(white && top > 170)) || (top < 150 && framed(s))) continue; // dans une photo sombre, un flou n'est pas une lettre
    const id = zones.length; let size = 0, k = 0, x0 = w, x1 = 0, y0 = h, y1 = 0; stack[k++] = s; label[s] = id;
    const add = j => { if (!label[j] && px[j * 4 + 3] >= 250 && Math.max(Math.abs(px[j * 4] - r), Math.abs(px[j * 4 + 1] - g), Math.abs(px[j * 4 + 2] - b)) <= 46) { label[j] = id; stack[k++] = j; } };
    let quiet = 0, edge = 0, crisp = 0; const sum = [0, 0, 0], sq = [0, 0, 0];
    while (k) {
      const i = stack[--k], X = i % w, Y = i / w | 0; size++;
      if (X < x0) x0 = X; if (X > x1) x1 = X; if (Y < y0) y0 = Y; if (Y > y1) y1 = Y;
      if ((X & 3) === 0 && (Y & 3) === 0 && calm(i)) quiet += 16;
      for (let e = 0; e < 3; e++) { const c = px[i * 4 + e]; sum[e] += c; sq[e] += c * c; }
      if (X) add(i - 1); if (X < w - 1) add(i + 1); if (Y) add(i - w); if (Y < h - 1) add(i + w);
      // Bord franc ? Une lettre s'arrête net ; une touffe d'herbe ou un reflet se fond dans ce qui l'entoure.
      if (X >= far && X < w - far && Y >= far && Y < h - far) for (const d of [-1, 1, -w, w]) if (label[i + d] !== id) {
        const j = (i + d * far) * 4;
        edge++; if (px[j + 3] < 128 || Math.max(Math.abs(px[j] - r), Math.abs(px[j + 1] - g), Math.abs(px[j + 2] - b)) > 80) crisp++;
      }
    }
    const spread = Math.sqrt(Math.max(...sum.map((v, e) => sq[e] / size - (v / size) ** 2)));
    zones.push({ id, size, spread, calm: quiet / size, tint: sum.map(v => v / size), crisp: crisp / Math.max(1, edge), x0, x1, y0, y1, ok: size > 180 * u * u && quiet > size * 0.6 && spread < 15.6 && crisp > edge * 0.8 }); // une lettre est d'une seule couleur ; l'herbe, non
  }
  // Une lettre juste sous le seuil suit celles du même style (même hauteur, même teinte) : un mot n'est jamais traité à moitié.
  for (const z of zones) if (z && !z.ok && z.size > 180 * u * u && z.spread < 20 && z.crisp > 0.72 && z.calm > 0.55 && zones.filter(q => q?.ok && Math.abs(z.y1 - z.y0 - q.y1 + q.y0) < 0.12 * (q.y1 - q.y0) && [0, 1, 2].every(e => Math.abs(z.tint[e] - q.tint[e]) < 30)).length >= 3) z.ok = true;
  return { label, zones };
}
/** Même hauteur (à slack près), même ligne, même teinte, à moins de reach hauteurs. */
const beside = (a, b, slack, reach) => { const h = a.y1 - a.y0, k = b.y1 - b.y0; return Math.abs(h - k) < slack * Math.max(h, k) && Math.abs(a.y0 + a.y1 - b.y0 - b.y1) < 0.8 * h && Math.max(a.x0, b.x0) - Math.min(a.x1, b.x1) < reach * h && [0, 1, 2].every(e => Math.abs(a.tint[e] - b.tint[e]) < 30); };

/** Lettres d'un mot : au moins trois aplats de même teinte et de même hauteur, côte à côte. Une carte ou une tache isolée, non. */
export function wordLetters(zones) {
  const list = zones.filter(z => z?.ok), out = new Set();
  for (const a of list) if (!out.has(a.id)) { const team = [a]; for (const p of team) for (const q of list) if (!team.includes(q) && beside(p, q, 0.25, 1.2)) team.push(q); if (team.length >= 3) for (const z of team) out.add(z.id); }
  return out;
}
