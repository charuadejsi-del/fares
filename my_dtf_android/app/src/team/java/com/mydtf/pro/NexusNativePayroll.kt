package com.mydtf.pro
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.mydtf.client.ui.components.LuxCard
import com.mydtf.client.ui.theme.Lux
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch
import kotlinx.serialization.json.*
import java.math.BigDecimal
import java.time.LocalDate
import java.util.UUID

private fun JsonObject.long(k:String)=(this[k] as? JsonPrimitive)?.longOrNull ?: 0L
private fun JsonObject.txt(k:String)=(this[k] as? JsonPrimitive)?.contentOrNull.orEmpty()
private fun cents(s:String):Long?=try{
    val t=s.trim().replace(',','.')
    if(!Regex("^\\d+(?:\\.\\d{1,2})?$").matches(t))null else BigDecimal(t).movePointRight(2).longValueExact().takeIf{it in 0..10000000000L}
}catch(_:Exception){null}
@Composable
fun NexusNativePayroll(vm:ProViewModel,defaultFrom:String,defaultTo:String,onChanged:()->Unit){
    var worker by remember(vm.me?.id){mutableStateOf("")}
    var from by remember(vm.me?.id){mutableStateOf(defaultFrom)}
    var to by remember(vm.me?.id){mutableStateOf(defaultTo)}
    var amount by remember(vm.me?.id){mutableStateOf("")}
    var method by remember(vm.me?.id){mutableStateOf("cash")}
    var note by remember(vm.me?.id){mutableStateOf("")}
    var kind by remember(vm.me?.id){mutableStateOf("advance")}
    var preview by remember(vm.me?.id){mutableStateOf<JsonObject?>(null)}
    var busy by remember(vm.me?.id){mutableStateOf(false)}
    var error by remember(vm.me?.id){mutableStateOf("")}
    var confirm by remember(vm.me?.id){mutableStateOf(false)}
    val reqs=remember(vm.me?.id){mutableMapOf<String,String>()}
    val scope=rememberCoroutineScope()
    val workers=vm.staff.filter{it.active&&it.role !in listOf("admin","client")}
    fun validDate(s:String)=runCatching{LocalDate.parse(s)}.getOrNull()
    fun periodOk()=validDate(from)?.let{a->validDate(to)?.let{b->!a.isAfter(b)&&!b.isAfter(LocalDate.parse(defaultTo))&&b.toEpochDay()-a.toEpochDay()<=366}}==true
    fun clearPreview(){preview=null;error=""}
    fun load(){if(busy||worker.isEmpty()||!periodOk())return;busy=true;error="";scope.launch{
        try{preview=Pro.nexusJson("dtf_payroll_preview",buildJsonObject{put("p_worker",worker);put("p_from",from);put("p_to",to)}) as? JsonObject}
        catch(e:CancellationException){throw e}catch(e:Exception){error=e.message?:"تعذر تحميل الكشف"}finally{busy=false}
    }}
    val n=cents(amount)
    val snap=preview
    val valid=worker.isNotEmpty()&&n!=null&&periodOk()&&when(kind){
        "advance"->n>0
        "rate"->n>0
        "settle"->snap!=null&&snap.txt("workerId")==worker&&snap.txt("from")==from&&snap.txt("to")==to&&snap.txt("issues")!="true"&&n<=snap.long("remaining")
        else->false
    }
    LuxCard(Modifier.fillMaxWidth()){
        Text("إدارة الأجر",style=MaterialTheme.typography.titleMedium)
        Row(Modifier.horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(6.dp)){
            workers.forEach{w->if(worker==w.id)Button(onClick={},enabled=!busy){Text(w.fullName)}else OutlinedButton(onClick={worker=w.id;clearPreview()},enabled=!busy){Text(w.fullName)}}
        }
        Row(Modifier.horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(6.dp)){
            listOf("advance" to "تسبيق","settle" to "تسديد الأجر","rate" to "سعر الساعة").forEach{(k,label)->if(kind==k)Button(onClick={},enabled=!busy){Text(label)}else OutlinedButton(onClick={kind=k;amount="";clearPreview()},enabled=!busy){Text(label)}}
        }
        OutlinedTextField(from,{from=it;clearPreview()},label={Text(if(kind=="rate")"تاريخ بداية السعر YYYY-MM-DD" else "من YYYY-MM-DD")},enabled=!busy,singleLine=true,modifier=Modifier.fillMaxWidth())
        OutlinedTextField(to,{to=it;clearPreview()},label={Text(if(kind=="advance")"تاريخ التسبيق YYYY-MM-DD" else "إلى YYYY-MM-DD")},enabled=!busy,singleLine=true,modifier=Modifier.fillMaxWidth())
        if(kind=="settle"){
            OutlinedButton(onClick={load()},enabled=!busy&&worker.isNotEmpty()&&periodOk()){Text("حساب الكشف")}
            snap?.let{v->
                Text("الساعات: "+(v.long("minutes")/60.0)+" · الإجمالي: "+(v.long("gross")/100.0)+" دج")
                Text("التسبيقات: "+(v.long("advance")/100.0)+" · الباقي: "+(v.long("remaining")/100.0)+" دج")
                if(v.txt("issues")=="true")Text("راجع الحضور والأجر أولاً",color=Lux.Danger)
                OutlinedButton(onClick={amount=BigDecimal.valueOf(v.long("remaining"),2).toPlainString()},enabled=!busy){Text("تسديد كامل المتبقي")}
            }
        }
        OutlinedTextField(amount,{amount=it},label={Text(if(kind=="rate")"دج / ساعة" else "المبلغ بالدينار")},enabled=!busy,singleLine=true,modifier=Modifier.fillMaxWidth())
        if(kind=="advance")OutlinedTextField(note,{note=it.take(200)},label={Text("ملاحظة")},enabled=!busy,modifier=Modifier.fillMaxWidth())
        if(kind!="rate")Row(Modifier.horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(6.dp)){
            listOf("cash" to "نقداً","transfer" to "تحويل","other" to "أخرى").forEach{(k,label)->if(method==k)Button(onClick={},enabled=!busy){Text(label)}else OutlinedButton(onClick={method=k},enabled=!busy){Text(label)}}
        }
        if(error.isNotEmpty())Text(error,color=Lux.Danger)
        Button(onClick={confirm=true},enabled=valid&&!busy){Text("مراجعة وتأكيد")}
    }
    if(confirm)AlertDialog(onDismissRequest={confirm=false},title={Text("تأكيد الأجر")},text={Text("هل تؤكد تسجيل "+amount+" دج؟ التسديد النقدي يُخصم من الصندوق المفتوح.")},confirmButton={TextButton(onClick={
        confirm=false
        val value=n?:return@TextButton
        val fn=when(kind){"advance"->"dtf_payroll_advance_v2";"rate"->"dtf_payroll_rate";else->"dtf_payroll_settle"}
        val args=buildJsonObject{
            put("p_worker",worker)
            when(kind){
                "advance"->{put("p_day",to);put("p_amount",value);put("p_note",note.trim());put("p_method",method)}
                "rate"->{put("p_from",from);put("p_rate",value)}
                else->{val p=snap?:return@buildJsonObject;put("p_from",from);put("p_to",to);put("p_amount",value);put("p_method",method);put("p_expected_gross",p.long("gross"));put("p_expected_advance",p.long("advance"));put("p_expected_paid",p.long("paid"));put("p_expected_minutes",p.long("minutes").toInt())}
            }
        }
        val key=fn+args.toString()
        val request=reqs.getOrPut(key){UUID.randomUUID().toString()}
        val payload=if(kind=="rate")args else JsonObject(args+("p_request" to JsonPrimitive(request)))
        busy=true;error=""
        scope.launch{try{Pro.nexusExecute(fn,payload);reqs.remove(key);amount="";note="";preview=null;onChanged()}catch(e:CancellationException){throw e}catch(e:Exception){error=e.message?:"تعذر التسجيل"}finally{busy=false}}
    }){Text("تأكيد")}},dismissButton={TextButton(onClick={confirm=false}){Text("إلغاء")}})
}