import test from 'node:test';
import assert from 'node:assert/strict';
import { detectBackground } from '../engine.js';
import { findFrames } from '../frames.js';
import { finish } from '../finish.js';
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

test('relief : la lettre est éclairée en haut à gauche ; un personnage n’est jamais modifié', () => {
  const { rgba: o, lettered } = finish(art, S, S, { relief: true });
  assert.equal(lettered, 1); assert.ok(px(o, 103, 150)[0] > px(o, 196, 150)[0]);
  const body = { data: new Float32Array(1).fill(1), w: 1, h: 1 }, same = finish(art, S, S, { relief: true, objects: body });
  assert.equal(same.lettered, 0); assert.deepEqual(px(same.rgba, 103, 150), [200, 0, 10, 255]);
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
  assert.deepEqual(f('Enlève le fond, 4K, sans finition'), { contour: '', relief: false, line: false });
  assert.equal(understand('Enlève le fond, 4K, sans finition').background, 'remove');
  assert.deepEqual(f('avec des contours nets et lisses'), {});
  assert.equal(understand('finition pro').background, 'remove');
});
