package com.mydtf.pro

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Logout
import androidx.compose.material.icons.rounded.Brush
import androidx.compose.material.icons.rounded.Chat
import androidx.compose.material.icons.rounded.Dashboard
import androidx.compose.material.icons.rounded.GridView
import androidx.compose.material.icons.rounded.Inventory2
import androidx.compose.material.icons.rounded.Print
import androidx.compose.material.icons.rounded.ReceiptLong
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.platform.LocalContext
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.mydtf.client.ui.components.LuxField
import com.mydtf.client.ui.components.bouncyClick
import com.mydtf.client.ui.theme.Lux

data class Tab(val id: String, val label: String, val icon: ImageVector)

@Composable
fun ProShell(vm: ProViewModel) {
    if (!com.mydtf.client.BuildConfig.ADMIN) com.mydtf.client.push.PersonalPushEffect(vm.me?.id,vm.role)
    val tabs = (if (com.mydtf.client.BuildConfig.ADMIN) listOf(
        Tab("control", "القيادة", Icons.Rounded.Dashboard), Tab("orders", "الطلبيات", Icons.Rounded.ReceiptLong),
        Tab("machines", "الآلات", Icons.Rounded.Inventory2), Tab("chat", "الدردشة", Icons.Rounded.Chat),
        Tab("more", "المزيد", Icons.Rounded.GridView),
    ) else listOf(Tab("home","القيادة",Icons.Rounded.Dashboard)) + when (vm.role) {
        "printer" -> listOf(Tab("station","المهام",Icons.Rounded.Print),Tab("machines","آلتي",Icons.Rounded.Inventory2))
        "designer" -> listOf(Tab("desk","المهام",Icons.Rounded.Brush))
        else -> listOf(Tab("orders","الطلبيات",Icons.Rounded.ReceiptLong),Tab("tools","الورشة",Icons.Rounded.Inventory2))
    } + listOf(Tab("teamchat","التواصل",Icons.Rounded.Chat),Tab("account","حسابي",Icons.Rounded.GridView),Tab("nexus","Nexus",Icons.Rounded.ReceiptLong))) + listOf(Tab("eco","Eco",Icons.Rounded.Print))
    var sel by remember { mutableIntStateOf(0) }
    var askOut by remember { mutableStateOf(false) }
    var appearance by remember { mutableStateOf(false) }
    var controls by remember { mutableStateOf(false) }
    var search by remember { mutableStateOf(false) }
    var target by remember { mutableStateOf<Pair<String,String>?>(null) }
    val motion=com.mydtf.client.ui.components.motionEnabled()
    var moreSection by remember { mutableStateOf<String?>(null) }
    val context = LocalContext.current
    val noticeActive = vm.foreground && vm.authReady && com.mydtf.client.BuildConfig.ADMIN && vm.role == "admin"
    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { NexusAlerts.schedule(context) }
    LaunchedEffect(noticeActive) {
        if (noticeActive) {
            val p = context.getSharedPreferences("nexus_notice_settings", android.content.Context.MODE_PRIVATE)
            if (android.os.Build.VERSION.SDK_INT >= 33 && !NexusAlerts.allowed(context) && !p.getBoolean("asked", false)) {
                p.edit().putBoolean("asked",true).apply()
                permission.launch(android.Manifest.permission.POST_NOTIFICATIONS)
            }
            NexusAlerts.schedule(context)
            while (isActive) {
                try { NexusAlerts.scan(context) } catch (e: kotlinx.coroutines.CancellationException) { throw e } catch (_: Exception) { }
                delay(15000L)
            }
        }
    }
    fun go(dest:String,id:String?=null){val i=tabs.indexOfFirst{it.id==dest};if(i>=0){target=id?.let{dest to it};sel=i}}
    val route = NexusAlerts.destination.value
    LaunchedEffect(route) {
        if (route != null && (com.mydtf.client.BuildConfig.ADMIN || route in setOf("machines","eco"))) {
            val tab = if (route == "printexp" || route == "notifications" || route == "teamchat") "more" else route
            moreSection = if (tab == "more") route else null
            tabs.indexOfFirst { it.id == tab }.takeIf { it >= 0 }?.let { sel = it }
            NexusAlerts.destination.value = null
        }
    }
    val monitor = vm.foreground && vm.authReady && vm.role in setOf("admin","manager","printer") && (com.mydtf.client.ui.components.TitaniumPrefs.island || tabs.getOrNull(sel)?.id in listOf("control", "machines","station","home","tools"))
    val fastMonitor=tabs.getOrNull(sel)?.id in listOf("control","machines","station","home","tools")
    LaunchedEffect(monitor,fastMonitor) {
        if (monitor) while (isActive) { vm.pollPrintExp(); delay(if(fastMonitor)10000L else 20000L) }
    }
    LaunchedEffect(monitor) {
        if (monitor) while (isActive) { vm.tickPrintExp(); delay(1000L) }
    }
    Box(Modifier.fillMaxSize().background(Lux.nightBrush)) {
    com.mydtf.client.ui.components.TitaniumBackdrop(Modifier.matchParentSize())
    Column(Modifier.fillMaxSize()) {
        TopBar(vm, onOut = { askOut = true }, onAppearance={controls=true})
        if(com.mydtf.client.ui.components.TitaniumPrefs.island && vm.role in setOf("admin","manager","printer"))TitaniumIsland(vm, onMachine={eco->tabs.indexOfFirst{it.id==(if(eco)"eco" else if(tabs.any{it.id=="machines"})"machines" else "tools")}.takeIf{it>=0}?.let{sel=it}})
        vm.netError?.let { e ->
            Row(Modifier.fillMaxWidth().background(Lux.Danger.copy(alpha = .16f)).padding(horizontal = 14.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                Text("تعذّر تحديث البيانات: $e", color = Lux.Danger, style = MaterialTheme.typography.bodySmall, modifier = Modifier.weight(1f))
                androidx.compose.material3.TextButton(onClick = { vm.refresh() }, modifier = Modifier.heightIn(min = 48.dp)) { Text("إعادة المحاولة", color = Lux.Gold, fontWeight = FontWeight.Bold) }
            }
        }
        Box(Modifier.weight(1f)) {
            AnimatedContent(sel, transitionSpec = { if(motion)(slideInHorizontally { if (targetState > initialState) -it / 8 else it / 8 } + fadeIn()) togetherWith fadeOut() else androidx.compose.animation.EnterTransition.None togetherWith androidx.compose.animation.ExitTransition.None }, label = "tab") { i ->
                when (tabs.getOrNull(i)?.id) {
                    "home" -> WorkforceHome(vm) { dest -> tabs.indexOfFirst { it.id == dest }.takeIf { it >= 0 }?.let { sel = it } }
                    "teamchat" -> WorkforceTeam(vm)
                    "account" -> WorkforceAccount(vm)
                    "nexus" -> IndependentNexusScreen(vm)
                    "tools" -> WorkforceManagerTools(vm)
                    "station" -> PrinterStation(vm)
                    "desk" -> DesignerDesk(vm,target?.takeIf{it.first=="desk"}?.second){target=null}
                    "control" -> Cockpit(vm)
                    "orders" -> OrdersMgr(vm,target?.takeIf{it.first=="orders"}?.second){target=null}
                    "machines" -> MachinesScreen(vm,target?.takeIf{it.first=="machines"}?.second){target=null}
                    "eco" -> com.mydtf.client.ui.eco.EcoScreen(vm.role,vm.me?.id)
                    "chat" -> ChatMgr(vm,target?.takeIf{it.first=="chat"}?.second){target=null}
                    "more" -> AdminMore(vm, moreSection) { moreSection = null }
                    else -> {}
                }
            }
        }
        if (tabs.size > 1) BottomBar(tabs, sel, badges = mapOf("orders" to vm.orders.count { it.status == "new" }, "chat" to vm.convs.sumOf { it.unread }, "desk" to vm.work.count { it.status == "in_design" }, "station" to vm.work.count { it.status == "ready_to_print" })) { target=null;sel = it }
    }
    }
    if(controls)TitaniumControl(vm,tabs,onClose={controls=false},onSearch={controls=false;search=true},onAppearance={controls=false;appearance=true},onRoute={controls=false;go(it)})
    if(search){
        val items=buildList<com.mydtf.client.ui.components.TitaniumSearchItem>{
            if(vm.isMgr){
                vm.orders.forEach{o->add(com.mydtf.client.ui.components.TitaniumSearchItem("order:"+o.id,"طلبية #"+o.code,o.shipName.orEmpty(),"DTF",listOf(o.code.toString(),o.trackingNumber.orEmpty(),o.status)){go("orders",o.id)})}
                if(tabs.any{it.id=="chat"})vm.convs.forEach{c->add(com.mydtf.client.ui.components.TitaniumSearchItem("client:"+c.clientId,c.fullName?:"زبون","محادثة الزبون","الزبائن",listOf(c.phone.orEmpty())){go("chat",c.clientId)})}
            }
            if(vm.role=="designer")vm.work.filter{it.status=="in_design"}.forEach{o->add(com.mydtf.client.ui.components.TitaniumSearchItem("work:"+o.id,"طلبية #"+o.code,o.clientName.orEmpty(),"التصميم",listOf(o.code.toString())){go("desk",o.id)})}
            if(tabs.any{it.id=="machines"})vm.board.forEach{m->add(com.mydtf.client.ui.components.TitaniumSearchItem("machine:"+m.id,m.name,m.model.orEmpty(),"الآلات",listOf(m.code.toString())){go("machines",m.id)})}
            tabs.forEach{t->add(com.mydtf.client.ui.components.TitaniumSearchItem("nav:"+t.id,t.label,"فتح القسم","التنقل",listOf(t.id)){go(t.id)})}
        }
        com.mydtf.client.ui.components.TitaniumSearch(items,onClose={search=false})
    }
    if(appearance)com.mydtf.client.ui.components.TitaniumSettings(onClose={appearance=false},staff=true)
    if (askOut) {
        Dialog(onDismissRequest = { askOut = false }, properties = DialogProperties(usePlatformDefaultWidth = false)) {
            if (vm.role == "admin") Box(Modifier.fillMaxSize().background(Lux.nightBrush), contentAlignment = Alignment.Center) {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text("الخروج من الحساب؟", style = MaterialTheme.typography.titleLarge)
                    Row { TextButton(onClick = { askOut = false; vm.logout() }) { Text("خروج", color = Lux.Danger) }; TextButton(onClick = { askOut = false }) { Text("إلغاء") } }
                }
            } else PinScreen("تسجيل الخروج", "أدخل رمزك السري لإنهاء يوم العمل", vm.me?.fullName?.firstOrNull()?.toString() ?: "?", vm.pinError, vm.pinShake,
                { vm.clockOut(it) { askOut = false } }) { TextButton(onClick = { askOut = false }) { Text("إلغاء", color = Lux.Muted) } }
        }
    }
}

