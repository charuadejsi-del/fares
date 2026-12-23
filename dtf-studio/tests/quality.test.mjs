import test from 'node:test';
import assert from 'node:assert/strict';
import * as E from '../engine.js';
import { faithful, shrink } from '../restore.js';
import { tidy } from '../clean.js';
import { clarity, vivid } from '../colour.js';
import { inspect, readPng } from '../quality.js';
import { MODES, MOST_PIXELS, scaleFor } from '../modes.js';
import { kindOf } from '../kind.js';
import { understand } from '../intent.js';
import { describe } from '../messages.js';

/** Visuel de synthèse : couleur et transparence exactes, à la taille finale. shapes : [distance signée (x, y), couleur, transparence]. */
function truth(W, H, shapes) {
  const alpha = new Float32Array(W * H), col = new Float32Array(W * H * 3), tag = new Uint8Array(W * H);
  shapes.forEach(([d, c, soft], k) => { for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const i = y * W + x, v = soft ? Math.max(0, Math.min(1, -d(x + 0.5, y + 0.5) / soft)) : Math.max(0, Math.min(1, 0.5 - d(x + 0.5, y + 0.5))); if (v > 0) { alpha[i] = Math.max(alpha[i], v); col.set(c, i * 3); tag[i] = k + 1; } } });
  return { alpha, col, tag };
}
/** Compression façon JPEG : blocs 8 × 8, cosinus, quantification. */
function jpeg(px, w, h, q = 6) {
  const C = Array.from({ length: 8 }, (_, u) => Array.from({ length: 8 }, (_, x) => (u ? 0.5 : Math.SQRT1_2 / 2) * Math.cos((2 * x + 1) * u * Math.PI / 16)));
  for (let e = 0; e < 3; e++) for (let by = 0; by + 8 <= h; by += 8) for (let bx = 0; bx + 8 <= w; bx += 8) {
    const at = (x, y) => ((by + y) * w + bx + x) * 4 + e, F = new Float64Array(64), T = new Float64Array(64);
    for (let u = 0; u < 8; u++) for (let y = 0; y < 8; y++) { let s = 0; for (let x = 0; x < 8; x++) s += px[at(x, y)] * C[u][x]; T[y * 8 + u] = s; }
    for (let v = 0; v < 8; v++) for (let u = 0; u < 8; u++) { let s = 0; for (let y = 0; y < 8; y++) s += T[y * 8 + u] * C[v][y]; const k = q * (1 + (u + v) * 0.9); F[v * 8 + u] = Math.round(s / k) * k; }
    for (let v = 0; v < 8; v++) for (let x = 0; x < 8; x++) { let s = 0; for (let u = 0; u < 8; u++) s += F[v * 8 + u] * C[u][x]; T[v * 8 + x] = s; }
    for (let y = 0; y < 8; y++) for (let x = 0; x < 8; x++) { let s = 0; for (let v = 0; v < 8; v++) s += T[v * 8 + x] * C[v][y]; px[at(x, y)] = s; }
  }
}
/** Tout le trajet : fond posé, réduction ×3, compression, agrandissement, détourage. */
function journey(t, W, H, ground, options = {}) {
  const full = new Uint8ClampedArray(W * H * 4), w = W / 3, h = H / 3;
  for (let i = 0; i < W * H; i++) { for (let e = 0; e < 3; e++) full[i * 4 + e] = t.col[i * 3 + e] * t.alpha[i] + ground[e] * (1 - t.alpha[i]); full[i * 4 + 3] = 255; }
  const low = shrink(full, W, H, w, h), small = new Uint8ClampedArray(w * h * 4); for (let i = 0; i < w * h; i++) small.set([low[i * 3], low[i * 3 + 1], low[i * 3 + 2], 255], i * 4);
  jpeg(small, w, h);
  const big = new Uint8ClampedArray(W * H * 4).fill(255);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const fx = Math.max(0, Math.min(w - 1.001, (x + 0.5) / 3 - 0.5)), fy = Math.max(0, Math.min(h - 1.001, (y + 0.5) / 3 - 0.5)), X = fx | 0, Y = fy | 0, a = fx - X, b = fy - Y, p = (Y * w + X) * 4; for (let e = 0; e < 3; e++) big[(y * W + x) * 4 + e] = (small[p + e] * (1 - a) + small[p + 4 + e] * a) * (1 - b) + (small[p + w * 4 + e] * (1 - a) + small[p + w * 4 + 4 + e] * a) * b; }
  faithful(big, W, H, small, w, h);
  const source = { data: small, w, h }, bg = E.detectBackground(small, w, h), an = E.analyse(big, W, H, bg), seg = E.segment(an, bg, bg.tolerance, { source, rgba: big, ...options });
  return { source, bg, big, ...E.refine(big, an, bg, E.buildMask(seg, W, H), null, bg.tolerance, 0.75, { ai: options.ai }) };
}
const disc = (cx, cy, r) => (x, y) => Math.hypot(x - cx, y - cy) - r, bar = (x0, y0, x1, y1) => (x, y) => Math.max(x0 - x, x - x1, y0 - y, y - y1);
const edgeError = (t, out, W, k) => { let s = 0, n = 0; for (let i = 0; i < t.alpha.length; i++) { if (t.tag[i] !== k && !(t.tag[i - 3] === k || t.tag[i + 3] === k || t.tag[i - 3 * W] === k || t.tag[i + 3 * W] === k)) continue; let near = false; for (const d of [-3, 3, -3 * W, 3 * W]) if (Math.abs(t.alpha[i] - t.alpha[i + d]) > 0.5) near = true; if (near) { s += Math.abs(out[i * 4 + 3] - t.alpha[i] * 255); n++; } } return s / n; };

