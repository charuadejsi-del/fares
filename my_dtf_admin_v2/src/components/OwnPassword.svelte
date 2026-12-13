<script>
  import { sb } from '../lib/sb.js';
  import { changeOwnPassword } from '../lib/ownPassword.js';
  export let ownerId;
  export let name='';
  let current='', next='', confirmation='', busy=false, error='', success=false;
  async function save(){
    if(busy)return;
    busy=true;error='';success=false;
    try{
      await changeOwnPassword(sb.auth,ownerId,current,next,confirmation);
      success=true;
    }catch(e){error=e?.message || 'تعذّر تغيير كلمة السر';}
    finally{current='';next='';confirmation='';busy=false;}
  }
</script>
<div class="card security">
  <div class="section-title">أمان الحساب · Sécurité du compte</div>
  <h2>تغيير كلمة المرور</h2>
  <p class="muted">{name} · تغيير كلمة مرور حسابك الشخصي فقط، وليس رمز الحضور.</p>
  <form on:submit|preventDefault={save}>
    <label for="own-current">كلمة المرور الحالية</label>
    <input id="own-current" type="password" autocomplete="current-password" dir="ltr" bind:value={current} required disabled={busy}/>
    <label for="own-next">كلمة المرور الجديدة (12 حرفاً على الأقل)</label>
    <input id="own-next" type="password" autocomplete="new-password" dir="ltr" bind:value={next} minlength="12" required disabled={busy}/>
    <label for="own-confirm">تأكيد كلمة المرور الجديدة</label>
    <input id="own-confirm" type="password" autocomplete="new-password" dir="ltr" bind:value={confirmation} required disabled={busy}/>
    {#if error}<p class="notice red" role="alert">{error}</p>{/if}
    {#if success}<p class="notice" role="status">تم تغيير كلمة المرور بنجاح. استخدم الجديدة عند تسجيل الدخول القادم.</p>{/if}
    <button type="submit" class="btn ok" disabled={busy||!current||next.length<12||next!==confirmation||next===current}>{busy?'جارٍ التحقق والحفظ…':'حفظ كلمة المرور الجديدة'}</button>
  </form>
  <p class="muted small">استخدم كلمة مرور فريدة وقوية. قد تحتاج لإعادة تسجيل الدخول على أجهزتك الأخرى.</p>
</div>
<style>
  .security{max-width:620px;margin:auto}.security form{display:grid;gap:10px;margin:18px 0}.security input{width:100%;box-sizing:border-box}
</style>
