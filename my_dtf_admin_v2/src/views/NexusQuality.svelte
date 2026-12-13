<script>
 import {onMount} from 'svelte';
 import {rpc,errMsg} from '../lib/sb.js';
 import {toast,liveTick} from '../lib/store.js';
 import {confirmAction,decimalText} from '../lib/smartInput.js';
 import NexusHeader from '../components/NexusHeader.svelte';
 import NexusMetric from '../components/NexusMetric.svelte';
 let data={orders:[],runs:[]},loaded=false,busy=false,error='',selection={},valid={},reason={},requests={};
 const fmt=v=>Number(v||0).toLocaleString('fr-DZ',{maximumFractionDigits:3})+' م';
 const labels={completed:'اكتملت',cancelled:'أُلغيت',failed:'فشلت'};
 const candidates=r=>data.orders.filter(o=>o.machine_id===r.machine_id&&new Date(r.started_at)>=new Date(o.print_started_at));
 const accepted=(r,values=valid)=>{const v=decimalText(values[r.id]??'');return /^\d+(?:\.\d{1,3})?$/.test(v)?Number(v):NaN;};
 async function load(){if(busy)return;busy=true;error='';try{data=await rpc('dtf_nexus_quality_board');loaded=true;}catch(e){error=errMsg(e);}finally{busy=false;}}
 async function link(r){const id=selection[r.id];if(busy||!id||!candidates(r).some(o=>o.id===id))return;
 const o=data.orders.find(o=>o.id===id);
 if(!await confirmAction('هل هذه الطبعة تخص الطلبية MD'+o.code+' فعلاً؟ لا يتم خصم المخزون مرة أخرى.'))return;
 if(busy)return;busy=true;error='';
 try{await rpc('dtf_nexus_quality_link',{p_run:r.id,p_order:id});toast('رُبطت الطبعة بالطلبية');liveTick.update(n=>n+1);}catch(e){error=errMsg(e);}finally{busy=false;}const previous=error;await load();if(previous)error=previous;
 }
 async function assess(r){const v=accepted(r),why=(reason[r.id]||'').trim();if(busy||!Number.isFinite(v)||v<0||v>Number(r.reported_m)||why.length<3||r.needs_review)return;
 if(!await confirmAction('تأكيد '+fmt(v)+' صالحة و '+fmt(Number(r.reported_m)-v)+' غير صالحة؟ لا يتغير الخصم الفعلي من المخزون.'))return;
 if(busy)return;busy=true;error='';const k=JSON.stringify([v,why]);if(requests[r.id]?.k!==k)requests[r.id]={k,id:crypto.randomUUID()};
 try{await rpc('dtf_nexus_quality_assess',{p_run:r.id,p_accepted:v,p_reason:why,p_request:requests[r.id].id});toast('حُفظ التقييم');liveTick.update(n=>n+1);}catch(e){error=errMsg(e);}finally{busy=false;}const previous=error;await load();if(previous)error=previous;
 }
 onMount(load);
