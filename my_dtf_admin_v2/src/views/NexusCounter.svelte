<script>
 import {onMount} from 'svelte';
 import {sb,q,rpc,errMsg,invokeAdmin} from '../lib/sb.js';
 import {toast,liveTick,openSheet,me} from '../lib/store.js';
 import {confirmAction,decimalText} from '../lib/smartInput.js';
 import NexusHeader from '../components/NexusHeader.svelte';
 import NexusMetric from '../components/NexusMetric.svelte';
 import OrderSheet from './OrderSheet.svelte';
 let clients=[],debts=[],client='',length='',note='',search='',busy=false,error='',selected='',amount='',method='cash',request=null,createRequest=null;
 let newClient=false, fullName='',phone='',email='',password='',showPassword=false,verified=false,clientSearch='',createdAccount='',lastOrder='',unit='m';
 $: visibleClients=clients.filter(c=>!clientSearch.trim()||[c.full_name,c.phone].some(v=>String(v||'').toLowerCase().includes(clientSearch.trim().toLowerCase()))||c.id===client);
 $: lengthCm=parse(length)*(unit==='m'?100:1);
 $: validAccount=fullName.trim().length>=2&&phone.replace(/\D/g,'').length>=9&&/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim())&&password.length>=12&&verified;
 function generatePassword(){password=Array.from(crypto.getRandomValues(new Uint8Array(24)),x=>x.toString(16).padStart(2,'0')).join('')+'!Aa1';showPassword=true;}
 function clearCredentials(){password='';showPassword=false;createdAccount='';}
 const da=v=>Number(v||0).toLocaleString('fr-DZ',{maximumFractionDigits:2})+' دج';
 const parse=v=>{const s=decimalText(v);return /^\d+(?:\.\d{1,2})?$/.test(s)?Number(s):NaN};
 $: filtered=debts.filter(o=>String(o.code).includes(search)||o.client.toLowerCase().includes(search.toLowerCase()));
 $: current=debts.find(o=>o.id===selected);
 async function load(){const [a,b]=await Promise.all([q(sb.from('dtf_profiles').select('id,full_name,phone').eq('role','client').eq('active',true).order('full_name').limit(1000)),rpc('dtf_nexus_client_debts')]);clients=a||[];debts=b||[];}
 async function refresh(){if(busy)return;busy=true;error='';try{await load()}catch(e){error=errMsg(e)}finally{busy=false}}
 async function create(){
 if(busy||!(lengthCm>0&&lengthCm<=100000)||(!newClient&&!client)||(newClient&&(!validAccount||$me?.role!=='admin')))return;
 busy=true;error='';lastOrder='';
 try{
 if(!await confirmAction('إنشاء طلبية طباعة للاستلام من الورشة بطول '+lengthCm+' سم؟'+(newClient?' سيتم إنشاء حساب زبون أيضاً.':'')))return;
 if(newClient){
 const account=await invokeAdmin({full_name:fullName.trim(),phone:phone.trim(),email:email.trim(),password,email_verified:verified},'dtf-nexus-counter-client');
 client=account.id;
 clients=[...clients,{id:client,full_name:fullName.trim(),phone:phone.trim()}].filter((c,i,a)=>a.findIndex(x=>x.id===c.id)===i);
 createdAccount=email.trim();newClient=false;verified=false;fullName='';phone='';email='';showPassword=false;
 }
 const args={p_client:client,p_length_cm:lengthCm,p_note:note.trim()};
 const k=JSON.stringify(args);
 if(createRequest?.k!==k)createRequest={k,id:crypto.randomUUID()};
 const id=await rpc('dtf_nexus_counter_create_v2',{...args,p_request:createRequest.id});
 createRequest=null;lastOrder=id;toast('تم إنشاء الطلبية');length='';note='';liveTick.update(n=>n+1);
 if(!createdAccount)openSheet(OrderSheet,{id});
 }catch(e){error=(createdAccount?'تم إنشاء الحساب. تحقق من الطلبية وأعد المحاولة دون إنشاء حساب جديد. ':'')+errMsg(e)}finally{busy=false}
 }
 async function pay(){const n=parse(amount);if(busy||!current||!(n>0)||n>Number(current.debt))return;busy=true;error='';try{if(!await confirmAction('تأكيد مبلغ مستلم فعلاً '+da(n)+' للطلبية MD'+current.code+'؟'))return;const k=JSON.stringify([selected,n,method]);if(request?.k!==k)request={k,id:crypto.randomUUID()};await rpc('dtf_nexus_pickup_payment',{p_request:request.id,p_order:selected,p_amount:n,p_method:method,p_deliver:false});request=null;amount='';toast('تم تسجيل التسديد');liveTick.update(n=>n+1);await load();}catch(e){error=errMsg(e)}finally{busy=false}}
 function receipt(o){const w=window.open('','_blank');if(!w){error='اسمح بفتح نافذة الطباعة';return}w.opener=null;w.document.body.dir='rtl';w.document.body.style.cssText='font-family:Arial;padding:20px;line-height:1.6';for(const [t,v] of [['h2','MY DTF · MD'+o.code],['p','الزبون: '+o.client],['p','المجموع: '+da(o.total)],['p','المبلغ المدفوع: '+da(o.paid)],['p','الباقي: '+da(o.debt)],['p','كشف حساب داخلي — ليس فاتورة ضريبية']]){const el=w.document.createElement(t);el.textContent=v;w.document.body.appendChild(el)}w.print()}
 onMount(refresh);
