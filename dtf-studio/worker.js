import * as E from './engine.js';
import * as C from './scene.js';
import { understand } from './intent.js';
import { findFrames } from './frames.js';
import { finish } from './finish.js';
import { Sam, DOWNLOAD, isReady } from './sam.js';

/** Ce que l'IA cherche d'elle-même, pour ne jamais prendre un objet pour du fond. Le plus courant d'abord. */
const USUAL = ['background', 'person', 'clothing', 'shoe', 'hat', 'sunglasses', 'hair', 'animal', 'car', 'toy', 'sticker', 'bag', 'electronic device', 'weapon', 'cup', 'bottle', 'food', 'plant', 'grass', 'statue', 'crown', 'skull', 'jewelry', 'motorcycle', 'flag', 'musical instrument', 'ball', 'furniture', 'flame', 'heart', 'star', 'engine', 'playing card', 'helmet', 'mask', 'robot', 'dragon', 'wing', 'flower', 'tree', 'rock', 'building', 'box'];
/** Tampons vidéo réutilisés à taille égale : la mémoire vidéo reste bornée, même sur une carte lente. */
const GPU = { name: 'webgpu', storageBufferCacheMode: 'simple' };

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
      net = await ort.InferenceSession.create(url, { executionProviders: [ep], logSeverityLevel: 3 });
      const r = await net.run({ [net.inputNames[0]]: new ort.Tensor('float32', input, [1, 3, N, N]) });
      return Float32Array.from(await r[net.outputNames[0]].getData());
    };
    let data;
    if (await hasGpu()) try { data = await attempt(GPU); } catch { net = null; }
    data = data || await attempt('wasm');
    return { data, w: N, h: N };
  } catch (e) { console.warn('Reconnaissance indisponible', e); return null; }
  finally { try { await net?.release(); } catch { /* déjà libéré */ } }
}

/** Regarde l'image avec SAM 3 : carte graphique d'abord, processeur sinon. null si l'appareil ne suit pas. */
async function look(bitmap, wanted) {
  const ort = await runtime();
  for (const gpu of await hasGpu() ? [true, false] : [false]) try {
    const sam = new Sam(ort, gpu), first = !await isReady();
    let got = 0;
    progress(first ? 'Téléchargement de l’IA, une seule fois…' : 'Réveil de l’IA…', 0);
    await sam.download(n => { got += n; progress(`Téléchargement de l’IA, une seule fois… ${Math.round(got / 1e6)} sur ${Math.round(DOWNLOAD / 1e6)} Mo`, got / DOWNLOAD); });
    progress(`L’IA regarde l’image (${gpu ? 'carte graphique' : 'processeur, plus lent'})…`, 0);
    await sam.look(bitmap);
    // Sans carte graphique, on se limite au plus courant.
    await sam.find([...new Set([...wanted, ...(gpu ? USUAL : USUAL.slice(0, 11))])], (v, word) => progress('L’IA reconnaît les objets…', v || 0.01));
    return sam;
  } catch (e) { console.warn('SAM 3 indisponible', gpu ? 'sur la carte graphique' : 'sur le processeur', e); }
  return null;
}

const post = (type, data = {}, transfer = []) => self.postMessage({ type, ...data }, transfer);
const progress = (label, value) => post('progress', { label, value });

