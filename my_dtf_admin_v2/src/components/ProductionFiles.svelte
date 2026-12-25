<script>
 import {onMount} from 'svelte';import {rpc,sb,errMsg} from '../lib/sb.js';import {me,toast,liveTick} from '../lib/store.js';import {confirmAction} from '../lib/smartInput.js';import {canPurge,purge} from '../lib/purge.js';
 export let orderId=null;
 let rows=[],busy=false,error='',selected='',kind='',note='',file=null,pending=null,search='';
 const labels={source:'ملف الاستقبال',design:'تصميم جاهز',issue:'ملف يحتاج تصحيحاً',correction:'نسخة مصححة'};
 $: role=$me?.role;
 $: manager=['admin','manager'].includes(role);
 $: o=rows.find(x=>x.id===selected);
 $: allowed=o?options(o,role,manager):[];
 $: if(allowed.length&&!allowed.includes(kind))kind=allowed[0];else if(!allowed.length)kind='';
 $: visible=rows.filter(r=>String(r.code).includes(search.trim()));
 function options(r,role,mgr){const a=[];if(mgr&&['new','in_design'].includes(r.status))a.push('source');if((mgr||role==='designer')&&r.status==='in_design')a.push('design');if((mgr||role==='printer')&&['ready_to_print','printing'].includes(r.status)&&!r.repair_pending&&r.designer_id)a.push('issue');if((mgr||role==='designer')&&r.repair_pending)a.push('correction');return a;}
 async function load(){rows=await rpc('dtf_nexus_file_board',{p_order:orderId});if(orderId)selected=orderId;else if(!rows.some(x=>x.id===selected))selected=rows[0]?.id||'';}
 async function refresh(){if(busy)return;busy=true;error='';try{await load()}catch(e){error=errMsg(e)}finally{busy=false}}
 function pick(e){file=e.currentTarget.files?.[0]||null;pending=null;}
 async function upload(){if(busy||!o||!file||!allowed.includes(kind))return;busy=true;error='';try{
  if(file.size>50*1024*1024||file.size===0)throw Error('حجم الملف بين 1 بايت و 50 MB');
  if(!/\.(png|jpe?g|pdf|psd|ai|tiff?)$/i.test(file.name))throw Error('امتداد الملف غير مدعوم');
  if(kind==='issue'&&note.trim().length<3)throw Error('اكتب سبب التصحيح');
  if(!await confirmAction(labels[kind]+' · MD'+o.code+'؟'))return;
  const k=JSON.stringify([o.id,kind,note.trim(),file.name,file.size,file.lastModified]);
  if(pending?.k!==k){const id=crypto.randomUUID();const clean=file.name.replace(/[^a-zA-Z0-9._-]/g,'_').slice(-180);pending={k,id,path:$me.id+'/'+id+'/'+clean,uploaded:false};}
  if(!pending.uploaded){const {error:e}=await sb.storage.from('dtf-production-files').upload(pending.path,file,{upsert:false});if(e)throw e;pending.uploaded=true;}
  await rpc('dtf_nexus_file_register',{p_id:pending.id,p_order:o.id,p_path:pending.path,p_name:file.name,p_kind:kind,p_note:note.trim()});pending=null;file=null;note='';toast('تم حفظ نسخة الملف');liveTick.update(n=>n+1);await load();
 }catch(e){error=errMsg(e)}finally{busy=false}}
 async function download(f){try{const {data,error:e}=await sb.storage.from('dtf-production-files').createSignedUrl(f.path,120,{download:f.name});if(e)throw e;const a=document.createElement('a');a.href=data.signedUrl;a.download=f.name;a.rel='noopener';a.click()}catch(e){error=errMsg(e)}}
 async function removeFile(f){if(busy||!o)return;busy=true;error='';try{if(!await confirmAction('حذف «'+f.name+'» نهائياً من التخزين؟ لا يمكن استرجاعه.'))return;await purge(o.id,'dtf-production-files',[f.path]);await load();toast('حُذف الملف')}catch(e){error=errMsg(e)}finally{busy=false}}
 onMount(refresh);
</script>
<div class="card files" dir="rtl"><div class="row between wrap"><h3>نسخ ملفات الإنتاج</h3><button class="btn quiet sm" disabled={busy} on:click={refresh}>تحديث</button></div>
{#if error}<p class="notice red">{error}</p>{/if}
{#if !orderId}<input placeholder="رقم الطلبية" bind:value={search}/><select bind:value={selected} disabled={busy}><option value="">اختر الطلبية</option>{#each visible as r}<option value={r.id}>MD{r.code} {r.repair_pending?'· يحتاج تصحيحاً':''}</option>{/each}</select>{/if}
{#if o}<div class="row between"><b>MD{o.code}</b>{#if o.repair_pending}<span class="chip c-amber">في انتظار التصحيح</span>{/if}</div>
{#each o.files as f}<div class="row between wrap"><div style="min-width:0"><b>{labels[f.kind]}</b><div class="muted small" style="overflow-wrap:anywhere">{f.name}</div><div class="faint small">{f.note}</div></div>{#if f.deleted_at}<span class="faint small">حُذف الملف</span>{:else}<div class="row"><button class="btn quiet sm" on:click={()=>download(f)}>تنزيل</button>{#if canPurge(role,o.status)}<button class="btn danger sm" disabled={busy} on:click={()=>removeFile(f)}>حذف</button>{/if}</div>{/if}</div>{:else}<p class="muted small">لا توجد نسخة إنتاج محفوظة بعد.</p>{/each}
{#if allowed.length}<label>نوع النسخة<select bind:value={kind} disabled={busy}>{#each allowed as k}<option value={k}>{labels[k]}</option>{/each}</select></label><input type="file" accept=".png,.jpg,.jpeg,.pdf,.psd,.ai,.tif,.tiff" disabled={busy} on:change={pick}/><label>ملاحظة / سبب التصحيح<input bind:value={note} maxlength="450" disabled={busy}/></label><button class="btn" disabled={busy||!file||!kind||(kind==='issue'&&note.trim().length<3)} on:click={upload}>{pending?.uploaded?'إعادة تسجيل النسخة':'تحميل النسخة'}</button><p class="faint small">كل نسخة محفوظة مستقلة، مع رقم الطلبية نفسه. أقصى حجم 50 MB.</p>{/if}
{:else}<p class="muted">لا توجد طلبية متاحة.</p>{/if}</div>
<style>.files{display:grid;gap:10px;margin:12px 0}.files h3{margin:0}.files label{display:grid;gap:4px}.files input,.files select{max-width:100%;min-width:0}</style>