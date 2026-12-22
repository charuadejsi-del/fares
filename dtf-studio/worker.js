import * as E from './engine.js';

const TILE = 256, PAD = 20, CORE = TILE - 2 * PAD, SCALE = 4;
let session = null, provider = '', S = null; // S : image en cours

const post = (type, data = {}, transfer = []) => self.postMessage({ type, ...data }, transfer);
const progress = (label, value) => post('progress', { label, value });

async function loadModel(forceCpu = false) {
  if (session && !forceCpu) return session;
  progress('Chargement du modèle d’agrandissement…', 0);
  const ort = await import('./vendor/ort.webgpu.min.mjs');
  ort.env.wasm.wasmPaths = new URL('./vendor/', import.meta.url).href;
  ort.env.wasm.numThreads = self.crossOriginIsolated ? Math.min(8, Math.max(1, (navigator.hardwareConcurrency || 2) - 1)) : 1;
  const url = new URL('./models/realesr-general-x4v3.onnx', import.meta.url).href;
  let gpu = false;
  if (!forceCpu) try { gpu = !!(navigator.gpu && await navigator.gpu.requestAdapter()); } catch { /* pas de WebGPU */ }
  if (gpu) try { session = await ort.InferenceSession.create(url, { executionProviders: ['webgpu'] }); provider = 'carte graphique'; } catch { gpu = false; }
  if (!gpu) { session = await ort.InferenceSession.create(url, { executionProviders: ['wasm'] }); provider = 'processeur'; }
  session.Tensor = ort.Tensor;
  return session;
}

/** Agrandit par tuiles ; le résultat est mêlé à 20 % d'agrandissement classique pour rester fidèle à la source. */
async function upscale(bitmap, W, H, useAI) {
  const w = bitmap.width, h = bitmap.height, f = W / w;
  const canvas = new OffscreenCanvas(W, H), ctx = canvas.getContext('2d', { willReadFrequently: true });
  ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(bitmap, 0, 0, W, H);
  if (!useAI || f <= 1.05) return ctx.getImageData(0, 0, W, H);

  await loadModel();
  const sc = new OffscreenCanvas(w, h), sx = sc.getContext('2d', { willReadFrequently: true });
  sx.drawImage(bitmap, 0, 0);
  const src = sx.getImageData(0, 0, w, h).data, T = TILE * TILE;
  const tc = new OffscreenCanvas(TILE * SCALE, TILE * SCALE), tx = tc.getContext('2d');
  const nx = Math.ceil(w / CORE), ny = Math.ceil(h / CORE);
  ctx.globalAlpha = 0.8;
  for (let ty = 0, done = 0; ty < ny; ty++) for (let tix = 0; tix < nx; tix++) {
    const x0 = tix * CORE, y0 = ty * CORE, input = new Float32Array(3 * T);
    for (let y = 0, i = 0; y < TILE; y++) {
      const yy = Math.min(h - 1, Math.max(0, y0 - PAD + y)) * w;
      for (let x = 0; x < TILE; x++, i++) {
        const p = (yy + Math.min(w - 1, Math.max(0, x0 - PAD + x))) * 4;
        input[i] = src[p] / 255; input[T + i] = src[p + 1] / 255; input[2 * T + i] = src[p + 2] / 255;
      }
    }
    const run = async () => { const r = await session.run({ x: new session.Tensor('float32', input, [1, 3, TILE, TILE]) }); return r.y.getData(); };
    let y;
    try { y = await run(); } catch (e) { if (provider === 'processeur') throw e; await loadModel(true); y = await run(); }
    const N = T * SCALE * SCALE, img = new ImageData(TILE * SCALE, TILE * SCALE), o = img.data;
    for (let i = 0; i < N; i++) { o[i * 4] = y[i] * 255; o[i * 4 + 1] = y[N + i] * 255; o[i * 4 + 2] = y[2 * N + i] * 255; o[i * 4 + 3] = 255; }
    tx.putImageData(img, 0, 0);
    // Bords de tuile calés sur des pixels entiers : aucune couture.
    const X0 = Math.round(x0 * f), Y0 = Math.round(y0 * f);
    const X1 = Math.round(Math.min(w, x0 + CORE) * f), Y1 = Math.round(Math.min(h, y0 + CORE) * f);
    const q = SCALE / f;
    ctx.drawImage(tc, PAD * SCALE + (X0 / f - x0) * SCALE, PAD * SCALE + (Y0 / f - y0) * SCALE, (X1 - X0) * q, (Y1 - Y0) * q, X0, Y0, X1 - X0, Y1 - Y0);
    progress(`Agrandissement IA (${provider})…`, ++done / (nx * ny));
  }
  return ctx.getImageData(0, 0, W, H);
}

async function send(withOriginal) {
  progress('Finition des contours…', 1);
  const r = E.refine(S.rgba, S.an, S.bg, S.base, S.locks, S.tolerance, S.k, S.smooth);
  S.mask = r.mask; S.out = r.out;
  const { w, h } = S.an, result = await createImageBitmap(new ImageData(r.out, w, h)), list = [result];
  let original;
  if (withOriginal) { original = await createImageBitmap(new ImageData(S.rgba, w, h)); list.push(original); }
  post('result', { result, original, w, h, bg: S.bg.type, tolerance: S.tolerance, canUndo: S.history.length > 0, provider }, list);
}

