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
    var qty by remember(section,owner){mutableStateOf("")}
    var length by remember(section,owner){mutableStateOf("")}
    var paid by remember(section,owner){mutableStateOf("")}
    var purchaseKind by remember(section,owner){mutableStateOf("film")}
    var supplierName by remember(section,owner){mutableStateOf("")}
    var phone by remember(section,owner){mutableStateOf("")}
    var clients by remember(section,owner){mutableStateOf<List<StaffLite>>(emptyList())}
    var query by remember(section,owner){mutableStateOf("")}
    LaunchedEffect(section,owner){if(section=="counter")try{clients=Pro.nexusClients()}catch(e:CancellationException){throw e}catch(_:Exception){clients=emptyList()}}
    var busy by remember(section,owner){mutableStateOf(false)}
    var error by remember(section,owner){mutableStateOf("")}
    var pending by remember(section,owner){mutableStateOf<Action?>(null)}
    val requests=remember(section,owner){mutableMapOf<String,String>()}
    val scope=rememberCoroutineScope()
    val session=data["session"].asObj()
    val modeOptions=when(section){
        "finance" -> (if(session.field("id").isEmpty()) listOf("open" to "فتح الصندوق") else listOf("income" to "إدخال نقدي","expense" to "مصروف","close" to "إغلاق الصندوق"))+listOf("supplier" to "تسديد مورد","newSupplier" to "مورد جديد","purchase" to "شراء مواد")
        "counter" -> listOf("debt" to "تسديد دين","manual" to "طلبية يدوية")
        "quality" -> listOf("link" to "ربط طبعة","assess" to "تقييم الأمتار")
        "vaults" -> listOf("init" to "تهيئة خزنة","transfer" to "تحويل مالي")
        "permissions" -> listOf("access" to "تعديل صلاحية")
        else -> emptyList()
    }
    if(modeOptions.isEmpty())return
    val actualKind=kind.takeIf{k->modeOptions.any{it.first==k}} ?: modeOptions.first().first
    val items=when(section){
        "finance" -> if(actualKind=="supplier")data["suppliers"].asRows().filter{it.num("debt")>0} else if(actualKind=="purchase")data["suppliers"].asRows().filter{it.field("active")=="true"} else emptyList()
        "counter" -> if(actualKind=="manual")clients.map{c->buildJsonObject{put("id",c.id);put("name",c.fullName)}}else value.asRows()
        "permissions" -> value.asRows()
        "quality" -> data["runs"].asRows().filter{if(actualKind=="link")it.field("order_id").isEmpty() else it.field("order_id").isNotEmpty()&&it.field("accepted_m").isEmpty()&&it.field("needs_review")!="true"}
        "vaults" -> data["vaults"].asRows()
        else -> emptyList()
    }
    val item=items.firstOrNull{it.field("id")==selected}
    val choices=items.map{it.field("id") to when(section){
        "counter" -> if(actualKind=="manual")it.field("name")else "MD"+it.field("code")+" · "+it.field("client")+" · "+it.field("debt")+" دج"
        "quality" -> it.field("job_name")+" · "+it.field("reported_m")+" م"
        else -> it.field("name").ifBlank{it.field("id")}
    }}
    fun reset(){selected="";second="";amount="";note="";error="";qty="";length="";paid="";supplierName="";phone="";query=""}
    fun action():Action? {
        val n=decimal(amount,if(section=="quality")3 else 2)
        val reason=note.trim()
        if(reason.length>350)return null
        return when(section){
            "finance" -> when(actualKind){
                "open" -> n?.let{Action("dtf_nexus_cash_open",buildJsonObject{put("p_opening",it)})}
                "close" -> n?.let{Action("dtf_nexus_cash_close",buildJsonObject{put("p_session",session.field("id"));put("p_counted",it);put("p_note",reason)},false)}
                "newSupplier" -> if(supplierName.trim().length in 2..100)Action("dtf_nexus_supplier_save",buildJsonObject{put("p_id",JsonNull);put("p_name",supplierName.trim());put("p_phone",phone.trim());put("p_note",reason)},false)else null
                "purchase" -> {
                    val q=decimal(qty,3);val len=decimal(length,3);val a=decimal(paid)
                    if(item!=null&&q!=null&&q>0&&n!=null&&n>0&&a!=null&&a<=n&&reason.length>=3&&(purchaseKind!="film"||(q%1.0==0.0&&len!=null&&len>0)))Action("dtf_nexus_supplier_purchase",buildJsonObject{put("p_supplier",selected);put("p_kind",purchaseKind);put("p_qty",q);put("p_length",len?:0.0);put("p_total",n);put("p_paid",a);put("p_method",method);put("p_note",reason)})else null
                }
                "supplier" -> if(item!=null&&n!=null&&n>0&&n<=item.num("debt")&&reason.length>=3)Action("dtf_nexus_supplier_pay",buildJsonObject{put("p_supplier",selected);put("p_amount",n);put("p_method",method);put("p_note",reason)})else null
                else -> if(n!=null&&n>0&&reason.length>=3)Action("dtf_nexus_cash_move",buildJsonObject{put("p_kind",actualKind);put("p_amount",n);put("p_note",reason)})else null
            }
            "counter" -> if(actualKind=="manual"){if(item!=null&&n!=null&&n>0&&n<=100000)Action("dtf_nexus_counter_create_v2",buildJsonObject{put("p_client",selected);put("p_length_cm",n);put("p_note",reason)})else null}else if(item!=null&&n!=null&&n>0&&n<=item.num("debt"))Action("dtf_nexus_pickup_payment",buildJsonObject{put("p_order",selected);put("p_amount",n);put("p_method",method);put("p_deliver",false)})else null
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
        if(section=="counter"&&actualKind=="manual"){NexusCounterManualOrder(role,owner,onChanged)}else{
        if(choices.size>12)OutlinedTextField(query,{query=it},label={Text("بحث")},singleLine=true,enabled=!busy,modifier=Modifier.fillMaxWidth())
        if(choices.isNotEmpty()){
            choices.firstOrNull{it.first==selected}?.let{Text(it.second,color=Lux.GoldLight)}
            NxChoose(choices.filter{it.second.contains(query,ignoreCase=true)}.take(20),selected,!busy){selected=it;second=""}
        }
        if(section=="quality"&&actualKind=="link"&&item!=null){
            NxChoose(data["orders"].asRows().filter{it.field("machine_id")==item.field("machine_id")}.map{it.field("id") to ("MD"+it.field("code"))},second,!busy){second=it}
        }
        if(section=="vaults"&&actualKind=="transfer")NxChoose(listOf("reception" to "الاستقبال","vault1" to "خزنة 1","vault2" to "خزنة 2","external" to "خارج النظام").filter{it.first!=selected},second,!busy){second=it}
        if(section=="permissions"&&item!=null){
            val r=item.field("role")
            NxChoose(listOf("finance" to "المالية","stock_report" to "المخزون","quality" to "الجودة","files" to "الملفات").filter{when(it.first){"finance","stock_report"->r=="manager";"quality"->r in listOf("manager","printer");else->r in listOf("manager","printer","designer")}},second,!busy){second=it}
            NxChoose(listOf("allow" to "تفعيل","deny" to "تعطيل"),method,!busy){method=it}
        }
        if(actualKind=="newSupplier"){
            OutlinedTextField(supplierName,{supplierName=it.take(100)},label={Text("اسم المورد")},enabled=!busy,singleLine=true,modifier=Modifier.fillMaxWidth())
            OutlinedTextField(phone,{phone=it.take(40)},label={Text("الهاتف")},enabled=!busy,singleLine=true,modifier=Modifier.fillMaxWidth())
        }
        if(actualKind=="purchase"){
            NxChoose(listOf("film" to "رولو","ink" to "حبر (لتر)","powder" to "بودرة (كغ)","other" to "أخرى"),purchaseKind,!busy){purchaseKind=it}
            OutlinedTextField(qty,{qty=it},label={Text("الكمية")},enabled=!busy,singleLine=true,modifier=Modifier.fillMaxWidth())
            if(purchaseKind=="film")OutlinedTextField(length,{length=it},label={Text("طول كل رولو بالمتر")},enabled=!busy,singleLine=true,modifier=Modifier.fillMaxWidth())
            OutlinedTextField(paid,{paid=it},label={Text("المبلغ المدفوع فعلاً")},enabled=!busy,singleLine=true,modifier=Modifier.fillMaxWidth())
        }
        if(section!="permissions"&&actualKind!="newSupplier"&&!(section=="quality"&&actualKind=="link"))OutlinedTextField(amount,{amount=it},label={Text(when{section=="quality"->"الأمتار الصالحة";actualKind=="manual"->"طول التصميم بالسم";actualKind=="purchase"->"إجمالي الشراء بالدينار";else->"المبلغ بالدينار"})},enabled=!busy,singleLine=true,modifier=Modifier.fillMaxWidth())
        if((section=="counter"&&actualKind=="debt")||actualKind in listOf("supplier","purchase"))NxChoose(listOf("cash" to "نقداً","transfer" to "تحويل","other" to "أخرى"),method,!busy){method=it}
        if(actualKind in listOf("income","expense","close","supplier","assess","transfer","manual","purchase","newSupplier"))OutlinedTextField(note,{note=it.take(350)},label={Text("السبب / ملاحظة")},enabled=!busy,modifier=Modifier.fillMaxWidth())
        if(error.isNotEmpty())Text(error,color=Lux.Danger)
        Button(onClick={pending=action()},enabled=!busy&&owner!=null&&action()!=null){Text(if(busy)"جارٍ الحفظ…" else "مراجعة وتأكيد")}
        }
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