async function loadModel(forceCpu = false) {
  if (session && !forceCpu) return session;
  progress('Chargement du modèle d’agrandissement…', 0);
  const ort = await runtime();
  const url = new URL('./models/realesr-general-x4v3.onnx', import.meta.url).href;
  let gpu = !forceCpu && await hasGpu();
  if (gpu) try { session = await ort.InferenceSession.create(url, { executionProviders: [GPU], logSeverityLevel: 3 }); provider = 'carte graphique'; } catch { gpu = false; }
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
  const { w, h } = S.an, o = S.order, gone = z => o && o.data[(z.y * o.h / h | 0) * o.w + (z.x * o.w / w | 0)] === 1; // déjà effacé sur demande
  const list = S.seg ? E.doubts(S.seg).filter(z => !gone(z)) : [];
  if (!list.length || (S.blackCloth && S.bg.type === 'noir')) return { zones: [], map: null };
  const f = Math.min(1, 1600 / Math.max(w, h)), mw = Math.round(w * f), mh = Math.round(h * f), data = new Uint8Array(mw * mh), rank = new Map(list.map((z, i) => [z.id, i + 1]));
  for (let y = 0; y < mh; y++) for (let x = 0; x < mw; x++) data[y * mw + x] = rank.get(S.seg.labels[Math.floor((y + 0.5) / f) * w + Math.floor((x + 0.5) / f)]) || 0;
  return { zones: list.map(z => ({ id: z.id, x0: z.x0, y0: z.y0, x1: z.x1, y1: z.y1, remove: !!z.remove })), map: { w: mw, h: mh, data } };
}

async function send(withOriginal) {
  progress('Finition des contours…', 1);
  const { w, h } = S.an, base = S.given || E.buildMask(S.seg, w, h);
  const r = E.refine(S.rgba, S.an, S.bg, base, mergeLocks(), S.tolerance, S.k, { smooth: S.smooth, blackCloth: S.blackCloth, ai: S.seg?.aiUsed ? S.ai : null, ordered: !!S.order });
  S.mask = r.mask; S.cut = r.out;
  await dress();
  await show(withOriginal);
}
async function show(withOriginal) {
  const { w, h } = S.an;
  const result = await createImageBitmap(new ImageData(S.out, w, h)), list = [result];
  let original;
  if (withOriginal) { original = await createImageBitmap(new ImageData(S.rgba, w, h)); list.push(original); }
  post('result', { result, original, w, h, bg: S.bg.type, engine: S.sam ? (S.sam.gpu ? 'IA complète, carte graphique' : 'IA complète, processeur') : S.front ? 'IA légère' : 'sans IA', recognised: !!S.ai, exact: !!S.ai?.exact, tolerance: S.tolerance, canUndo: S.history.length > 0, provider, doubts: doubtMap() }, list);
}

