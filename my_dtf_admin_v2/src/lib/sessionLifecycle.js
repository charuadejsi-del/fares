// Keep account logout separate from attendance. Never clear unrelated device settings.
export async function endLocalSession(auth, storage, key) {
  let error;
  try { ({ error } = await auth.signOut({ scope: 'local' })); }
  catch (e) { error = e; }
  if (!error) return { serverRevoked: true };
  // Older SDKs can retain persisted credentials when the logout request fails.
  // Stop refresh before removing this project's credentials and reloading.
  if (auth.stopAutoRefresh) await auth.stopAutoRefresh();
  storage.removeItem(key);
  storage.removeItem(key + '-code-verifier');
  if (storage.getItem(key) !== null) throw new Error('Local session could not be cleared');
  return { serverRevoked: false };
}

export function executeDenied(error, fn) {
  return error?.code === '42501' && (error.message || '').trim() === 'permission denied for function ' + fn;
}
