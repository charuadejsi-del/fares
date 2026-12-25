<script>
 import {onMount} from 'svelte';
 import {sb,q,errMsg} from '../lib/sb.js';
 import {me,toast} from '../lib/store.js';
 let rows=[],machines=[],busy=false,error='',draft=null;
 const blank=()=>({name:'',price_per_meter:null,min_order_amount:null,film_width_cm:null,gap_cm:.3,allow_rotation:true,machine_id:''});
 function edit(row){draft={...row,machine_id:row.machine_id||''};error='';}
 async function load(){
  const [a,b]=await Promise.all([q(sb.from('dtf_print_service_config').select('*').order('name')),q(sb.from('dtf_machines').select('id,name,width_cm,active').eq('active',true).order('name'))]);
  rows=a||[];machines=b||[];
 }
 async function refresh(){busy=true;error='';try{await load()}catch(e){error=errMsg(e)}finally{busy=false}}
 const n=v=>v===null||v===undefined||v===''?null:Number(String(v).replace(',','.'));
 $: machine=machines.find(m=>m.id===draft?.machine_id);
 $: ready=draft&&draft.name.trim().length>0&&draft.name.trim().toLowerCase()!=='dtf'&&n(draft.price_per_meter)>0&&n(draft.min_order_amount)!==null&&n(draft.min_order_amount)>=0&&n(draft.film_width_cm)>0&&n(draft.film_width_cm)<=300&&n(draft.gap_cm)!==null&&n(draft.gap_cm)>=0&&n(draft.gap_cm)<=10&&machine&&n(draft.film_width_cm)<=Number(machine.width_cm);
 function configured(r){return +r.price_per_meter>0&&r.min_order_amount!==null&&+r.film_width_cm>0&&!!r.machine_id&&machines.some(m=>m.id===r.machine_id&&+m.width_cm>=+r.film_width_cm);}
 async function save(){
  if(busy||!ready)return;
  busy=true;error='';
  try{
   const payload={name:draft.name.trim(),price_per_meter:n(draft.price_per_meter),min_order_amount:n(draft.min_order_amount),film_width_cm:n(draft.film_width_cm),gap_cm:n(draft.gap_cm),allow_rotation:!!draft.allow_rotation,machine_id:draft.machine_id};
   const req=draft.id?sb.from('dtf_print_service_config').update(payload).eq('id',draft.id):sb.from('dtf_print_service_config').insert(payload);
   await q(req.select().single());await load();draft=null;toast('حُفظت إعدادات الخدمة');
  }catch(e){error=errMsg(e)}finally{busy=false}
 }
 onMount(()=>{if($me?.role==='admin')refresh()});
</script>
{#if $me?.role==='admin'}
<section class="card services">
 <div class="row between wrap"><div><h3>خدمات الطباعة · NEXUS</h3><p class="muted small">تعريف الخدمات وأسعارها وإعدادات الرولو والآلة.</p></div><button class="btn" disabled={busy} on:click={()=>{draft=blank();error=''}}>＋ إضافة خدمة</button></div>
 <div class="service-row"><div><b>DTF</b><p class="muted small">الخدمة الأصلية · إعدادات الأسعار والفيلم أعلاه</p></div><span class="chip c-green">مفعلة</span></div>
 {#each rows as row (row.id)}
 <div class="service-row"><div><b>{row.name}</b><p class="muted small">{row.price_per_meter==null?'السعر غير محدد':row.price_per_meter+' دج / م'} · {row.film_width_cm==null?'العرض غير محدد':row.film_width_cm+' سم'}</p><p class="muted small">{machines.find(m=>m.id===row.machine_id)?.name||'الآلة غير محددة'}</p></div><div class="service-actions"><span class="chip {configured(row)?'c-green':'c-amber'}">{configured(row)?'مفعلة':'غير مكتملة'}</span><button class="btn quiet sm" disabled={busy} on:click={()=>edit(row)}>تعديل</button></div></div>
 {/each}
 {#if error}<div class="notice red">{error}</div>{/if}
 {#if draft}<div class="service-editor">
 <label>اسم الخدمة<input bind:value={draft.name} maxlength="80" disabled={busy}/></label>
 <div class="service-grid"><label>سعر المتر (دج)<input inputmode="decimal" dir="ltr" bind:value={draft.price_per_meter} disabled={busy}/></label><label>الحد الأدنى (دج)<input inputmode="decimal" dir="ltr" bind:value={draft.min_order_amount} disabled={busy}/></label><label>عرض الفيلم المفيد (سم)<input inputmode="decimal" dir="ltr" bind:value={draft.film_width_cm} disabled={busy}/></label><label>المسافة بين الصور (سم)<input inputmode="decimal" dir="ltr" bind:value={draft.gap_cm} disabled={busy}/></label></div>
 <label>الآلة المرتبطة<select bind:value={draft.machine_id} disabled={busy}><option value="">اختر الآلة</option>{#each machines as m}<option value={m.id}>{m.name} · {m.width_cm} سم</option>{/each}</select></label>
 <label>تدوير الصور<select bind:value={draft.allow_rotation} disabled={busy}><option value={true}>مسموح</option><option value={false}>غير مسموح</option></select></label>
 {#if machine&&n(draft.film_width_cm)>Number(machine.width_cm)}<p class="red small">عرض الفيلم أكبر من عرض الآلة.</p>{/if}
 <div class="row"><button class="btn grow" disabled={busy||!ready} on:click={save}>حفظ الخدمة</button><button class="btn quiet" disabled={busy} on:click={()=>draft=null}>إلغاء</button></div>
 </div>{/if}
 <p class="notice small">الخدمة المكتملة تظهر للزبائن عند إنشاء الطلبية وتذهب إلى آلتها فقط. عيّن عاملاً للآلة من صفحة الآلات. تغيير السعر يسري على الطلبيات الجديدة وعلى التي ينهي المصمم قياسها بعد التغيير.</p>
</section>
{/if}
<style>
.services{margin-top:18px;display:grid;gap:12px}.service-row{display:flex;justify-content:space-between;align-items:center;gap:12px;background:var(--card2);border:1px solid var(--line);padding:14px;border-radius:14px}.service-actions{display:grid;gap:5px;justify-items:end}.service-editor{display:grid;gap:12px;border:1px solid var(--accent);padding:16px;border-radius:14px}.service-grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:10px}.service-editor label{display:grid;gap:4px}.service-editor input,.service-editor select{min-width:0;width:100%}
</style>
