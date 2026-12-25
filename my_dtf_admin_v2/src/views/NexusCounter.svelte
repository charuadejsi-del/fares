<script>
 import {onMount,onDestroy} from 'svelte';
 import {sb,q,rpc,errMsg,invokeAdmin} from '../lib/sb.js';
 import {toast,liveTick,openSheet,me,settings} from '../lib/store.js';
 import {confirmAction,decimalText} from '../lib/smartInput.js';
 import NexusHeader from '../components/NexusHeader.svelte';
 import NexusMetric from '../components/NexusMetric.svelte';
 import OrderSheet from './OrderSheet.svelte';
 import {nest} from '../lib/nest.js';
 import FilmCanvas from '../components/FilmCanvas.svelte';
 let clients=[],debts=[],client='',length='',note='',search='',busy=false,error='',selected='',amount='',method='cash',request=null,createRequest=null;
 let guest=false,guestRequest=null,delivery='pickup',rates=[],communes=[],wilayaCode='',commune='',address='',shipName='',shipPhone='',shipLoading=false,shipSeq=0;
 let newClient=false, fullName='',phone='',email='',password='',showPassword=false,verified=false,clientSearch='',createdAccount='',lastOrder='',unit='m';
 $: visibleClients=clients.filter(c=>!clientSearch.trim()||[c.full_name,c.phone].some(v=>String(v||'').toLowerCase().includes(clientSearch.trim().toLowerCase()))||c.id===client);
 let serviceConfigs=[];
 let route='photos',designers=[],printers=[],designerId='',printerId='',readyFile=null,readyPending=null,resume=null,readyInput;
 let guests=[],guestSearch='',promoting='',qaEmail='',qaPassword='',qaVerified=false,qaShow=false,qaDone='';
 const READY_RE=/\.(png|jpe?g|pdf|psd|ai|tiff?)$/i,READY_MAX=500*1024*1024;
 $: routeValid=route==='ready'?!!readyFile&&!photos.length:(!photos.length||!!designerId);
 $: visibleGuests=guests.filter(g=>!guestSearch.trim()||[g.full_name,g.phone].some(v=>String(v||'').toLowerCase().includes(guestSearch.trim().toLowerCase())));
 $: qaValid=/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(qaEmail.trim())&&qaPassword.length>=12&&qaVerified;
 let service='dtf',photos=[],photoDraft=null,uploadProgress='',fileInput;
 const mimeExt={'image/png':'png','image/jpeg':'jpg','image/webp':'webp'};
 $: items=photos.map(p=>({id:p.id,width_cm:parse(p.w),height_cm:parse(p.h),quantity:parse(p.qty)}));
 $: copies=items.reduce((n,i)=>n+(Number.isFinite(i.quantity)?i.quantity:0),0);
 $: photoValid=items.length>0&&copies<=2000&&items.every(i=>i.width_cm>0&&i.width_cm<=9999&&i.height_cm>0&&i.height_cm<=9999&&Number.isInteger(i.quantity)&&i.quantity>=1&&i.quantity<=1000);
 $: serviceCfg=service==='dtf'?$settings:serviceConfigs.find(r=>r.id===service);
 $: film=photoValid&&serviceCfg&&+serviceCfg.film_width_cm>0?nest(items,+serviceCfg.film_width_cm,+serviceCfg.gap_cm||0,serviceCfg.allow_rotation!==false):null;
 $: imgMeta=Object.fromEntries(photos.map((p,i)=>[p.id,{url:p.url,index:i}]));
 $: lengthCm=photos.length?film&&!film.error?Math.ceil(film.length*100-1e-8)/100:NaN:parse(length)*(unit==='m'?100:1);
 $: chosen=clients.find(c=>c.id===client);
 $: preview=serviceCfg&&lengthCm>0&&+serviceCfg.price_per_meter>0&&serviceCfg.min_order_amount!=null?makeQuote(lengthCm,serviceCfg,service==='dtf'&&!newClient&&!guest?chosen?.special_price:null):null;
 function makeQuote(cm,cfg,special){let m=cm/100;const step=+cfg.meter_rounding_step;if(step>0)m=Math.ceil(m/step-1e-9)*step;const tier=[...(cfg.price_tiers||[])].sort((a,b)=>+b.min_m-+a.min_m).find(t=>+t.min_m<=m+1e-9);const ppm=+(special??tier?.price??cfg.price_per_meter);return {m:Math.round(m*1000)/1000,ppm,total:Math.round(Math.max(m*ppm,+cfg.min_order_amount))};}
 function pickFiles(files){error='';for(const file of Array.from(files||[])){if(photos.length>=40){error='40 صورة كحد أقصى';break;}if(!mimeExt[file.type]||!file.size||file.size>41943040){error='PNG / JPG / WEBP — 40 MB maximum par image';continue;}const p={id:crypto.randomUUID(),file,url:URL.createObjectURL(file),w:'',h:'',qty:'1',ratio:0,lock:true};photos=[...photos,p];const im=new Image();im.onload=()=>{if(!photos.includes(p))return;p.ratio=im.naturalHeight/im.naturalWidth;if(!p.w&&!p.h){p.w='10';p.h=String(Math.max(.01,Math.round(1000*p.ratio)/100));}photos=[...photos];};im.onerror=()=>{removePhoto(p);error='صورة غير صالحة';};im.src=p.url;}}
 function editPhoto(p,key,value){p[key]=value;const v=parse(value);if(p.lock&&p.ratio>0&&v>0){if(key==='w')p.h=String(Math.max(.01,Math.round(v*p.ratio*100)/100));if(key==='h')p.w=String(Math.max(.01,Math.round(v/p.ratio*100)/100));}photos=[...photos];}
 function removePhoto(p){URL.revokeObjectURL(p.url);photos=photos.filter(x=>x!==p);}
 function clearPhotos(){photos.forEach(p=>URL.revokeObjectURL(p.url));photos=[];photoDraft=null;}
 onDestroy(()=>photos.forEach(p=>URL.revokeObjectURL(p.url)));
 async function createWithPhotos(ship){
 const key=JSON.stringify([client,lengthCm,note.trim(),items,ship]);
 if(photoDraft?.key!==key)photoDraft={key,id:crypto.randomUUID(),uploaded:new Set()};
 const d=photoDraft;
 const manifest=[];
 for(let i=0;i<photos.length;i++){const p=photos[i],it=items[i],name='counter_'+p.id+'.'+mimeExt[p.file.type],prefix=client+'/'+d.id,path=prefix+'/'+name;
 uploadProgress=(i+1)+' / '+photos.length;
 if(!d.uploaded.has(path)){const {error:e}=await sb.storage.from('dtf-images').upload(path,p.file,{upsert:false,contentType:p.file.type});
 if(e){const {data:list,error:le}=await sb.storage.from('dtf-images').list(prefix,{search:name,limit:20});if(le||!list?.some(x=>x.name===name&&Number(x.metadata?.size)===p.file.size))throw e;}d.uploaded.add(path);}
 manifest.push({storage_path:path,width_cm:it.width_cm,height_cm:it.height_cm,quantity:it.quantity});}
 return await rpc('dtf_nexus_counter_fulfillment',{p_request:d.id,p_client:client,p_length_cm:lengthCm,p_note:note.trim(),p_images:manifest,p_delivery:ship});
 }

 $: guestValid=fullName.trim().length>=2&&validPhone(phone);
 $: rate=rates.find(r=>String(r.wilaya_code)===String(wilayaCode));
 $: deliveryFee=delivery==='pickup'?0:rate?(delivery==='home'?rate.home:rate.desk):null;
 $: availableCommunes=communes.filter(c=>delivery!=='stopdesk'||c.has_desk);
 $: recipient=shipName.trim()||((newClient||guest)?fullName.trim():chosen?.full_name||'');
 $: recipientPhone=shipPhone.trim()||((newClient||guest)?phone.trim():chosen?.phone||'');
 $: deliveryValid=delivery==='pickup'||(!shipLoading&&rate&&deliveryFee!=null&&availableCommunes.some(c=>c.name===commune)&&recipient.trim().length>=2&&validPhone(recipientPhone)&&(delivery==='stopdesk'||address.trim()));
 function validPhone(v){return /^(0|\+213|00213|213)[567]\d{8}$/.test(String(v||'').replace(/[\s().-]/g,''));}
 $: missing=[service!=='dtf'&&'نوع الطباعة DTF',(newClient?!validAccount:guest?!guestValid:!client)&&(newClient?'بيانات الحساب الجديد':guest?'الاسم والهاتف الصحيح':'اختيار الزبون'),!deliveryValid&&'معلومات التوصيل',route==='ready'&&!readyFile&&'الملف الجاهز',route!=='ready'&&photos.length>0&&!designerId&&'اختيار المصمم',!(lengthCm>0&&lengthCm<=100000)&&(photos.length?'مقاسات الصور':'طول التصميم')].filter(Boolean);
 function chooseMode(m){newClient=m==='new';guest=m==='guest';client='';shipName='';shipPhone='';if(!guest)guestRequest=null;}
 function resetDelivery(){delivery='pickup';wilayaCode='';commune='';communes=[];address='';shipName='';shipPhone='';shipSeq++;shipLoading=false;}
 async function loadRates(){rates=await q(sb.from('dtf_ship_rates').select('wilaya_code,name,home,desk,carrier').eq('carrier','dhd').order('wilaya_code'))||[];}
 async function loadCommunes(){const seq=++shipSeq;commune='';communes=[];if(!wilayaCode){shipLoading=false;return;}shipLoading=true;try{const rows=await q(sb.from('dtf_ship_communes').select('name,has_desk').eq('carrier','dhd').eq('wilaya_code',Number(wilayaCode)).order('name'));if(seq===shipSeq)communes=rows||[];}catch(e){if(seq===shipSeq)error=errMsg(e);}finally{if(seq===shipSeq)shipLoading=false;}}
 function deliveryPayload(){return delivery==='pickup'?{mode:'pickup'}:{mode:delivery,carrier:'dhd',wilaya_code:Number(wilayaCode),commune,address:delivery==='home'?address.trim():'',name:recipient,phone:recipientPhone};}
 $: validAccount=fullName.trim().length>=2&&phone.replace(/\D/g,'').length>=9&&/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim())&&password.length>=12&&verified;
 function generatePassword(){password=Array.from(crypto.getRandomValues(new Uint8Array(24)),x=>x.toString(16).padStart(2,'0')).join('')+'!Aa1';showPassword=true;}
 function clearCredentials(){password='';showPassword=false;createdAccount='';}
 const da=v=>Number(v||0).toLocaleString('fr-DZ',{maximumFractionDigits:2})+' دج';
 const parse=v=>{const s=decimalText(v);return /^\d+(?:\.\d{1,2})?$/.test(s)?Number(s):NaN};
 $: filtered=debts.filter(o=>String(o.code).includes(search)||o.client.toLowerCase().includes(search.toLowerCase()));
 $: current=debts.find(o=>o.id===selected);
 async function load(){const [a,b,g,st]=await Promise.all([q(sb.from('dtf_profiles').select('id,full_name,phone,special_price').eq('role','client').eq('active',true).eq('is_guest',false).order('full_name').limit(1000)),rpc('dtf_nexus_client_debts'),rpc('dtf_nexus_counter_guests'),q(sb.from('dtf_profiles').select('id,full_name,role').in('role',['designer','printer']).eq('active',true).eq('is_guest',false).order('full_name'))]);clients=a||[];debts=b||[];guests=g||[];designers=(st||[]).filter(x=>x.role==='designer');printers=(st||[]).filter(x=>x.role==='printer');if(designerId&&!designers.some(x=>x.id===designerId))designerId='';if(printerId&&!printers.some(x=>x.id===printerId))printerId='';}
 function pickReady(e){const f=e.currentTarget.files?.[0]||null;e.currentTarget.value='';error='';readyPending=null;if(!f){readyFile=null;return;}if(!READY_RE.test(f.name)){error='الصيغ المقبولة: PDF · AI · PNG · TIFF · PSD';return;}if(!f.size||f.size>READY_MAX){error='حجم الملف بين 1 بايت و 500 MB';return;}readyFile=f;}
 async function routeOrder(id){
  if(route==='ready'){
   const f=readyFile;if(!f)throw Error('الملف الجاهز غير محدد');
   if(!readyPending||readyPending.order!==id){const fid=crypto.randomUUID();const clean=f.name.replace(/[^a-zA-Z0-9._-]/g,'_').slice(-180);readyPending={order:id,id:fid,path:$me.id+'/'+fid+'/'+clean,uploaded:false,registered:false};}
   if(!readyPending.uploaded){uploadProgress='رفع الملف الجاهز… ('+Math.ceil(f.size/1048576)+' MB)';const {error:e}=await sb.storage.from('dtf-production-files').upload(readyPending.path,f,{upsert:false});if(e)throw e;readyPending.uploaded=true;}
   if(!readyPending.registered){await rpc('dtf_nexus_file_register',{p_id:readyPending.id,p_order:id,p_path:readyPending.path,p_name:f.name,p_kind:'source',p_note:note.trim()});readyPending.registered=true;}
   await rpc('dtf_nexus_counter_ready',{p_order:id,p_printer:printerId||null});
  }else if(designerId){await rpc('dtf_assign_designer',{p_order:id,p_designer:designerId});}
 }
 async function finishRoute(){if(busy||!resume)return;busy=true;error='';try{await routeOrder(resume.id);lastOrder=resume.id;resume=null;readyFile=null;readyPending=null;designerId='';printerId='';toast('اكتمل توجيه الطلبية');liveTick.update(n=>n+1);}catch(e){error='لم يكتمل التوجيه، الطلبية موجودة: '+errMsg(e)}finally{busy=false;uploadProgress=''}}
 function qaGenerate(){qaPassword=Array.from(crypto.getRandomValues(new Uint8Array(24)),x=>x.toString(16).padStart(2,'0')).join('')+'!Aa1';qaShow=true;}
 function qaClear(){qaPassword='';qaShow=false;qaDone='';qaEmail='';qaVerified=false;}
 async function quickAccount(g){if(busy||!qaValid||$me?.role!=='admin')return;busy=true;error='';try{if(!await confirmAction('إنشاء حساب للزبون '+g.full_name+'؟ سيتحول من زبون عابر إلى زبون بحساب وتبقى طلباته.'))return;await invokeAdmin({promote_id:g.id,email:qaEmail.trim(),password:qaPassword,email_verified:true},'dtf-nexus-counter-client');qaDone=qaEmail.trim();promoting='';toast('تم إنشاء الحساب');await load();}catch(e){error=errMsg(e)}finally{busy=false}}
 async function refresh(){if(busy)return;busy=true;error='';try{await Promise.all([load(),loadRates()])}catch(e){error=errMsg(e)}finally{busy=false}}
 async function create(){
 if(busy||service!=='dtf'||!(lengthCm>0&&lengthCm<=100000)||(photos.length&&$me?.role!=='admin')||(!newClient&&!guest&&!client)||(newClient&&(!validAccount||$me?.role!=='admin'))||(guest&&!guestValid)||!deliveryValid||!routeValid||resume)return;
 busy=true;error='';lastOrder='';
 try{
 const ship=deliveryPayload();
 if(!await confirmAction('إنشاء طلبية طباعة بطول '+lengthCm+' سم — '+(delivery==='pickup'?'استلام في الورشة':delivery==='home'?'توصيل إلى المنزل':'استلام من مكتب التوصيل')+'؟'+(newClient?' سيتم إنشاء حساب زبون أيضاً.':'')))return;
 if(guest){const k=JSON.stringify([fullName.trim(),phone.trim()]);if(guestRequest?.k!==k)guestRequest={k,id:crypto.randomUUID()};client=await rpc('dtf_nexus_counter_guest',{p_id:guestRequest.id,p_name:fullName.trim(),p_phone:phone.trim()});}
 if(newClient){
 const account=await invokeAdmin({full_name:fullName.trim(),phone:phone.trim(),email:email.trim(),password,email_verified:verified},'dtf-nexus-counter-client');
 client=account.id;
 clients=[...clients,{id:client,full_name:fullName.trim(),phone:phone.trim()}].filter((c,i,a)=>a.findIndex(x=>x.id===c.id)===i);
 createdAccount=email.trim();newClient=false;verified=false;fullName='';phone='';email='';showPassword=false;
 }
 const args={p_client:client,p_length_cm:lengthCm,p_note:note.trim(),p_images:null,p_delivery:ship};
 const k=JSON.stringify(args);
 if(createRequest?.k!==k)createRequest={k,id:crypto.randomUUID()};
 const id=photos.length?await createWithPhotos(ship):await rpc('dtf_nexus_counter_fulfillment',{...args,p_request:createRequest.id});
 createRequest=null;clearPhotos();if(guest){guest=false;guestRequest=null;client='';fullName='';phone='';}resetDelivery();lastOrder=id;length='';liveTick.update(n=>n+1);
 resume={id};
 try{await routeOrder(id);}catch(e){error='أُنشئت الطلبية لكن لم يكتمل توجيهها: '+errMsg(e);return;}
 resume=null;readyFile=null;readyPending=null;designerId='';printerId='';note='';toast('تم إنشاء الطلبية');
 if(!createdAccount)openSheet(OrderSheet,{id});
 }catch(e){error=(createdAccount?'تم إنشاء الحساب. تحقق من الطلبية وأعد المحاولة دون إنشاء حساب جديد. ':'')+errMsg(e)}finally{busy=false;uploadProgress=''}
 }
 async function pay(){const n=parse(amount);if(busy||!current||!(n>0)||n>Number(current.debt))return;busy=true;error='';try{if(!await confirmAction('تأكيد مبلغ مستلم فعلاً '+da(n)+' للطلبية MD'+current.code+'؟'))return;const k=JSON.stringify([selected,n,method]);if(request?.k!==k)request={k,id:crypto.randomUUID()};await rpc('dtf_nexus_pickup_payment',{p_request:request.id,p_order:selected,p_amount:n,p_method:method,p_deliver:false});request=null;amount='';toast('تم تسجيل التسديد');liveTick.update(n=>n+1);await load();}catch(e){error=errMsg(e)}finally{busy=false}}
 function receipt(o){const w=window.open('','_blank');if(!w){error='اسمح بفتح نافذة الطباعة';return}w.opener=null;w.document.body.dir='rtl';w.document.body.style.cssText='font-family:Arial;padding:20px;line-height:1.6';for(const [t,v] of [['h2','MY DTF · MD'+o.code],['p','الزبون: '+o.client],['p','المجموع: '+da(o.total)],['p','المبلغ المدفوع: '+da(o.paid)],['p','الباقي: '+da(o.debt)],['p','كشف حساب داخلي — ليس فاتورة ضريبية']]){const el=w.document.createElement(t);el.textContent=v;w.document.body.appendChild(el)}w.print()}
 onMount(async()=>{await refresh();if($me?.role==='admin'){try{serviceConfigs=await q(sb.from('dtf_print_service_config').select('*').order('name'))||[];}catch(e){error=errMsg(e);}}});