const snapshot = () => { S.history.push(S.locks ? S.locks.slice() : null); if (S.history.length > 8) S.history.shift(); if (!S.locks) S.locks = new Uint8Array(S.an.w * S.an.h); };

const actions = {
  async load({ bitmap, side, ai }) {
    S = null;
    const w = bitmap.width, h = bitmap.height;
    const f = Math.min(SCALE, side / Math.max(w, h)), W = Math.round(w * f), H = Math.round(h * f);
    const pc = new OffscreenCanvas(w, h), px = pc.getContext('2d', { willReadFrequently: true });
    px.drawImage(bitmap, 0, 0);
    const small = px.getImageData(0, 0, w, h).data;
    let clear = 0;
    for (let i = 3; i < small.length; i += 4) if (small[i] < 128) clear++;
    let given = null, source = bitmap;
    if (clear > w * h * 0.01) { // l'image est déjà détourée : on garde sa transparence
      const a = new OffscreenCanvas(W, H), ax = a.getContext('2d', { willReadFrequently: true });
      ax.imageSmoothingQuality = 'high'; ax.drawImage(bitmap, 0, 0, W, H);
      const d = ax.getImageData(0, 0, W, H).data;
      given = new Uint8Array(W * H);
      for (let i = 0; i < given.length; i++) given[i] = d[i * 4 + 3] >= 128 ? 1 : 0;
      px.globalCompositeOperation = 'destination-over'; px.fillStyle = '#808080'; px.fillRect(0, 0, w, h);
      source = pc;
    }
    const image = await upscale(source, W, H, ai);
    progress('Analyse du fond…', 1);
    const bg = given ? { type: 'transparent', a: [128, 128, 128], b: [128, 128, 128], tolerance: 12 } : E.detectBackground(small, w, h);
    const k = Math.max(0.3, f / SCALE), an = E.analyse(image.data, W, H, bg);
    S = { rgba: image.data, an, bg, k, tolerance: bg.tolerance, smooth: 1, locks: null, history: [], given };
    S.base = given || E.autoMask(an, bg, S.tolerance, k);
    await send(true);
  },
  async settings({ tolerance, smooth }) {
    if (tolerance !== S.tolerance && !S.given) { S.tolerance = tolerance; S.base = E.autoMask(S.an, S.bg, tolerance, S.k); }
    S.smooth = smooth;
    await send();
  },
  async wand({ x, y }) {
    const { w, h } = S.an, erased = !S.mask[y * w + x];
    const hit = erased ? E.removedPocket(S.mask, w, h, x, y) : E.floodSimilar(S.an, S.mask, x, y, 32, S.tolerance);
    if (!hit) return post('notice', { text: 'C’est le fond extérieur. Pour récupérer un détail à cet endroit, utilisez le pinceau Restaurer.' });
    snapshot();
    for (const i of hit) S.locks[i] = erased ? 2 : 1;
    await send();
  },
  async brush({ points, radius, restore }) {
    const { w, h } = S.an, v = restore ? 2 : 1, r2 = radius * radius;
    snapshot();
    const dab = (cx, cy) => {
      for (let y = Math.max(0, Math.ceil(cy - radius)); y <= Math.min(h - 1, cy + radius); y++)
        for (let x = Math.max(0, Math.ceil(cx - radius)); x <= Math.min(w - 1, cx + radius); x++)
          if ((x - cx) ** 2 + (y - cy) ** 2 <= r2) S.locks[y * w + x] = v;
    };
    points.forEach(([x, y], i) => {
      const [px, py] = points[Math.max(0, i - 1)], n = Math.max(1, Math.ceil(Math.hypot(x - px, y - py) / Math.max(1, radius / 3)));
      for (let s = 1; s <= n; s++) dab(px + (x - px) * s / n, py + (y - py) * s / n);
    });
    await send();
  },
  async undo() { if (S.history.length) { S.locks = S.history.pop(); await send(); } },
  async export({ width }) {
    progress('Création du PNG…', 1);
    const { w, h } = S.an, H = Math.round(h * width / w);
    let c = new OffscreenCanvas(w, h);
    c.getContext('2d').putImageData(new ImageData(S.out, w, h), 0, 0);
    if (width !== w) { const d = new OffscreenCanvas(width, H), x = d.getContext('2d'); x.imageSmoothingQuality = 'high'; x.drawImage(c, 0, 0, width, H); c = d; }
    const png = new Uint8Array(await (await c.convertToBlob({ type: 'image/png' })).arrayBuffer());
    post('file', { blob: new Blob([E.setPngDpi(png, 300)], { type: 'image/png' }), w: width, h: H });
  },
};

// Une action à la fois, dans l'ordre.
let queue = Promise.resolve();
self.onmessage = ({ data }) => {
  queue = queue.then(() => (S || data.type === 'load') && actions[data.type](data)).catch(e => { console.error(e); post('error', { text: String(e && e.message || e) }); });
};