/** Traduit la demande en cartes : ce qui est un objet, ce qui est commandé (1 = effacer, 2 = garder). */
async function obey() {
  S.order = null; S.report = [];
  if (!S.sam) { S.report = S.steps.map(t => ({ ...t, found: -1 })); return frame(); }
  const wanted = S.steps.flatMap(t => C.names(t.what)), scene = await S.sam.find([...new Set([...S.sam.items.keys(), ...wanted])], v => progress('L’IA cherche ce que vous avez demandé…', v || 0.01));
  Object.assign(S, C.plan(scene, S.steps, { source: S.source, photo: S.bg.type === 'photo', front: S.front && E.aiIsReliable(S.front) ? S.front : null }));
  if (!S.ai) S.ai = S.front;
  frame();
}
/** Cadres photo : repérés une fois, puis traités comme des objets entiers. */
function frame() {
  S.objects = S.ai?.exact ? { ...S.ai, data: S.ai.data.slice() } : S.ai;
  if (!S.frames) S.frames = S.given || S.keepBg ? [] : findFrames(S.source, S.bg, S.ai?.exact ? S.ai : null);
  if (S.ai?.exact) C.addFrames(S.ai, S.frames);
}
/** Encre d'origine, contour, filet des cadres et relief, posés sur le résultat sans toucher au détourage. */
async function dress() {
  const { w, h } = S.an, f = S.finish || {}, contour = S.keepBg || (f.contour === 'black' && S.blackCloth) ? '' : f.contour, relief = f.relief && !!S.sam, strip = f.stripWhite || f.stripBlack, signature = S.sam ? f.signature : '';
  S.made = { lettered: 0, signed: 0, white: 0, black: 0 }; S.out = S.cut; S.dressed = false;
  if (S.keepBg && !S.insist) return; // « 4K sans toucher au fond » : l'image n'est pas décorée d'office
  if (!contour && !relief && !strip && !signature && !f.vivid && !(f.line && S.frames.length)) return;
  if (S.sam && (((relief || strip) && !S.logos) || (signature && S.signs === undefined))) {
    const scene = await S.sam.find([...new Set([...S.sam.items.keys(), ...(relief || strip ? ['logo', 'shield', 'number', 'lettering'] : []), ...(signature ? ['signature'] : [])])], v => progress('L’IA repère les textes et les logos…', v || 0.01));
    if (relief || strip) { const marks = C.emblems(scene); S.digits = C.digits(scene, S.source); S.logos = marks.length ? C.snap(C.union(scene, marks), S.source) : { data: new Float32Array(1), w: 1, h: 1 }; }
    if (signature) S.signs = C.signatures(scene, S.source);
  }
  progress('Finition…', 1);
  const kx = w / S.source.w, ky = h / S.source.h, frames = S.frames.map(k => ({ x0: k.x0 * kx, y0: k.y0 * ky, x1: (k.x1 + 1) * kx, y1: (k.y1 + 1) * ky }));
  const { rgba, ...made } = finish(S.cut, w, h, { contour, mm: f.mm, relief, line: f.line, signature, stripWhite: f.stripWhite, stripBlack: f.stripBlack, vivid: f.vivid, frames, objects: S.objects, logos: S.logos, signs: S.signs, digits: S.digits, cache: S.ink });
  S.out = rgba; S.made = made; S.dressed = !!(contour || relief || f.line || f.vivid);
}
/** Les retouches à la main l'emportent toujours sur la demande écrite. */
function mergeLocks() {
  if (!S.order) return S.locks;
  const { w, h } = S.an, out = new Uint8Array(w * h), o = S.order;
  for (let y = 0, i = 0; y < h; y++) { const q = (y * o.h / h | 0) * o.w; for (let x = 0; x < w; x++, i++) out[i] = (S.locks && S.locks[i]) || o.data[q + (x * o.w / w | 0)]; }
  return out;
}
/** Ajoute de nouvelles étapes ; la dernière demande sur une même chose remplace l'ancienne. */
function addSteps(steps) {
  const same = (a, b) => a.what === b.what && (!b.colour || a.colour === b.colour) && (!b.place || a.place === b.place);
  S.steps = [...S.steps.filter(a => !steps.some(b => same(a, b))), ...steps];
}

const decide = () => {
  if (S.given) S.seg = null;
  else if (S.keepBg) S.seg = { fixed: new Uint8Array(S.an.w * S.an.h).fill(1), zones: [], aiUsed: false };
  else S.seg = E.segment(S.an, S.bg, S.tolerance, { source: S.source, ai: S.ai, ground: S.ground, frames: S.frames || [], rgba: S.rgba });
};
const snapshot = () => {
  S.history.push({ locks: S.locks ? S.locks.slice() : null, removed: S.seg ? S.seg.zones.map(z => !!z.remove) : [], steps: S.steps, keepBg: S.keepBg });
  if (S.history.length > 8) S.history.shift();
};
/** Finition demandée en toutes lettres : appliquée même si le fond est gardé. */
const explicit = ({ finish: f }) => !!(f.relief || f.signature || f.stripWhite || f.stripBlack || f.vivid);
const lock = () => { if (!S.locks) S.locks = new Uint8Array(S.an.w * S.an.h); };

