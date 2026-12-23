/**
 * Modes de qualité : chacun n'est qu'un jeu de réglages visibles, donc modifiable et réversible.
 * side : taille finale (0 = taille d'origine) · ai : agrandissement par IA · level, edges, speck : nettoyage (clean.js) · power, clarity : couleurs et textures, en %
 */
const PLAIN = { contour: '', line: false, relief: false, signature: false, stripWhite: false, stripBlack: false };
export const MODES = {
  faithful: { ...PLAIN, side: 0, ai: false, vivid: false, power: 100, clarity: 0, level: '', edges: 'natural', speck: 0.4 },
  clean: { ...PLAIN, side: 0, ai: false, vivid: false, power: 100, clarity: 0, level: 'residue', edges: 'clean', speck: 0.4 },
  pro: { ...PLAIN, side: 4320, ai: true, vivid: true, power: 60, clarity: 25, level: 'residue', edges: 'clean', speck: 0.4 },
  premium: { side: 4320, ai: true, contour: 'black', line: true, relief: true, signature: true, stripWhite: false, stripBlack: false, vivid: true, power: 100, clarity: 50, level: 'strong', edges: 'clean', speck: 0.5 },
};
/** Facteur d'agrandissement : jamais plus de quatre fois, jamais de réduction sauf demande explicite (« Maximum 6144 px »). */
export const scaleFor = (w, h, side) => { const big = Math.max(w, h), f = side ? side / big : 1; return f >= 1 ? Math.min(4, f) : side >= 6144 ? f : 1; };
/** Au-delà, la mémoire d'un navigateur ne suffit plus. */
export const MOST_PIXELS = 36e6;
