<script>
 import {onMount} from 'svelte';
 import {rpc,errMsg} from '../lib/sb.js';
 import {toast,liveTick} from '../lib/store.js';
 import {confirmAction,decimalText} from '../lib/smartInput.js';
 import NexusHeader from '../components/NexusHeader.svelte';
 import NexusMetric from '../components/NexusMetric.svelte';
 import Vaults from '../components/Vaults.svelte';
 import {me} from '../lib/store.js';
 let data={session:null,cash:[],closed:[],suppliers:[]},loaded=false,busy=false,error='',tab='cash',selected='',history=null,historyError='',seq=0;
 let opening='',counted='',closeNote='',moveKind='income',moveAmount='',moveNote='';
 let name='',phone='',supplierNote='',kind='film',qty='',length='',total='',paid='0',method='cash',purchaseNote='',payment='',payMethod='cash',payNote='';
 const requests={};
 const da=v=>Number(v||0).toLocaleString('fr-DZ',{minimumFractionDigits:2,maximumFractionDigits:2})+' دج';
 const dt=v=>v?new Date(v).toLocaleString('fr-DZ',{timeZone:'Africa/Algiers'}):'—';
 const num=(v,d=2)=>{const s=decimalText(v);return new RegExp('^\\d+(?:\\.\\d{1,'+d+'})?$').test(s)?Number(s):NaN;};
 const positive=v=>Number.isFinite(v)&&v>0;
 const nonnegative=v=>Number.isFinite(v)&&v>=0;
 const labels={income:'دخول نقدي',expense:'مصروف',supplier:'تسديد مورد',transfer_in:'تحويل داخلي وارد',transfer_out:'تحويل داخلي صادر',film:'فيلم',ink:'حبر',powder:'بودرة',other:'أخرى'};
 const methodLabels={cash:'نقداً',transfer:'تحويل',other:'أخرى'};
 $: current=data.suppliers.find(x=>x.id===selected);
 $: debt=data.suppliers.reduce((s,x)=>s+Number(x.debt),0);
 $: if(selected) loadHistory(selected);else{history=null;seq++;}
 function argsFor(fn,args){const k=JSON.stringify(args);if(requests[fn]?.k!==k)requests[fn]={k,id:crypto.randomUUID()};return {...args,p_request:requests[fn].id};}
 async function load(){const v=await rpc('dtf_nexus_finance_board');data=v;loaded=true;}
 async function loadHistory(id){const i=++seq;history=null;historyError='';try{const v=await rpc('dtf_nexus_supplier_history',{p_supplier:id});if(i===seq)history=v;}catch(e){if(i===seq)historyError=errMsg(e);}}
 async function refresh(){if(busy)return;busy=true;error='';try{await load();if(selected)await loadHistory(selected);}catch(e){error=errMsg(e);}finally{busy=false;}}
 async function act(fn,args,question,success,reset,request=true){
  if(busy||!loaded)return;busy=true;error='';
  try{if(!await confirmAction(question))return;
   const result=await rpc(fn,request?argsFor(fn,args):args);
   if(request)delete requests[fn];reset?.(result);toast(success);liveTick.update(n=>n+1);
   try{await load();if(selected)await loadHistory(selected);}catch(e){error='تم حفظ العملية، تعذّر تحديث العرض: '+errMsg(e);}
  }catch(e){error=errMsg(e);}finally{busy=false;}
 }
 function openCash(){const n=num(opening);if(!nonnegative(n))return;return act('dtf_nexus_cash_open',{p_opening:n},'فتح الصندوق برصيد فعلي '+da(n)+'؟','تم فتح الصندوق',()=>opening='');}
 function addMove(){const n=num(moveAmount);if(!positive(n)||moveNote.trim().length<3)return;return act('dtf_nexus_cash_move',{p_kind:moveKind,p_amount:n,p_note:moveNote.trim()},'تسجيل '+labels[moveKind]+' حقيقي بقيمة '+da(n)+'؟','تم تسجيل الحركة',()=>{moveAmount='';moveNote='';});}
 function closeCash(){const n=num(counted);if(!nonnegative(n)||!data.session)return;return act('dtf_nexus_cash_close',{p_session:data.session.id,p_counted:n,p_note:closeNote.trim()},'إغلاق الصندوق بعد جرد '+da(n)+'؟','تم إغلاق الصندوق',()=>{counted='';closeNote='';},false);}
 function saveSupplier(){if(name.trim().length<2)return;return act('dtf_nexus_supplier_save',{p_id:null,p_name:name.trim(),p_phone:phone.trim(),p_note:supplierNote.trim()},'إضافة المورد '+name.trim()+'؟','تم تسجيل المورد',id=>{selected=id;name='';phone='';supplierNote='';},false);}
 function buy(){const q=num(qty,3),l=num(length,3),t=num(total),a=num(paid);if(!current||!positive(q)||!positive(t)||!nonnegative(a)||a>t||purchaseNote.trim().length<3||(kind==='film'&&(!Number.isInteger(q)||!positive(l))))return;
 if(a>0&&method==='cash'&&!data.session){error='افتح الصندوق أولاً لتسجيل الدفع النقدي';return;}
 return act('dtf_nexus_supplier_purchase',{p_supplier:selected,p_kind:kind,p_qty:q,p_length:kind==='film'?l:null,p_total:t,p_paid:a,p_method:method,p_note:purchaseNote.trim()},'تسجيل شراء جديد بقيمة '+da(t)+'، مدفوع '+da(a)+'، دين '+da(t-a)+'؟ سيُضاف المخزون مرة واحدة.','تم حفظ الشراء',()=>{qty='';length='';total='';paid='0';purchaseNote='';});}
 function payDebt(){const n=num(payment);if(!current||!positive(n)||n>Number(current.debt)||payNote.trim().length<3)return;
 if(payMethod==='cash'&&!data.session){error='افتح الصندوق أولاً لتسجيل الدفع النقدي';return;}
 return act('dtf_nexus_supplier_pay',{p_supplier:selected,p_amount:n,p_method:payMethod,p_note:payNote.trim()},'تأكيد تسديد فعلي للمورد '+current.name+' بقيمة '+da(n)+'؟','تم تسجيل التسديد',()=>{payment='';payNote='';});}
 onMount(refresh);
