// Hors ligne : modèle et moteur en cache, fichiers du logiciel toujours rafraîchis si le réseau répond.
const C = 'dtf-studio-v9', APP = ['./', './app.js', './style.css', './worker.js', './engine.js', './scene.js', './sam.js', './intent.js', './messages.js', './frames.js', './finish.js', './letters.js', './ink.js', './colour.js', './checker.js', './matte.js', './restore.js', './clean.js', './kind.js', './quality.js', './modes.js', './manifest.webmanifest', './icon.svg'];
self.addEventListener('install', e => { e.waitUntil(caches.open(C).then(c => c.addAll(APP))); self.skipWaiting(); });
self.addEventListener('activate', e => { e.waitUntil(caches.keys().then(k => Promise.all(k.filter(x => x.startsWith('dtf-studio-') && x !== C).map(x => caches.delete(x))))); self.clients.claim(); });
self.addEventListener('fetch', e => {
  const r = e.request, u = new URL(r.url);
  if (r.method !== 'GET' || u.origin !== location.origin) return;
  const save = res => { if (res.ok) { const copy = res.clone(); e.waitUntil(caches.open(C).then(c => c.put(r, copy))); } return res; };
  if (/\/(vendor|models)\//.test(u.pathname)) e.respondWith(caches.match(r).then(m => m || fetch(r).then(save)));
  else e.respondWith(fetch(r).then(save).catch(() => caches.match(r, { ignoreSearch: true })));
});