const W = 900, H = 900, INK = [230, 60, 50];
for (const [name, ground, most] of [['noir', [0, 0, 0], 30], ['blanc', [255, 255, 255], 30], ['vert', [20, 200, 60], 34]]) test(`synthèse, fond ${name} : bords justes, petits signes gardés, aucune trace du fond`, () => {
  const dots = Array.from({ length: 12 }, (_, k) => [disc(120 + k * 60, 760, 5 + (k % 4) * 2), INK]);
  const t = truth(W, H, [[disc(300, 300, 180), INK], [bar(520, 200, 800, 216), INK], [bar(520, 300, 800, 306), INK], ...dots]), { out } = journey(t, W, H, ground);
  assert.ok(edgeError(t, out, W, 1) < most, `bord du disque : ${edgeError(t, out, W, 1).toFixed(1)}`);
  assert.equal(out[(300 * W + 300) * 4 + 3], 255); assert.equal(out[(500 * W + 700) * 4 + 3], 0);
  dots.forEach((_, k) => assert.ok(out[(760 * W + 120 + k * 60) * 4 + 3] > 128, `point ${k}`)); // un petit signe net n'est jamais jeté pour sa taille
  assert.ok(out[(303 * W + 660) * 4 + 3] > 128, 'filet de 6 px');
  let off = 0, n = 0; for (let i = 0; i < W * H; i++) if (t.tag[i] === 1 && out[i * 4 + 3] > 128 && t.alpha[i] < 0.99) { off += Math.abs(out[i * 4] - INK[0]) + Math.abs(out[i * 4 + 1] - INK[1]) + Math.abs(out[i * 4 + 2] - INK[2]); n++; }
  assert.ok(off / n / 3 < (name === 'blanc' ? 40 : 24), `couleur du bord : ${(off / n / 3).toFixed(1)}`); // ni halo noir, ni halo blanc
});

test('lueur sur fond noir : elle devient translucide, sans disque noir', () => {
  const t = truth(W, H, [[disc(450, 450, 300), [255, 90, 180], 300], [bar(60, 60, 200, 200), INK]]), ai = { data: new Float32Array(100 * 100), w: 100, h: 100, exact: true };
  const { out, veiled } = journey(t, W, H, [0, 0, 0], { ai });
  assert.ok(veiled > 50000);
  const a = x => out[(450 * W + x) * 4 + 3]; assert.ok(a(450) > 230); assert.ok(a(600) > 80 && a(600) < 190, String(a(600))); assert.ok(a(720) < 50);
  assert.ok(out[(450 * W + 600) * 4] > 180, 'la couleur reste vive, c’est la transparence qui varie');
});

test('agrandissement : le recalage rend ce que l’IA a perdu, sans ramener le bruit', () => {
  const w = 60, h = 60, src = new Uint8ClampedArray(w * h * 4).fill(255), big = new Uint8ClampedArray(w * h * 144).fill(255);
  for (let i = 0; i < w * h; i++) { const v = (i % w) < 30 ? 100 : 100 + ((i * 7) % 5 - 2); src.set([v, v, v], i * 4); if ((i % w) === 10) src.set([220, 220, 220], i * 4); }
  for (let i = 0; i < w * h * 36; i++) big.set([100, 100, 100], i * 4); // l'IA a effacé le trait clair et lissé le grain
  const { before, after } = faithful(big, 360, 360, src, w, h), at = x => big[(180 * 360 + x) * 4];
  assert.ok(at(63) > 190, `trait rendu : ${at(63)}`); assert.equal(at(300), 100); assert.ok(after < before / 2);
});

