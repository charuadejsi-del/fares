import test from 'node:test';
import assert from 'node:assert/strict';
import { analyse, buildMask, detectBackground, segment } from '../engine.js';
import { findFrames } from '../frames.js';
import { finish } from '../finish.js';
import { stripOutline, whiteSignature } from '../ink.js';
import { vivid } from '../colour.js';
import { checkerMap, whiteRim } from '../checker.js';
import { understand } from '../intent.js';

// Fond noir, deux photos sombres séparées par une gouttière, un bloc de rayures vives.
const W = 400, H = 400, noise = (x, y) => ((x * 7919 + y * 104729) % 23);
const photo = (x, y) => [16 + (x % 90) / 6 + noise(x, y) / 9, 18 + (y % 70) / 7, 26 + noise(y, x) / 8];
const data = new Uint8ClampedArray(W * H * 4);
for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
  let c = [0, 0, 0];
  if (y >= 40 && y <= 160 && ((x >= 30 && x <= 180) || (x >= 190 && x <= 360))) c = photo(x, y);
  if (y >= 220 && y <= 280 && x >= 40 && x <= 200) c = (x >> 3) & 1 ? [250, 250, 250] : [10, 30, 120];
  data.set([...c, 255], (y * W + x) * 4);
}
const source = { data, w: W, h: H }, bg = detectBackground(data, W, H), frames = findFrames(source, bg);

test('cadres photo sombres trouvés au pixel près, bloc de texte ignoré', () => {
  assert.equal(bg.type, 'noir');
  assert.deepEqual(frames.map(f => [f.x0, f.x1, f.y0, f.y1]).sort((a, b) => a[0] - b[0]), [[30, 180, 40, 160], [190, 360, 40, 160]]);
});

test('un cadre dont un personnage cache le bord est quand même trouvé', () => {
  const seen = { data: new Float32Array(W * H), w: W, h: H }, d = data.slice();
  for (let y = 90; y < 390; y++) for (let x = 300; x < 390; x++) { seen.data[y * W + x] = 1; d.set([230, 200, 190, 255], (y * W + x) * 4); }
  const found = findFrames({ data: d, w: W, h: H }, bg, seen);
  assert.ok(found.some(f => f.x0 === 190 && f.x1 === 360 && f.y0 === 40 && f.y1 === 160), JSON.stringify(found));
});

const S = 300, art = new Uint8ClampedArray(S * S * 4);
for (let y = 100; y < 200; y++) for (let x = 100; x < 200; x++) art.set([200, 0, 10, 255], (y * S + x) * 4);
const px = (o, x, y) => [...o.subarray((y * S + x) * 4, (y * S + x) * 4 + 4)];

test('contour : épaisseur demandée, dessin intact, extérieur transparent', () => {
  const o = finish(art, S, S, { contour: 'black', mm: 1 }).rgba; // 1 mm = 12 px à 300 DPI
  assert.deepEqual(px(o, 150, 150), [200, 0, 10, 255]);
  assert.equal(px(o, 92, 150)[3], 255); assert.ok(px(o, 92, 150)[0] < 20); assert.equal(px(o, 80, 150)[3], 0);
  const b = finish(art, S, S, { contour: 'both', mm: 2 }).rgba;
  assert.ok(px(b, 95, 150)[0] > 240); assert.ok(px(b, 80, 150)[0] < 20);
  assert.ok(finish(art, S, S, {}).rgba.every((v, i) => v === art[i]));
});

// Un mot de trois lettres, et une tache toute seule.
const word = new Uint8ClampedArray(S * S * 4);
for (const x0 of [30, 110, 190]) for (let y = 100; y < 170; y++) for (let x = x0; x < x0 + 60; x++) word.set([200, 0, 10, 255], (y * S + x) * 4);

test('relief : les lettres d’un mot sont éclairées en haut à gauche ; une tache seule et un personnage restent plats', () => {
  const { rgba: o, lettered } = finish(word, S, S, { relief: true });
  assert.equal(lettered, 3); assert.ok(px(o, 33, 135)[0] > px(o, 87, 135)[0]);
  assert.equal(finish(art, S, S, { relief: true }).lettered, 0);
  assert.equal(finish(art, S, S, { relief: true, digits: { data: new Float32Array(1).fill(1), w: 1, h: 1 } }).lettered, 1); // un grand chiffre
  const body = { data: new Float32Array(1).fill(1), w: 1, h: 1 }, same = finish(word, S, S, { relief: true, objects: body });
  assert.equal(same.lettered, 0); assert.deepEqual(px(same.rgba, 33, 135), [200, 0, 10, 255]);
});

