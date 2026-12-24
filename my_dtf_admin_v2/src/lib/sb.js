import { createClient } from '@supabase/supabase-js';
import { CONFIG } from '../config.js';
import { endLocalSession, executeDenied } from './sessionLifecycle.js';

const authKey = 'sb-' + new URL(CONFIG.supabaseUrl).hostname.split('.')[0] + '-auth-token';

export const sb = createClient(
  CONFIG.supabaseUrl,
  CONFIG.supabaseAnonKey,
  { auth: { storageKey: authKey }, realtime: { params: { eventsPerSecond: 5 } } },
);

// Session perdue (jeton expiré / révoqué) : la requête part en « anon » → « permission denied ».
const lostSession = e => e && (e.code === 'PGRST301' || /JWT expired|invalid JWT|JWT is expired|invalid token/i.test(e.message || ''));
let healing = null;
/** Tente de récupérer la session une seule fois (partagé entre les appels simultanés). */
export async function heal() {
  if (!healing) healing = (async () => {
    try {
      const r = await sb.auth.refreshSession();
      return !r.error && !!r.data.session;
    } catch (_) { return false; }
  })().finally(() => setTimeout(() => (healing = null), 3000));
  return healing;
}
export const SESSION_LOST = 'انتهت جلستك — أعد الدخول بحسابك';

export const signOutDevice = () => endLocalSession(sb.auth, window.localStorage, authKey);

export async function rpc(fn, args = {}) {
  const attendance = ['dtf_clock_in', 'dtf_clock_out', 'dtf_pin_set'].includes(fn);
  if (attendance) {
    const { data, error } = await sb.auth.getSession();
    if (error) throw error;
    if (!data.session) {
      window.dispatchEvent(new Event('mydtfsessionlost'));
      throw new Error(SESSION_LOST);
    }
  }
  let { data, error } = await sb.rpc(fn, args);
  // A direct EXECUTE denial means PostgreSQL did not enter this RPC.
  // Only these known authenticated endpoints can be retried once after refresh.
  if (error && (attendance || fn === 'dtf_staff_stats') && executeDenied(error, fn)) {
    const ok = await heal();
    if (!ok) {
      window.dispatchEvent(new Event('mydtfsessionlost'));
      throw new Error(SESSION_LOST);
    }
    ({ data, error } = await sb.rpc(fn, args));
  } else if (error && lostSession(error)) {
    // Never replay an ambiguous mutation.
    const ok = await heal();
    window.dispatchEvent(new Event(ok ? 'mydtfhealed' : 'mydtfsessionlost'));
    if (!ok) throw new Error(SESSION_LOST);
  }
  if (error) throw error;
  return data;
}

export async function q(promise) {
  const { data, error } = await promise;
  if (error && lostSession(error)) { heal().then(ok => window.dispatchEvent(new Event(ok ? 'mydtfhealed' : 'mydtfsessionlost'))); throw new Error(SESSION_LOST); }
  if (error) throw error;
  return data;
}

/** URLs signées en un seul appel (miniatures si disponibles). */
export async function signedUrls(paths, download = false) {
  const list = paths.filter(Boolean);
  if (!list.length) return {};
  const { data } = await sb.storage.from('dtf-images').createSignedUrls(list, 3600, download ? { download: true } : undefined);
  return Object.fromEntries((data || []).map(d => [d.path, d.signedUrl]));
}

export const invokeDhd = body => invokeAdmin(body, 'dtf-dhd');
export async function invokeAdmin(body, fn = 'dtf-admin') {
  const { data, error } = await sb.functions.invoke(fn, { body });
  if (error) {
    let msg = error.message;
    try { msg = (await error.context.json()).error || msg; } catch (_) {}
    throw new Error(msg);
  }
  if (data?.error) throw new Error(data.error);
  return data;
}

export function errMsg(e) {
  const m = (e && (e.message || e.error_description || e.error)) || String(e);
  if (/Invalid login/i.test(m)) return 'البريد الإلكتروني أو كلمة السر غير صحيحة';
  if (/Failed to fetch|NetworkError/i.test(m)) return 'لا يوجد اتصال بالإنترنت';
  return m;
}
