import { understand, language } from './intent.js';
import { describe } from './messages.js';

const $ = id => document.getElementById(id);
const view = $('view'), ctx = view.getContext('2d'), stage = $('stage');
const worker = new Worker('./worker.js', { type: 'module' });
const HINTS = {
  pan: 'Glissez pour déplacer, molette ou deux doigts pour zoomer.',
  wand: 'Cliquez sur un reste de fond pour le retirer, ou sur un trou pour le reboucher.',
  erase: 'Peignez ce qui doit devenir transparent.',
  restore: 'Peignez ce qui a été retiré par erreur.',
};
let ready = false, demands = [], lang = 'fr'; // ready : un résultat est affiché
let file = null, img = null, original = null, showOriginal = false, busy = false;
let doubts = [], doubtMap = null, current = -1, layer = null;
let zoom = 1, ox = 0, oy = 0, stroke = null, toastTimer = 0;
const pointers = new Map();
const tool = () => document.querySelector('input[name=tool]:checked').value;
const textile = () => document.querySelector('input[name=bg]:checked').value;

const pattern = (() => { const c = document.createElement('canvas'); c.width = c.height = 20; const x = c.getContext('2d'); x.fillStyle = '#8b8f98'; x.fillRect(0, 0, 20, 20); x.fillStyle = '#7b7f88'; x.fillRect(0, 0, 10, 10); x.fillRect(10, 10, 10, 10); return ctx.createPattern(c, 'repeat'); })();

function draw() {
  const r = devicePixelRatio || 1, W = Math.round(stage.clientWidth * r), H = Math.round(stage.clientHeight * r);
  if (view.width !== W || view.height !== H) { view.width = W; view.height = H; }
  ctx.setTransform(r, 0, 0, r, 0, 0);
  ctx.clearRect(0, 0, W, H);
  if (!img) return;
  const w = img.width * zoom, h = img.height * zoom;
  ctx.fillStyle = textile() === 'grid' ? pattern : textile();
  ctx.fillRect(ox, oy, w, h);
  ctx.imageSmoothingEnabled = zoom < 2; ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(showOriginal ? original : img, ox, oy, w, h);
  if (layer && current >= 0 && !showOriginal) {
    ctx.imageSmoothingEnabled = true; ctx.globalAlpha = 0.75; ctx.drawImage(layer, ox, oy, w, h); ctx.globalAlpha = 1;
  }
  if (stroke) {
    ctx.strokeStyle = ctx.fillStyle = tool() === 'erase' ? 'rgba(255,70,70,.55)' : 'rgba(70,220,120,.55)';
    ctx.lineWidth = +$('size').value; ctx.lineCap = ctx.lineJoin = 'round';
    ctx.beginPath();
    stroke.forEach(([x, y], i) => ctx[i ? 'lineTo' : 'moveTo'](ox + x * zoom, oy + y * zoom));
    if (stroke.length === 1) ctx.lineTo(ox + stroke[0][0] * zoom + .01, oy + stroke[0][1] * zoom);
    ctx.stroke();
  }
}
function fit() {
  zoom = Math.min((stage.clientWidth - 32) / img.width, (stage.clientHeight - 32) / img.height);
  ox = (stage.clientWidth - img.width * zoom) / 2; oy = (stage.clientHeight - img.height * zoom) / 2;
}
/** Colore les zones à vérifier : la zone en cours en vif, les autres en léger. */
function paintDoubts() {
  $('review').hidden = !doubts.length;
  if (!doubts.length) { layer = null; current = -1; return; }
  const { w, h, data } = doubtMap, px = new ImageData(w, h), z = current >= 0 ? doubts[current] : null;
  for (let i = 0; i < data.length; i++) {
    const k = data[i] - 1;
    if (k < 0) continue;
    px.data.set(k === current ? [255, 40, 200, 255] : [255, 40, 200, 90], i * 4);
  }
  layer = document.createElement('canvas'); layer.width = w; layer.height = h; layer.getContext('2d').putImageData(px, 0, 0);
  $('reviewCount').textContent = z ? `${current + 1} sur ${doubts.length}` : `${doubts.length} zone${doubts.length > 1 ? 's' : ''}`;
  $('nextZone').textContent = z ? 'Suivante' : 'Commencer';
  $('asArt').disabled = $('asBg').disabled = $('prevZone').disabled = !z;
  $('asArt').setAttribute('aria-pressed', !!z && !z.remove); $('asBg').setAttribute('aria-pressed', !!z && z.remove);
}
function goTo(i) {
  if (i >= doubts.length) { current = -1; fit(); }
  else {
    current = Math.max(0, i);
    const z = doubts[current], bw = z.x1 - z.x0, bh = z.y1 - z.y0, W = stage.clientWidth, H = stage.clientHeight;
    zoom = Math.min(1.5, W / Math.max(bw * 2.2, img.width / 5), H / Math.max(bh * 2.2, img.height / 5));
    ox = W / 2 - (z.x0 + bw / 2) * zoom; oy = H / 2 - (z.y0 + bh / 2) * zoom;
  }
  paintDoubts(); draw();
}
function answer(remove) {
  const z = doubts[current], next = current + 1;
  if (z.remove === remove) return goTo(next);
  afterResult = () => goTo(next); ask('zone', { id: z.id, remove });
}
let afterResult = null;
function zoomAt(x, y, f) {
  const z = Math.min(8, Math.max(0.03, zoom * f));
  ox = x - (x - ox) * z / zoom; oy = y - (y - oy) * z / zoom; zoom = z; draw();
}
function setBusy(on, label = '', value = 0) {
  busy = on; $('busy').hidden = !on; $('busyText').textContent = label;
  if (value > 0 && value < 1) $('bar').value = value; else $('bar').removeAttribute('value');
  view.classList.toggle('busy', on);
  $('tools').disabled = on || !ready; $('redo').disabled = on || !ready; $('go').disabled = on || !file;
  for (const id of ['tol', 'smooth']) $(id).disabled = on || !ready || (id === 'tol' && fixedBg);
}
function toast(text) { $('toast').textContent = text; $('toast').hidden = false; clearTimeout(toastTimer); toastTimer = setTimeout(() => $('toast').hidden = true, 7000); }
function ask(type, data = {}, transfer = []) { setBusy(true, 'Un instant…'); worker.postMessage({ type, ...data }, transfer); }

