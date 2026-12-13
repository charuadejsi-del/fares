<script>
 import {onMount} from 'svelte';
 import {rpc,errMsg} from '../lib/sb.js';
 import {dateKey,hours,da,slipHtml} from '../lib/nexusPayroll.js';
 import {settings} from '../lib/store.js';
 let from=dateKey().slice(0,7)+'-01',to=dateKey(),data=null,slips=[],busy=false,error='';
 async function load(){if(busy||!from||!to||from>to)return;busy=true;error='';try{const [p,s]=await Promise.all([rpc('dtf_payroll_my_preview',{p_from:from,p_to:to}),rpc('dtf_payroll_my_slips')]);data=p;slips=Array.isArray(s)?s:[];}catch(e){error=errMsg(e);}finally{busy=false;}}
 function print(s){const w=window.open('','_blank');if(!w){error='اسمح بفتح نافذة الطباعة';return;}w.opener=null;w.document.write(slipHtml(s,$settings?.workshop_name||'My DTF'));w.document.close();w.print();}
 onMount(load);
</script>
<div class="card" style="margin-top:14px" dir="rtl"><h2>أجوري · MY PAYROLL</h2><p class="muted">حساب الأجر الشخصي حسب ساعات العمل والتسبيقات المسجلة.</p><div class="grid g2"><label>من<input type="date" bind:value={from}></label><label>إلى<input type="date" bind:value={to}></label></div><button class="btn quiet" disabled={busy||!from||!to||from>to} on:click={load}>عرض الكشف</button>{#if error}<p class="red">{error}</p>{/if}
{#if data}<div class="grid g2" style="margin:12px 0"><div class="tile">ساعات العمل <b>{hours(data.minutes)}</b></div><div class="tile">الأجر الإجمالي <b>{da(data.gross)}</b></div><div class="tile">التسبيقات <b>{da(data.advance)}</b></div><div class="tile">المتبقي <b>{da(data.remaining)}</b></div></div>{#if data.issues}<p class="amber">بعض الساعات أو الأسعار تحتاج مراجعة المدير.</p>{/if}{#each data.lines||[] as d}<div class="row between"><span>{d.date} · {hours(d.minutes)}</span><b>{d.amount==null?'مراجعة':da(d.amount)}</b></div>{/each}{/if}
<h3>الكشوف المحفوظة</h3>{#each slips as s}<div class="row between"><span>{s.from} — {s.to} · {da(s.amount)}</span><button class="btn quiet sm" on:click={()=>print(s)}>طباعة</button></div>{:else}<p class="muted">لا توجد كشوف بعد.</p>{/each}</div>