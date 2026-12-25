// Suppression définitive des fichiers d'une commande terminée (admin). Les lignes restent comme trace.
import { sb, rpc } from './sb.js';
export const PURGE_STATUS = ['printed', 'ready_pickup', 'shipped', 'delivered', 'cancelled'];
export const canPurge = (role, status) => role === 'admin' && PURGE_STATUS.includes(status);
export async function purge(orderId, bucket, paths, extra = []) {
  const { error } = await sb.storage.from(bucket).remove([...paths, ...extra].filter(Boolean));
  if (error) throw error;
  return rpc('dtf_nexus_files_purged', { p_order: orderId, p_paths: paths });
}