test('noirs voulus : cases d’un damier et texte noir sur plaque de couleur', () => {
  const N = 900, w = 300, px = new Uint8ClampedArray(N * N * 4), box = (x0, y0, x1, y1, c) => { for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) px.set([...c, 255], (y * N + x) * 4); };
  box(0, 0, N, N, [0, 0, 0]);
  for (let r = 0; r < 5; r++) for (let c = 0; c < 9; c++) if ((r + c) % 2 === 0) box(100 + c * 42, 100 + r * 42, 144 + c * 42, 144 + r * 42, [240, 240, 240]);
  box(100, 500, 800, 620, [240, 90, 160]); for (let k = 0; k < 7; k++) box(130 + k * 92, 525, 180 + k * 92, 595, [0, 0, 0]); // sept signes
  box(560, 100, 800, 340, [240, 90, 160]); box(620, 160, 740, 280, [0, 0, 0]); // un anneau, dont le creux est le fond
  const src = new Uint8ClampedArray(w * w * 4); for (let y = 0; y < w; y++) for (let x = 0; x < w; x++) src.set(px.subarray(((y * 3 + 1) * N + x * 3 + 1) * 4, ((y * 3 + 1) * N + x * 3 + 1) * 4 + 4), (y * w + x) * 4);
  const bg = E.detectBackground(src, w, w), an = E.analyse(px, N, N, bg), ai = { data: new Float32Array(2500), w: 50, h: 50, exact: true }, ground = { data: new Float32Array(2500).fill(1), w: 50, h: 50 };
  const m = E.buildMask(E.segment(an, bg, bg.tolerance, { source: { data: src, w, h: w }, ai, ground, rgba: px }), N, N), at = (x, y) => m[y * N + x] ? 1 : 0;
  assert.equal(at(100 + 42 * 3 + 20, 100 + 42 * 2 + 20), 1, 'case noire du damier'); assert.equal(at(155, 560), 1, 'premier signe'); assert.equal(at(155 + 92 * 6, 560), 1, 'dernier signe');
  assert.equal(at(680, 220), 0, 'creux de l’anneau'); assert.equal(at(450, 800), 0);
});

test('nettoyage : particules, pixels semi-transparents, et rien d’autre', () => {
  const N = 600, make = () => { const p = new Uint8ClampedArray(N * N * 4); const box = (x0, y0, x1, y1, a = 255) => { for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) p.set([200, 40, 40, a], (y * N + x) * 4); }; box(100, 100, 300, 300); box(301, 200, 303, 202); box(500, 500, 502, 502); box(400, 100, 420, 120, 12); box(400, 140, 420, 160, 250); box(400, 180, 420, 200, 130); return p; }, at = (p, x, y) => p[(y * N + x) * 4 + 3];
  const keep = make(); tidy(keep, N, N, { level: '', edges: 'natural' }); assert.deepEqual(keep, make());
  const p = make(), made = tidy(p, N, N, { level: 'residue', edges: 'clean', mm: 0.4 });
  assert.equal(made.specks, 1); assert.equal(at(p, 501, 501), 0); assert.equal(at(p, 302, 201), 255, 'un point près du dessin reste');
  assert.equal(at(p, 410, 110), 0); assert.equal(at(p, 410, 150), 255); assert.ok(at(p, 410, 190) > 90 && at(p, 410, 190) < 160);
  const s = make(); tidy(s, N, N, { edges: 'solid' }); for (let i = 3; i < s.length; i += 4) assert.ok(s[i] === 0 || s[i] === 255);
});

test('couleurs : noirs profonds, blancs et gris inchangés, contraste sans halo', () => {
  const N = 300, p = new Uint8ClampedArray(N * N * 4); for (let i = 0; i < N * N; i++) p.set((i % N) < 150 ? [60, 60, 60, 255] : [190, 190, 190, 255], i * 4);
  clarity(p, N, N, 0.5); assert.ok(Math.abs(p[(150 * N + 146) * 4] - 60) <= 4); assert.ok(Math.abs(p[(150 * N + 154) * 4] - 190) <= 4);
  const q = new Uint8ClampedArray([4, 4, 5, 255, 255, 255, 255, 255, 90, 90, 90, 255, 200, 60, 40, 255]); vivid(q); assert.ok(q[0] <= 5); assert.deepEqual([...q.slice(4, 7)], [255, 255, 255]); assert.equal(q[8], q[9]);
});

