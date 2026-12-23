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
function run(d, { ai = null, ...opts } = {}) {
  const bg = E.detectBackground(d, W, H), an = E.analyse(d, W, H, bg);
  const seg = E.segment(an, bg, bg.tolerance, { source: { data: d, w: W, h: H }, ai });
  const base = E.buildMask(seg, W, H);
  const { out } = E.refine(d, an, bg, base, null, bg.tolerance, 1, opts);
  return { bg, an, seg, base, out, a: (x, y) => out[(y * W + x) * 4 + 3] };
}
const checker = (x, y) => ((x >> 4) + (y >> 4)) & 1 ? [205, 205, 205] : [250, 250, 250];

for (const [name, bgAt] of [['damier', checker], ['couleur', () => [0, 220, 60]]])
  test(`fond ${name} : retiré, trou compris, sujet opaque`, () => {
    const r = run(scene(bgAt));
    assert.equal(r.bg.type, name);
    assert.equal(r.a(3, 3), 0); assert.equal(r.a(120, 120), 0); assert.equal(r.a(120, 60), 255);
  });

// Scènes à fond noir, assez grandes pour que les traits aient une épaisseur réaliste.
function big(paint, opts) {
  const N = 1000, d = new Uint8ClampedArray(N * N * 4);
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) d.set([...(paint(x, y) || [0, 0, 0]), 255], (y * N + x) * 4);
  const bg = E.detectBackground(d, N, N), an = E.analyse(d, N, N, bg), seg = E.segment(an, bg, bg.tolerance, { source: { data: d, w: N, h: N }, ai: opts?.ai });
  const alpha = (o = opts) => { const { out } = E.refine(d, an, bg, E.buildMask(seg, N, N), null, bg.tolerance, 0.3, o); return (x, y) => out[(y * N + x) * 4 + 3]; };
  return { bg, seg, alpha, a: alpha() };
}
const box = (x, y, x0, y0, x1, y1) => x >= x0 && x < x1 && y >= y0 && y < y1;

test('noir : un trou dans un objet uni est gardé, signalé, puis retiré sur demande', () => {
  const r = big((x, y) => { const q = Math.hypot(x - 500, y - 500); return q < 300 && q > 90 ? [210, 30, 30] : null; });
  assert.equal(r.bg.type, 'noir'); assert.equal(r.a(5, 5), 0); assert.equal(r.a(500, 500), 255);
  const [z] = E.doubts(r.seg);
  assert.ok(z, 'zone à vérifier attendue'); z.remove = true;
  assert.equal(r.alpha()(500, 500), 0);
});

test('noir : un logo évidé (contour blanc fin) garde son intérieur noir', () => {
  const r = big((x, y) => box(x, y, 300, 300, 700, 500) && !box(x, y, 304, 304, 696, 496) ? [250, 250, 250] : null);
  assert.equal(r.a(500, 400), 255); assert.equal(r.a(500, 700), 0);
});

test('noir : un intervalle entre objets de couleurs différentes est retiré', () => {
  const r = big((x, y) => !box(x, y, 200, 200, 800, 800) || box(x, y, 350, 350, 650, 650) ? null : y < 350 ? [240, 240, 230] : y >= 650 ? [220, 30, 30] : x < 500 ? [240, 180, 20] : [40, 90, 220]);
  assert.equal(r.a(500, 500), 0); assert.equal(r.a(250, 250), 255);
});

test('noir : une fissure dans le contour ne vide pas la chaussure noire', () => {
  const r = big((x, y) => {
    if (!box(x, y, 200, 300, 800, 700)) return null;
    if (!box(x, y, 206, 306, 794, 694)) return box(x, y, 495, 300, 499, 306) ? null : [250, 250, 250];
    return box(x, y, 230, 330, 770, 670) ? [24, 24, 26] : null; // corps sombre bordé de noir pur
  });
  for (const [x, y] of [[215, 500], [500, 318], [500, 500], [780, 500]]) assert.equal(r.a(x, y), 255, `${x},${y}`);
});

test('noir : le halo sombre autour d’un objet clair disparaît', () => {
  const r = big((x, y) => { const q = Math.hypot(x - 500, y - 500); return q < 150 ? [240, 190, 20] : q > 170 && q < 172 ? [30, 28, 20] : null; });
  assert.equal(r.a(500, 500), 255); assert.equal(r.a(660, 500), 0); assert.equal(r.a(671, 500), 0);
});

test('textile noir : le noir du dessin n’est pas imprimé', () => {
  const r = big((x, y) => box(x, y, 200, 200, 800, 800) ? (box(x, y, 300, 300, 700, 700) ? (box(x, y, 300, 300, 700, 380) ? [30, 30, 34] : [2, 2, 2]) : box(x, y, 240, 220, 244, 280) ? [2, 2, 2] : [250, 250, 250]) : null);
  assert.equal(r.a(500, 500), 255); assert.equal(r.alpha({ blackCloth: true })(500, 500), 0); const c = r.alpha({ blackCloth: true });
  assert.equal(c(270, 250), 255); assert.equal(c(242, 250), 255, 'trait fin'); assert.equal(c(500, 340), 255, 'ombre');
});

test('reconnaissance : une chemise blanche sur fond blanc est protégée', () => {
  const N = 256, data = new Float32Array(N * N);
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) data[y * N + x] = box(x, y, 64, 64, 192, 192) ? 1 : 0;
  const shirt = (x, y) => box(x, y, 450, 270, 550, 300) ? [90, 60, 40] : [255, 255, 255];
  assert.equal(big(shirt).a(500, 500), 0);
  assert.equal(big(shirt, { ai: { data, w: N, h: N } }).a(500, 500), 255);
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
  assert.equal(p.indexOf('pHYs'), p.lastIndexOf('pHYs')); assert.equal(p.indexOf('sRGB'), p.lastIndexOf('sRGB')); assert.ok(p.indexOf('sRGB') > 0); assert.equal(p.length, b.length + 34);
});