</script>
<div class="nx" dir="rtl"><NexusHeader title="NEXUS COUNTER" sub="الاستقبال · الطلبيات اليدوية · تسديد الديون" icon="orders" code="COUNTER"><button class="btn quiet" disabled={busy} on:click={refresh}>تحديث</button></NexusHeader>
{#if error}<p class="notice red">{error}</p>{/if}
<div class="nx-metrics"><NexusMetric label="الديون الظاهرة (حتى 500 طلبية)" value={da(debts.reduce((s,o)=>s+Number(o.debt),0))}/><NexusMetric label="طلبيات غير مسددة" value={String(debts.length)}/></div>
<div class="card form"><h3>NEXUS ORDER CENTER · طلبية يدوية للطباعة</h3><div class="section-title">01 · الزبون</div><p class="muted">الطلبية تدخل نفس مسار التصميم والطباعة. اختر حساب الزبون أو طلبية بدون حساب، ثم طريقة الاستلام.</p>
<div class="row wrap"><button class="btn {newClient||guest?'quiet':''}" disabled={busy} on:click={()=>chooseMode('existing')}>زبون لديه حساب</button>{#if $me?.role==='admin'}<button class="btn {newClient?'':'quiet'}" disabled={busy||!!createdAccount} on:click={()=>chooseMode('new')}>زبون جديد + حساب</button>{/if}<button class="btn {guest?'':'quiet'}" disabled={busy} on:click={()=>chooseMode('guest')}>زبون بدون حساب</button></div>
{#if newClient||guest}
<label>الاسم الكامل<input bind:value={fullName} maxlength="120" disabled={busy} autocomplete="off"/></label>
<label>الهاتف<input dir="ltr" inputmode="tel" bind:value={phone} maxlength="30" disabled={busy} autocomplete="off"/></label>
{#if newClient}<label>البريد الإلكتروني<input dir="ltr" type="email" bind:value={email} maxlength="254" disabled={busy} autocomplete="off"/></label>
<label>كلمة السر (12 حرفاً على الأقل)<input dir="ltr" type={showPassword?'text':'password'} value={password} on:input={e=>password=e.currentTarget.value} disabled={busy} autocomplete="new-password"/></label>
<div class="row wrap"><button class="btn quiet" disabled={busy} on:click={generatePassword}>توليد كلمة سر قوية</button><button class="btn quiet" disabled={busy} on:click={()=>showPassword=!showPassword}>{showPassword?'إخفاء':'إظهار'}</button></div>
<label class="check"><input type="checkbox" bind:checked={verified} disabled={busy}/> تأكدت من ملكية الزبون لهذا البريد وموافقته على إنشاء الحساب. سلّم كلمة السر للزبون مباشرة وبشكل آمن.</label>{:else}<p class="muted">يُحفظ الاسم والهاتف فقط دون إنشاء حساب دخول.</p>{/if}
{:else}
<label>البحث عن الزبون<input placeholder="الاسم أو الهاتف" bind:value={clientSearch} disabled={busy}/></label>
<label>الزبون الموجود<select bind:value={client} disabled={busy}><option value="">اختر الزبون</option>{#each visibleClients as c}<option value={c.id}>{c.full_name} · {c.phone||''}</option>{/each}</select></label>
{/if}
<div class="section-title">طريقة الاستلام</div>
<div class="row wrap">{#each [['pickup','استلام في الورشة'],['home','توصيل إلى المنزل'],['stopdesk','استلام من مكتب التوصيل']] as m}<button class="btn {delivery===m[0]?'':'quiet'}" disabled={busy} on:click={()=>{delivery=m[0];if(!availableCommunes.some(c=>c.name===commune))commune='';}}>{m[1]}</button>{/each}</div>
{#if delivery!=='pickup'}
<label>اسم المستلم<input bind:value={shipName} placeholder={recipient} maxlength="120" disabled={busy}/></label>
<label>هاتف المستلم<input bind:value={shipPhone} placeholder={recipientPhone} inputmode="tel" dir="ltr" disabled={busy}/></label>
<label>الولاية<select bind:value={wilayaCode} on:change={loadCommunes} disabled={busy}><option value="">اختر الولاية</option>{#each rates as r}<option value={String(r.wilaya_code)}>{r.wilaya_code} · {r.name}</option>{/each}</select></label>
<label>البلدية<select bind:value={commune} disabled={busy||shipLoading||!wilayaCode}><option value="">{shipLoading?'تحميل…':'اختر البلدية'}</option>{#each availableCommunes as c}<option value={c.name}>{c.name}</option>{/each}</select></label>
{#if delivery==='home'}<label>العنوان الكامل<input bind:value={address} maxlength="250" disabled={busy}/></label>{/if}
<p>{deliveryFee==null?'اختر ولاية ذات تعريفة توصيل متاحة':'مصاريف التوصيل: '+da(deliveryFee)}</p>
{:else}<p class="muted">استلام في الورشة — دون مصاريف التوصيل.</p>{/if}
<div class="section-title">02 · نوع الطباعة</div>
<div class="service-grid"><button class:active={service==='dtf'} disabled={busy} on:click={()=>service='dtf'}><b>DTF</b><small>الطباعة على النسيج</small></button>{#each serviceConfigs as cfg (cfg.id)}<button class:active={service===cfg.id} disabled={busy} on:click={()=>service=cfg.id}><b>{cfg.name}</b><small>{cfg.price_per_meter==null?'السعر غير محدد':cfg.price_per_meter+' دج / م'}</small></button>{/each}</div>
{#if service!=='dtf'}<div class="notice">معاينة المقاسات والسعر فقط. تفعيل الطلبية يتطلب ربط مسار الإنتاج. <a href="#settings">إعدادات الخدمات</a></div>{/if}
<div class="section-title">03 · نوع الطلب والتوجيه</div>
<div class="row wrap"><button class="btn {route==='photos'?'':'quiet'}" disabled={busy||!!resume} on:click={()=>{route='photos';readyFile=null;readyPending=null}}>صور للتحضير ← المصمم</button><button class="btn {route==='ready'?'':'quiet'}" disabled={busy||!!resume} on:click={()=>{route='ready';clearPhotos()}}>ملف جاهز ← عامل الآلة</button></div>
{#if route==='photos'}<label>المصمم (إلزامي عند إضافة صور)<select bind:value={designerId} disabled={busy||!!resume}><option value="">اختر المصمم</option>{#each designers as d}<option value={d.id}>{d.full_name}</option>{/each}</select></label>
{:else}<label>عامل الآلة (اختياري)<select bind:value={printerId} disabled={busy||!!resume}><option value="">أول عامل متاح</option>{#each printers as d}<option value={d.id}>{d.full_name}</option>{/each}</select></label>
<input bind:this={readyInput} type="file" accept=".pdf,.ai,.png,.tif,.tiff,.psd" hidden on:change={pickReady}/>
<button class="upload-zone" disabled={busy||!!resume} on:click={()=>readyInput.click()}><strong>{readyFile?readyFile.name:'＋ اختيار الملف الجاهز'}</strong><small>PDF · AI · PNG · TIFF · PSD | {readyFile?Math.ceil(readyFile.size/1048576)+' MB · ':''}حتى 500 MB</small></button>{#if readyFile}<div class="row between wrap"><span class="muted small" style="overflow-wrap:anywhere;min-width:0">{readyFile.name}</span><button class="btn danger sm" disabled={busy||!!resume} on:click={()=>{readyFile=null;readyPending=null;}}>حذف الملف</button></div>{/if}
<p class="muted">يدخل الملف مباشرة إلى طابور الطباعة. أدخل طول التصميم أدناه.</p>{/if}
{#if route==='photos'&&$me?.role==='admin'}<div class="section-title">04 · صور الزبون والمقاسات</div>
<input bind:this={fileInput} type="file" accept="image/png,image/jpeg,image/webp" multiple hidden on:change={e=>{pickFiles(e.currentTarget.files);e.currentTarget.value=''}}/>
<button class="upload-zone" disabled={busy} on:click={()=>fileInput.click()} on:dragover|preventDefault on:drop|preventDefault={e=>{if(!busy)pickFiles(e.dataTransfer.files)}}><strong>＋ إضافة عدة صور / سحب وإفلات</strong><small>PNG · JPG · WEBP | 40 MB / image · 40 images</small></button>
{#each photos as p,i (p.id)}<div class="photo-card"><img src={p.url} alt=""/><div class="photo-info"><div class="row between"><b class="filename">{i+1}. {p.file.name}</b><button class="btn quiet sm" disabled={busy} on:click={()=>removePhoto(p)}>حذف</button></div><div class="photo-fields"><label>العرض (سم)<input inputmode="decimal" value={p.w} disabled={busy} on:input={e=>editPhoto(p,'w',e.currentTarget.value)}/></label><label>الطول (سم)<input inputmode="decimal" value={p.h} disabled={busy} on:input={e=>editPhoto(p,'h',e.currentTarget.value)}/></label><label>الكمية<input inputmode="numeric" value={p.qty} disabled={busy} on:input={e=>editPhoto(p,'qty',e.currentTarget.value)}/></label></div><label class="check"><input type="checkbox" bind:checked={p.lock} disabled={busy}/> الحفاظ على النسبة</label></div></div>{/each}
{#if photos.length&&!photoValid}<p class="red">تحقق من المقاسات والكميات (2000 نسخة كحد أقصى).</p>{:else if film?.error}<p class="red">إحدى الصور أعرض من الفيلم.</p>{:else if film&&film.length}<div class="film-preview"><div class="row between"><b>ترتيب الصور على الفيلم</b><span>{photos.length} صور · {copies} نسخة</span></div><FilmCanvas result={film} images={imgMeta} height={250}/></div>{/if}
{/if}
{#if !photos.length}<div class="row"><label style="flex:1">طول التصميم<input inputmode="decimal" bind:value={length} disabled={busy}/></label><label>الوحدة<select bind:value={unit} disabled={busy}><option value="m">متر</option><option value="cm">سم</option></select></label></div>{/if}
{#if preview}<div class="price-panel"><div><small>الأمتار المحسوبة</small><b>{preview.m} m</b></div><div><small>سعر المتر</small><b>{da(preview.ppm)}</b></div><div><small>المجموع التقديري مع التوصيل</small><strong>{deliveryFee==null?'—':da(preview.total+Number(deliveryFee))}</strong></div><p>{service==='dtf'?'السعر النهائي يحسب في الخادم حسب تعريفة الزبون.':'معاينة حسب سعر الخدمة المسجل؛ لا يمكن حفظ الطلبية بعد.'}</p></div>{/if}
{#if uploadProgress}<p>رفع الصور: {uploadProgress}</p>{/if}
<label>ملاحظة<textarea maxlength="450" bind:value={note} disabled={busy}></textarea></label>
{#if missing.length&&!busy&&!resume}<p class="muted small">لتفعيل الزر أكمل: {missing.join(' · ')}</p>{/if}{#if error}<p class="notice red">{error}</p>{/if}
<button class="btn" disabled={busy||service!=='dtf'||!(lengthCm>0&&lengthCm<=100000)||(newClient?!validAccount:guest?!guestValid:!client)||!deliveryValid||!routeValid||!!resume} on:click={create}>{newClient?'إنشاء الحساب والطلبية':'إنشاء الطلبية'}</button>
{#if resume}<div class="notice red"><p>الطلبية أُنشئت لكن التوجيه لم يكتمل (لا حاجة لإعادة إدخال شيء).</p><button class="btn" disabled={busy} on:click={finishRoute}>إعادة محاولة التوجيه</button></div>{/if}
{#if createdAccount}<div class="notice"><b>تم إنشاء حساب الزبون: {createdAccount}</b><p>سلّم بيانات الدخول مباشرة للزبون. لا يتم إرسال كلمة السر بالبريد.</p>{#if showPassword}<p class="ltr">{password}</p>{/if}<div class="row wrap"><button class="btn quiet" on:click={()=>showPassword=!showPassword}>{showPassword?'إخفاء كلمة السر':'إظهار كلمة السر'}</button><button class="btn quiet" on:click={clearCredentials}>تم التسليم — مسح كلمة السر</button></div></div>{/if}
{#if lastOrder}<button class="btn ok" on:click={()=>openSheet(OrderSheet,{id:lastOrder})}>فتح الطلبية</button>{/if}
</div>
{#if $me?.role==='admin'}<div class="card form"><h3>الزبائن العابرون · حساب سريع</h3><input placeholder="الاسم أو الهاتف" bind:value={guestSearch}/>
{#if qaDone}<div class="notice"><b>تم إنشاء الحساب: {qaDone}</b><p>سلّم بيانات الدخول مباشرة للزبون. لا يتم إرسال كلمة السر بالبريد.</p>{#if qaShow}<p class="ltr">{qaPassword}</p>{/if}<div class="row wrap"><button class="btn quiet" on:click={()=>qaShow=!qaShow}>{qaShow?'إخفاء كلمة السر':'إظهار كلمة السر'}</button><button class="btn quiet" on:click={qaClear}>تم التسليم — مسح كلمة السر</button></div></div>{/if}
<div class="nx-table"><table><thead><tr><th>الاسم</th><th>الهاتف</th><th>الطلبيات</th><th></th></tr></thead><tbody>{#each visibleGuests as g (g.id)}<tr><td>{g.full_name}</td><td dir="ltr">{g.phone}</td><td>{g.orders}</td><td><button class="btn quiet sm" disabled={busy} on:click={()=>{const o=promoting===g.id;qaClear();promoting=o?'':g.id}}>حساب سريع</button></td></tr>
{#if promoting===g.id}<tr><td colspan="4"><div class="form"><label>البريد الإلكتروني<input dir="ltr" type="email" bind:value={qaEmail} maxlength="254" disabled={busy} autocomplete="off"/></label><label>كلمة السر (12 حرفاً على الأقل)<input dir="ltr" type={qaShow?'text':'password'} value={qaPassword} on:input={e=>qaPassword=e.currentTarget.value} disabled={busy} autocomplete="new-password"/></label><div class="row wrap"><button class="btn quiet" disabled={busy} on:click={qaGenerate}>توليد كلمة سر قوية</button><button class="btn quiet" disabled={busy} on:click={()=>qaShow=!qaShow}>{qaShow?'إخفاء':'إظهار'}</button></div><label class="check"><input type="checkbox" bind:checked={qaVerified} disabled={busy}/> الزبون موافق على إنشاء الحساب وأنا متأكد من بريده.</label><button class="btn" disabled={busy||!qaValid} on:click={()=>quickAccount(g)}>إنشاء الحساب</button></div></td></tr>{/if}{:else}<tr><td colspan="4">لا يوجد زبائن عابرون</td></tr>{/each}</tbody></table></div></div>{/if}
<div class="card form"><h3>تسديد طلبية</h3><input placeholder="ابحث بالاسم أو الرقم" bind:value={search}/><div class="nx-table"><table><thead><tr><th>رقم</th><th>الزبون</th><th>الإجمالي</th><th>المدفوع</th><th>الدين</th><th></th></tr></thead><tbody>{#each filtered as o}<tr><td>MD{o.code}</td><td>{o.client}</td><td>{da(o.total)}</td><td>{da(o.paid)}</td><td>{da(o.debt)}</td><td><button class="btn quiet sm" disabled={busy} on:click={()=>{selected=o.id;amount=''}}>تسديد</button> <button class="btn quiet sm" on:click={()=>receipt(o)}>كشف</button></td></tr>{:else}<tr><td colspan="6">لا توجد ديون مطابقة</td></tr>{/each}</tbody></table></div>
{#if current}<p>MD{current.code} · المتبقي <b>{da(current.debt)}</b></p><label>المبلغ المستلم<input inputmode="decimal" bind:value={amount}/></label><label>طريقة الدفع<select bind:value={method}><option value="cash">نقداً</option><option value="transfer">تحويل</option><option value="other">أخرى</option></select></label><button class="btn ok" disabled={busy||!(parse(amount)>0)||parse(amount)>Number(current.debt)} on:click={pay}>تأكيد التسديد</button>{/if}</div></div>
<style>.form{display:grid;gap:12px}.form label{display:grid;gap:5px}.form input,.form select,.form textarea{width:100%;box-sizing:border-box}.form .check{display:flex;align-items:flex-start;gap:8px}.form .check input{width:auto}.service-grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:10px}.service-grid button{padding:18px;border:1px solid var(--line);background:var(--card2);border-radius:14px;display:grid;gap:5px;text-align:center}.service-grid button.active{border-color:var(--accent);background:var(--accent-soft)}.service-grid small,.upload-zone small,.price-panel small{color:var(--muted)}.upload-zone{display:grid;gap:8px;padding:25px;border:2px dashed var(--accent);border-radius:14px;background:var(--accent-soft)}.photo-card{display:flex;align-items:flex-start;gap:12px;border:1px solid var(--line);padding:12px;border-radius:14px;background:var(--card2)}.photo-card img{width:92px;height:92px;object-fit:contain;background:var(--bg2);border-radius:10px}.photo-info{flex:1;min-width:0}.photo-fields{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:8px}.filename{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;max-width:70%}.price-panel{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:12px;padding:16px;background:var(--accent-soft);border:1px solid var(--accent);border-radius:14px}.price-panel div{display:grid;gap:6px}.price-panel strong{color:var(--accent);font-size:24px}.price-panel p{grid-column:1/-1;font-size:12px;color:var(--muted)}.film-preview{padding:12px;border:1px solid var(--line);border-radius:12px}@media(max-width:600px){.photo-card{flex-direction:column}.photo-info{width:100%}.price-panel{grid-template-columns:1fr 1fr}.price-panel div:last-of-type{grid-column:1/-1}}</style>