</script>
<div class="nx" dir="rtl">
 <NexusHeader title="NEXUS INDUSTRIAL" sub="الجودة · الأمتار الصالحة · الاسترجاع" icon="machine" code="QUALITY"><button class="btn quiet" disabled={busy} on:click={load}>تحديث</button></NexusHeader>
 <div class="notice small">تُربط الطبعات الجديدة تلقائياً عند تطابق اسم الملف MD أو M مع رقم الطلبية والآلة ووقت البدء. اربط الأسماء الأخرى يدوياً. يبدأ التحقق بعد أول ربط؛ السجلات القديمة محفوظة. تقييم الجودة مستقل عن خصم المخزون.</div>
 {#if error}<p class="notice red" role="alert">{error}</p>{/if}
 {#if !loaded&&busy}<div class="spinner"></div>{/if}
 <div class="nx-metrics"><NexusMetric label="قيد الطباعة" value={String(data.orders.length)}/><NexusMetric label="قيد متابعة الجودة" value={String(data.orders.filter(o=>o.tracked).length)}/><NexusMetric label="تنتظر الربط" value={String(data.runs.filter(r=>!r.order_id).length)}/></div>
 <h3>متابعة الطلبيات</h3>
 <div class="grid g2">{#each data.orders as o (o.id)}
 <div class="card q-order"><div class="row between wrap"><b>MD{o.code} · {o.machine_name}</b><span class="chip c-{o.tracked?(o.progress.ready?'green':'amber'):'gray'}">{o.tracked?(o.progress.ready?'جاهزة للإنهاء':'غير مكتملة'):'تنتظر الربط'}</span></div>
 <div class="grid g2"><div>المطلوب <b>{fmt(o.progress.target_m)}</b></div><div>الصالح <b class="green">{fmt(o.progress.accepted_m)}</b></div><div>المتبقي <b>{fmt(o.progress.remaining_m)}</b></div><div>مراجعة <b>{o.progress.pending}</b></div></div>
 <progress max={Math.max(1,Number(o.progress.target_m))} value={Math.min(Number(o.progress.target_m),Number(o.progress.accepted_m))}></progress>
 </div>{:else}<div class="card empty">لا توجد طلبيات قيد الطباعة.</div>{/each}</div>
 <h3>الطبعات المتاحة للربط والتقييم</h3>
 {#each data.runs as r (r.id)}
 <div class="card q-run"><div class="row between wrap"><b dir="auto">{r.job_name||'—'}</b><span class="chip c-{r.outcome==='completed'?'green':'amber'}">{labels[r.outcome]}</span></div><div class="muted small">{r.machine_name} · {new Date(r.ended_at).toLocaleString('fr-DZ',{timeZone:'Africa/Algiers'})}</div>
 <div class="grid g2"><div>الطول المقروء <b>{fmt(r.reported_m)}</b></div><div>الخصم من المخزون <b>{r.counted_in_stock?fmt(r.deducted_m):'غير مخصوم'}</b></div></div>
 {#if !r.order_id}<div class="row wrap"><select bind:value={selection[r.id]}><option value="">اختر الطلبية الصحيحة</option>{#each candidates(r) as o}<option value={o.id}>MD{o.code} · {o.machine_name}</option>{/each}</select><button class="btn" disabled={busy||!selection[r.id]} on:click={()=>link(r)}>ربط</button></div>
 {:else}<p>الطلبية <b>MD{r.order_code}</b></p>
 {#if r.needs_review}<p class="notice warn small">يجب مراجعة سجل PrintExp من صفحة الآلات قبل تقييم الجودة.</p>
 {:else if r.accepted_m!=null}<div class="grid g2"><div class="green">صالح {fmt(r.accepted_m)}</div><div class="amber">غير صالح {fmt(r.waste_m)}</div></div><p class="muted small">{r.reason}</p>
 {:else}<div class="row wrap"><button class="btn quiet sm" on:click={()=>valid[r.id]='0'}>كلها فاسدة</button><button class="btn quiet sm" on:click={()=>valid[r.id]=String(r.reported_m)}>كلها صالحة</button></div><label>الأمتار الصالحة</label><input type="text" inputmode="decimal" dir="ltr" bind:value={valid[r.id]}/><label>السبب</label><input maxlength="450" bind:value={reason[r.id]} placeholder="مثال: توقف الآلة أو جزء صالح"/><button class="btn ok" disabled={busy||!Number.isFinite(accepted(r,valid))||accepted(r,valid)>Number(r.reported_m)||!(reason[r.id]||'').trim()||reason[r.id].trim().length<3} on:click={()=>assess(r)}>تأكيد الجودة</button>{/if}{/if}
 </div>{:else}<div class="card empty">لا توجد طبعات حديثة مطابقة لطلبيات قيد الطباعة.</div>{/each}
</div>
<style>.q-order,.q-run{display:grid;gap:10px}.q-order progress{width:100%;accent-color:var(--green)}.q-run input,.q-run select{min-width:0}.q-run b{overflow-wrap:anywhere}</style>