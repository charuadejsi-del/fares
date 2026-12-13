// Preview-only payroll. Integer centimes and minutes; no production writes.
export const blank=()=>({version:1,rates:{},days:{},advances:[],periods:[],slips:[]});
export function decode(raw){try{const s=JSON.parse(raw);if(s?.version===1&&s.rates&&s.days&&Array.isArray(s.advances)&&Array.isArray(s.periods)&&Array.isArray(s.slips))return s}catch(_){}return blank()}
export const dateKey=(v=new Date())=>new Intl.DateTimeFormat('en-CA',{timeZone:'Africa/Algiers',year:'numeric',month:'2-digit',day:'2-digit'}).format(new Date(v));
const dateOK=v=>typeof v==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(v)&&Number.isFinite(Date.parse(v))&&new Date(v+'T00:00:00Z').toISOString().slice(0,10)===v;
const money=(v,positive=false)=>{if(v===''||v==null||!Number.isFinite(Number(v))||Number(v)<0||Number(v)>1e8||(positive&&Number(v)<=0))throw Error('المبلغ غير صالح');const n=Math.round(Number(v)*100);if(positive&&!n)throw Error('المبلغ غير صالح');return n};
const id=()=>crypto.randomUUID();
const covered=(s,w,day)=>s.periods.some(p=>p.workerId===w&&day>=p.from&&day<=p.to);
export function setRate(s,w,from,value){if(!w||!dateOK(from))throw Error('حدد العامل والتاريخ');const rate=money(value,true);const old=s.rates[w]||[];return {...s,rates:{...s.rates,[w]:[...old.filter(x=>x.from!==from),{from,rate}].sort((a,b)=>a.from.localeCompare(b.from))}}}
export const rateAt=(s,w,day)=>(s.rates[w]||[]).filter(r=>r.from<=day).at(-1)?.rate??null;
export function attendanceDays(rows,w,from,to){
 const by={};for(const a of rows||[]){if(a.user_id!==w||a.work_date<from||a.work_date>to)continue;const k=a.work_date;const d=by[k]??(by[k]={date:k,intervals:[],review:false});const start=Date.parse(a.clock_in),end=Date.parse(a.clock_out);if(!a.clock_out||a.auto_closed||!Number.isFinite(start)||!Number.isFinite(end)||end<=start){d.review=true;continue}d.intervals.push([start,end])}
 return Object.values(by).map(d=>{const sorted=d.intervals.sort((a,b)=>a[0]-b[0]);const merged=[];for(const pair of sorted){const prev=merged.at(-1);if(prev&&pair[0]<=prev[1])prev[1]=Math.max(prev[1],pair[1]);else merged.push([...pair])}const mins=Math.round(merged.reduce((n,[a,b])=>n+b-a,0)/60000);return {date:d.date,minutes:mins,review:d.review||mins>1440,in:merged.length?new Date(merged[0][0]).toISOString():null,out:merged.length?new Date(merged.at(-1)[1]).toISOString():null,source:'attendance'}}).sort((a,b)=>a.date.localeCompare(b.date))
}
export function saveDay(s,w,day,hours,minutes,reason){if(!w||!dateOK(day)||covered(s,w,day))throw Error('اليوم غير صالح أو داخل فترة محفوظة');const h=Number(hours),m=Number(minutes);if(!Number.isInteger(h)||!Number.isInteger(m)||h<0||m<0||m>59||h*60+m>1440||!String(reason||'').trim())throw Error('حدد مدة صحيحة وسبب التصحيح');return {...s,days:{...s.days,[w]:{...s.days[w],[day]:{date:day,minutes:h*60+m,review:false,source:'manual',reason:String(reason).trim().slice(0,200)}}}}}
export function addAdvance(s,w,day,value,note=''){if(!w||!dateOK(day)||covered(s,w,day))throw Error('التاريخ داخل فترة محفوظة أو غير صالح');const a={id:id(),workerId:w,date:day,amount:money(value,true),note:String(note).slice(0,200),at:new Date().toISOString()};return {...s,advances:[a,...s.advances]}}
export function statement(s,w,from,to,rows){
 if(!w||!dateOK(from)||!dateOK(to)||from>to)throw Error('الفترة غير صالحة');
 const existing=s.periods.find(p=>p.workerId===w&&p.from===from&&p.to===to);
 if(existing)return {...existing,paid:s.slips.filter(p=>p.periodId===existing.id).reduce((n,p)=>n+p.amount,0),locked:true};
 if(s.periods.some(p=>p.workerId===w&&p.from<=to&&p.to>=from))throw Error('الفترة تتداخل مع كشف محفوظ؛ اختر الفترة الأصلية أو فترة جديدة');
 const by=Object.fromEntries(attendanceDays(rows,w,from,to).map(x=>[x.date,x]));for(const [day,x] of Object.entries(s.days[w]||{}))if(day>=from&&day<=to)by[day]=x;
 const lines=Object.values(by).sort((a,b)=>a.date.localeCompare(b.date)).map(x=>{const rate=rateAt(s,w,x.date);return {...x,rate,amount:rate===null||x.review?null:Math.round(x.minutes*rate/60)}});
 const advances=s.advances.filter(a=>a.workerId===w&&a.date>=from&&a.date<=to).sort((a,b)=>a.date.localeCompare(b.date));const gross=lines.reduce((n,x)=>n+(x.amount||0),0);const advance=advances.reduce((n,a)=>n+a.amount,0);
 return {workerId:w,from,to,lines,advances,gross,advance,minutes:lines.reduce((n,x)=>n+x.minutes,0),paid:0,locked:false,issues:lines.some(x=>x.amount===null)};
}
export const balance=p=>p.gross-p.advance-p.paid;
export function settle(s,p,workerName,value,method='cash'){
 if(!p||p.issues||!p.lines.length)throw Error('راجع الساعات والأجر أولاً');
 const amount=money(value);const existing=s.periods.find(x=>x.id===p.id);let saved=existing;
 if(!saved){if(s.periods.some(x=>x.workerId===p.workerId&&x.from<=p.to&&x.to>=p.from))throw Error('تداخل الفترات');saved={...p,id:id(),locked:true,workerName,paid:0}}
 const already=s.slips.filter(x=>x.periodId===saved.id).reduce((n,x)=>n+x.amount,0);const due=saved.gross-saved.advance-already;
 if(due<0)throw Error('التسبيقات تتجاوز الأجر؛ راجع الحساب يدوياً');
 if(amount>due||(!amount&&due!==0)||(!amount&&s.slips.some(x=>x.periodId===saved.id)))throw Error('المبلغ يتجاوز المتبقي أو سبق التسديد');
 const slip={id:id(),periodId:saved.id,workerId:p.workerId,workerName:saved.workerName||workerName,from:saved.from,to:saved.to,lines:saved.lines,advances:saved.advances,gross:saved.gross,advance:saved.advance,minutes:saved.minutes,previous:already,amount,remaining:due-amount,method,at:new Date().toISOString()};
 return {state:{...s,periods:existing?s.periods:[saved,...s.periods],slips:[slip,...s.slips]},slip}
}
export const hours=n=>Math.floor(n/60)+' س '+String(n%60).padStart(2,'0')+' د';
export const da=n=>(Number(n||0)/100).toLocaleString('fr-DZ',{minimumFractionDigits:2,maximumFractionDigits:2})+' دج';
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
export function slipHtml(p,shop='My DTF'){
 const date=v=>v?new Date(v).toLocaleTimeString('fr-DZ',{timeZone:'Africa/Algiers',hour:'2-digit',minute:'2-digit'}):'—';
 return '<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><title>كشف الأجر</title><style>@page{size:A4;margin:14mm}body{font:14px Arial,sans-serif;color:#17231c}h1,h2{text-align:center;margin:7px}table{width:100%;border-collapse:collapse;margin:12px 0}td,th{padding:7px;border-bottom:1px solid #ccc;text-align:right}th{background:#e7f0e9}tr{break-inside:avoid}.sum{display:flex;justify-content:space-between;padding:7px;border-bottom:1px solid #ddd}.sign{display:flex;justify-content:space-around;margin-top:38px}.demo{text-align:center;border:2px solid #a33;padding:8px;color:#a33}button{padding:8px 18px}@media print{button{display:none}}</style></head><body><h1>'+esc(shop)+'</h1><h2>كشف تسديد الأجر بالساعة</h2><div class="demo" style="border-color:#41694d;color:#41694d">كشف داخلي لتسجيل تسديد المستحقات</div><p>العامل: '+esc(p.workerName)+' · الفترة: '+esc(p.from)+' — '+esc(p.to)+'</p><p>رقم الكشف: '+esc(p.id)+' · تاريخ التسجيل: '+esc(p.at.slice(0,10))+'</p><table><thead><tr><th>اليوم</th><th>الدخول</th><th>الخروج</th><th>المدة</th><th>سعر الساعة</th><th>الأجر</th></tr></thead><tbody>'+p.lines.map(x=>'<tr><td>'+esc(x.date)+(x.source==='manual'?' *':'')+'</td><td>'+date(x.in)+'</td><td>'+date(x.out)+'</td><td>'+hours(x.minutes)+'</td><td>'+da(x.rate)+'</td><td>'+da(x.amount)+'</td></tr>').join('')+'</tbody></table><p>* مدة مصححة يدوياً من الإدارة.</p><h3>التسبيقات</h3><table><tr><th>التاريخ</th><th>الملاحظة</th><th>المبلغ</th></tr>'+p.advances.map(a=>'<tr><td>'+esc(a.date)+'</td><td>'+esc(a.note)+'</td><td>'+da(a.amount)+'</td></tr>').join('')+'</table>'+[['إجمالي الساعات',hours(p.minutes)],['الأجر الإجمالي',da(p.gross)],['التسبيقات المحتسبة',da(p.advance)],['منها رصيد مرحّل سابقاً',da(p.carryIn||0)],['الدفعات السابقة',da(p.previous)],['المستحق قبل الدفع',da(Math.max(0,p.gross-p.advance-p.previous))],['المدفوع الآن',da(p.amount)],['الباقي بعد الدفع',da(p.remaining)],['فائض التسبيق المرحّل للفترة التالية',da(p.carryOut||0)]].map(([k,v])=>'<div class="sum"><span>'+k+'</span><b>'+v+'</b></div>').join('')+'<p>طريقة الدفع: '+esc(p.method==='cash'?'نقداً':p.method==='transfer'?'تحويل':'أخرى')+'</p><div class="sign"><span>إمضاء المدير</span><span>إمضاء العامل</span></div><p><button onclick="window.print()">طباعة / حفظ PDF</button></p></body></html>';
}
