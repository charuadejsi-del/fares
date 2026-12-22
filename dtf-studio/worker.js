import * as E from './engine.js';

const TILE = 256, PAD = 20, CORE = TILE - 2 * PAD, SCALE = 4;
let session = null, provider = '', S = null; // S : image en cours

async function runtime() {
  const ort = await import('./vendor/ort.webgpu.min.mjs');
  ort.env.wasm.wasmPaths = new URL('./vendor/', import.meta.url).href;
  ort.env.wasm.numThreads = self.crossOriginIsolated ? Math.min(8, Math.max(1, (navigator.hardwareConcurrency || 2) - 1)) : 1;
  return ort;
}

async function hasGpu() { try { return !!(navigator.gpu && await navigator.gpu.requestAdapter()); } catch { return false; } }

/** Repère les objets (modèle IS-Net). Sert de second avis : null si l'appareil ne suit pas. */
async function recognise(bitmap) {
  let net = null;
  try {
    progress('Reconnaissance des objets…', 0);
    const ort = await runtime(), N = 1024, url = new URL('./models/isnet-general-use-w8.onnx', import.meta.url).href;
    const c = new OffscreenCanvas(N, N), x = c.getContext('2d', { willReadFrequently: true });
    x.imageSmoothingQuality = 'high'; x.drawImage(bitmap, 0, 0, N, N);
    const p = x.getImageData(0, 0, N, N).data, input = new Float32Array(3 * N * N);
    for (let i = 0; i < N * N; i++) for (let k = 0; k < 3; k++) input[k * N * N + i] = p[i * 4 + k] / 255 - 0.5;
    const attempt = async ep => {
      net = await ort.InferenceSession.create(url, { executionProviders: [ep] });
      const r = await net.run({ [net.inputNames[0]]: new ort.Tensor('float32', input, [1, 3, N, N]) });
      return Float32Array.from(await r[net.outputNames[0]].getData());
    };
    let data;
    if (await hasGpu()) try { data = await attempt('webgpu'); } catch { net = null; }
    data = data || await attempt('wasm');
    return { data, w: N, h: N };
  } catch (e) { console.warn('Reconnaissance indisponible', e); return null; }
  finally { try { await net?.release(); } catch { /* déjà libéré */ } }
}

const post = (type, data = {}, transfer = []) => self.postMessage({ type, ...data }, transfer);
const progress = (label, value) => post('progress', { label, value });

async function loadModel(forceCpu = false) {
  if (session && !forceCpu) return session;
  progress('Chargement du modèle d’agrandissement…', 0);
  const ort = await runtime();
  const url = new URL('./models/realesr-general-x4v3.onnx', import.meta.url).href;
  let gpu = !forceCpu && await hasGpu();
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

/** Réduit les zones à confirmer à une petite carte que l'interface peut colorer. */
function doubtMap() {
  const { w, h } = S.an, list = S.seg ? E.doubts(S.seg) : [];
  if (!list.length || (S.blackCloth && S.bg.type === 'noir')) return { zones: [], map: null };
  const f = Math.min(1, 1600 / Math.max(w, h)), mw = Math.round(w * f), mh = Math.round(h * f), data = new Uint8Array(mw * mh), rank = new Map(list.map((z, i) => [z.id, i + 1]));
  for (let y = 0; y < mh; y++) for (let x = 0; x < mw; x++) data[y * mw + x] = rank.get(S.seg.labels[Math.floor((y + 0.5) / f) * w + Math.floor((x + 0.5) / f)]) || 0;
  return { zones: list.map(z => ({ id: z.id, x0: z.x0, y0: z.y0, x1: z.x1, y1: z.y1, remove: !!z.remove })), map: { w: mw, h: mh, data } };
}

async function send(withOriginal) {
  progress('Finition des contours…', 1);
  const { w, h } = S.an, base = S.given || E.buildMask(S.seg, w, h);
  const r = E.refine(S.rgba, S.an, S.bg, base, S.locks, S.tolerance, S.k, { smooth: S.smooth, blackCloth: S.blackCloth, ai: S.seg?.aiUsed ? S.ai : null });
  S.mask = r.mask; S.out = r.out;
  const result = await createImageBitmap(new ImageData(r.out, w, h)), list = [result];
  let original;
  if (withOriginal) { original = await createImageBitmap(new ImageData(S.rgba, w, h)); list.push(original); }
  post('result', { result, original, w, h, bg: S.bg.type, recognised: !!S.ai, tolerance: S.tolerance, canUndo: S.history.length > 0, provider, doubts: doubtMap() }, list);
}

const decide = () => { S.seg = S.given ? null : E.segment(S.an, S.bg, S.tolerance, { source: S.source, ai: S.ai }); };
const snapshot = () => {
  S.history.push({ locks: S.locks ? S.locks.slice() : null, removed: S.seg ? S.seg.zones.map(z => !!z.remove) : [] });
  if (S.history.length > 8) S.history.shift();
};
const lock = () => { if (!S.locks) S.locks = new Uint8Array(S.an.w * S.an.h); };

const actions = {
  async load({ bitmap, side, ai, smart, blackCloth }) {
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
    const seen = smart && !given ? await recognise(bitmap) : null;
    const image = await upscale(source, W, H, ai);
    progress('Analyse du fond…', 1);
    const bg = given ? { type: 'transparent', a: [128, 128, 128], b: [128, 128, 128], tolerance: 12 } : E.detectBackground(small, w, h);
    const k = Math.max(0.3, f / SCALE), an = E.analyse(image.data, W, H, bg);
    S = { rgba: image.data, an, bg, k, tolerance: bg.tolerance, smooth: 1, blackCloth, locks: null, history: [], given, ai: seen, source: { data: small, w, h } };
    decide();
    await send(true);
    if (bg.type === 'photo') post('notice', { text: seen ? 'Cette image a un vrai décor : le sujet a été repéré par l’IA. Vérifiez bien les bords.' : 'Cette image a un vrai décor. Activez « Reconnaissance des objets », puis relancez.' });
  },
  async settings({ tolerance, smooth, blackCloth }) {
    if (tolerance !== S.tolerance && !S.given) { S.tolerance = tolerance; S.history = []; decide(); }
    S.smooth = smooth; S.blackCloth = blackCloth;
    await send();
  },
  async zone({ id, remove }) {
    const z = S.seg?.zones[id];
    if (!z) return send();
    snapshot(); z.remove = remove;
    await send();
  },
  async wand({ x, y }) {
    const { w, h } = S.an, erased = !S.mask[y * w + x];
    const hit = erased ? E.removedPocket(S.mask, w, h, x, y) : E.floodSimilar(S.an, S.mask, x, y, 32, S.tolerance);
    if (!hit) return post('notice', { text: 'C’est le fond extérieur. Pour récupérer un détail à cet endroit, utilisez le pinceau Restaurer.' });
    snapshot(); lock();
    for (const i of hit) S.locks[i] = erased ? 2 : 1;
    await send();
  },
  async brush({ points, radius, restore }) {
    const { w, h } = S.an, v = restore ? 2 : 1, r2 = radius * radius;
    snapshot(); lock();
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
  async undo() {
    const last = S.history.pop();
    if (!last) return send();
    S.locks = last.locks; S.seg?.zones.forEach((z, i) => { z.remove = last.removed[i]; });
    await send();
  },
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
