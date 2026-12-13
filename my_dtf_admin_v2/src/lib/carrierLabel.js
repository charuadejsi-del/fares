// Carrier PDF only. Reserve a browser tab before the network calls, to avoid popup blocking.
export function reserveLabelWindow() {
  if (window.mydtfCollector) return null;
  try { const w = window.open('about:blank', '_blank'); if (w) w.opener = null; return w; } catch (_) { return null; }
}
export function closeLabelWindow(w) { try { if (w && !w.closed) w.close(); } catch (_) {} }
export async function openCarrierLabel(result, code, popup) {
  const pdf = result?.pdf;
  if (typeof pdf !== 'string' || pdf.length > 14 * 1024 * 1024 || !pdf.startsWith('JVBERi0')) throw new Error('ملف PDF غير صالح من شركة التوصيل');
  const name = 'CMD' + String(code).replace(/[^0-9]/g, '') + '-' + String(result.tracking || 'label').replace(/[^a-zA-Z0-9_-]/g, '_').slice(0,80);
  if (window.mydtfCollector?.openCarrierLabel) {
    await window.mydtfCollector.openCarrierLabel({ pdf, name });
    return 'chrome';
  }
  const bin = Uint8Array.from(atob(pdf), c => c.charCodeAt(0));
  const url = URL.createObjectURL(new Blob([bin], { type: 'application/pdf' }));
  try {
    if (popup && !popup.closed) { popup.location.replace(url); return 'browser'; }
    if (window.mydtfCollector) { window.open(url, '_blank'); return 'legacy'; }
    const a = document.createElement('a');
    a.href = url; a.download = name + '.pdf'; document.body.appendChild(a); a.click(); a.remove();
    return 'download';
  } finally { setTimeout(() => URL.revokeObjectURL(url), 120000); }
}
export const labelMessage = mode => mode === 'legacy' ? 'تم فتح الملصق — حدّث برنامج Windows لفتحه مباشرة في Google Chrome' : mode === 'download' ? 'تم تنزيل الملصق — افتحه في Google Chrome للطباعة' : mode === 'chrome' ? 'تم إرسال الملصق إلى Google Chrome للطباعة' : 'تم فتح الملصق في المتصفح للطباعة';
