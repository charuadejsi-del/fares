<script>
 import {onMount} from 'svelte';import {rpc,errMsg} from '../lib/sb.js';import {confirmAction} from '../lib/smartInput.js';import {toast} from '../lib/store.js';import NexusHeader from '../components/NexusHeader.svelte';
 let staff=[],busy=false,error='';
 const caps=[['finance','الصندوق والاستقبال والموردون'],['quality','الجودة والاسترجاع'],['files','ملفات الإنتاج'],['stock_report','تقارير المخزون']];
 function valid(role,key){return key==='finance'||key==='stock_report'?role==='manager':key==='quality'?['manager','printer'].includes(role):['manager','designer','printer'].includes(role)}
 async function load(){staff=await rpc('dtf_nexus_access_board')}
 async function refresh(){if(busy)return;busy=true;error='';try{await load()}catch(e){error=errMsg(e)}finally{busy=false}}
 async function change(w,key,allowed){if(busy)return;busy=true;error='';try{if(!await confirmAction((allowed?'تفعيل':'تعطيل')+' صلاحية '+caps.find(x=>x[0]===key)[1]+' لـ '+w.name+'؟'))return;await rpc('dtf_nexus_access_set',{p_user:w.id,p_cap:key,p_allowed:allowed});toast('تم حفظ الصلاحية');await load()}catch(e){error=errMsg(e)}finally{busy=false}}
 onMount(refresh);
</script>
<div class="nx"><NexusHeader title="NEXUS ACCESS" sub="صلاحيات فردية للعامل" icon="settings" code="ACCESS"><button class="btn quiet" disabled={busy} on:click={refresh}>تحديث</button></NexusHeader><p class="notice small">هذه الصلاحيات تقيد وحدات Nexus الجديدة فقط؛ لا تمنح صلاحيات خارج الدور الأساسي. التقييد يطبق في الخادم فوراً، ويتحدث العرض عند تسجيل الدخول من جديد.</p>{#if error}<p class="red">{error}</p>{/if}
{#each staff as w}<div class="card"><div class="row between"><h3>{w.name}</h3><span>{({manager:'مسير',designer:'مصمم',printer:'طابع'})[w.role]} · {w.active?'نشط':'متوقف'}</span></div>{#each caps as [key,label]}{#if valid(w.role,key)}<div class="row between wrap" style="padding:8px 0;border-top:1px solid var(--line)"><span>{label}</span><button class="btn quiet sm" disabled={busy||!w.active} on:click={()=>change(w,key,w.overrides?.[key]===false)}>{w.overrides?.[key]===false?'معطلة — تفعيل':'مفعلة — تعطيل'}</button></div>{/if}{/each}</div>{:else}<div class="card empty">لا يوجد عمال</div>{/each}</div>