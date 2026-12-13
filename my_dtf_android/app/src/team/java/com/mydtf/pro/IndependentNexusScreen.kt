package com.mydtf.pro

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.mydtf.client.ui.components.LuxCard
import com.mydtf.client.ui.theme.Lux
import kotlinx.coroutines.CancellationException
import kotlinx.serialization.json.*
import java.time.LocalDate
import java.time.ZoneId
import java.util.Locale

private data class NxSection(val id: String, val title: String, val route: String)
private fun JsonElement?.obj() = this as? JsonObject ?: JsonObject(emptyMap())
private fun JsonElement?.rows() = (this as? JsonArray)?.map { it.obj() }.orEmpty()
private fun JsonObject.str(key: String, fallback: String = "—"): String = (this[key] as? JsonPrimitive)?.contentOrNull ?: fallback
private fun JsonObject.number(key: String): Double = str(key,"0").toDoubleOrNull() ?: 0.0
private fun nxDa(n: Double) = String.format(Locale.FRANCE, "%,.2f دج", n)
private fun nxM(n: Double) = String.format(Locale.FRANCE, "%,.3f م", n)

@Composable
fun IndependentNexusScreen(vm: ProViewModel) {
    val role = vm.role
    val manager = role in setOf("admin","manager")
    var access by remember(vm.me?.id) { mutableStateOf<JsonObject?>(null) }
    LaunchedEffect(vm.me?.id) {
        while (true) {
            try { access=Pro.nexusJson("dtf_nexus_access_me").obj() } catch(e:CancellationException){throw e} catch(_:Exception){access=null}
            kotlinx.coroutines.delay(30000L)
        }
    }
    fun allowed(cap:String)=role=="admin" || access?.str(cap)=="true"
    val sections = buildList {
        if (manager) {
            if(allowed("finance")) { add(NxSection("finance","الصندوق والموردون","finance")); add(NxSection("counter","ديون العملاء","counter"));add(NxSection("eco","تقارير Eco","eco")) }
            if(allowed("stock_report"))add(NxSection("stock","استهلاك المخزون","stock"))
            add(NxSection("workforce","إنتاج العمال","workforce"))
        }
        if ((manager || role=="printer") && allowed("quality")) add(NxSection("quality","الجودة والاسترجاع","quality"))
        if(role=="admin"){add(NxSection("vaults","الخزنات","finance"));add(NxSection("permissions","الصلاحيات","permissions"))}
        if (role=="admin") add(NxSection("server","مراقبة الخادم","server"))
        if (role=="admin") add(NxSection("payroll","الأجور","payroll"))
        else add(NxSection("myPay","أجوري","account"))
    }
    var section by remember(role,vm.me?.id) { mutableStateOf(sections.firstOrNull()?.id ?: "myPay") }
    LaunchedEffect(sections.map{it.id}){if(sections.none{it.id==section}) section=sections.firstOrNull()?.id ?: "myPay"}
    var result by remember { mutableStateOf<JsonElement?>(null) }
    var error by remember { mutableStateOf<String?>(null) }
    var loading by remember { mutableStateOf(false) }
    var refresh by remember { mutableStateOf(0) }
    val context = LocalContext.current
    val now = LocalDate.now(ZoneId.of("Africa/Algiers"))
    val month = now.withDayOfMonth(1)
    LaunchedEffect(section,refresh,vm.me?.id,sections.map{it.id}) {
        result=null;error=null;loading=true
        if(sections.none{it.id==section}){loading=false;return@LaunchedEffect}
        val period=buildJsonObject { put("p_from",month.toString());put("p_to",now.toString()) }
        try {
            result=when(section){
                "finance" -> Pro.nexusJson("dtf_nexus_finance_board")
                "vaults" -> Pro.nexusJson("dtf_nexus_vault_board")
                "permissions" -> Pro.nexusJson("dtf_nexus_access_board")
                "workforce" -> Pro.nexusJson("dtf_nexus_workforce_report",period)
                "counter" -> Pro.nexusJson("dtf_nexus_client_debts")
                "stock" -> Pro.nexusJson("dtf_nexus_stock_report",period)
                "eco" -> Pro.nexusJson("eco_nexus_report",period)
                "quality" -> Pro.nexusJson("dtf_nexus_quality_board")
                "server" -> Pro.nexusJson("dtf_nexus_server_status")
                "payroll" -> Pro.nexusJson("dtf_payroll_cost_report",period)
                else -> Pro.nexusJson("dtf_payroll_my_preview",period)
            }
        } catch(e:CancellationException){throw e} catch(e:Exception){error=e.message ?: "تعذر تحميل البيانات"} finally {loading=false}
    }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp),verticalArrangement=Arrangement.spacedBy(10.dp)){
        Text("MY DTF NEXUS",style=MaterialTheme.typography.headlineSmall,color=Lux.GoldLight)
        Text("من "+month+" إلى "+now,color=Lux.Muted)
        Row(Modifier.horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(8.dp)){
            sections.forEach { s -> if(section==s.id) Button(onClick={}){Text(s.title)} else OutlinedButton(onClick={section=s.id}){Text(s.title)} }
        }
        Row(horizontalArrangement=Arrangement.spacedBy(8.dp)){
            OutlinedButton(enabled=!loading,onClick={refresh++}){Text("تحديث")}
            OutlinedButton(onClick={
                val route=sections.firstOrNull{it.id==section}?.route ?: "account"
                context.startActivity(Intent(Intent.ACTION_VIEW,Uri.parse("https://mydtf-admin-ancien.pages.dev/#"+route)))
            }){Text("إدارة من الموقع")}
        }
        Text("البيانات والصلاحيات من الخادم مباشرة. أكد العمليات الفعلية فقط.",color=Lux.Muted,style=MaterialTheme.typography.bodySmall)
        if(loading)Text("جارٍ التحميل…")
        error?.let{Text(it,color=Lux.Danger)}
        result?.takeIf{sections.any{s->s.id==section}}?.let { value ->
            val data=value.obj()
            when(section){
                "finance" -> {
                    val session=data["session"].obj()
                    NxMetric("رصيد الصندوق",if(session.isEmpty())"مغلق" else nxDa(session.number("balance")))
                    val suppliers=data["suppliers"].rows()
                    NxMetric("ديون الموردين",nxDa(suppliers.sumOf{it.number("debt")}))
                    suppliers.take(100).forEach{NxMetric(it.str("name"),nxDa(it.number("debt")))}
                    NexusNativeActions("finance",data,role,vm.me?.id){refresh++}
                    data["cash"].rows().take(50).forEach{NxMetric(it.str("note"),nxDa(it.number("amount")))}
                }
                "counter" -> {
                    val debts=value.rows()
                    NxMetric("الديون الظاهرة",nxDa(debts.sumOf{it.number("debt")}))
                    NexusNativeActions("counter",value,role,vm.me?.id){refresh++}
                    debts.take(100).forEach { NxMetric("MD"+it.str("code")+" · "+it.str("client"),nxDa(it.number("debt"))) }
                }
                "stock" -> {
                    val totals=data["totals"].obj()
                    NxMetric("حركات الطباعة",nxM(totals.number("printed_m")))
                    NxMetric("الهدر",nxM(totals.number("waste_m")))
                    NxMetric("تكلفة الفيلم",nxDa(totals.number("film_cost")))
                    data["machines"].rows().forEach { NxMetric(it.str("name"),nxM(it.number("printed_m"))+" · "+nxDa(it.number("film_cost"))) }
                }
                "eco" -> {
                    val sales=data["sales"].obj(); val costs=data["costs"].obj()
                    NxMetric("قيمة الطلبيات",nxDa(sales.number("sales")))
                    NxMetric("المساحة",String.format(Locale.FRANCE,"%.2f م²",sales.number("area_m2")))
                    NxMetric("الديون",nxDa(sales.number("debt")))
                    NxMetric("تكلفة المواد",nxDa(costs.number("material_cost")))
                    NxMetric("المصاريف",nxDa(costs.number("expenses")))
                }
                "quality" -> {
                    val orders=data["orders"].rows()
                    if(orders.isEmpty())NxMetric("الطلبيات","لا توجد طلبيات قيد الطباعة")
                    orders.forEach{ val p=it["progress"].obj(); NxMetric("MD"+it.str("code")+" · "+it.str("machine_name"),"صالح "+nxM(p.number("accepted_m"))+" / باقي "+nxM(p.number("remaining_m"))+" · مراجعة "+p.str("pending","0")) }
                    NexusNativeActions("quality",data,role,vm.me?.id){refresh++}
                    data["runs"].rows().take(100).forEach{NxMetric(it.str("job_name"),nxM(it.number("reported_m"))+" · "+it.str("outcome"))}
                }
                "vaults" -> { data["vaults"].rows().forEach{NxMetric(it.str("name",it.str("id")),if(it.str("initialized_at")=="—") "غير مهيأة" else nxDa(it.number("balance")))};NexusNativeActions("vaults",data,role,vm.me?.id){refresh++} }
                "permissions" -> NexusNativeActions("permissions",value,role,vm.me?.id){refresh++}
                "workforce" -> value.rows().forEach{NxMetric(it.str("worker_name")+" · "+it.str("machine"),nxM(it.number("physical_m"))+" · "+String.format(Locale.FRANCE,"%.2f ساعة",it.number("elapsed_seconds")/3600))}
                "server" -> {
                    NxMetric("اتصالات قاعدة البيانات",data.str("connections")+" / "+data.str("max_connections"))
                    NxMetric("استعلامات نشطة",data.str("active"))
                    NxMetric("حجم قاعدة البيانات",String.format(Locale.FRANCE,"%.1f MB",data.number("database_bytes")/1048576))
                    NxMetric("طبعات للمراجعة",data.str("pending_review"))
                    NxMetric("آلات دون قراءة حديثة",data.str("stale_machines"))
                }
                "myPay" -> {
                    NxMetric("ساعات العمل",String.format(Locale.FRANCE,"%.2f ساعة",data.number("minutes")/60))
                    NxMetric("الأجر الإجمالي",nxDa(data.number("gross")/100))
                    NxMetric("التسبيقات",nxDa(data.number("advance")/100))
                    NxMetric("المتبقي",nxDa(data.number("remaining")/100))
                }
                else -> {
                    // Detailed edits and payroll statements are on the authenticated web portal.
                    NxMetric("تقرير الأجور","عرض الفترة الحالية")
                    NxMetric("الأجر الإجمالي",nxDa(data.number("gross")/100))
                    NxMetric("التسبيقات",nxDa(data.number("advances")/100))
                    NxMetric("المدفوع",nxDa(data.number("payments")/100))
                    NxMetric("أيام تحتاج مراجعة",data.str("pending","0"))
                    NexusNativePayroll(vm,month.toString(),now.toString()){refresh++}
                }
            }
        }
    }
}

@Composable
private fun NxMetric(title:String,value:String){
    LuxCard(Modifier.fillMaxWidth()){
        Text(title,color=Lux.Muted,style=MaterialTheme.typography.labelMedium)
        Text(value,style=MaterialTheme.typography.titleLarge,color=Lux.GoldLight)
    }
}