let fixedBg = false;
/** Affiche l'image tout de suite ; le travail commence quand la demande est envoyée. */
async function open(f) {
  if (busy || !f) return;
  let bitmap;
  try { bitmap = await createImageBitmap(f); } catch { return toast('Ce fichier ne peut pas être lu. Choisissez une image PNG, JPG ou WebP.'); }
  file = f; ready = false; demands = []; img = original = bitmap; doubts = []; current = -1; layer = null; $('review').hidden = true; $('answer').hidden = true; $('drop').hidden = true;
  signAll = false; showLook(PRO); setBusy(false); fit(); draw(); say(false);
  if ($('ask').value.trim()) send(); else if (!matchMedia('(pointer: coarse)').matches) $('ask').focus();
}
const say = on => { $('ask').placeholder = on ? 'Une correction ? Ex. : enlève aussi le logo, remets le chapeau' : 'Ex. : enlève le fond, touche pas aux lunettes noires, 4K'; $('go').textContent = on ? 'Envoyer' : 'Lancer'; };

/** Finition pro appliquée d'office à chaque nouvelle image ; seule l'épaisseur choisie est mémorisée. */
const PRO = { contour: 'black', line: true, relief: true, signature: true, stripWhite: false, stripBlack: false, vivid: true };
const FINISH = ['contour', 'mm', 'line', 'relief', 'signature', 'stripWhite', 'stripBlack', 'vivid'], TICK = FINISH.slice(2);
let signAll = false; // une signature d'une seule couleur n'est blanchie que sur demande
const look = () => ({ contour: $('contour').value, mm: +$('mm').value, ...Object.fromEntries(TICK.map(id => [id, $(id).checked])), signature: $('signature').checked ? signAll ? 'all' : 'auto' : '' });
function showLook(l) {
  for (const id of FINISH) if (l[id] !== undefined) $(id)[TICK.includes(id) ? 'checked' : 'value'] = l[id];
  $('mmRow').hidden = !$('contour').value; $('mmOut').textContent = `${(+$('mm').value).toLocaleString('fr')} mm`;
  try { localStorage.setItem('contour-mm', $('mm').value); } catch { /* navigation privée */ }
}
try { showLook({ ...PRO, mm: localStorage.getItem('contour-mm') || 1.25 }); } catch { showLook(PRO); }
for (const id of FINISH) $(id).onchange = () => { if (id === 'signature') signAll = $(id).checked; showLook({}); if (ready) ask('finish', { finish: look() }); };
$('mm').oninput = () => { $('mmOut').textContent = `${(+$('mm').value).toLocaleString('fr')} mm`; };