test('contour : un point près d’une lettre reste, une poussière isolée part, un petit texte a sa plaque', () => {
  const N = 1000, d = new Uint8ClampedArray(N * N * 4), box = (x0, y0, x1, y1) => { for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) d.set([250, 250, 250, 255], (y * N + x) * 4); };
  for (let k = 0; k < 5; k++) box(100 + k * 30, 100, 112 + k * 30, 120); // cinq lettres écartées de 18 px
  box(235, 115, 241, 120); box(700, 700, 704, 704);
  const o = finish(d, N, N, { contour: 'black', mm: 0.6 }).rgba, at = (x, y) => o[(y * N + x) * 4 + 3];
  assert.equal(at(238, 117), 255); assert.equal(at(702, 702), 0); assert.equal(at(121, 110), 255);
});

test('couleurs vives : tons moyens éclaircis, noir et blanc intacts, gris resté gris', () => {
  const d = new Uint8ClampedArray(400 * 4); for (let i = 0; i < 400; i++) d.set([[90, 50, 30, 255], [8, 8, 8, 255], [255, 255, 255, 255], [110, 110, 110, 255]][i % 4], i * 4);
  vivid(d);
  assert.ok(d[0] > 105); assert.ok(d[0] - d[2] > 65); assert.deepEqual([...d.subarray(4, 12)], [8, 8, 8, 255, 255, 255, 255, 255]); assert.equal(d[12], d[13]); assert.ok(d[12] > 120);
});

test('filet du cadre : caché derrière ce qui déborde du cadre', () => {
  const objects = { data: new Float32Array(S * S), w: S, h: S };
  for (let y = 50; y < 150; y++) for (let x = 180; x < 260; x++) objects.data[y * S + x] = 1;
  const o = finish(art, S, S, { line: true, frames: [{ x0: 100, y0: 100, x1: 200, y1: 200 }], objects }).rgba;
  assert.deepEqual(px(o, 100, 150), [255, 255, 255, 255]); assert.deepEqual(px(o, 199, 120), [200, 0, 10, 255]); assert.deepEqual(px(o, 150, 150), [200, 0, 10, 255]);
});

test('finition demandée par écrit', () => {
  const f = t => understand(t).finish;
  assert.deepEqual(f('supprime le fond, contour noir, 4k'), { contour: 'black' });
  assert.deepEqual(f('remove background with a white outline'), { contour: 'white' });
  assert.deepEqual(f('finition pro'), { contour: 'black', relief: true, line: true });
  assert.deepEqual(f('enlève le contour'), { contour: '' });
  assert.deepEqual(f('Enlève le fond, 4K, sans finition'), { contour: '', relief: false, line: false, signature: false, stripWhite: false, stripBlack: false, vivid: false });
  assert.equal(understand('Enlève le fond, 4K, sans finition').background, 'remove');
  assert.deepEqual(f('avec des contours nets et lisses'), {});
  assert.equal(understand('finition pro').background, 'remove');
});

// Lettres rouges cernées de blanc, sur fond noir, sans objet reconnu.
function lettering(paint) {
  const N = 1000, d = new Uint8ClampedArray(N * N * 4), ai = { data: new Float32Array(N * N), w: N, h: N, exact: true };
  for (let i = 3; i < d.length; i += 4) d[i] = 255;
  paint((x0, y0, x1, y1, c) => { for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) d.set(c, (y * N + x) * 4); });
  const ground = detectBackground(d, N, N), an = analyse(d, N, N, ground), seg = segment(an, ground, ground.tolerance, { source: { data: d, w: N, h: N }, ai, rgba: d });
  const mask = buildMask(seg, N, N);
  return (x, y) => mask[y * N + x];
}
const RED = [215, 0, 5], WHITE = [250, 250, 250], BLACK = [0, 0, 0];

test('lettres : le noir coincé entre deux lettres est retiré', () => {
  const at = lettering(box => { box(196, 196, 604, 504, WHITE); box(388, 210, 393, 490, BLACK); box(200, 200, 384, 500, RED); box(397, 200, 600, 500, RED); });
  assert.equal(at(390, 350), 0); assert.equal(at(300, 350), 1); assert.equal(at(386, 350), 1);
});

