package com.mydtf.pro

import android.content.Intent
import android.provider.Settings
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.mydtf.client.data.Supa
import com.mydtf.client.data.friendlyError
import com.mydtf.client.ui.components.*
import com.mydtf.client.ui.theme.Lux
import com.mydtf.client.ui.theme.AdminAppearance
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.postgrest
import io.github.jan.supabase.postgrest.query.Columns
import io.github.jan.supabase.postgrest.query.Order as SortOrder
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.isActive
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerialName
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.Duration

@Serializable internal data class WorkforceHistory(@SerialName("event_id") val id:Long,@SerialName("order_id") val orderId:String,val code:Long,val kind:String,val at:String,@SerialName("length_cm") val length:Double?=null)
@Serializable internal data class WorkforceSession(val id:String,@SerialName("order_id") val orderId:String,@SerialName("started_at") val start:String,@SerialName("ended_at") val end:String?=null)
@Serializable internal data class WorkforceMessage(val id:String,@SerialName("sender_id") val sender:String,@SerialName("recipient_id") val recipient:String,val kind:String,val body:String,@SerialName("created_at") val at:String)
@Serializable internal data class WorkforceNotice(val id:String,val kind:String,@SerialName("created_at") val at:String)

internal object WorkforceData {
    private val sb get()=Supa.client
    suspend fun history():List<WorkforceHistory> = sb.postgrest.rpc("dtf_workforce_history").decodeAs()
    suspend fun attendance():List<AttendanceRow> {
        val uid=Pro.uid?:return emptyList()
        return sb.from("dtf_attendance").select(columns=Columns.list("id","user_id","work_date","clock_in","clock_out","auto_closed")) {
            filter { eq("user_id",uid);gte("work_date",LocalDate.now(ZoneId.of("Africa/Algiers")).minusDays(29).toString()) };order("clock_in",SortOrder.DESCENDING)
        }.decodeList()
    }
    suspend fun sessions():List<WorkforceSession> {
        val uid=Pro.uid?:return emptyList()
        return sb.from("dtf_workforce_sessions").select(columns=Columns.list("id","order_id","started_at","ended_at")) {
            filter {eq("user_id",uid)};order("started_at",SortOrder.DESCENDING);limit(200L)
        }.decodeList()
    }
    suspend fun timer(id:String,start:Boolean) {
        sb.postgrest.rpc("dtf_workforce_timer",buildJsonObject{put("p_order",id);put("p_start",start)})
    }
    suspend fun messages(peer:String):List<WorkforceMessage> {
        val uid=Pro.uid?:return emptyList()
        return sb.from("dtf_workforce_messages").select {
            filter {
                or {
                    and {eq("sender_id",uid);eq("recipient_id",peer)}
                    and {eq("sender_id",peer);eq("recipient_id",uid)}
                }
            };order("created_at",SortOrder.DESCENDING);limit(100L)
        }.decodeList<WorkforceMessage>().asReversed()
    }
    suspend fun send(peer:String,kind:String,body:String) {
        sb.from("dtf_workforce_messages").insert(buildJsonObject{put("recipient_id",peer);put("kind",kind);put("body",body.trim())})
    }
    suspend fun notices():List<WorkforceNotice> {
        val uid=Pro.uid?:return emptyList()
        return sb.from("dtf_personal_push_events").select(columns=Columns.list("id","kind","created_at")) {
            filter {eq("user_id",uid);eq("app","pro")};order("created_at",SortOrder.DESCENDING);limit(100L)
        }.decodeList()
    }
}
private val algiers=ZoneId.of("Africa/Algiers")
private fun localDay(s:String?)=parseTs(s)?.atZoneSameInstant(algiers)?.toLocalDate()
private fun dayLabel(s:String?)=parseTs(s)?.atZoneSameInstant(algiers)?.format(java.time.format.DateTimeFormatter.ofPattern("dd/MM · HH:mm"))?:"—"
private fun noticeLabel(k:String)=when(k){
    "design_task"->"مهمة تصميم جديدة";"print_task"->"طلبية جاهزة للطباعة";"assignment"->"مهمة جديدة"
    "printed"->"انتهاء الطباعة";"fault"->"عطل آلة";"roll"->"رصيد الرولو منخفض";"team_chat"->"رسالة من الفريق"
    else->"تحديث مهمة"
}
private fun historyLabel(k:String)=when(k){
    "ready_to_print"->"أُرسل للطباعة";"printed","ready_pickup"->"اكتملت الطباعة";"in_design"->"تحويل للمصمم";"printing"->"بدء الطباعة";"shipped"->"أُرسل للتوصيل";"delivered"->"تسليم";"rejected"->"رفض";"cancelled"->"إلغاء";else->k
}
@Composable private fun WorkforcePage(content:@Composable ColumnScope.()->Unit) {
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal=16.dp,vertical=10.dp),verticalArrangement=Arrangement.spacedBy(12.dp),content=content)
}
@Composable private fun Metric(label:String,value:String,color:Color,modifier:Modifier=Modifier) {
    Column(modifier.clip(RoundedCornerShape(18.dp)).background(Lux.Surface).border(1.dp,Lux.outline,RoundedCornerShape(18.dp)).padding(12.dp),verticalArrangement=Arrangement.spacedBy(4.dp)) {
        Text(value,style=MaterialTheme.typography.headlineSmall,color=color,fontWeight=FontWeight.ExtraBold)
        Text(label,style=MaterialTheme.typography.labelSmall,color=Lux.Muted)
    }
}
@Composable private fun ActionTile(title:String,subtitle:String,icon:androidx.compose.ui.graphics.vector.ImageVector,onClick:()->Unit) {
    LuxCard(Modifier.fillMaxWidth(),onClick=onClick) {
        Row(verticalAlignment=Alignment.CenterVertically) {
            Box(Modifier.size(44.dp).clip(RoundedCornerShape(14.dp)).background(Lux.Gold.copy(alpha=.13f)),contentAlignment=Alignment.Center){Icon(icon,null,tint=Lux.GoldLight)}
            Spacer(Modifier.width(12.dp))
            Column(Modifier.weight(1f)){Text(title,fontWeight=FontWeight.Bold);Text(subtitle,style=MaterialTheme.typography.bodySmall,color=Lux.Muted)}
        }
    }
}
@Composable internal fun WorkforceHome(vm:ProViewModel,go:(String)->Unit) {
    var history by remember(vm.me?.id){mutableStateOf<List<WorkforceHistory>?>(null)}
    var failure by remember {mutableStateOf<String?>(null)}
    var active by remember(vm.me?.id){mutableStateOf<WorkforceSession?>(null)}
    LaunchedEffect(vm.me?.id,vm.tick,vm.authReady) {
        if(!vm.authReady)return@LaunchedEffect
        try {history=WorkforceData.history();active=WorkforceData.sessions().firstOrNull{it.end==null};failure=null}
        catch(e:CancellationException){throw e}catch(e:Exception){failure=friendlyError(e)}
    }
    val role=vm.role
    val todo=when(role){"designer"->vm.work.filter{it.status=="in_design"};"printer"->vm.work.filter{it.status=="ready_to_print"};else->emptyList()}
    val pending=if(role=="manager")vm.orders.count{it.status=="new"} else todo.count{it.id!=active?.orderId}
    val running=if(role=="printer")vm.work.count{it.status=="printing"&&it.printerId==vm.me?.id} else if(role=="manager")vm.orders.count{it.status in setOf("in_design","ready_to_print","printing")} else if(active!=null)1 else 0
    val today=history?.filter{localDay(it.at)==LocalDate.now(algiers)}
    val taskTab=when(role){"designer"->"desk";"printer"->"station";else->"orders"}
    WorkforcePage {
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(26.dp)).background(Brush.linearGradient(listOf(Lux.Surface2,Lux.Night2))).border(1.dp,Lux.Gold.copy(alpha=.35f),RoundedCornerShape(26.dp)).padding(20.dp),verticalArrangement=Arrangement.spacedBy(10.dp)){
            Row(verticalAlignment=Alignment.CenterVertically){
                Text("NEXUS X",style=MaterialTheme.typography.headlineSmall,color=Lux.GoldLight,fontWeight=FontWeight.ExtraBold,modifier=Modifier.weight(1f))
                StatusDot(if(vm.authReady&&vm.netError==null&&vm.tick>0)Lux.Success else Lux.Muted,false,8)
            }
            Text("WORKFORCE COMPANION · "+(ROLE[role]?:""),color=Lux.Muted,style=MaterialTheme.typography.labelSmall)
            Text("مدة الدوام الحالي",color=Lux.Muted)
            if(vm.since!=null)LiveClock(vm.since,MaterialTheme.typography.displaySmall,Lux.Ivory) else Text("—",style=MaterialTheme.typography.displaySmall)
            Text(if(vm.authReady&&vm.netError==null&&vm.tick>0)"تم تحديث بيانات الورشة" else "بانتظار تحديث البيانات",color=if(vm.authReady&&vm.netError==null&&vm.tick>0)Lux.Success else Lux.Muted,style=MaterialTheme.typography.labelSmall)
        }
        Row(horizontalArrangement=Arrangement.spacedBy(8.dp)){
            Metric("انتظار",if(vm.tick==0)"—" else pending.toString(),Lux.GoldLight,Modifier.weight(1f))
            Metric("قيد العمل",if(vm.tick==0)"—" else running.toString(),Lux.Ivory,Modifier.weight(1f))
            Metric(if(role=="manager")"إجراءات اليوم" else "إنجاز اليوم",today?.size?.toString()?:"—",Lux.Success,Modifier.weight(1f))
        }
        failure?.let{Text("تعذر تحديث السجل: "+it,color=Lux.Danger,style=MaterialTheme.typography.bodySmall)}
        if(role!="manager"&&today!=null) LuxCard(Modifier.fillMaxWidth()){
            Text("الطول النهائي لطلبيات اليوم",color=Lux.Muted,style=MaterialTheme.typography.labelSmall)
            Text(if(today.any{it.length==null})"غير مكتمل" else m2(today.sumOf{it.length?:0.0}/100.0),style=MaterialTheme.typography.headlineSmall,color=Lux.Success)
        }
        if(role=="printer") {
            val machine=vm.board.singleOrNull()
            if(machine==null) Text("بانتظار تعيين المدير للآلة",color=Lux.Muted)
            else LuxCard(Modifier.fillMaxWidth(),highlight=true,onClick={go("machines")}) {
                Text("آلتي · "+machine.name,style=MaterialTheme.typography.titleLarge)
                vm.pxCard(machine)?.let{PxCardPanel(it)}
                Text("فتح تفاصيل الآلة",color=Lux.GoldLight)
            }
        }
        SectionTitle("مساحة العمل")
        active?.let{a->LuxCard(Modifier.fillMaxWidth(),highlight=true){
            Text("مؤقّت مهمة نشط",color=Lux.Success);LiveClock(a.start)
            TextButton(onClick={vm.act{WorkforceData.timer(a.orderId,false)}}){Text("إيقاف المؤقّت")}
        }}
        todo.minByOrNull{it.updatedAt}?.let{o->LuxCard(Modifier.fillMaxWidth(),highlight=true,onClick={go(taskTab)}){
            Text("المهمة التالية · #"+o.label,style=MaterialTheme.typography.titleLarge)
            Text("الطول التقديري: "+com.mydtf.core.ltr("%.1f".format(o.estimatedLengthCm))+" سم",color=Lux.Muted)
            Text("فتح قائمة العمل",color=Lux.GoldLight,fontWeight=FontWeight.Bold)
        }}
        ActionTile("إدارة المهام","الطلبيات الحالية ومراحل العمل",Icons.Rounded.ReceiptLong){go(taskTab)}
        ActionTile("التواصل الداخلي","محادثات خاصة وطلب المساعدة",Icons.Rounded.Chat){go("teamchat")}
        ActionTile("حسابي وإنتاجي","الإنجازات والحضور والإشعارات",Icons.Rounded.Dashboard){go("account")}
        GhostButton("تحديث البيانات",{vm.refresh()},Modifier.fillMaxWidth(),Icons.Rounded.Refresh)
        Text("NEXUS X · Powered by Fares Kahoul",color=Lux.Muted,style=MaterialTheme.typography.labelSmall)
    }
}
@Composable internal fun WorkforceTimer(vm:ProViewModel,orderId:String) {
    var session by remember(orderId){mutableStateOf<WorkforceSession?>(null)}
    var ready by remember(orderId){mutableStateOf(false)}
    var error by remember(orderId){mutableStateOf<String?>(null)}
    var reload by remember {mutableIntStateOf(0)}
    LaunchedEffect(orderId,reload,vm.tick,vm.authReady) {
        if(!vm.authReady)return@LaunchedEffect
        try{session=WorkforceData.sessions().firstOrNull{it.orderId==orderId&&it.end==null};ready=true;error=null}
        catch(e:CancellationException){throw e}catch(e:Exception){ready=false;error=friendlyError(e)}
    }
    LuxCard(Modifier.fillMaxWidth()){
        Text("مؤقّت المهمة",style=MaterialTheme.typography.titleMedium)
        if(session!=null)LiveClock(session?.start) else Text(if(ready)"متوقف" else "بانتظار الخادم",color=Lux.Muted)
        Text("ابدأ المؤقّت عند العمل فعلياً في Photoshop أو الطباعة. بدء مهمة أخرى يوقف المؤقّت السابق.",color=Lux.Muted,style=MaterialTheme.typography.bodySmall)
        error?.let{Text(it,color=Lux.Danger)}
        GoldButton(if(session==null)"بدء / استئناف العمل" else "إيقاف مؤقت",enabled=ready&&vm.authReady&&!vm.busy,modifier=Modifier.fillMaxWidth(),onClick={
            vm.act(onDone={e->error=e;reload++}){WorkforceData.timer(orderId,session==null)}
        })
        if(!ready)TextButton(onClick={reload++}){Text("إعادة المحاولة")}
    }
}
@Composable internal fun WorkforceAccount(vm:ProViewModel) {
    val c=LocalContext.current
    var section by remember {mutableStateOf("home")}
    var history by remember(vm.me?.id){mutableStateOf<List<WorkforceHistory>?>(null)}
    var attendance by remember(vm.me?.id){mutableStateOf<List<AttendanceRow>?>(null)}
    var notices by remember(vm.me?.id){mutableStateOf<List<WorkforceNotice>?>(null)}
    var sessions by remember(vm.me?.id){mutableStateOf<List<WorkforceSession>?>(null)}
    var failure by remember{mutableStateOf<String?>(null)}
    var reload by remember{mutableIntStateOf(0)}
    LaunchedEffect(section,reload,vm.authReady,vm.me?.id,vm.tick){
        if(!vm.authReady)return@LaunchedEffect
        try{
            when(section){"history"->{history=WorkforceData.history();sessions=WorkforceData.sessions()};"attendance"->attendance=WorkforceData.attendance();"notices"->notices=WorkforceData.notices()}
            failure=null
        }catch(e:CancellationException){throw e}catch(e:Exception){failure=friendlyError(e)}
    }
    androidx.activity.compose.BackHandler(section!="home"){section="home"}
    WorkforcePage{
        if(section!="home")TextButton(onClick={section="home"}){Text("رجوع إلى حسابي")}
        failure?.let{Text(it,color=Lux.Danger);TextButton(onClick={reload++}){Text("إعادة التحميل")}}
        when(section){
            "home"->{
                LuxCard(Modifier.fillMaxWidth(),highlight=true){
                    Text(vm.me?.fullName.orEmpty(),style=MaterialTheme.typography.headlineSmall)
                    Text(ROLE[vm.role].orEmpty(),color=Lux.GoldLight)
                    if(vm.since!=null){Text("الدوام الحالي",color=Lux.Muted);LiveClock(vm.since)}
                }
                ActionTile("مركز الأداء","إنجازات آخر 30 يوماً ومؤقتات العمل",Icons.Rounded.ReceiptLong){section="history"}
                ActionTile("الحضور والانصراف","سجل الدوام الفعلي",Icons.Rounded.AccessTime){section="attendance"}
                ActionTile("مركز الإشعارات","أحداث الحساب خلال آخر 7 أيام",Icons.Rounded.Notifications){section="notices"}
                ActionTile("المظهر","Graphite · AMOLED · Light",Icons.Rounded.Palette){section="theme"}
                ActionTile("إعدادات الصوت","تحكم بنغمات وفئات إشعارات Android",Icons.Rounded.Settings){
                    c.startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE,c.packageName))
                }
            }
            "history"->{
                SectionTitle("سجل الإنجازات · آخر 30 يوماً")
                val rows=history
                if(rows==null)Text("بانتظار البيانات",color=Lux.Muted) else {
                    val today=rows.filter{localDay(it.at)==LocalDate.now(algiers)}
                    val week=rows.filter{(localDay(it.at)?:LocalDate.MIN)>=LocalDate.now(algiers).minusDays(6)}
                    Row(horizontalArrangement=Arrangement.spacedBy(8.dp)){Metric("اليوم",today.size.toString(),Lux.Success,Modifier.weight(1f));Metric("7 أيام",week.size.toString(),Lux.GoldLight,Modifier.weight(1f));Metric("30 يوماً",rows.size.toString(),Lux.Ivory,Modifier.weight(1f))}
                    if(rows.isEmpty())Text("لا يوجد إنجاز مسجّل في هذه الفترة",color=Lux.Muted)
                    rows.take(100).forEach{r->LuxCard(Modifier.fillMaxWidth()){Text("#"+r.code+" · "+historyLabel(r.kind),fontWeight=FontWeight.Bold);Text(dayLabel(r.at)+(r.length?.let{" · "+m2(it/100.0)}?:""),color=Lux.Muted)}}
                    if(rows.size>100)Text("عرض آخر 100 حدث من السجل",color=Lux.Muted)
                }
                SectionTitle("جلسات المؤقّت المسجّلة")
                sessions?.take(30)?.forEach{s->LuxCard(Modifier.fillMaxWidth()){
                    val end=parseTs(s.end);val start=parseTs(s.start)
                    Text("بدء "+dayLabel(s.start),fontWeight=FontWeight.Bold)
                    if(s.end==null)LiveClock(s.start) else Text(if(start!=null&&end!=null)dur(Duration.between(start,end).toMinutes().coerceAtLeast(0)) else "—",color=Lux.Muted)
                }}
                Text("الإنجازات من أحداث الطلبية المسجلة باسمك، والطول هو القيمة النهائية الحالية. المؤقّت اختياري ولا يقيس وقت Photoshop آلياً.",color=Lux.Muted,style=MaterialTheme.typography.bodySmall)
            }
            "attendance"->{
                SectionTitle("سجل الحضور · آخر 30 يوماً")
                val rows=attendance
                if(rows==null)Text("بانتظار البيانات",color=Lux.Muted) else {
                    val mins=rows.sumOf{r->val start=parseTs(r.clockIn);val end=parseTs(r.clockOut);if(start!=null&&end!=null)Duration.between(start,end).toMinutes().coerceAtLeast(0) else 0L}
                    Metric("مدة الدوام المغلق","${mins/60} س ${mins%60} د",Lux.Success,Modifier.fillMaxWidth())
                    if(rows.isEmpty())Text("لا توجد سجلات",color=Lux.Muted)
                    rows.forEach{r->LuxCard(Modifier.fillMaxWidth()){Text(r.workDate,style=MaterialTheme.typography.titleMedium);Text("دخول "+hhmm(r.clockIn)+" · خروج "+(if(r.clockOut==null)"مستمر" else hhmm(r.clockOut)),color=Lux.Muted);if(r.autoClosed)Text("إغلاق تلقائي",color=Lux.GoldLight)}}
                }
            }
            "notices"->{
                SectionTitle("أحداث الإشعارات")
                Text("سجل الأحداث على الخادم، وليس إثباتاً لوصول الصوت إلى الهاتف.",color=Lux.Muted,style=MaterialTheme.typography.bodySmall)
                if(notices==null)Text("بانتظار البيانات") else if(notices!!.isEmpty())Text("لا توجد إشعارات حديثة",color=Lux.Muted)
                notices.orEmpty().forEach{n->LuxCard(Modifier.fillMaxWidth()){Text(noticeLabel(n.kind),fontWeight=FontWeight.Bold);Text(dayLabel(n.at),color=Lux.Muted)}}
                GhostButton("إعدادات الإشعارات",{c.startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE,c.packageName))},Modifier.fillMaxWidth())
            }
            "theme"->{
                SectionTitle("هوية Nexus X")
                listOf(AdminAppearance.NEXUS,AdminAppearance.AMOLED,AdminAppearance.DAY).forEach{mode->
                    LuxCard(Modifier.fillMaxWidth(),highlight=Lux.appearance==mode,onClick={
                        Lux.selectAdminAppearance(mode);c.getSharedPreferences("nexus_appearance",0).edit().putString("theme",mode.name).apply()
                    }){Text(mode.title,fontWeight=FontWeight.Bold);Text(mode.subtitle,color=Lux.Muted)}
                }
            }
        }
    }
}
@Composable internal fun WorkforceChat(vm:ProViewModel) {
    val uid=vm.me?.id
    val peers=vm.staff.filter{it.active&&it.id!=uid&&it.role in listOf("admin","manager","designer","printer")}
    var selected by remember(uid){mutableStateOf<String?>(null)}
    val peer=peers.firstOrNull{it.id==selected}
    var messages by remember(uid,selected){mutableStateOf<List<WorkforceMessage>>(emptyList())}
    var body by remember(uid,selected){mutableStateOf("")}
    var help by remember(uid,selected){mutableStateOf(false)}
    var err by remember(uid,selected){mutableStateOf<String?>(null)}
    var loading by remember(uid,selected){mutableStateOf(true)}
    var sending by remember{mutableStateOf(false)}
    var reload by remember{mutableIntStateOf(0)}
    val scope=rememberCoroutineScope()
    LaunchedEffect(vm.authReady){if(vm.authReady)vm.reloadStaff()}
    LaunchedEffect(uid,selected,vm.foreground,vm.authReady,reload){
        if(uid==null||selected==null||!vm.foreground||!vm.authReady)return@LaunchedEffect
        val target=selected?:return@LaunchedEffect
        while(isActive){
            try{messages=WorkforceData.messages(target);err=null;loading=false}
            catch(e:CancellationException){throw e}catch(e:Exception){err=friendlyError(e);loading=false}
            delay(5000)
        }
    }
    Column(Modifier.fillMaxSize().padding(16.dp).imePadding(),verticalArrangement=Arrangement.spacedBy(10.dp)){
        if(peer==null){
            SectionTitle("التواصل مع الفريق")
            Text("رسائل داخلية خاصة · لا تظهر للزبائن",color=Lux.Muted)
            vm.staffError?.let{Text(it,color=Lux.Danger)}
            TextButton(onClick={scope.launch{vm.reloadStaff()}}){Text("تحديث الفريق")}
            LazyColumn(verticalArrangement=Arrangement.spacedBy(8.dp)){
                items(peers,key={it.id}){p->ActionTile(p.fullName,ROLE[p.role].orEmpty(),Icons.Rounded.Chat){selected=p.id}}
                if(peers.isEmpty())item{Text(if(vm.staffLoading)"جارٍ التحميل…" else "لا توجد حسابات متاحة",color=Lux.Muted)}
            }
        } else{
            Row(verticalAlignment=Alignment.CenterVertically){Column(Modifier.weight(1f)){Text(peer.fullName,style=MaterialTheme.typography.titleLarge);Text(ROLE[peer.role].orEmpty(),color=Lux.Muted)};TextButton(onClick={selected=null}){Text("رجوع")}}
            androidx.activity.compose.BackHandler{selected=null}
            err?.let{Text(it,color=Lux.Danger)}
            LazyColumn(Modifier.weight(1f),reverseLayout=true,verticalArrangement=Arrangement.spacedBy(8.dp)){
                items(messages.asReversed(),key={it.id}){m->
                    val mine=m.sender==uid
                    Box(Modifier.fillMaxWidth(),contentAlignment=if(mine)Alignment.CenterStart else Alignment.CenterEnd){
                        Column(Modifier.widthIn(max=300.dp).clip(RoundedCornerShape(16.dp)).background(if(mine)Lux.Gold.copy(alpha=.15f)else Lux.Surface).padding(12.dp)){
                            if(m.kind=="help")Text("طلب مساعدة",color=Lux.GoldLight,fontWeight=FontWeight.Bold)
                            Text(m.body);Text(dayLabel(m.at),style=MaterialTheme.typography.labelSmall,color=Lux.Muted)
                        }
                    }
                }
                if(messages.isEmpty())item{Text(if(loading)"جارٍ التحميل…" else "ابدأ محادثة جديدة",color=Lux.Muted)}
            }
            if(peer.role in listOf("admin","manager"))Row(verticalAlignment=Alignment.CenterVertically){Checkbox(help,{help=it});Text("طلب مساعدة / إبلاغ عن مشكلة")}
            LuxField(body,{body=it.take(2000)},"اكتب رسالتك")
            GoldButton(if(help)"إرسال طلب المساعدة" else "إرسال",enabled=body.isNotBlank()&&!sending&&vm.authReady,loading=sending,modifier=Modifier.fillMaxWidth(),onClick={
                val target=peer.id;val value=body.trim();val kind=if(help)"help" else "chat"
                sending=true
                scope.launch{
                    try{WorkforceData.send(target,kind,value);body="";help=false;reload++}
                    catch(e:CancellationException){throw e}catch(e:Exception){err=friendlyError(e)}
                    finally{sending=false}
                }
            })
        }
    }
}
@Composable internal fun WorkforceManagerTools(vm:ProViewModel) {
    var machines by remember {mutableStateOf(false)}
    Column(Modifier.fillMaxSize()){
        Row(Modifier.fillMaxWidth().padding(horizontal=16.dp),horizontalArrangement=Arrangement.spacedBy(8.dp)){
            TextButton(onClick={machines=false},modifier=Modifier.weight(1f)){Text("القيادة",color=if(!machines)Lux.GoldLight else Lux.Muted)}
            TextButton(onClick={machines=true},modifier=Modifier.weight(1f)){Text("الآلات",color=if(machines)Lux.GoldLight else Lux.Muted)}
        }
        Box(Modifier.weight(1f)){if(machines)MachinesScreen(vm)else Cockpit(vm)}
    }
}
@Composable internal fun WorkforceTeam(vm:ProViewModel) {
    var clients by remember {mutableStateOf(false)}
    Column(Modifier.fillMaxSize()){
        if(vm.isMgr)Row(Modifier.fillMaxWidth().padding(horizontal=16.dp)){
            TextButton(onClick={clients=false},modifier=Modifier.weight(1f)){Text("الفريق",color=if(!clients)Lux.GoldLight else Lux.Muted)}
            TextButton(onClick={clients=true},modifier=Modifier.weight(1f)){Text("الزبائن",color=if(clients)Lux.GoldLight else Lux.Muted)}
        }
        Box(Modifier.weight(1f)){if(vm.isMgr&&clients)ChatMgr(vm)else WorkforceChat(vm)}
    }
}