/** Ce que la phrase dit des réglages est appliqué aux réglages : l'écran montre toujours l'état réel. */
function applyWish(wish) {
  if (wish.enlarge === 'max') $('side').value = '6144'; else if (wish.enlarge === '4k' && $('side').value === '3000') $('side').value = '4320';
  const f = { ...wish.finish }, had = $('contour').value;
  // « Enlève le contour noir » vise aussi celui que le logiciel a ajouté.
  if (f.contour === undefined && f.stripBlack && (had === 'black' || had === 'both')) f.contour = had === 'both' ? 'white' : '';
  if (f.contour === undefined && f.stripWhite && (had === 'white' || had === 'both')) f.contour = had === 'both' ? 'black' : '';
  if (f.signature) signAll = true;
  showLook(f);
  if (wish.fabric) { $('cloth').value = wish.fabric === 'black' ? '1' : '0'; clothView(); }
}
function send() {
  const text = $('ask').value.trim();
  if (busy || !file) return;
  lang = text ? language(text) : lang; $('answer').hidden = true;
  const wish = understand(text), side = $('side').value, cloth = $('cloth').value;
  applyWish(wish); $('ask').value = '';
  if (wish.width_cm) wantedCm = wish.width_cm;
  if (!ready || $('side').value !== side) { if (text) demands.push(text); return process(); }
  if (!text) return;
  if (!wish.undo) demands.push(text); else demands.pop();
  if ($('cloth').value !== cloth) applySettings();
  ask('order', { text, finish: look() });
}
let wantedCm = 0, sourceWidth = 0;
async function process() {
  let bitmap;
  try { bitmap = await createImageBitmap(file); } catch { return toast('L’image n’est plus lisible. Ouvrez-la à nouveau.'); }
  const side = +$('side').value, big = Math.max(bitmap.width, bitmap.height);
  if (big * 4 < side) toast(`Petite image (${bitmap.width} × ${bitmap.height} px) : elle sera agrandie quatre fois au maximum.`);
  ready = false; sourceWidth = bitmap.width;
  if ($('smart').value === 'full') navigator.storage?.persist?.().catch(() => {}); // évite que le navigateur n'efface l'IA téléchargée
  ask('load', { bitmap, side, ai: $('ai').value === '1', smart: $('smart').value, blackCloth: $('cloth').value === '1', finish: look(), text: demands.join('. ') }, [bitmap]);
}

function printSize() {
  const cm = +$('cm').value;
  if (!img || !(cm > 0)) { $('dims').textContent = 'Indiquez une largeur en centimètres.'; $('save').disabled = true; return 0; }
  let px = Math.round(cm / 2.54 * 300);
  if (Math.abs(px - img.width) <= 6) px = img.width; // arrondi au millimètre
  const h = Math.round(px * img.height / img.width), ok = px * h <= 6e7;
  $('save').disabled = !ok;
  $('dims').textContent = !ok ? 'Trop grand pour être créé ici. Réduisez la largeur.'
    : `${cm.toLocaleString('fr')} × ${(h / 300 * 2.54).toFixed(1).replace('.', ',')} cm, soit ${px} × ${h} px.` + (px > img.width * 1.05 ? ' Plus grand que l’image préparée : le rendu sera moins net.' : '');
  return px;
}

