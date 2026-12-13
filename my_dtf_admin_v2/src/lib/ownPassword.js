// Change only the authenticated account, after verifying the current password with Auth.
export async function changeOwnPassword(auth, ownerId, current, next, confirmation) {
  if (!ownerId || !current || next.length < 12 || current === next || next !== confirmation)
    throw new Error('تحقق من كلمة السر الجديدة وتأكيدها (12 حرفاً على الأقل).');
  const first = await auth.getUser();
  if (first.error || first.data?.user?.id !== ownerId || !first.data.user.email)
    throw new Error('انتهت الجلسة — أعد تسجيل الدخول.');
  const email = first.data.user.email;
  const verified = await auth.signInWithPassword({email, password: current});
  if (verified.error || verified.data?.user?.id !== ownerId)
    throw new Error('تعذّر التحقق من كلمة السر الحالية. تحقق منها ومن الاتصال.');
  const session = await auth.getSession();
  if (session.error || session.data?.session?.user?.id !== ownerId)
    throw new Error('تغيّر الحساب — أعد تسجيل الدخول.');
  const result = await auth.updateUser({password: next});
  if (result.error) throw new Error('تعذّر حفظ كلمة السر الجديدة. تحقق من شروط الأمان والاتصال.');
}