@Composable
private fun TopBar(vm: ProViewModel, onOut: () -> Unit, onAppearance:()->Unit) {
    var closing by remember { mutableStateOf(false) }
    var note by remember { mutableStateOf("") }
    Row(Modifier.fillMaxWidth().statusBarsPadding().padding(horizontal = 16.dp, vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.size(42.dp).clip(CircleShape).background(Lux.goldBrush), contentAlignment = Alignment.Center) {
            Text(vm.me?.fullName?.firstOrNull()?.toString() ?: "?", color = Lux.OnAccent, fontWeight = FontWeight.ExtraBold)
        }
        Spacer(Modifier.width(10.dp))
        Column(Modifier.weight(1f)) {
            Text(vm.me?.fullName ?: "", style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(if (com.mydtf.client.BuildConfig.ADMIN) "NEXUS PRO · المدير" else ROLE[vm.role] ?: "", style = MaterialTheme.typography.labelSmall, color = Lux.Muted)
                if (vm.since != null) { Text("  ·  ", color = Lux.Muted); LiveClock(vm.since, MaterialTheme.typography.labelMedium, Lux.Success) }
            }
        }
        if (vm.isMgr) {
            val open = vm.shop.isOpen
            val c = if (open) Lux.Success else Lux.Danger
            Row(
                Modifier.clip(CircleShape).background(c.copy(alpha = 0.12f)).border(1.dp, c.copy(alpha = 0.4f), CircleShape)
                    .bouncyClick { if (open) closing = true else vm.act { Pro.setOpen(true, null) } }.padding(horizontal = 10.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                StatusDot(c, pulse = open, size = 7)
                Text(if (open) "تعمل" else "مغلقة", color = c, style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.Bold)
            }
            Spacer(Modifier.width(6.dp))
        }
        Box(Modifier.size(40.dp).clip(CircleShape).background(Lux.Surface).bouncyClick(onClick=onAppearance),contentAlignment=Alignment.Center){Icon(Icons.Rounded.GridView,"إعدادات المظهر",tint=Lux.GoldLight)}
        Spacer(Modifier.width(4.dp))
        Box(Modifier.size(40.dp).clip(CircleShape).background(Lux.Surface).bouncyClick(onClick = onOut), contentAlignment = Alignment.Center) {
            Icon(Icons.AutoMirrored.Rounded.Logout, "خروج", tint = Lux.Danger)
        }
    }
    if (closing) AlertDialog(
        onDismissRequest = { closing = false },
        title = { Text("إغلاق الورشة؟") },
        text = { Column { Text("يرى الزبائن أن الورشة مغلقة، وتُعالج طلبياتهم عند الفتح.", color = Lux.Muted); Spacer(Modifier.height(10.dp)); LuxField(note, { note = it }, "رسالة للزبائن (اختياري)") } },
        confirmButton = { TextButton(onClick = { closing = false; vm.act { Pro.setOpen(false, note.ifBlank { null }) }; note = "" }) { Text("إغلاق", color = Lux.Danger) } },
        dismissButton = { TextButton(onClick = { closing = false }) { Text("إلغاء") } },
        containerColor = Lux.Surface,
    )
}

/** Barre du bas avec pastille qui glisse sous l'onglet actif. */
@Composable
private fun BottomBar(tabs: List<Tab>, sel: Int, badges: Map<String, Int>, onSel: (Int) -> Unit) {
    com.mydtf.client.ui.components.TitaniumBar(tabs.map{com.mydtf.client.ui.components.TitaniumTab(it.id,it.label,it.icon,badges[it.id]?:0)},tabs.getOrNull(sel)?.id.orEmpty(),onSelect={id->tabs.indexOfFirst{it.id==id}.takeIf{it>=0}?.let(onSel)})
}

val Transparent = Color.Transparent
