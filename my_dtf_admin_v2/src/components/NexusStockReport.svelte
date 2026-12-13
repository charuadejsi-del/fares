<script>
 import {onMount} from 'svelte';
 import {rpc,errMsg} from '../lib/sb.js';
 import {dateKey} from '../lib/nexusPayroll.js';
 import NexusMetric from './NexusMetric.svelte';
 let from=dateKey().slice(0,7)+'-01',to=dateKey(),data=null,error='',busy=false;
 const m=v=>Number(v||0).toLocaleString('fr-DZ',{maximumFractionDigits:3})+' م';
 const da=v=>Number(v||0).toLocaleString('fr-DZ',{maximumFractionDigits:2})+' دج';
 async function load(){if(busy||!from||!to||from>to)return;busy=true;error='';try{data=await rpc('dtf_nexus_stock_report',{p_from:from,p_to:to});}catch(e){error=errMsg(e);data=null;}finally{busy=false;}}
 onMount(load);
</script>
<div class="card report" dir="rtl" style="margin-top:12px">
 <div class="row between wrap"><div><h3>استهلاك الفيلم والتكاليف</h3><p class="muted small">حركات المخزون المسجلة خلال الفترة، لا تعني بالضرورة أمتاراً صالحة.</p></div><button class="btn quiet" disabled={busy||!from||!to||from>to} on:click={load}>عرض التقرير</button></div>
 <div class="grid g2"><label>من<input type="date" bind:value={from}></label><label>إلى<input type="date" bind:value={to}></label></div>
 {#if error}<p class="notice red">{error}</p>{/if}
 {#if data}<div class="nx-metrics"><NexusMetric label="حركات الطباعة" value={m(data.totals.printed_m)}/><NexusMetric label="حركات الهدر" value={m(data.totals.waste_m)}/><NexusMetric label="تكلفة الفيلم المعروفة" value={da(data.totals.film_cost)}/><NexusMetric label="أمتار بدون تكلفة مؤكدة" value={m(data.totals.unpriced_m)}/></div>
 <h3>حسب الآلة</h3><div class="nx-table"><table><thead><tr><th>الآلة</th><th>طباعة</th><th>هدر</th><th>تكلفة الفيلم</th><th>بدون تكلفة</th></tr></thead><tbody>{#each data.machines as x}<tr><td>{x.name}</td><td>{m(x.printed_m)}</td><td>{m(x.waste_m)}</td><td>{da(x.film_cost)}</td><td>{m(x.unpriced_m)}</td></tr>{:else}<tr><td colspan="5">لا توجد حركات في الفترة</td></tr>{/each}</tbody></table></div>
 <h3>مشتريات الرولوات حسب المورّد</h3><div class="nx-table"><table><thead><tr><th>المورّد</th><th>رولوات</th><th>الطول المشترى</th><th>المتبقي حالياً</th><th>قيمة الشراء</th></tr></thead><tbody>{#each data.suppliers as x}<tr><td>{x.name}</td><td>{x.rolls}</td><td>{m(x.purchased_m)}</td><td>{m(x.remaining_m)}</td><td>{da(x.purchase_cost)}</td></tr>{:else}<tr><td colspan="5">لا توجد مشتريات</td></tr>{/each}</tbody></table></div>
 <h3>تنبيهات المواد الحالية</h3>{#each data.supplies as x}<div class="row between"><span>{({ink:'الحبر',powder:'البودرة'})[x.kind]||x.kind} · {x.stock}</span><span class="chip c-{x.low?'amber':'green'}">{x.low?'مخزون منخفض':'متوفر'}</span></div>{/each}
 {/if}
</div><style>.report{display:grid;gap:12px}.report h3{margin:0}.report label input{width:100%}</style>