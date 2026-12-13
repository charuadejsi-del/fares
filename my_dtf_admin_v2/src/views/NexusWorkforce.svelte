<script>
 import {onMount} from 'svelte';import {rpc,errMsg} from '../lib/sb.js';import {dateKey} from '../lib/nexusPayroll.js';import NexusHeader from '../components/NexusHeader.svelte';import NexusMetric from '../components/NexusMetric.svelte';
 let from=dateKey().slice(0,7)+'-01',to=dateKey(),rows=[],busy=false,error='';
 const m=v=>Number(v||0).toLocaleString('fr-DZ',{maximumFractionDigits:3})+' م';
 const h=v=>(Number(v||0)/3600).toLocaleString('fr-DZ',{maximumFractionDigits:2})+' سا';
 async function load(){if(busy||!from||!to||from>to)return;busy=true;error='';try{rows=await rpc('dtf_nexus_workforce_report',{p_from:from,p_to:to})}catch(e){error=errMsg(e);rows=[]}finally{busy=false}}
 onMount(load);
</script>
<div class="nx"><NexusHeader title="NEXUS WORKFORCE" sub="إنتاج العمال حسب سجل تعيين الآلات" icon="team" code="WORKFORCE"/><div class="notice small">تُنسب الطبعة للعامل فقط عندما يغطي سجل تعيينه مدة الطبعة كاملة. إذا غاب الدليل أو تغير العامل أثناءها تبقى غير منسوبة. الأمتار هنا مادية وليست بالضرورة صالحة، والمدة هي الفرق بين وقت البداية والنهاية.</div><div class="card grid g2"><label>من<input type="date" bind:value={from}/></label><label>إلى<input type="date" bind:value={to}/></label><button class="btn" disabled={busy||from>to} on:click={load}>عرض التقرير</button></div>{#if error}<p class="red">{error}</p>{/if}
<div class="nx-metrics"><NexusMetric label="أمتار منسوبة" value={m(rows.filter(x=>x.worker).reduce((s,x)=>s+Number(x.physical_m),0))}/><NexusMetric label="أمتار غير منسوبة" value={m(rows.filter(x=>!x.worker).reduce((s,x)=>s+Number(x.physical_m),0))}/></div>
<div class="card nx-table"><table><thead><tr><th>العامل</th><th>الآلة</th><th>الطبعات</th><th>الأمتار المقروءة</th><th>المدة</th></tr></thead><tbody>{#each rows as x}<tr><td>{x.worker_name}</td><td>{x.machine||'—'}</td><td>{x.runs}</td><td>{m(x.physical_m)}</td><td>{h(x.elapsed_seconds)}</td></tr>{:else}<tr><td colspan="5">لا توجد قراءات للفترة</td></tr>{/each}</tbody></table></div></div>