test('lettres : un trait noir entre la lettre et son liseré blanc est gardé', () => {
  const at = lettering(box => { box(190, 190, 610, 510, WHITE); box(196, 196, 604, 504, BLACK); box(200, 200, 600, 500, RED); });
  assert.equal(at(198, 350), 1); assert.equal(at(400, 198), 1);
});

test('signature au trait clair remplie de noir : le remplissage interrompu est complété', () => {
  // Deux barres au trait blanc de 2 px, creux noir de 6 px : la première est fermée, la seconde ouverte à droite.
  const at = lettering(box => { box(200, 200, 520, 210, WHITE); box(202, 202, 440, 208, BLACK); box(442, 202, 520, 208, BLACK); });
  assert.equal(at(220, 205), 1); assert.equal(at(480, 205), 1); assert.equal(at(480, 230), 0);
});

test('relief : une tache aux bords fondus n’est pas prise pour une lettre', () => {
  const N = 400, d = new Uint8ClampedArray(N * N * 4), glow = (x, y) => Math.max(0, 1 - Math.max(0, Math.hypot(x - 200, y - 200) - 30) / 120);
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) d.set([90 + 60 * glow(x, y), 120 + 70 * glow(x, y), 30, 255], (y * N + x) * 4);
  assert.equal(finish(d, N, N, { relief: true }).lettered, 0);
});

test('signature et contours d’origine demandés par écrit', () => {
  const f = t => understand(t).finish;
  for (const t of ['signature en blanc', 'COMME LA SIGNATEUR JE VEUX QUE ELLE RESTE TOUT EN BLANC', 'make the signature white', 'التوقيع بالأبيض']) assert.deepEqual(f(t), { signature: true }, t);
  for (const t of ['enlève le contour blanc', 'ENLVER LE COUNTOURE EN BLANC', 'remove the white outline of the letters', 'حيد الكونتور الأبيض']) assert.deepEqual(f(t), { stripWhite: true }, t);
  assert.deepEqual(f('je veux enlever le countoure en blanc meme les countour noir'), { stripWhite: true, stripBlack: true, contour: '' });
  assert.deepEqual(f('remets le contour blanc'), { stripWhite: false });
  assert.deepEqual(f('contour blanc'), { contour: 'white' });
  assert.deepEqual(f('garde la signature, enlève le contour noir'), { stripBlack: true });
});

// Un mot par image, fond transparent.
function sheet(paint) {
  const N = 1000, d = new Uint8ClampedArray(N * N * 4);
  paint((x0, y0, x1, y1, c) => { for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) d.set([...c, 255], (y * N + x) * 4); });
  return { d, at: (x, y) => [...d.subarray((y * N + x) * 4, (y * N + x) * 4 + 4)] };
}

test('contour blanc retiré : lettre intacte, place rendue transparente', () => {
  const { d, at } = sheet(box => { box(195, 195, 305, 405, WHITE); box(200, 200, 300, 400, RED); });
  assert.equal(stripOutline(d, 1000, 1000, () => false, [], 1, 'white'), 1);
  assert.deepEqual(at(250, 300), [...RED, 255]); assert.deepEqual(at(201, 300).slice(0, 3), RED); assert.equal(at(196, 300)[3], 0);
});

test('contour noir sur une photo : la photo est prolongée, sans trou', () => {
  const { d, at } = sheet(box => { box(100, 100, 600, 600, [70, 74, 90]); box(195, 195, 305, 405, BLACK); box(200, 200, 300, 400, RED); });
  assert.equal(stripOutline(d, 1000, 1000, () => false, [{ x0: 100, y0: 100, x1: 600, y1: 600 }], 1, 'black'), 1);
  assert.deepEqual(at(196, 300), [70, 74, 90, 255]);
});

test('une étiquette blanche derrière un texte n’est pas un contour', () => {
  const { d, at } = sheet(box => { box(100, 100, 600, 600, WHITE); box(200, 200, 300, 400, RED); });
  assert.equal(stripOutline(d, 1000, 1000, () => false, [], 1, 'white'), 0); assert.equal(at(196, 300)[3], 255);
});

