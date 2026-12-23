/**
 * SAM 3 dans le navigateur : « regarde » l'image une fois, puis dessine le contour de chaque chose nommée.
 * Les poids (380 Mo) viennent de Hugging Face, version figée et vérifiée, et restent ensuite dans le navigateur.
 * models/sam3-vision-graph.onnx : même calcul que l'original, attention découpée pour tenir dans 2 Go de mémoire vidéo.
 */
const HUB = 'https://huggingface.co/ai-babai/sam3-text-onnx/resolve/ace12d73da1617d09bd694a69f8e1f3763c75afc/onnx/';
const FILES = {
  eyes: ['vision_encoder_q4.onnx', 351934362, '0a49a08c56a5fdecd6d3b78c9a0fad458e68fe94adf4c4aa29701e8174e2c276'],
  hand: ['prompt_decoder_q4.onnx', 27656616, 'c343ec7f1092cdbbd71264e8dae37e8d1a705b88ea049838c61f8b233c51db89'],
};
export const DOWNLOAD = FILES.eyes[1] + FILES.hand[1];
const STORE = 'dtf-ia-1', SIZE = 1008, GRID = 288, QUERIES = 200, TOKENS = 32, WIDTH = 256;
const here = path => new URL(path, import.meta.url).href;

export async function isReady() {
  try { const c = await caches.open(STORE); return (await Promise.all(Object.values(FILES).map(([f]) => c.match(HUB + f)))).every(Boolean); } catch { return false; }
}

/** Télécharge un fichier une seule fois, avec contrôle d'intégrité. */
async function weights(key, onProgress) {
  const [name, size, sha] = FILES[key], url = HUB + name;
  let store = null;
  try { store = await caches.open(STORE); const hit = await store.match(url); if (hit) return new Uint8Array(await hit.arrayBuffer()); } catch { /* navigation privée : pas de stockage */ }
  const res = await fetch(url);
  if (!res.ok) throw new Error(`Téléchargement de l’IA refusé (${res.status})`);
  const data = new Uint8Array(size), reader = res.body.getReader();
  for (let at = 0; ;) {
    const { done, value } = await reader.read();
    if (done) { if (at !== size) throw new Error('Téléchargement de l’IA interrompu'); break; }
    if (at + value.length > size) throw new Error('Fichier de l’IA inattendu');
    data.set(value, at); at += value.length; onProgress?.(value.length);
  }
  const hash = [...new Uint8Array(await crypto.subtle.digest('SHA-256', data))].map(b => b.toString(16).padStart(2, '0')).join('');
  if (hash !== sha) throw new Error('Fichier de l’IA abîmé pendant le téléchargement');
  try { await store?.put(url, new Response(data, { headers: { 'Content-Type': 'application/octet-stream' } })); } catch { /* disque plein : on continue sans garder */ }
  return data;
}

const half = u => { const s = u >> 15 ? -1 : 1, e = u >> 10 & 31, m = u & 1023; return e ? s * 2 ** (e - 15) * (1 + m / 1024) : s * 2 ** -24 * m; };
let vocabulary = null;
async function words() {
  if (!vocabulary) {
    const [index, raw] = await Promise.all([fetch(here('./models/sam3-words.json')).then(r => r.json()), fetch(here('./models/sam3-words.f16')).then(r => r.arrayBuffer())]);
    vocabulary = { index, data: Float32Array.from(new Uint16Array(raw), half) };
  }
  return vocabulary;
}

/** 'simple' : tampons réutilisés à taille égale, pour que la mémoire vidéo reste bornée même si la carte est lente. */
const provider = gpu => gpu ? { name: 'webgpu', storageBufferCacheMode: 'simple' } : 'wasm';

export class Sam {
  constructor(ort, gpu) { this.ort = ort; this.gpu = gpu; this.features = null; this.items = new Map(); }

  async download(onProgress) {
    const left = [];
    for (const key of Object.keys(FILES)) left.push(await weights(key, onProgress));
    [this.eyes, this.hand] = left;
  }

  /** Première lecture de l'image. La mémoire vidéo est rendue aussitôt après. */
  async look(bitmap) {
    const c = new OffscreenCanvas(SIZE, SIZE), x = c.getContext('2d', { willReadFrequently: true });
    x.imageSmoothingQuality = 'high'; x.drawImage(bitmap, 0, 0, SIZE, SIZE);
    const p = x.getImageData(0, 0, SIZE, SIZE).data, n = SIZE * SIZE, input = new Float32Array(3 * n);
    for (let i = 0; i < n; i++) for (let k = 0; k < 3; k++) input[k * n + i] = p[i * 4 + k] / 127.5 - 1;
    const net = await this.ort.InferenceSession.create(here('./models/sam3-vision-graph.onnx'), { executionProviders: [provider(this.gpu)], externalData: [{ path: FILES.eyes[0], data: this.eyes }], logSeverityLevel: 3 });
    this.eyes = null;
    try {
      const r = await net.run({ pixel_values: new this.ort.Tensor('float32', input, [1, 3, SIZE, SIZE]) });
      this.features = {};
      for (const k of [0, 1, 2]) { const t = r[`fpn_hidden_state_${k}`]; this.features[`fpn_hidden_state_${k}`] = [Float32Array.from(await t.getData()), t.dims]; }
    } finally { await net.release(); }
    const probe = this.features.fpn_hidden_state_2[0];
    for (let i = 0; i < probe.length; i += 997) if (!Number.isFinite(probe[i])) throw new Error('Calcul de la carte graphique incorrect');
  }

  /** Contours de chaque chose nommée. Les noms déjà cherchés ne sont pas recalculés. */
  async find(names, onProgress) {
    const { index, data } = await words(), todo = names.filter(w => index[w] && !this.items.has(w));
    if (todo.length) {
      const { Tensor, InferenceSession } = this.ort, net = await InferenceSession.create(this.hand, { executionProviders: [provider(this.gpu)], logSeverityLevel: 3 });
      try {
        const feeds = Object.fromEntries(Object.entries(this.features).map(([k, [d, dims]]) => [k, new Tensor('float32', d, dims)])), S = v => 1 / (1 + Math.exp(-v));
        for (const [step, word] of todo.entries()) {
          onProgress?.(step / todo.length, word);
          const [at, n] = index[word], text = new Float32Array(TOKENS * WIDTH), mask = new BigInt64Array(TOKENS);
          text.set(data.subarray(at * WIDTH, (at + n) * WIDTH)); mask.fill(1n, 0, n);
          const r = await net.run({ ...feeds, text_features: new Tensor('float32', text, [1, TOKENS, WIDTH]), attention_mask: new Tensor('int64', mask, [1, TOKENS]) });
          const logits = await r.pred_logits.getData(), presence = S((await r.presence_logits.getData())[0]), boxes = await r.pred_boxes.getData(), found = [];
          let masks = null;
          for (let q = 0; q < QUERIES; q++) {
            const score = S(logits[q]) * presence;
            if (score < 0.3) continue;
            masks = masks || await r.pred_masks.getData();
            const m = new Int8Array(GRID * GRID), o = q * m.length;
            for (let i = 0; i < m.length; i++) m[i] = Math.max(-127, Math.min(127, Math.round(masks[o + i] * 8)));
            found.push({ word, score, box: [...boxes.subarray(q * 4, q * 4 + 4)], mask: m });
          }
          for (const t of Object.values(r)) t.dispose?.();
          this.items.set(word, found);
        }
      } finally { await net.release(); }
    }
    return { size: GRID, items: names.flatMap(w => this.items.get(w) || []) };
  }

  static knows = async word => !!(await words()).index[word];
}
