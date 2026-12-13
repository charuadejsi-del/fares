import { writable, get } from 'svelte/store';

export const me = writable(null);        // profil connecté
export const settings = writable(null);
export const staff = writable([]);       // équipe (hors clients)
export const shift = writable(null);     // { since } si pointé
export const badges = writable({});      // compteurs du menu
export const sheet = writable(null);     // { component, props } panneau latéral / bas
export const modal = writable(null);     // { component, props }
export const toastMsg = writable(null);
export const liveTick = writable(0);     // incrémenté à chaque changement en direct

let th;
export function toast(text, error = false) {
  toastMsg.set({ text, error });
  clearTimeout(th);
  th = setTimeout(() => toastMsg.set(null), 3400);
}
export const openSheet = (component, props = {}) => sheet.set({ component, props });
export const closeSheet = () => sheet.set(null);
export const openModal = (component, props = {}) => modal.set({ component, props });
export const closeModal = () => modal.set(null);

export const staffName = id => get(staff).find(s => s.id === id)?.full_name || '—';
export const isMgr = () => ['admin', 'manager'].includes(get(me)?.role);

// Parc de machines (tableau de bord temps réel) — partagé par toutes les vues.
export const board = writable(null);
export const liveOrphans = writable([]);
// État PrintExp affichable : la connexion, l'activité et la fraîcheur sont trois signaux distincts.
export const LIVE_STALE_S = 45;
export function liveView(l, now = Date.now()) {
  if (!l) return null;
  const age = (now - new Date(l.read_at).getTime()) / 1000;
  const updatedAge = (now - new Date(l.updated_at).getTime()) / 1000;
  const stale = !l.read_at || !l.updated_at || ![age, updatedAge].every(v => Number.isFinite(v) && v >= -15 && v <= LIVE_STALE_S);
  const conn = stale || l.connection === 'unknown' ? { t: stale ? 'قراءة غير حديثة' : 'اتصال غير مؤكد', c: 'amber' } : l.connection === 'connected' ? { t: 'متصلة', c: 'green' } : { t: 'غير متصلة', c: 'red' };
  const act = stale || l.connection !== 'connected' ? null : l.activity === 'printing' ? { t: 'تطبع الآن', c: 'green' } : l.activity === 'paused' ? { t: 'متوقفة مؤقتاً', c: 'amber' }
    : l.activity === 'error' ? { t: 'خطأ في الطابعة', c: 'red' } : l.activity === 'idle' ? { t: 'لا تطبع', c: 'blue' } : null;
  return { ...l, age, stale, conn, act, activeJob: !!act && ['printing','paused'].includes(l.activity) };
}
export function machineLive(x, now = Date.now()) {
  if (x?.live_error) return { ...(x.live?.machine_id===x.id&&x.live?.printer_key===x.printexp_id?x.live:{}), activeJob:false, state: 'unavailable', t: 'تعذّر تحديث الاتصال', c: 'amber', linked: !!x.printexp_id };
  if (!x?.printexp_id) return { state: 'unlinked', t: 'غير مربوطة بـ PrintExp', c: 'gray', linked: false };
  const l = x.live;
  const v = l && l.machine_id === x.id && l.printer_key === x.printexp_id ? liveView(l, now) : null;
  if (!v) return { state: 'stale', t: 'بانتظار أول قراءة', c: 'amber', linked: true };
  const state = v.stale ? 'stale' : v.connection !== 'connected' ? (v.connection === 'disconnected' ? 'disconnected' : 'unknown') : v.act ? v.activity : 'unknown';
  const t = state === 'idle' ? 'متصلة — لا تطبع' : v.act?.t || v.conn.t;
  return { ...v, state, t, c: v.act?.c || v.conn.c, linked: true };
}
export function machinePrinting(x, now = Date.now()) {
  const v = machineLive(x, now);
  return v.state === 'unlinked' ? x.status === 'running' : v.state === 'printing';
}
export const OUTCOME = { completed: ['اكتملت', 'green'], cancelled: ['أُلغيت', 'amber'], failed: ['فشلت', 'red'], unknown: ['النتيجة غير معروفة', 'gray'] };
let boardRequest = null;
export function loadBoard() {
  if (boardRequest) return boardRequest;
  boardRequest = (async () => {
    try {
      const { sb } = await import('./sb.js');
      const { data: bundle, error } = await sb.rpc('dtf_fast_board');
      if (error) throw error;
      if (!bundle || !Array.isArray(bundle.rows) || !Array.isArray(bundle.live) || !Array.isArray(bundle.ids)) throw Error('Invalid machine board response');
      const data = bundle.rows, live = {data:bundle.live}, ids = {data:bundle.ids};
      const previous = get(board) || [];
      const L = live.data || [], P = Object.fromEntries((ids.data || []).map(r => [r.id, r.printexp_id]));
      const rows = (data || []).map(x => {
        const old = previous.find(r => r.id === x.id);
        const key = ids.error ? old?.printexp_id || null : P[x.id] || null;
        return { ...x, assigned_operator_id: ids.error ? null : ids.data?.find(r=>r.id===x.id)?.assigned_operator_id || null, printexp_id: key, live_error: !!(ids.error || live.error), live: !key ? null : live.error ? old?.live || null : L.find(l => l.machine_id === x.id && l.printer_key === key) || null };
      });
      if (!live.error && !ids.error) liveOrphans.set(L.filter(l => !l.machine_id || P[l.machine_id] !== l.printer_key));
      board.set(rows);
      return rows;
    } catch (e) {
      if(get(me)?.role==='printer') board.set([]); else board.update(rows => rows?.map(x => ({ ...x, live_error: true })) || null);
      return get(board) || [];
    }
  })().finally(() => { boardRequest = null; });
  return boardRequest;
}
// Machine choisie par le poste d'impression (mémorisée sur cet appareil).
const MK = 'mydtf.machine';
let saved = null; try { saved = localStorage.getItem(MK); } catch (_) {}
export const myMachine = writable(saved);
myMachine.subscribe(v => { try { v ? localStorage.setItem(MK, v) : localStorage.removeItem(MK); } catch (_) {} });
// État déclaré de la machine (choisi par l'équipe). « idle » = à l'arrêt, pas forcément prête à imprimer.
export const MSTATUS = { idle: ['متوقفة', 'idle', 'blue'], running: ['تطبع', 'run', 'green'], maintenance: ['صيانة', 'maint', 'amber'], down: ['عطل', 'down', 'red'] };
// Aptitude réelle à imprimer, déduite de l'état ET du rouleau : t = libellé, c = couleur, block = impression impossible, why = raison / action.
export function readiness(x) {
  if (!x) return { t: '—', c: 'gray' };
  const left = +x.roll_remaining, hasRoll = !!x.roll_code;
  if (x.active === false) return { t: 'غير مفعّلة', c: 'gray', block: true, why: 'الآلة موقوفة من الإعدادات' };
  if (x.status === 'down') return { t: 'معطّلة', c: 'red', block: true, why: x.status_note || 'عطل — أصلح الآلة ثم غيّر حالتها' };
  if (x.status === 'maintenance') return { t: 'في الصيانة', c: 'amber', block: true, why: x.status_note || 'صيانة جارية' };
  if (x.status === 'running') return hasRoll ? { t: 'تطبع', c: 'green' } : { t: 'تطبع — دون رولو مسجّل', c: 'amber', why: 'سجّل الرولو المركّب حتى يُحسب الاستهلاك' };
  if (!hasRoll) return { t: 'تحتاج رولو', c: 'amber', block: true, why: 'لا يوجد رولو مركّب — ركّب رولو لتبدأ الطباعة' };
  if (left <= 0) return { t: 'الرولو انتهى', c: 'red', block: true, why: 'الرولو فارغ — بدّله برولو جديد' };
  if (left <= +x.alert_m) return { t: 'جاهزة — الرولو ينفد', c: 'amber', why: `بقي ${left.toFixed(1)} م فقط — جهّز رولو جديداً` };
  return { t: 'جاهزة للطباعة', c: 'green' };
}
export const tv = writable(false);
