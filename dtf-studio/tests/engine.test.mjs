// node --test dtf-studio/tests/
import test from 'node:test';
import assert from 'node:assert/strict';
import * as E from '../engine.js';

const W = 240, H = 240;
function scene(bgAt, extra = () => null) { // disque rouge avec un trou central
  const d = new Uint8ClampedArray(W * H * 4);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const r = Math.hypot(x - 120, y - 120);
    const c = extra(x, y) || (r < 90 && r > 35 ? [210, 30, 30] : bgAt(x, y));
    d.set([...c, 255], (y * W + x) * 4);
  }
  return d;
}
function run(d) {
  const bg = E.detectBackground(d, W, H), an = E.analyse(d, W, H, bg);
  const base = E.autoMask(an, bg, bg.tolerance, 1);
  const { out } = E.refine(d, an, bg, base, null, bg.tolerance, 1);
  return { bg, an, base, out, a: (x, y) => out[(y * W + x) * 4 + 3] };
}
const checker = (x, y) => ((x >> 4) + (y >> 4)) & 1 ? [205, 205, 205] : [250, 250, 250];

for (const [name, bgAt] of [['damier', checker], ['noir', () => [0, 0, 0]], ['couleur', () => [0, 220, 60]]])
  test(`fond ${name} : retiré, trou compris, sujet opaque`, () => {
    const r = run(scene(bgAt));
    assert.equal(r.bg.type, name);
    assert.equal(r.a(3, 3), 0); assert.equal(r.a(120, 120), 0); assert.equal(r.a(120, 60), 255);
  });

test('fond blanc : la zone blanche enfermée reste, puis part à la baguette', () => {
  const d = scene(() => [255, 255, 255]), r = run(d);
  assert.equal(r.bg.type, 'uni');
  assert.equal(r.a(3, 3), 0); assert.equal(r.a(120, 120), 255);
  const hit = E.floodSimilar(r.an, r.base, 120, 120, 32, r.bg.tolerance), locks = new Uint8Array(W * H);
  for (const i of hit) locks[i] = 1;
  const { out } = E.refine(d, r.an, r.bg, r.base, locks, r.bg.tolerance, 1);
  assert.equal(out[(120 * W + 120) * 4 + 3], 0); assert.equal(out[(60 * W + 120) * 4 + 3], 255);
});

test('damier : un aplat blanc du dessin est conservé', () => {
  const r = run(scene(checker, (x, y) => Math.abs(x - 120) < 40 && Math.abs(y - 120) < 40 ? [252, 252, 252] : null));
  assert.equal(r.a(120, 120), 255);
});

test('damier : une mèche grise légèrement teintée est conservée', () => {
  const r = run(scene(checker, (x, y) => Math.abs(x - 120) < 40 && Math.abs(y - 120) < 40 ? (x < 120 ? [200, 205, 220] : [240, 243, 254]) : null));
  assert.equal(r.a(100, 120), 255);
});

test('les bords ne gardent pas la couleur du fond', () => {
  const { out } = run(scene(() => [0, 220, 60]));
  for (let i = 0; i < out.length; i += 4) if (out[i + 3] > 0) assert.ok(out[i + 1] < 80, `vert résiduel ${out[i + 1]}`);
});

test('poche retirée : retrouvée ; fond extérieur : refusé', () => {
  const r = run(scene(checker));
  assert.ok(E.removedPocket(r.base, W, H, 120, 120).length > 1000);
  assert.equal(E.removedPocket(r.base, W, H, 2, 2), null);
});

test('PNG : 300 DPI inscrits une seule fois', () => {
  const b = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==', 'base64');
  const p = Buffer.from(E.setPngDpi(E.setPngDpi(new Uint8Array(b), 72), 300));
  assert.equal(p.readUInt32BE(p.indexOf('pHYs') + 4), 11811);
  assert.equal(p.indexOf('pHYs'), p.lastIndexOf('pHYs')); assert.equal(p.length, b.length + 21);
});