worker.onmessage = ({ data: d }) => {
  if (d.type === 'progress') return setBusy(true, d.label, d.value);
  if (d.type === 'result') {
    const first = !!d.original;
    if (img !== original) img?.close(); img = d.result;
    if (first) { original = d.original; showOriginal = false; $('compare').textContent = 'Voir l’original'; fit(); $('cm').value = (img.width / 300 * 2.54).toFixed(1); }
    if (wantedCm) { $('cm').value = wantedCm; wantedCm = 0; }
    ready = true; say(true);
    $('tol').value = d.tolerance; $('tolOut').textContent = d.tolerance;
    fixedBg = d.bg === 'transparent' || d.bg === 'photo';
    $('bgType').textContent = 'Fond d’origine : ' + { damier: 'damier détecté', noir: 'noir détecté', uni: 'uni détecté', couleur: 'couleur unie détectée', photo: 'décor réel détecté', transparent: 'déjà transparent' }[d.bg] + `. Analyse : ${d.engine}.`;
    doubts = d.doubts.zones; doubtMap = d.doubts.map;
    if (first || current >= doubts.length) current = -1;
    setBusy(false); $('undo').disabled = !d.canUndo; printSize(); paintDoubts(); draw();
    const then = afterResult; afterResult = null; then?.();
  }
  if (d.type === 'reply') {
    const r = describe(lang, { ...d, enlarged: ready && original.width > sourceWidth });
    $('answer').textContent = r.text; $('answer').classList.toggle('warning', r.warning); $('answer').hidden = false;
    return;
  }
  if (d.type === 'notice') { setBusy(false); toast(d.text); }
  if (d.type === 'error') {
    setBusy(false);
    toast('Le traitement a échoué. Essayez une taille plus légère ou la méthode Rapide. (' + d.text + ')');
  }
  if (d.type === 'file') {
    setBusy(false);
    const a = document.createElement('a'); a.href = URL.createObjectURL(d.blob);
    a.download = file.name.replace(/\.[^.]+$/, '') + `_DTF_${d.w}x${d.h}_300dpi.png`; a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 60000);
  }
};
worker.onerror = e => { setBusy(false); toast('Le moteur n’a pas pu démarrer. Ouvrez le logiciel par son adresse web, pas en double-cliquant sur le fichier.'); console.error(e.message); };

$('file').onchange = e => { open(e.target.files[0]); e.target.value = ''; };
$('redo').onclick = () => process();
$('chat').onsubmit = e => { e.preventDefault(); send(); };
$('ask').onkeydown = e => { if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) { e.preventDefault(); send(); } };
document.querySelectorAll('[data-say]').forEach(b => b.onclick = () => { $('ask').value = b.dataset.say; if (file) send(); else $('file').click(); });
$('undo').onclick = () => ask('undo');
$('save').onclick = () => { const width = printSize(); if (width) ask('export', { width }); };
$('cm').oninput = printSize;
const applySettings = () => ask('settings', { tolerance: +$('tol').value, smooth: +$('smooth').value, blackCloth: $('cloth').value === '1' });
for (const id of ['tol', 'smooth']) {
  $(id).oninput = () => $(id + 'Out').textContent = $(id).value;
  $(id).onchange = applySettings;
}
function clothView() {
  const black = $('cloth').value === '1';
  $('clothHint').hidden = !black;
  document.querySelector(`input[name=bg][value="${black ? '#0b0b0c' : 'grid'}"]`).checked = true;
}
$('cloth').onchange = () => { clothView(); applySettings(); };
$('asArt').onclick = () => answer(false);
$('asBg').onclick = () => answer(true);
$('prevZone').onclick = () => goTo(current - 1);
$('nextZone').onclick = () => goTo(current + 1);
$('compare').onclick = () => { showOriginal = !showOriginal; $('compare').textContent = showOriginal ? 'Voir le résultat' : 'Voir l’original'; draw(); };
document.querySelectorAll('input[name=bg]').forEach(i => i.onchange = draw);
function toolChanged() { const t = tool(); $('hint').textContent = HINTS[t]; $('sizeRow').hidden = t !== 'erase' && t !== 'restore'; view.style.cursor = t === 'pan' ? 'grab' : 'crosshair'; }
document.querySelectorAll('input[name=tool]').forEach(i => i.onchange = toolChanged); toolChanged();

