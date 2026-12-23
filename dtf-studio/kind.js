/**
 * Type de visuel, pour adapter les réglages. Deux indices : ce que l'IA a reconnu, et la façon dont l'image est faite (aplats, traits noirs, dégradés).
 * Fonction pure. Rend { id, flat, line, tones } ; id parmi ceux de KINDS.
 */
/** clarity : force du contraste local · vivid : force des couleurs. */
export const KINDS = {
  auto: { name: 'automobile', clarity: 0.55, vivid: 1 }, moto: { name: 'moto', clarity: 0.5, vivid: 1 }, manga: { name: 'anime ou manga', clarity: 0.15, vivid: 0.9 },
  portrait: { name: 'personnage réaliste', clarity: 0.25, vivid: 1 }, scene: { name: 'illustration gaming ou scène', clarity: 0.4, vivid: 1 }, nature: { name: 'motif floral ou animal', clarity: 0.3, vivid: 0.9 },
  collage: { name: 'collage graphique', clarity: 0.35, vivid: 1 }, type: { name: 'typographie ou logo', clarity: 0.1, vivid: 0.9 }, art: { name: 'illustration', clarity: 0.3, vivid: 1 },
};

/** Mesures sur l'image d'origine, hors fond : part d'aplats, part de traits noirs. */
export function texture({ data, w, h }, bg) {
  let all = 0, flat = 0, line = 0;
  const near = p => bg.type !== 'photo' && Math.min(...[bg.a, bg.b].map(c => Math.max(Math.abs(data[p] - c[0]), Math.abs(data[p + 1] - c[1]), Math.abs(data[p + 2] - c[2])))) < 14;
  for (let y = 2; y < h - 2; y += 2) for (let x = 2; x < w - 2; x += 2) {
    const p = (y * w + x) * 4; if (near(p)) continue;
    all++;
    let most = 0, light = 0; const own = Math.max(data[p], data[p + 1], data[p + 2]);
    for (const d of [-8, 8, -8 * w, 8 * w]) { const q = p + d; most = Math.max(most, Math.abs(data[q] - data[p]), Math.abs(data[q + 1] - data[p + 1]), Math.abs(data[q + 2] - data[p + 2])); if (Math.max(data[q], data[q + 1], data[q + 2]) > own + 70) light++; }
    if (most <= 7) flat++; if (own < 50 && light >= 2) line++;
  }
  return { flat: all ? flat / all : 0, line: all ? line / all : 0 };
}

/** Dessin au trait ou photo ? Sur un personnage dessiné, les aplats purs l'emportent sur les fines variations de matière ; sur une photo, c'est l'inverse. */
function drawn({ data, w, h }, scene) {
  const people = scene.items.filter(o => o.score >= 0.5 && (o.word === 'person' || o.word === 'hair' || o.word === 'clothing')), g = scene.size; let pure = 0, grain = 0;
  for (let y = 2; y < h - 2; y += 2) for (let x = 2; x < w - 2; x += 2) {
    const k = (y * g / h | 0) * g + (x * g / w | 0), p = (y * w + x) * 4; if (Math.max(data[p], data[p + 1], data[p + 2]) < 60 || !people.some(o => o.mask[k] > 8)) continue;
    let t = 0; for (const d of [-8, 8, -8 * w, 8 * w]) for (let e = 0; e < 3; e++) t = Math.max(t, Math.abs(data[p + d + e] - data[p + e]));
    if (t < 6) pure++; else if (t > 7 && t < 31) grain++;
  }
  return pure / Math.max(1, grain);
}

/** scene : objets de SAM 3 ({ items: [{ word, score, mask }], size }), ou null en version légère. */
export function kindOf(source, bg, scene, frames = 0) {
  const { flat, line } = texture(source, bg), share = {};
  if (scene) for (const o of scene.items) if (o.score >= 0.5) { let k = 0; for (let i = 0; i < o.mask.length; i += 3) if (o.mask[i] > 0) k++; share[o.word] = Math.max(share[o.word] || 0, k * 3 / o.mask.length); }
  const has = (...words) => Math.max(0, ...words.map(k => share[k] || 0)), person = has('person', 'clothing', 'hair'), bike = has('motorcycle'), car = has('car');
  let id = 'art';
  if (!scene) id = flat > 0.62 ? 'type' : 'art';
  else if (frames >= 2) id = 'collage';
  else if (bike > 0.08 && bike >= car) id = 'moto';
  else if (car > 0.08 && car > person) id = 'auto';
  else if (person > 0.06) id = drawn(source, scene) > 0.6 ? 'manga' : car + bike + has('weapon', 'building') > 0.008 ? 'scene' : 'portrait';
  else if (has('flower', 'plant', 'animal', 'tree') > 0.06) id = 'nature';
  else if (flat > 0.5 || has('logo', 'lettering', 'number') > 0.2) id = 'type';
  return { id, flat, line };
}