</script>
<div class="nx" dir="rtl"><NexusHeader title="NEXUS COUNTER" sub="الاستقبال · الطلبيات اليدوية · تسديد الديون" icon="orders" code="COUNTER"><button class="btn quiet" disabled={busy} on:click={refresh}>تحديث</button></NexusHeader>
{#if error}<p class="notice red">{error}</p>{/if}
<div class="nx-metrics"><NexusMetric label="الديون الظاهرة (حتى 500 طلبية)" value={da(debts.reduce((s,o)=>s+Number(o.debt),0))}/><NexusMetric label="طلبيات غير مسددة" value={String(debts.length)}/></div>
<div class="card form"><h3>طلبية يدوية للطباعة</h3><p class="muted">الطلبية تدخل نفس مسار التصميم والطباعة. السعر حسب إعدادات الزبون. لا تُنشأ خدمة توصيل.</p>
{#if $me?.role==='admin'}<div class="row wrap"><button class="btn {newClient?'quiet':''}" disabled={busy} on:click={()=>{newClient=false}}>زبون موجود</button><button class="btn {newClient?'':'quiet'}" disabled={busy||!!createdAccount} on:click={()=>{newClient=true;client=''}}>زبون جديد + حساب</button></div>{/if}
{#if newClient}
<label>الاسم الكامل<input bind:value={fullName} maxlength="120" disabled={busy} autocomplete="off"/></label>
<label>الهاتف<input dir="ltr" inputmode="tel" bind:value={phone} maxlength="30" disabled={busy} autocomplete="off"/></label>
<label>البريد الإلكتروني<input dir="ltr" type="email" bind:value={email} maxlength="254" disabled={busy} autocomplete="off"/></label>
<label>كلمة السر (12 حرفاً على الأقل)<input dir="ltr" type={showPassword?'text':'password'} value={password} on:input={e=>password=e.currentTarget.value} disabled={busy} autocomplete="new-password"/></label>
<div class="row wrap"><button class="btn quiet" disabled={busy} on:click={generatePassword}>توليد كلمة سر قوية</button><button class="btn quiet" disabled={busy} on:click={()=>showPassword=!showPassword}>{showPassword?'إخفاء':'إظهار'}</button></div>
<label class="check"><input type="checkbox" bind:checked={verified} disabled={busy}/> تأكدت من ملكية الزبون لهذا البريد وموافقته على إنشاء الحساب. سلّم كلمة السر للزبون مباشرة وبشكل آمن.</label>
{:else}
<label>البحث عن الزبون<input placeholder="الاسم أو الهاتف" bind:value={clientSearch} disabled={busy}/></label>
<label>الزبون الموجود<select bind:value={client} disabled={busy}><option value="">اختر الزبون</option>{#each visibleClients as c}<option value={c.id}>{c.full_name} · {c.phone||''}</option>{/each}</select></label>
{/if}
<div class="row"><label style="flex:1">طول التصميم<input inputmode="decimal" bind:value={length} disabled={busy}/></label><label>الوحدة<select bind:value={unit} disabled={busy}><option value="m">متر</option><option value="cm">سم</option></select></label></div>
<label>ملاحظة<textarea maxlength="450" bind:value={note} disabled={busy}></textarea></label>
<button class="btn" disabled={busy||!(lengthCm>0&&lengthCm<=100000)||(newClient?!validAccount:!client)} on:click={create}>{newClient?'إنشاء الحساب والطلبية':'إنشاء الطلبية'}</button>
{#if createdAccount}<div class="notice"><b>تم إنشاء حساب الزبون: {createdAccount}</b><p>سلّم بيانات الدخول مباشرة للزبون. لا يتم إرسال كلمة السر بالبريد.</p>{#if showPassword}<p class="ltr">{password}</p>{/if}<div class="row wrap"><button class="btn quiet" on:click={()=>showPassword=!showPassword}>{showPassword?'إخفاء كلمة السر':'إظهار كلمة السر'}</button><button class="btn quiet" on:click={clearCredentials}>تم التسليم — مسح كلمة السر</button></div></div>{/if}
{#if lastOrder}<button class="btn ok" on:click={()=>openSheet(OrderSheet,{id:lastOrder})}>فتح الطلبية</button>{/if}
</div>
<div class="card form"><h3>تسديد طلبية</h3><input placeholder="ابحث بالاسم أو الرقم" bind:value={search}/><div class="nx-table"><table><thead><tr><th>رقم</th><th>الزبون</th><th>الإجمالي</th><th>المدفوع</th><th>الدين</th><th></th></tr></thead><tbody>{#each filtered as o}<tr><td>MD{o.code}</td><td>{o.client}</td><td>{da(o.total)}</td><td>{da(o.paid)}</td><td>{da(o.debt)}</td><td><button class="btn quiet sm" disabled={busy} on:click={()=>{selected=o.id;amount=''}}>تسديد</button> <button class="btn quiet sm" on:click={()=>receipt(o)}>كشف</button></td></tr>{:else}<tr><td colspan="6">لا توجد ديون مطابقة</td></tr>{/each}</tbody></table></div>
{#if current}<p>MD{current.code} · المتبقي <b>{da(current.debt)}</b></p><label>المبلغ المستلم<input inputmode="decimal" bind:value={amount}/></label><label>طريقة الدفع<select bind:value={method}><option value="cash">نقداً</option><option value="transfer">تحويل</option><option value="other">أخرى</option></select></label><button class="btn ok" disabled={busy||!(parse(amount)>0)||parse(amount)>Number(current.debt)} on:click={pay}>تأكيد التسديد</button>{/if}</div></div>
<style>.form{display:grid;gap:12px}.form label{display:grid;gap:5px}.form input,.form select,.form textarea{width:100%;box-sizing:border-box}.form .check{display:flex;align-items:flex-start;gap:8px}.form .check input{width:auto}</style>