stage.ondragover = e => { e.preventDefault(); stage.classList.add('over'); };
stage.ondragleave = () => stage.classList.remove('over');
stage.ondrop = e => { e.preventDefault(); stage.classList.remove('over'); open(e.dataTransfer.files[0]); };
addEventListener('paste', e => { const f = [...e.clipboardData.files][0]; if (f) open(f); });

const at = e => { const b = view.getBoundingClientRect(); return [e.clientX - b.left, e.clientY - b.top]; };
const toImage = ([x, y]) => [(x - ox) / zoom, (y - oy) / zoom];
view.onpointerdown = e => {
  if (!img) return;
  view.setPointerCapture(e.pointerId); pointers.set(e.pointerId, at(e));
  if (pointers.size > 1) { stroke = null; draw(); return; }
  const t = tool(), p = toImage(at(e));
  if (e.button === 1) return;
  if (t === 'erase' || t === 'restore') { stroke = [p]; draw(); }
};
view.onpointermove = e => {
  if (!pointers.has(e.pointerId)) return;
  const prev = pointers.get(e.pointerId), now = at(e);
  if (pointers.size === 2) {
    const other = [...pointers].find(([id]) => id !== e.pointerId)[1];
    const a = Math.hypot(prev[0] - other[0], prev[1] - other[1]), b = Math.hypot(now[0] - other[0], now[1] - other[1]);
    ox += (now[0] - prev[0]) / 2; oy += (now[1] - prev[1]) / 2;
    zoomAt((now[0] + other[0]) / 2, (now[1] + other[1]) / 2, b / Math.max(1, a));
  } else if (stroke) { stroke.push(toImage(now)); draw(); }
  else if (tool() === 'pan' || e.buttons === 4) { ox += now[0] - prev[0]; oy += now[1] - prev[1]; draw(); }
  pointers.set(e.pointerId, now);
};
view.onpointerup = view.onpointercancel = e => {
  if (!pointers.delete(e.pointerId) || pointers.size) return;
  if (e.type === 'pointercancel') { stroke = null; return draw(); }
  if (stroke) {
    ask('brush', { points: stroke, radius: +$('size').value / 2 / zoom, restore: tool() === 'restore' });
    stroke = null;
  } else if (tool() === 'wand' && e.button === 0) {
    const [x, y] = toImage(at(e)).map(Math.floor);
    if (x >= 0 && y >= 0 && x < img.width && y < img.height) ask('wand', { x, y });
  }
};
view.addEventListener('wheel', e => { e.preventDefault(); if (img) zoomAt(...at(e), Math.exp(-e.deltaY * 0.0015)); }, { passive: false });
addEventListener('keydown', e => {
  if ((e.ctrlKey || e.metaKey) && e.key === 'z' && !busy && !$('undo').disabled && img) { e.preventDefault(); ask('undo'); }
  if (img && e.target === view) { if (e.key === '+') zoomAt(stage.clientWidth / 2, stage.clientHeight / 2, 1.25); if (e.key === '-') zoomAt(stage.clientWidth / 2, stage.clientHeight / 2, 0.8); if (e.key === '0') { fit(); draw(); } }
});
new ResizeObserver(draw).observe(stage);

// L'IA complète demande un ordinateur (2 Go de mémoire vidéo) : version légère sinon, rien sur téléphone.
if (matchMedia('(pointer: coarse)').matches || (navigator.deviceMemory || 8) < 4) $('smart').value = '';
else Promise.resolve(navigator.gpu?.requestAdapter()).catch(() => null).then(card => { if (!card && !ready && !busy) $('smart').value = 'light'; });

// Nouvelle version en ligne : appliquée d'office tant qu'aucune image n'est ouverte, proposée sinon.
if ('serviceWorker' in navigator) {
  let known = !!navigator.serviceWorker.controller;
  navigator.serviceWorker.addEventListener('controllerchange', () => {
    if (known) { if (file || busy) $('fresh').hidden = false; else location.reload(); }
    known = true;
  });
  navigator.serviceWorker.register('./sw.js').then(reg => {
    const check = () => document.visibilityState === 'visible' && reg.update().catch(() => {});
    document.addEventListener('visibilitychange', check); setInterval(check, 30 * 60 * 1000);
  }).catch(() => {});
  $('reload').onclick = () => location.reload();
}
