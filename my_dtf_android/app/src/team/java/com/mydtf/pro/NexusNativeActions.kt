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
import java.util.UUID

private fun JsonElement?.asObj()=this as? JsonObject ?: JsonObject(emptyMap())
private fun JsonElement?.asRows()=(this as? JsonArray)?.map{it.asObj()}.orEmpty()
private fun JsonObject.field(k:String)=(this[k] as? JsonPrimitive)?.contentOrNull.orEmpty()
private fun JsonObject.num(k:String)=field(k).toDoubleOrNull() ?: 0.0
private fun decimal(s:String,d:Int=2):Double? {
    val t=s.trim().replace(',','.')
    return if(Regex("^\\d+(?:\\.\\d{1,"+d+"})?$").matches(t)) t.toDoubleOrNull()?.takeIf{it.isFinite()&&it>=0&&it<=1000000000} else null
}
private data class Action(val name:String,val args:JsonObject,val request:Boolean=true)
@Composable
fun NexusNativeActions(section:String,value:JsonElement,role:String,owner:String?,onChanged:()->Unit){
    val data=value.asObj()
    var kind by remember(section,owner){mutableStateOf("")}
    var selected by remember(section,owner){mutableStateOf("")}
    var second by remember(section,owner){mutableStateOf("")}
    var amount by remember(section,owner){mutableStateOf("")}
    var note by remember(section,owner){mutableStateOf("")}
    var method by remember(section,owner){mutableStateOf("cash")}
    var busy by remember(section,owner){mutableStateOf(false)}
    var error by remember(section,owner){mutableStateOf("")}
    var pending by remember(section,owner){mutableStateOf<Action?>(null)}
    val requests=remember(section,owner){mutableMapOf<String,String>()}
    val scope=rememberCoroutineScope()
    val session=data["session"].asObj()
    val modeOptions=when(section){
        "finance" -> if(session.field("id").isEmpty()) listOf("open" to "فتح الصندوق","supplier" to "تسديد مورد") else listOf("income" to "إدخال نقدي","expense" to "مصروف","close" to "إغلاق الصندوق","supplier" to "تسديد مورد")
        "counter" -> listOf("debt" to "تسديد دين")
        "quality" -> listOf("link" to "ربط طبعة","assess" to "تقييم الأمتار")
        "vaults" -> listOf("init" to "تهيئة خزنة","transfer" to "تحويل مالي")
        "permissions" -> listOf("access" to "تعديل صلاحية")
        else -> emptyList()
    }
    if(modeOptions.isEmpty())return
    val actualKind=kind.takeIf{k->modeOptions.any{it.first==k}} ?: modeOptions.first().first
    val items=when(section){
        "finance" -> if(actualKind=="supplier")data["suppliers"].asRows().filter{it.num("debt")>0} else emptyList()
        "counter","permissions" -> value.asRows()
        "quality" -> data["runs"].asRows().filter{if(actualKind=="link")it.field("order_id").isEmpty() else it.field("order_id").isNotEmpty()&&it.field("accepted_m").isEmpty()&&it.field("needs_review")!="true"}
        "vaults" -> data["vaults"].asRows()
        else -> emptyList()
    }
    val item=items.firstOrNull{it.field("id")==selected}
    val choices=items.map{it.field("id") to when(section){
        "counter" -> "MD"+it.field("code")+" · "+it.field("client")+" · "+it.field("debt")+" دج"
        "quality" -> it.field("job_name")+" · "+it.field("reported_m")+" م"
        else -> it.field("name").ifBlank{it.field("id")}
    }}
    fun reset(){selected="";second="";amount="";note="";error=""}
    fun action():Action? {
        val n=decimal(amount,if(section=="quality")3 else 2)
        val reason=note.trim()
        if(reason.length>350)return null
        return when(section){
            "finance" -> when(actualKind){
                "open" -> n?.let{Action("dtf_nexus_cash_open",buildJsonObject{put("p_opening",it)})}
                "close" -> n?.let{Action("dtf_nexus_cash_close",buildJsonObject{put("p_session",session.field("id"));put("p_counted",it);put("p_note",reason)},false)}
                "supplier" -> if(item!=null&&n!=null&&n>0&&n<=item.num("debt")&&reason.length>=3)Action("dtf_nexus_supplier_pay",buildJsonObject{put("p_supplier",selected);put("p_amount",n);put("p_method",method);put("p_note",reason)})else null
                else -> if(n!=null&&n>0&&reason.length>=3)Action("dtf_nexus_cash_move",buildJsonObject{put("p_kind",actualKind);put("p_amount",n);put("p_note",reason)})else null
            }
            "counter" -> if(item!=null&&n!=null&&n>0&&n<=item.num("debt"))Action("dtf_nexus_pickup_payment",buildJsonObject{put("p_order",selected);put("p_amount",n);put("p_method",method);put("p_deliver",false)})else null
            "quality" -> if(item==null)null else if(actualKind=="link"){
                if(data["orders"].asRows().none{it.field("id")==second&&it.field("machine_id")==item.field("machine_id")})null else Action("dtf_nexus_quality_link",buildJsonObject{put("p_run",selected);put("p_order",second)},false)
            }else if(n!=null&&n<=item.num("reported_m")&&reason.length>=3)Action("dtf_nexus_quality_assess",buildJsonObject{put("p_run",selected);put("p_accepted",n);put("p_reason",reason)})else null
            "vaults" -> if(n==null||item==null)null else if(actualKind=="init"){
                Action("dtf_nexus_vault_init",buildJsonObject{put("p_vault",selected);put("p_opening",n)},false)
            }else if(second in listOf("reception","vault1","vault2","external")&&second!=selected&&n>0&&reason.length>=3)Action("dtf_nexus_vault_transfer",buildJsonObject{put("p_from",selected);put("p_to",second);put("p_amount",n);put("p_note",reason)})else null
            "permissions" -> if(item!=null&&second in listOf("finance","quality","files","stock_report")&&method in listOf("allow","deny"))Action("dtf_nexus_access_set",buildJsonObject{put("p_user",selected);put("p_cap",second);put("p_allowed",method=="allow")},false)else null
            else -> null
        }
    }
    LuxCard(Modifier.fillMaxWidth()){
        Text("العمليات",style=MaterialTheme.typography.titleMedium)
        NxChoose(modeOptions,actualKind,!busy){kind=it;reset()}
        if(choices.isNotEmpty())NxChoose(choices,selected,!busy){selected=it;second=""}
        if(section=="quality"&&actualKind=="link"&&item!=null){
            NxChoose(data["orders"].asRows().filter{it.field("machine_id")==item.field("machine_id")}.map{it.field("id") to ("MD"+it.field("code"))},second,!busy){second=it}
        }
        if(section=="vaults"&&actualKind=="transfer")NxChoose(listOf("reception" to "الاستقبال","vault1" to "خزنة 1","vault2" to "خزنة 2","external" to "خارج النظام").filter{it.first!=selected},second,!busy){second=it}
        if(section=="permissions"&&item!=null){
            val r=item.field("role")
            NxChoose(listOf("finance" to "المالية","stock_report" to "المخزون","quality" to "الجودة","files" to "الملفات").filter{when(it.first){"finance","stock_report"->r=="manager";"quality"->r in listOf("manager","printer");else->r in listOf("manager","printer","designer")}},second,!busy){second=it}
            NxChoose(listOf("allow" to "تفعيل","deny" to "تعطيل"),method,!busy){method=it}
        }
        if(section!="permissions"&&!(section=="quality"&&actualKind=="link"))OutlinedTextField(amount,{amount=it},label={Text(if(section=="quality")"الأمتار الصالحة" else "المبلغ بالدينار")},enabled=!busy,singleLine=true,modifier=Modifier.fillMaxWidth())
        if(section=="counter"||actualKind=="supplier")NxChoose(listOf("cash" to "نقداً","transfer" to "تحويل","other" to "أخرى"),method,!busy){method=it}
        if(actualKind in listOf("income","expense","close","supplier","assess","transfer"))OutlinedTextField(note,{note=it.take(350)},label={Text("السبب / ملاحظة")},enabled=!busy,modifier=Modifier.fillMaxWidth())
        if(error.isNotEmpty())Text(error,color=Lux.Danger)
        Button(onClick={pending=action()},enabled=!busy&&owner!=null&&action()!=null){Text(if(busy)"جارٍ الحفظ…" else "مراجعة وتأكيد")}
    }
    pending?.let{a->
        AlertDialog(onDismissRequest={if(!busy)pending=null},title={Text("تأكيد العملية")},text={Text("هل تؤكد هذه العملية الفعلية؟ "+if(amount.isNotBlank())amount else "")},confirmButton={TextButton(enabled=!busy,onClick={
            pending=null;busy=true;error=""
            val key=a.name+a.args.toString()
            val id=requests.getOrPut(key){UUID.randomUUID().toString()}
            val args=if(a.request)JsonObject(a.args+("p_request" to JsonPrimitive(id)))else a.args
            scope.launch{
                try{Pro.nexusExecute(a.name,args);requests.remove(key);reset();onChanged()}
                catch(e:CancellationException){throw e}
                catch(e:Exception){error=e.message?:"تعذر حفظ العملية. أعد المحاولة بنفس البيانات."}
                finally{busy=false}
            }
        }){Text("تأكيد")}},dismissButton={TextButton(onClick={pending=null}){Text("إلغاء")}})
    }
}
@Composable
private fun NxChoose(choices:List<Pair<String,String>>,selected:String,enabled:Boolean,onSelect:(String)->Unit){
    Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(6.dp)){
        choices.forEach{(id,label)-> if(id==selected)Button(enabled=enabled,onClick={}){Text(label)}else OutlinedButton(enabled=enabled,onClick={onSelect(id)}){Text(label)}}
    }
}