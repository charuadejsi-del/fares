// My DTF — programme Windows de la ورشة : une seule application pour toute l'équipe
// (administrateur, gérant, designers, imprimeurs). Elle charge le site de l'équipe : toujours identique
// au site et à jour sans réinstallation. En plus : téléchargements directs, PDF imprimables,
// notifications Windows, icône près de l'horloge, démarrage avec Windows, mise à jour automatique.
const { app, BrowserWindow, Menu, Tray, shell, nativeImage, session, Notification, dialog, globalShortcut, screen, ipcMain, protocol } = require('electron');
const { Collector } = require('./collector');
const { execFile } = require('child_process');
const path = require('path');
const fs = require('fs');
const { openLabel: openCarrierLabel } = require('./carrier-label');

const PKG = require('./package.json');
// Adresse du site de l'installation : package.json → "mydtf"."appUrl".
const REMOTE = 'https://mydtf-admin-ancien.pages.dev/';
const ORIGIN = new globalThis.URL(REMOTE).origin;
const SITE = path.join(__dirname,'site');
const LOCAL = fs.existsSync(path.join(SITE,'index.html'));
const URL = LOCAL ? 'app://mydtf-independent/' : REMOTE;
const MIME = {'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.mjs':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.json':'application/json','.webmanifest':'application/manifest+json','.svg':'image/svg+xml','.png':'image/png','.jpg':'image/jpeg','.jpeg':'image/jpeg','.webp':'image/webp','.ico':'image/x-icon','.woff':'font/woff','.woff2':'font/woff2','.ttf':'font/ttf','.wasm':'application/wasm','.mp3':'audio/mpeg','.wav':'audio/wav'};
if(LOCAL)protocol.registerSchemesAsPrivileged([{scheme:'app',privileges:{standard:true,secure:true,supportFetchAPI:true,corsEnabled:true,stream:true}}]);
function serveSite(){
 protocol.handle('app',async req=>{
  try{
   const u=new globalThis.URL(req.url);
   if(u.hostname!=='mydtf-independent'||u.username||u.password||u.port)return new Response('',{status:403});
   const part=decodeURIComponent(u.pathname);
   if(part==='/__time')return new Response(JSON.stringify({t:Date.now()}),{headers:{'content-type':'application/json','cache-control':'no-store'}});
   let f=path.resolve(SITE,'.'+(part==='/'?'/index.html':part));
   if(!f.startsWith(SITE+path.sep))return new Response('',{status:403});
   const st=await fs.promises.stat(f);
   if(!st.isFile())return new Response('',{status:404});
   return new Response(await fs.promises.readFile(f),{headers:{'content-type':MIME[path.extname(f).toLowerCase()]||'application/octet-stream','cache-control':'no-cache'}});
  }catch(_){return new Response('',{status:404});}
 });
}
const NAME = PKG.productName || 'My DTF';
const ICON = path.join(__dirname, 'build', 'icon.png');
const STATE = () => path.join(app.getPath('userData'), 'window.json');
const DL_DIR = () => path.join(app.getPath('downloads'), 'MyDTF');
let win, tray, quitting = false, updateReady = false, collector = null;

if (!app.requestSingleInstanceLock()) app.quit();
app.on('second-instance', () => { if (win) { if (win.isMinimized()) win.restore(); win.show(); win.focus(); } });
app.setAppUserModelId('com.mydtf.desktop');

function loadState() { try { return JSON.parse(fs.readFileSync(STATE(), 'utf8')); } catch (_) { return { width: 1360, height: 860 }; } }
function saveState() { try { if (win && !win.isMinimized()) fs.writeFileSync(STATE(), JSON.stringify({ ...win.getBounds(), max: win.isMaximized(), zoom: win.webContents.getZoomFactor() })); } catch (_) {} }
const inApp = url => { try { const u=new globalThis.URL(url); return (LOCAL&&u.protocol==='app:'&&u.hostname==='mydtf-independent'&&!u.username&&!u.password&&!u.port)||u.origin===ORIGIN; } catch (_) { return false; } };
function notify(title, body, onClick) {
  if (!Notification.isSupported()) return;
  const n = new Notification({ title, body, icon: ICON, silent: false });
  if (onClick) n.on('click', onClick);
  n.show();
}

// Fenêtre d'aperçu pour les PDF (étiquettes de livraison, factures) : impression directe avec Ctrl+P.
function openPreview(url) {
  const w = new BrowserWindow({ width: 900, height: 1000, title: NAME, icon: ICON, autoHideMenuBar: true, backgroundColor: '#090B11',
    webPreferences: { contextIsolation: true, sandbox: true, plugins: true } });
  w.loadURL(url);
  w.webContents.on('before-input-event', (_e, i) => { if (i.type === 'keyDown' && i.control && i.key.toLowerCase() === 'p') w.webContents.print(); });
}

function create() {
  const st = loadState();
  // Première ouverture : fenêtre adaptée à l'écran (portables 1366×768 inclus) et position valide même si un écran a été débranché.
  const wa = screen.getPrimaryDisplay().workAreaSize;
  const onScreen = st.x != null && screen.getAllDisplays().some(d => { const b = d.workArea; return st.x >= b.x - 50 && st.y >= b.y - 50 && st.x < b.x + b.width - 100 && st.y < b.y + b.height - 100; });
  if (!onScreen) { delete st.x; delete st.y; }
  win = new BrowserWindow({
    x: st.x, y: st.y, width: Math.min(st.width || 1360, wa.width), height: Math.min(st.height || 860, wa.height),
    minWidth: Math.min(900, wa.width), minHeight: Math.min(600, wa.height), show: false,
    backgroundColor: '#090B11', title: NAME, icon: ICON, autoHideMenuBar: true,
    webPreferences: { contextIsolation: true, sandbox: true, spellcheck: false, plugins: true, preload: path.join(__dirname, 'preload.js') },
  });
  if (st.max) win.maximize();
  Menu.setApplicationMenu(null);
  win.loadURL(URL);
  // Zoom : celui choisi par l'utilisateur, sinon 90 % sur les petits écrans pour voir tout le tableau de bord.
  win.once('ready-to-show', () => { win.show(); win.webContents.setZoomFactor(st.zoom || (wa.width < 1440 ? 0.9 : 1)); });
  // Ctrl + molette : zoom (comme dans un navigateur)
  win.webContents.on('zoom-changed', (_e, dir) => { const z = win.webContents.getZoomFactor(); win.webContents.setZoomFactor(dir === 'in' ? Math.min(2, z + 0.1) : Math.max(0.6, z - 0.1)); });
  win.on('page-title-updated', e => { e.preventDefault(); win.setTitle(NAME); });

  // Pas d'internet : page d'attente qui réessaie toute seule.
  win.webContents.on('did-fail-load', (_e, code, _d, _url, isMain) => {
    if (isMain && code !== -3) win.loadFile(path.join(__dirname, 'offline.html'), { query: { u: URL } });
  });
  // Fenêtres ouvertes par le site : PDF / fichiers générés (blob:) → aperçu imprimable ; liens externes → navigateur.
  win.webContents.setWindowOpenHandler(({ url }) => {
    if (url.startsWith('blob:') || url.startsWith('data:')) { openPreview(url); return { action: 'deny' }; }
    if (!inApp(url)) shell.openExternal(url);
    else win.loadURL(url);
    return { action: 'deny' };
  });
  win.webContents.on('will-navigate', (e, url) => { if (!inApp(url) && !url.startsWith('file:')) { e.preventDefault(); shell.openExternal(url); } });

  // Raccourcis : F5 actualiser, F11 plein écran (mode écran de l'atelier), Ctrl +/−/0 zoom, Ctrl+P imprimer.
  win.webContents.on('before-input-event', (e, i) => {
    if (i.type !== 'keyDown') return;
    const k = i.key.toLowerCase();
    if (k === 'f5') { win.webContents.reload(); e.preventDefault(); }
    else if (k === 'f11') { win.setFullScreen(!win.isFullScreen()); e.preventDefault(); }
    else if (i.control && (k === '=' || k === '+')) { win.webContents.setZoomFactor(Math.min(2, win.webContents.getZoomFactor() + 0.1)); e.preventDefault(); }
    else if (i.control && k === '-') { win.webContents.setZoomFactor(Math.max(0.6, win.webContents.getZoomFactor() - 0.1)); e.preventDefault(); }
    else if (i.control && k === '0') { win.webContents.setZoomFactor(1); e.preventDefault(); }
    else if (i.control && k === 'p') { win.webContents.print(); e.preventDefault(); }
  });
  win.on('close', e => { saveState(); if (!quitting) { e.preventDefault(); win.hide(); } });
}

// Téléchargements (fichiers des designers, exports CSV, étiquettes) : directement dans Téléchargements\MyDTF.
function setupDownloads() {
  session.defaultSession.on('will-download', (_e, item) => {
    try { fs.mkdirSync(DL_DIR(), { recursive: true }); } catch (_) {}
    const base = item.getFilename() || 'fichier';
    let target = path.join(DL_DIR(), base), n = 1;
    while (fs.existsSync(target)) { const p = path.parse(base); target = path.join(DL_DIR(), `${p.name} (${n++})${p.ext}`); }
    item.setSavePath(target);
    item.once('done', (_ev, state) => {
      if (state === 'completed') notify('تمّ التنزيل', path.basename(target), () => shell.showItemInFolder(target));
      else if (state !== 'cancelled') notify('فشل التنزيل', base);
    });
  });
}

// ---------- PrintExp : collecteur en lecture seule (voir collector/) ----------
// Seule la page de l'équipe (même origine) reçoit les relevés ; elle les enregistre avec la session connectée.
function setupCollector() {
  collector = new Collector(app, data => { if (win && !win.isDestroyed() && inApp(win.webContents.getURL())) win.webContents.send('collector:report', data); });
  const fromApp = e => e.senderFrame && e.sender === win?.webContents && e.senderFrame === e.sender.mainFrame && inApp(e.senderFrame.url);
  ipcMain.on('collector:ready', e => { if (fromApp(e)) collector.push(); });
  ipcMain.on('collector:ack', (e, keys) => { if (fromApp(e)) collector.ack(keys); });
  ipcMain.handle('collector:status', e => (fromApp(e) ? collector.status() : null));
  ipcMain.handle('collector:probe', e => (fromApp(e) ? runProbe() : null));
  ipcMain.handle('collector:config', e => (fromApp(e) ? shell.openPath(collector.cfgFile) : null));
  ipcMain.handle('collector:reload', e => { if (fromApp(e)) collector.restart(); return fromApp(e) ? collector.status() : null; });
  ipcMain.handle('collector:version', e => (fromApp(e) ? app.getVersion() : null));
  ipcMain.handle('carrier-label:open', (e, payload) => { if (!fromApp(e)) throw new Error('غير مسموح'); return openCarrierLabel(payload, app.getPath('userData')); });
  collector.start();
}
function printexpLabel() {
  const s = collector?.status(); if (!s) return '—';
  if (!s.configured) return s.cfgErr || 'غير مُعدّ بعد (source = off)';
  return `${s.source} · ${s.stale ? 'لا توجد قراءة حديثة' : 'يقرأ'}${s.pending ? ` · ${s.pending} بانتظار الإرسال` : ''}`;
}
// Rapport de diagnostic (version de PrintExp, journaux, arbre de la fenêtre) dans Téléchargements\MyDTF.
function runProbe() {
  return new Promise(resolve => {
  const out = path.join(DL_DIR(), 'PrintExp-diagnostic-' + new Date().toISOString().slice(0, 16).replace(/[:T]/g, '-'));
  fs.mkdirSync(out, { recursive: true });
  notify('أداة الفحص', 'جارٍ إنشاء التقرير… اترك PrintExp مفتوحاً');
  execFile('powershell.exe', ['-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', collector.script, '-Report', out],
    { windowsHide: true, timeout: 180000, maxBuffer: 4 << 20 }, err => {
      if (err) notify('تعذّر إنشاء التقرير', String(err.message || err).slice(0, 200));
      else notify('التقرير جاهز', 'أرسل محتوى هذا المجلد', () => shell.openPath(out));
      shell.openPath(out);
      resolve({ ok: !err, folder: out, error: err ? String(err.message || err).slice(0, 300) : null });
    });
  });
}

function buildTray() {
  tray = new Tray(nativeImage.createFromPath(ICON).resize({ width: 16, height: 16 }));
  const auto = () => app.getLoginItemSettings().openAtLogin;
  const menu = () => Menu.buildFromTemplate([
    { label: `فتح ${NAME}`, click: () => { win.show(); win.focus(); } },
    { label: 'تحديث الصفحة', click: () => win.loadURL(URL) },
    { label: 'مجلد التنزيلات', click: () => { fs.mkdirSync(DL_DIR(), { recursive: true }); shell.openPath(DL_DIR()); } },
    { label: 'PrintExp (قراءة فقط)', submenu: [
      { label: printexpLabel(), enabled: false },
      { label: 'PC: '+require('os').hostname(), enabled: false },
      { label: 'أداة الفحص — إنشاء تقرير لإرساله', click: runProbe },
      { label: 'فتح ملف الإعداد printexp.json', click: () => shell.openPath(collector.cfgFile) },
      { label: 'إعادة تحميل الإعداد', click: () => { collector.restart(); tray.setContextMenu(menu()); } },
    ] },
    { type: 'separator' },
    { label: 'التشغيل مع ويندوز', type: 'checkbox', checked: auto(), click: i => { app.setLoginItemSettings({ openAtLogin: i.checked }); tray.setContextMenu(menu()); } },
    { label: updateReady ? 'تثبيت التحديث الآن' : 'البحث عن تحديث', click: () => (updateReady ? installUpdate() : checkUpdates(true)) },
    { type: 'separator' },
    { label: `الإصدار ${app.getVersion()}`, enabled: false },
    { label: 'إغلاق نهائي', click: () => { quitting = true; app.quit(); } },
  ]);
  tray.setToolTip(NAME);
  tray.setContextMenu(menu());
  tray.on('click', () => { win.isVisible() ? win.focus() : win.show(); });
  return menu;
}

// ---------- Mise à jour automatique du programme (publication GitHub « my-dtf-desktop-latest ») ----------
let updater = null, refreshTray = () => {};
function installUpdate() { quitting = true; updater?.quitAndInstall(false, true); }
function checkUpdates(manual = false) {
  if (!updater) { if (manual) dialog.showMessageBox(win, { message: 'التحديث التلقائي غير متاح في هذه النسخة.' }); return; }
  updater.checkForUpdates().then(r => {
    if (manual && (!r || !r.updateInfo || r.updateInfo.version === app.getVersion())) dialog.showMessageBox(win, { message: `لديك آخر إصدار (${app.getVersion()}).` });
  }).catch(e => { if (manual) dialog.showMessageBox(win, { type: 'warning', message: 'تعذّر البحث عن تحديث', detail: String(e?.message || e) }); });
}
function setupUpdates() {
  if (!app.isPackaged) return;
  try { updater = require('electron-updater').autoUpdater; } catch (_) { return; }
  updater.autoDownload = true;
  updater.autoInstallOnAppQuit = true;
  updater.on('update-downloaded', info => {
    updateReady = true; refreshTray();
    notify('تحديث جديد جاهز', `الإصدار ${info.version} — يُثبَّت عند إغلاق البرنامج، أو اضغط للتثبيت الآن`, () => installUpdate());
  });
  updater.on('error', () => {});
  checkUpdates();
  setInterval(() => checkUpdates(), 6 * 3600 * 1000);
}

app.whenReady().then(() => {
  if(LOCAL)serveSite();
  // Notifications et téléchargements autorisés pour le site de l'équipe uniquement.
  session.defaultSession.setPermissionRequestHandler((wc, perm, cb) => cb(['notifications', 'clipboard-sanitized-write', 'fullscreen'].includes(perm) && inApp(wc.getURL())));
  // Premier lancement : démarrage avec Windows activé (désactivable depuis l'icône près de l'horloge).
  const first = path.join(app.getPath('userData'), 'first');
  if (!fs.existsSync(first)) { app.setLoginItemSettings({ openAtLogin: true }); try { fs.writeFileSync(first, '1'); } catch (_) {} }
  setupDownloads();
  setupCollector();
  create();
  const menu = buildTray();
  refreshTray = () => tray.setContextMenu(menu());
  setupUpdates();
});
app.on('before-quit', () => { quitting = true; saveState(); collector?.save(); collector?.stop(); });
app.on('will-quit', () => globalShortcut.unregisterAll());
app.on('window-all-closed', () => {});