</script>
<div class="nx" dir="rtl">
 <NexusHeader title="NEXUS FINANCE" sub="الصندوق · الموردون · المشتريات والديون" icon="coins" code="FINANCE"><button class="btn quiet" disabled={busy} on:click={refresh}>تحديث</button></NexusHeader>
 <div class="notice small">الصندوق يتابع الحركات اليدوية والمشتريات وتسديدات الموردين، وأجور العمال وتسديدات الاستقبال النقدية الجديدة. الأرصدة القديمة لا تُرحّل تلقائياً. لا تُعد تسجيل الحركات نفسها.</div>
 {#if error}<p class="notice red" role="alert">{error}</p>{/if}
 {#if !loaded&&busy}<div class="spinner"></div>{/if}
 {#if loaded}
 <div class="nx-metrics"><NexusMetric label="رصيد الصندوق المفتوح" value={data.session?da(data.session.balance):'مغلق'}/><NexusMetric label="ديون الموردين المسجلة" value={da(debt)}/><NexusMetric label="الموردون" value={String(data.suppliers.length)}/></div>
 <div class="nx-tabs"><button class:on={tab==='cash'} on:click={()=>tab='cash'} disabled={busy}>الصندوق</button><button class:on={tab==='suppliers'} on:click={()=>tab='suppliers'} disabled={busy}>الموردون</button>{#if $me?.role==='admin'}<button class:on={tab==='vaults'} on:click={()=>tab='vaults'} disabled={busy}>الخزنات</button>{/if}</div>
 {#if tab==='vaults'&&$me?.role==='admin'}<Vaults/>
 {:else if tab==='cash'}
  {#if !data.session}<div class="card finance-form"><h3>فتح الصندوق</h3><label>المبلغ النقدي الموجود فعلياً (دج)<input type="text" inputmode="decimal" bind:value={opening} disabled={busy}/></label><button class="btn ok" disabled={busy||!nonnegative(num(opening))} on:click={openCash}>فتح الصندوق</button></div>
  {:else}<div class="grid g2"><div class="card finance-form"><h3>تسجيل حركة نقدية</h3><label>النوع<select bind:value={moveKind} disabled={busy}><option value="income">دخول نقدي</option><option value="expense">مصروف نقدي</option></select></label><label>المبلغ (دج)<input type="text" inputmode="decimal" bind:value={moveAmount} disabled={busy}/></label><label>سبب الحركة<input bind:value={moveNote} maxlength="450" disabled={busy}/></label><button class="btn" disabled={busy||!positive(num(moveAmount))||moveNote.trim().length<3} on:click={addMove}>تسجيل</button></div>
  <div class="card finance-form"><h3>جرد وإغلاق الصندوق</h3><p>الافتتاح: {da(data.session.opening)} · الرصيد المتوقع: <b>{da(data.session.balance)}</b></p><label>المبلغ المعدود فعلياً<input type="text" inputmode="decimal" bind:value={counted} disabled={busy}/></label>{#if nonnegative(num(counted))}<p>الفرق: {da(num(counted)-Number(data.session.balance))}</p>{/if}<label>ملاحظة / سبب الفرق<input bind:value={closeNote} maxlength="450" disabled={busy}/></label><button class="btn quiet" disabled={busy||!nonnegative(num(counted))||(num(counted)!==Number(data.session.balance)&&closeNote.trim().length<3)} on:click={closeCash}>إغلاق الصندوق</button></div></div>
  <div class="card"><h3>آخر حركات الصندوق</h3><div class="nx-table"><table><thead><tr><th>الوقت</th><th>النوع</th><th>المبلغ</th><th>السبب</th></tr></thead><tbody>{#each data.cash as c}<tr><td>{dt(c.at)}</td><td>{labels[c.kind]}</td><td class={['income','transfer_in'].includes(c.kind)?'green':'red'}>{['income','transfer_in'].includes(c.kind)?'+':'−'}{da(c.amount)}</td><td>{c.note}</td></tr>{:else}<tr><td colspan="4">لا توجد حركات</td></tr>{/each}</tbody></table></div></div>{/if}
  <div class="card"><h3>سجل الإغلاقات</h3><div class="nx-table"><table><thead><tr><th>الإغلاق</th><th>المتوقع</th><th>المعدود</th><th>الفرق</th><th>السبب</th></tr></thead><tbody>{#each data.closed as s}<tr><td>{dt(s.closed_at)}</td><td>{da(s.expected)}</td><td>{da(s.counted)}</td><td>{da(Number(s.counted)-Number(s.expected))}</td><td>{s.close_note}</td></tr>{:else}<tr><td colspan="5">لا توجد إغلاقات</td></tr>{/each}</tbody></table></div></div>
 {:else}
 <div class="grid finance-grid"><div class="card finance-form"><h3>إضافة مورد</h3><label>الاسم<input bind:value={name} maxlength="160" disabled={busy}/></label><label>الهاتف<input type="tel" bind:value={phone} maxlength="80" disabled={busy}/></label><label>ملاحظة<input bind:value={supplierNote} maxlength="450" disabled={busy}/></label><button class="btn" disabled={busy||name.trim().length<2} on:click={saveSupplier}>إضافة</button><h3>الموردون</h3>{#each data.suppliers as s (s.id)}<button class="supplier" class:chosen={selected===s.id} disabled={busy} on:click={()=>selected=s.id}><b>{s.name}</b><span>{da(s.debt)}</span></button>{:else}<p class="muted">لا يوجد مورد مسجل</p>{/each}</div>
 <div class="finance-form">{#if current}<div class="card"><h2>{current.name}</h2><p>{current.phone||'—'} · الدين المتبقي <b class="red">{da(current.debt)}</b></p></div>
 <div class="card finance-form"><h3>شراء وإدخال المخزون</h3><label>المادة<select bind:value={kind} disabled={busy}><option value="film">رولوات الفيلم</option><option value="ink">الحبر (لتر)</option><option value="powder">البودرة (كغ)</option><option value="other">أخرى (دون إضافة للمخزون)</option></select></label><label>الكمية<input type="text" inputmode="decimal" bind:value={qty} disabled={busy}/></label>{#if kind==='film'}<label>طول الرولو بالمتر<input type="text" inputmode="decimal" bind:value={length} disabled={busy}/></label>{/if}<div class="grid g2"><label>الإجمالي<input type="text" inputmode="decimal" bind:value={total} disabled={busy}/></label><label>المدفوع<input type="text" inputmode="decimal" bind:value={paid} disabled={busy}/></label></div><label>طريقة الدفع<select bind:value={method} disabled={busy}>{#each Object.entries(methodLabels) as [k,v]}<option value={k}>{v}</option>{/each}</select></label><label>وصف / مرجع الفاتورة<input bind:value={purchaseNote} maxlength="450" disabled={busy}/></label><button class="btn ok" disabled={busy||!positive(num(qty,3))||!positive(num(total))||!nonnegative(num(paid))||num(paid)>num(total)||purchaseNote.trim().length<3||(kind==='film'&&(!Number.isInteger(num(qty,3))||!positive(num(length,3))))} on:click={buy}>تسجيل الشراء</button></div>
 <div class="card finance-form"><h3>تسديد الدين</h3><label>المبلغ<input type="text" inputmode="decimal" bind:value={payment} disabled={busy}/></label><label>طريقة الدفع<select bind:value={payMethod} disabled={busy}>{#each Object.entries(methodLabels) as [k,v]}<option value={k}>{v}</option>{/each}</select></label><label>السبب / المرجع<input bind:value={payNote} maxlength="450" disabled={busy}/></label><button class="btn" disabled={busy||!positive(num(payment))||num(payment)>Number(current.debt)||payNote.trim().length<3} on:click={payDebt}>تسجيل التسديد</button></div>
 <div class="card"><h3>سجل المورد</h3>{#if historyError}<p class="red">{historyError}</p>{/if}{#if history}<div class="nx-table"><table><thead><tr><th>التاريخ</th><th>العملية</th><th>القيمة</th><th>المدفوع</th><th>المرجع</th></tr></thead><tbody>{#each history.history as e}<tr><td>{dt(e.at)}</td><td>{e.type==='purchase'?'شراء '+labels[e.kind]:'تسديد'}</td><td>{da(e.total??e.amount)}</td><td>{da(e.paid??e.amount)}</td><td>{e.note}</td></tr>{:else}<tr><td colspan="5">لا توجد عمليات</td></tr>{/each}</tbody></table></div>{/if}</div>
 {:else}<div class="card empty">اختر مورداً لإدارة المشتريات والديون</div>{/if}</div></div>
 {/if}
 {/if}
</div>
<style>
.finance-form{display:grid;gap:12px;min-width:0}.finance-form h3{margin:0}.finance-form label{display:grid;gap:5px}.finance-form input,.finance-form select{width:100%;box-sizing:border-box}.finance-grid{grid-template-columns:minmax(230px,1fr) minmax(0,2fr)}.supplier{display:flex;justify-content:space-between;gap:12px;padding:12px;border:1px solid var(--line);border-radius:10px;text-align:right}.supplier.chosen{border-color:var(--accent2);background:var(--accent-soft)}@media(max-width:800px){.finance-grid{grid-template-columns:1fr}}
</style>