test('signature : trait clair rempli de noir → blanc plein ; signature noire seule → sur demande', () => {
  const hollow = () => sheet(box => { box(200, 200, 500, 216, WHITE); box(203, 203, 497, 213, BLACK); }), plain = () => sheet(box => box(200, 200, 500, 210, BLACK));
  let s = hollow(); assert.equal(whiteSignature(s.d, 1000, 1000, () => true, 1), 1); assert.deepEqual(s.at(350, 208), [255, 255, 255, 255]);
  s = plain(); assert.equal(whiteSignature(s.d, 1000, 1000, () => true, 1), 0); assert.deepEqual(s.at(350, 205), [0, 0, 0, 255]);
  assert.equal(whiteSignature(s.d, 1000, 1000, () => true, 1, true), 1); assert.deepEqual(s.at(350, 205), [255, 255, 255, 255]);
});

test('symbole noir sur une carte claire : gardé quand l’IA n’y voit pas le fond', () => {
  const N = 1000, d = new Uint8ClampedArray(N * N * 4), put = (x0, y0, x1, y1, c) => { for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) d.set(c, (y * N + x) * 4); };
  for (let i = 3; i < d.length; i += 4) d[i] = 255;
  put(200, 200, 500, 600, [240, 240, 240]); put(320, 360, 380, 440, [0, 0, 0]); // carte et symbole
  put(600, 200, 800, 600, [240, 240, 240]); put(670, 360, 730, 440, [0, 0, 0]); // anneau et trou
  const ground = { data: new Float32Array(N * N).fill(0.5), w: N, h: N }, ai = { data: new Float32Array(N * N), w: N, h: N, exact: true };
  for (let y = 200; y < 600; y++) for (let x = 200; x < 500; x++) ground.data[y * N + x] = 0.05;
  const bg2 = detectBackground(d, N, N), an = analyse(d, N, N, bg2), mask = buildMask(segment(an, bg2, bg2.tolerance, { source: { data: d, w: N, h: N }, ai, ground, rgba: d }), N, N);
  assert.ok(mask[400 * N + 350] > 0); assert.equal(mask[400 * N + 700], 0);
});

test('couleurs vives : un dégradé de peau reste un dégradé', () => {
  const N = 256, d = new Uint8ClampedArray(N * 4), jump = p => { let m = 0; for (let i = 1; i < N; i++) for (let e = 0; e < 3; e++) m = Math.max(m, Math.abs(p[i * 4 + e] - p[i * 4 - 4 + e])); return m; };
  for (let i = 0; i < N; i++) d.set([90 + i * 0.6, 50 + i * 0.55, 25 + i * 0.6, 255], i * 4);
  vivid(d);
  assert.ok(jump(d) <= 4, 'saut ' + jump(d));
});

// Damier de 8 px, un disque gris uni, des carrés rouges avec ou sans liseré blanc.
function grid(rim) {
  const N = 400, d = new Uint8ClampedArray(N * N * 4), put = (x0, y0, x1, y1, c) => { for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) d.set([...c, 255], (y * N + x) * 4); };
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) { const g = ((x >> 3) + (y >> 3)) & 1 ? 252 : 190; d.set([g, g, g, 255], (y * N + x) * 4); }
  put(40, 40, 140, 140, [215, 215, 215]);
  for (let k = 0; k < 6; k++) { const x = 40 + k * 56; if (rim) put(x - 6, 214, x + 36, 256, [252, 252, 252]); put(x, 220, x + 30, 250, [210, 0, 10]); }
  const source = { data: d, w: N, h: N }, bg3 = detectBackground(d, N, N), map = checkerMap(source, bg3);
  return { bg3, map, rim: whiteRim(source, bg3, map), at: (m, x, y) => m.data[y * N + x] };
}

test('damier : le motif est reconnu, un aplat gris de même teinte ne l’est pas', () => {
  const { bg3, map, at } = grid(false);
  assert.equal(bg3.type, 'damier'); assert.ok(Math.abs(map.cell - 8) < 2); assert.ok(at(map, 300, 100) > 0.8); assert.equal(at(map, 90, 90), 0);
});

test('damier : un liseré blanc est retrouvé ; sans liseré, rien n’est inventé', () => {
  const { rim, at } = grid(true);
  assert.ok(rim); assert.ok(at(rim, 37, 235) > 0.5); assert.ok(at(rim, 20, 235) < 0.5); assert.equal(grid(false).rim, null);
});