test('contrôle qualité : voit un trou, un halo et un élément perdu ; ne crie pas au loup', () => {
  const N = 600, w = 200, src = new Uint8ClampedArray(w * w * 4), big = new Uint8ClampedArray(N * N * 4), inside = (x, y) => x >= 50 && x < 150 && y >= 50 && y < 150, dot = (x, y) => x >= 170 && x < 176 && y >= 170 && y < 176;
  for (let y = 0; y < w; y++) for (let x = 0; x < w; x++) src.set(inside(x, y) || dot(x, y) ? [200, 60, 60, 255] : [0, 0, 0, 255], (y * w + x) * 4);
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) big.set(src.subarray(((y / 3 | 0) * w + (x / 3 | 0)) * 4, ((y / 3 | 0) * w + (x / 3 | 0)) * 4 + 4), (y * N + x) * 4);
  const cut = big.slice(); for (let i = 0; i < N * N; i++) if (cut[i * 4] < 50) cut[i * 4 + 3] = 0;
  const bg = { type: 'noir', a: [0, 0, 0], b: [0, 0, 0] }, object = i => inside((i % N) / 3 | 0, (i / N | 0) / 3 | 0) ? 1 : 0, run = c => Object.fromEntries(inspect({ cut: c, out: c, big, w: N, h: N, source: { data: src, w, h: w }, bg, object, ai: 'test' }).map(l => [l.id, l]));
  const good = run(cut); for (const id in good) assert.equal(good[id].state, 'ok', id);
  const bad = cut.slice(); for (let y = 280; y < 330; y++) for (let x = 280; x < 330; x++) bad[(y * N + x) * 4 + 3] = 0; for (let y = 505; y < 535; y++) for (let x = 505; x < 535; x++) bad[(y * N + x) * 4 + 3] = 0;
  for (let y = 148; y < 452; y++) for (let x = 148; x < 452; x++) if (!cut[(y * N + x) * 4 + 3]) bad[(y * N + x) * 4 + 3] = 255; // liseré noir du fond
  const r = run(bad); assert.equal(r.holes.state, 'look'); assert.ok(r.holes.box.x0 >= 279 && r.holes.box.x1 <= 330); assert.equal(r.halo.state, 'look'); assert.deepEqual(r.small.value, [1, 2]);
});

test('modes et tailles : jamais étirée, jamais réduite sans demande', () => {
  assert.equal(scaleFor(1024, 1536, 4320), 2.8125); assert.equal(scaleFor(300, 200, 4320), 4); assert.equal(scaleFor(5000, 5000, 4320), 1); assert.equal(scaleFor(800, 600, 0), 1); assert.ok(scaleFor(9000, 6000, 6144) < 1);
  assert.ok(6000 * 6000 <= MOST_PIXELS);
  for (const k of ['faithful', 'clean', 'pro']) assert.equal(MODES[k].contour, ''); assert.equal(MODES.faithful.vivid, false); assert.equal(MODES.faithful.level, '');
});

test('modes demandés par écrit, en trois langues', () => {
  for (const [t, m] of [['mode fidèle', 'faithful'], ['Enlève le fond, mode DTF propre', 'clean'], ['DTF 4K PRO', 'pro'], ['mode premium 4K', 'premium'], ['وضع احترافي', 'pro'], ['original fidelity', 'faithful'], ['enlève le fond, 4K', null], ['finition pro', null]]) assert.equal(understand(t).mode, m, t);
  assert.deepEqual(understand('mode pro, garde les lunettes noires').steps.map(s => s.what), ['sunglasses']);
  assert.match(describe('fr', { wish: understand('mode premium'), ai: 'full', followUp: true }).text, /Premium 4K/);
  assert.match(describe('fr', { wish: understand('4K'), ai: 'full', asked: 'full', enlarged: true, failed: true }).text, /seulement redimensionnée/); // jamais présenté comme une restauration
});

test('type de visuel : dessin et photo distingués', () => {
  const w = 200, make = grain => { const d = new Uint8ClampedArray(w * w * 4); for (let i = 0; i < w * w; i++) { const x = i % w, y = i / w | 0, v = 150 + grain * ((x * 31 + y * 17) % 23); d.set((x >> 5) % 2 && !grain ? [240, 180, 150, 255] : [v, v * 0.8, v * 0.7, 255], i * 4); } return { data: d, w, h: w }; }, scene = { size: 20, items: [{ word: 'person', score: 0.9, mask: new Int8Array(400).fill(40) }] }, bg = { type: 'noir', a: [0, 0, 0], b: [0, 0, 0] };
  assert.equal(kindOf(make(0), bg, scene).id, 'manga'); assert.equal(kindOf(make(1), bg, scene).id, 'portrait');
  assert.equal(kindOf(make(1), bg, { size: 20, items: [{ word: 'car', score: 0.9, mask: new Int8Array(400).fill(40) }] }).id, 'auto');
});

test('PNG relu : transparence, 300 DPI et sRGB', () => {
  const b = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==', 'base64');
  assert.deepEqual(readPng(E.setPngDpi(new Uint8Array(b), 300)), { w: 1, h: 1, bits: 8, alpha: true, dpi: 300, srgb: true });
});