/** Un dessin coupé par le bord n'aurait pas de contour de ce côté : on ajoute une petite marge de la couleur du fond. */
async function widen(bitmap) {
  const w = bitmap.width, h = bitmap.height, c = new OffscreenCanvas(w, h), x = c.getContext('2d', { willReadFrequently: true });
  x.drawImage(bitmap, 0, 0);
  const d = x.getImageData(0, 0, w, h).data, bg = E.detectBackground(d, w, h);
  if (bg.type !== 'noir' && bg.type !== 'uni') return bitmap;
  let touch = 0;
  const look = (X, Y) => { const i = (Y * w + X) * 4; if (Math.max(...[0, 1, 2].map(k => Math.abs(d[i + k] - bg.a[k]))) > 40) touch++; };
  for (let i = 0; i < w; i++) { look(i, 1); look(i, h - 2); } for (let i = 0; i < h; i++) { look(1, i); look(w - 2, i); }
  if (touch < 4) return bitmap;
  const m = Math.ceil(Math.max(w, h) * 0.014), o = new OffscreenCanvas(w + 2 * m, h + 2 * m), y = o.getContext('2d');
  y.fillStyle = `rgb(${bg.a.map(Math.round).join()})`; y.fillRect(0, 0, o.width, o.height); y.drawImage(bitmap, m, m);
  return o.transferToImageBitmap();
}

const actions = {
  async load({ bitmap, side, ai, smart, blackCloth, finish: look3, text = '' }) {
    S = null;
    const wish = understand(text);
    if (look3?.contour && wish.background !== 'keep') bitmap = await widen(bitmap);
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
    const bg = given ? { type: 'transparent', a: [128, 128, 128], b: [128, 128, 128], tolerance: 12 } : E.detectBackground(small, w, h);
    const sam = smart === 'full' ? await look(source, wish.steps.flatMap(t => C.names(t.what))) : null;
    const front = !given && ((sam && bg.type === 'photo') || (!sam && smart)) ? await recognise(bitmap) : null;
    const image = await upscale(source, W, H, ai);
    progress('Analyse du fond…', 1);
    const k = Math.max(0.3, f / SCALE), an = E.analyse(image.data, W, H, bg);
    S = { rgba: image.data, an, bg, k, tolerance: bg.tolerance, smooth: 1, blackCloth, locks: null, history: [], given, ai: front, front, sam, ground: null, order: null, steps: wish.steps, report: [], finish: look3, insist: explicit(wish), frames: null, logos: null, signs: undefined, ink: {}, keepBg: !given && wish.background === 'keep', source: { data: small, w, h } };
    await obey(); decide();
    await send(true);
    post('reply', { wish, report: S.report, ai: sam ? 'full' : front ? 'light' : 'none', asked: smart, keepBg: S.keepBg, frames: S.frames.length, ...S.made, dressed: S.dressed });
    if (bg.type === 'photo' && !S.keepBg && !sam) post('notice', { text: front ? 'Cette image a un vrai décor : le sujet a été repéré par l’IA. Vérifiez bien les bords.' : 'Cette image a un vrai décor. Activez « Reconnaissance des objets », puis relancez.' });
  },
  async settings({ tolerance, smooth, blackCloth }) {
    if (tolerance !== S.tolerance && !S.given) { S.tolerance = tolerance; S.history = []; decide(); }
    S.smooth = smooth; S.blackCloth = blackCloth;
    await send();
  },
  /** Demande écrite sur une image déjà préparée. */
  async order({ text, finish: look3 }) {
    const wish = understand(text);
    if (look3) S.finish = look3;
    if (explicit(wish)) S.insist = true;
    if (wish.undo && !wish.steps.length) { await actions.undo(); return post('reply', { wish, report: [], undone: true }); }
    snapshot(); addSteps(wish.steps);
    if (wish.aboutBackground && !S.given) S.keepBg = wish.background === 'keep';
    await obey(); decide();
    await send();
    post('reply', { wish, report: S.report.filter(r => wish.steps.some(t => t.what === r.what && t.do === r.do)), ai: S.sam ? 'full' : S.front ? 'light' : 'none', keepBg: S.keepBg, ...S.made, followUp: true });
  },
  async finish({ finish: look3 }) { S.finish = look3; await dress(); await show(); },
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
    S.locks = last.locks;
    if (last.steps !== S.steps || last.keepBg !== S.keepBg) { S.steps = last.steps; S.keepBg = last.keepBg; await obey(); decide(); }
    S.seg?.zones.forEach((z, i) => { if (i in last.removed) z.remove = last.removed[i]; });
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
