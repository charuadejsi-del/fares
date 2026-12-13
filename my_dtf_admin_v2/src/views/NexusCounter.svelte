<script>
 import {onMount} from 'svelte';
 import {sb,q,rpc,errMsg} from '../lib/sb.js';
 import {toast,liveTick,openSheet} from '../lib/store.js';
 import {confirmAction,decimalText} from '../lib/smartInput.js';
 import NexusHeader from '../components/NexusHeader.svelte';
 import NexusMetric from '../components/NexusMetric.svelte';
 import OrderSheet from './OrderSheet.svelte';
 let clients=[],debts=[],client='',length='',note='',search='',busy=false,error='',selected='',amount='',method='cash',request=null;
 const da=v=>Number(v||0).toLocaleString('fr-DZ',{maximumFractionDigits:2})+' دج';
 const parse=v=>{const s=decimalText(v);return /^\d+(?:\.\d{1,2})?$/.test(s)?Number(s):NaN};
 $: filtered=debts.filter(o=>String(o.code).includes(search)||o.client.toLowerCase().includes(search.toLowerCase()));
 $: current=debts.find(o=>o.id===selected);
 async function load(){const [a,b]=await Promise.all([q(sb.from('dtf_profiles').select('id,full_name,phone').eq('role','client').eq('active',true).order('full_name').limit(1000)),rpc('dtf_nexus_client_debts')]);clients=a||[];debts=b||[];}
 async function refresh(){if(busy)return;busy=true;error='';try{await load()}catch(e){error=errMsg(e)}finally{busy=false}}
 async function create(){if(busy||!client||!(parse(length)>0))return;busy=true;error='';try{if(!await confirmAction('إنشاء طلبية طباعة للاستلام من الورشة بطول '+parse(length)+' سم؟'))return;const id=await rpc('dtf_nexus_counter_create',{p_client:client,p_length_cm:parse(length),p_note:note.trim()});toast('تم إنشاء الطلبية');length='';note='';liveTick.update(n=>n+1);openSheet(OrderSheet,{id});}catch(e){error=errMsg(e)}finally{busy=false}}
 async function pay(){const n=parse(amount);if(busy||!current||!(n>0)||n>Number(current.debt))return;busy=true;error='';try{if(!await confirmAction('تأكيد مبلغ مستلم فعلاً '+da(n)+' للطلبية MD'+current.code+'؟'))return;const k=JSON.stringify([selected,n,method]);if(request?.k!==k)request={k,id:crypto.randomUUID()};await rpc('dtf_nexus_pickup_payment',{p_request:request.id,p_order:selected,p_amount:n,p_method:method,p_deliver:false});request=null;amount='';toast('تم تسجيل التسديد');liveTick.update(n=>n+1);await load();}catch(e){error=errMsg(e)}finally{busy=false}}
 function receipt(o){const w=window.open('','_blank');if(!w){error='اسمح بفتح نافذة الطباعة';return}w.opener=null;w.document.body.dir='rtl';w.document.body.style.cssText='font-family:Arial;padding:20px;line-height:1.6';for(const [t,v] of [['h2','MY DTF · MD'+o.code],['p','الزبون: '+o.client],['p','المجموع: '+da(o.total)],['p','المبلغ المدفوع: '+da(o.paid)],['p','الباقي: '+da(o.debt)],['p','كشف حساب داخلي — ليس فاتورة ضريبية']]){const el=w.document.createElement(t);el.textContent=v;w.document.body.appendChild(el)}w.print()}
 onMount(refresh);
</script>
<div class="nx" dir="rtl"><NexusHeader title="NEXUS COUNTER" sub="الاستقبال · الطلبيات اليدوية · تسديد الديون" icon="orders" code="COUNTER"><button class="btn quiet" disabled={busy} on:click={refresh}>تحديث</button></NexusHeader>
{#if error}<p class="notice red">{error}</p>{/if}
<div class="nx-metrics"><NexusMetric label="الديون الظاهرة (حتى 500 طلبية)" value={da(debts.reduce((s,o)=>s+Number(o.debt),0))}/><NexusMetric label="طلبيات غير مسددة" value={String(debts.length)}/></div>
<div class="card form"><h3>طلبية يدوية للطباعة</h3><p class="muted">الطلبية تدخل نفس مسار التصميم والطباعة. السعر حسب إعدادات الزبون. لا تُنشأ خدمة توصيل.</p><label>الزبون الموجود<select bind:value={client}><option value="">اختر الزبون</option>{#each clients as c}<option value={c.id}>{c.full_name} · {c.phone||''}</option>{/each}</select></label><label>طول التصميم بالسنتيمتر<input inputmode="decimal" bind:value={length}/></label><label>ملاحظة<textarea maxlength="450" bind:value={note}></textarea></label><button class="btn" disabled={busy||!client||!(parse(length)>0)} on:click={create}>إنشاء الطلبية</button></div>
<div class="card form"><h3>تسديد طلبية</h3><input placeholder="ابحث بالاسم أو الرقم" bind:value={search}/><div class="nx-table"><table><thead><tr><th>رقم</th><th>الزبون</th><th>الإجمالي</th><th>المدفوع</th><th>الدين</th><th></th></tr></thead><tbody>{#each filtered as o}<tr><td>MD{o.code}</td><td>{o.client}</td><td>{da(o.total)}</td><td>{da(o.paid)}</td><td>{da(o.debt)}</td><td><button class="btn quiet sm" disabled={busy} on:click={()=>{selected=o.id;amount=''}}>تسديد</button> <button class="btn quiet sm" on:click={()=>receipt(o)}>كشف</button></td></tr>{:else}<tr><td colspan="6">لا توجد ديون مطابقة</td></tr>{/each}</tbody></table></div>
{#if current}<p>MD{current.code} · المتبقي <b>{da(current.debt)}</b></p><label>المبلغ المستلم<input inputmode="decimal" bind:value={amount}/></label><label>طريقة الدفع<select bind:value={method}><option value="cash">نقداً</option><option value="transfer">تحويل</option><option value="other">أخرى</option></select></label><button class="btn ok" disabled={busy||!(parse(amount)>0)||parse(amount)>Number(current.debt)} on:click={pay}>تأكيد التسديد</button>{/if}</div></div>
<style>.form{display:grid;gap:12px}.form label{display:grid;gap:5px}.form input,.form select,.form textarea{width:100%;box-sizing:border-box}</style>