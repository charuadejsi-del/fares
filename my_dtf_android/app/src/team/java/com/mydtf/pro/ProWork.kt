package com.mydtf.pro

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Build
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.ContentCut
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Warning
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.material3.TextButton
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.imePadding
import androidx.compose.ui.text.style.TextOverflow
import coil.compose.AsyncImage
import com.mydtf.client.ui.components.EmptyState
import com.mydtf.client.ui.components.FilmPreview
import com.mydtf.client.ui.components.GhostButton
import com.mydtf.client.ui.components.GoldButton
import com.mydtf.client.ui.components.LuxCard
import com.mydtf.client.ui.components.LuxField
import com.mydtf.client.ui.components.SectionTitle
import com.mydtf.client.ui.components.Shimmer
import com.mydtf.client.ui.components.bouncyClick
import com.mydtf.client.ui.components.previewPalette
import com.mydtf.client.ui.components.staggerIn
import com.mydtf.client.ui.theme.Lux
import com.mydtf.core.NestItem
import com.mydtf.core.NestingEngine
import kotlinx.coroutines.launch

// ---------------- Miniatures (cache mémoire) ----------------
object Thumbs {
    val imgs = mutableStateMapOf<String, List<Img>>()
    val urls = mutableStateMapOf<String, String>()
    suspend fun load(ids: List<String>) {
        for (id in ids.filter { it !in imgs }) {
            val l = runCatching { Pro.images(id) }.getOrNull() ?: continue
            imgs[id] = l
            urls.putAll(Pro.signed(l.map { it.thumbPath ?: it.storagePath }.filter { it !in urls }))
        }
    }
}

@Composable
fun ThumbStrip(orderId: String, size: Int = 56, max: Int = 4) {
    val list = Thumbs.imgs[orderId].orEmpty()
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        list.take(max).forEach { im ->
            Box(Modifier.size(size.dp).clip(RoundedCornerShape(12.dp)).background(Lux.Surface2).border(1.dp, Lux.Gold.copy(alpha = 0.12f), RoundedCornerShape(12.dp))) {
                AsyncImage(Thumbs.urls[im.thumbPath ?: im.storagePath], null, contentScale = ContentScale.Fit, modifier = Modifier.fillMaxSize().padding(3.dp))
                Text("×${im.quantity}", style = MaterialTheme.typography.labelSmall, color = Color.White,
                    modifier = Modifier.align(Alignment.BottomStart).clip(RoundedCornerShape(6.dp)).background(Color(0xAA000000)).padding(horizontal = 4.dp))
            }
        }
        if (list.size > max) Box(Modifier.size(size.dp).clip(RoundedCornerShape(12.dp)).background(Lux.Surface2), contentAlignment = Alignment.Center) { Text("+${list.size - max}", color = Lux.Muted) }
        if (list.isEmpty()) Shimmer(Modifier.size(size.dp), RoundedCornerShape(12.dp))
    }
}

/** Message éphémère simple. */
@Composable
fun rememberSnack(): Pair<String?, (String?) -> Unit> {
    var msg by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(msg) { if (msg != null) { kotlinx.coroutines.delay(3200); msg = null } }
    return msg to { m: String? -> msg = m }
}

@Composable
fun Snack(msg: String?, modifier: Modifier = Modifier) {
    androidx.compose.animation.AnimatedVisibility(msg != null, modifier, enter = androidx.compose.animation.slideInVertically { it } + androidx.compose.animation.fadeIn(),
        exit = androidx.compose.animation.fadeOut()) {
        Box(Modifier.padding(16.dp).fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Lux.Surface2).border(1.dp, Lux.Gold.copy(alpha = 0.4f), RoundedCornerShape(16.dp)).padding(14.dp)) {
            Text(msg ?: "", color = Lux.Ivory)
        }
    }
}

// =========================== Poste d'impression ===========================
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PrinterStation(vm: ProViewModel) {
    val ctx = LocalContext.current
    val prefs = remember { ctx.getSharedPreferences("pro", 0) }
    var myMachine by remember { mutableStateOf(prefs.getString("machine", null)) }
    val machines = vm.board.filter { it.active }
    val cur = if(vm.role=="printer")machines.singleOrNull() else machines.firstOrNull { it.id == myMachine } ?: machines.firstOrNull()
    val queue = vm.work.filter { it.status == "ready_to_print" }
    val mine = vm.work.filter { it.status == "printing" && it.printerId == Pro.uid && it.machineId==cur?.id }
    val today = java.time.LocalDate.now()
    val done = vm.work.filter { it.status in setOf("printed", "ready_pickup") && it.printerId == Pro.uid && parseTs(it.updatedAt)?.toLocalDate() == today }
    val (snack, show) = rememberSnack()
    var sheetMachine by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(vm.tick) { Thumbs.load((queue + mine).map { it.id }) }

    Box(Modifier.fillMaxSize()) {
        LazyColumn(contentPadding = PaddingValues(16.dp, 4.dp, 16.dp, 90.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            if (cur==null) { item { EmptyState(Icons.Rounded.Build, "بانتظار تعيين الآلة", "المدير وحده يحدد الآلة المسؤولة عنها"); GhostButton("تحديث",{vm.refresh()},Modifier.fillMaxWidth()) }; return@LazyColumn }
            if(vm.role!="printer") item {
                Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    machines.forEach { m ->
                        val on = m.id == cur?.id
                        Row(Modifier.clip(CircleShape).background(if (on) Lux.Gold.copy(alpha = 0.16f) else Lux.Surface).border(1.dp, if (on) Lux.Gold else Lux.Surface2, CircleShape)
                            .bouncyClick { myMachine = m.id; prefs.edit().putString("machine", m.id).apply() }.padding(horizontal = 14.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                            StatusDot(mstate(m.status).color, m.status == "running" || m.status == "down", 6)
                            Text(m.name, fontWeight = FontWeight.Bold, color = if (on) Lux.GoldLight else Lux.Ivory)
                        }
                    }
                }
            }
            cur?.let { m -> item {
                SectionTitle("NEXUS X V7 · مهام الطباعة")
                if(vm.role=="printer") LuxCard(Modifier.fillMaxWidth()) {
                    Text("الآلة المخصصة: "+m.name,fontWeight=FontWeight.Bold)
                    Text("لمتابعة الملف والأمتار مباشرة، افتح تبويب «آلتي».",color=Lux.Muted,style=MaterialTheme.typography.bodySmall)
                } else { MachineCard(m,big=true,px=vm.pxCard(m)){sheetMachine=m.id};IndustrialLiveDetails(vm,m) }
            } }
            item {
                LuxCard(Modifier.fillMaxWidth()) {
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceEvenly) {
                        Stat("طبعت اليوم", "${done.size}", m2(done.sumOf { it.billedMeters }))
                        Stat("في الطابور", "${queue.size}", m2(queue.sumOf { it.billedMeters }))
                        Stat("عندي الآن", "${mine.size}", null, Lux.Success)
                    }
                    if(vm.role!="printer") vm.supplies.forEach { s ->
                        val low = s.stock <= s.alert
                        Spacer(Modifier.height(8.dp))
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(if (s.kind == "ink") "الحبر" else "البودرة", style = MaterialTheme.typography.labelMedium, modifier = Modifier.width(56.dp))
                            Gauge((s.stock / maxOf(s.alert * 4, s.stock, 1.0)).toFloat(), low, Modifier.weight(1f))
                            Text(com.mydtf.core.ltr("%.2f".format(s.stock.coerceAtLeast(0.0) / 1000)) + if (s.kind == "ink") " ل" else " كغ",
                                style = MaterialTheme.typography.labelMedium, color = if (low) Lux.Danger else Lux.Muted, modifier = Modifier.padding(start = 8.dp))
                        }
                    }
                }
            }
            if (mine.isNotEmpty()) {
                item { SectionTitle("قيد الطباعة عندي") }
                itemsIndexed(mine, key = { _, o -> "m" + o.id }) { i, o ->
                    LuxCard(Modifier.fillMaxWidth().staggerIn(i), highlight = true) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f)) {
                                Text("طلبية CMD${o.label}", style = MaterialTheme.typography.titleMedium)
                                Text(m2(o.billedMeters) + " · " + (machines.firstOrNull { it.id == o.machineId }?.name ?: ""), color = Lux.Muted, style = MaterialTheme.typography.bodySmall)
                            }
                            LiveClock(o.printStartedAt ?: o.updatedAt, MaterialTheme.typography.headlineSmall)
                        }
                        Spacer(Modifier.height(10.dp)); ThumbStrip(o.id)
                        Spacer(Modifier.height(12.dp))
                        if (!com.mydtf.client.BuildConfig.ADMIN) WorkforceTimer(vm,o.id)
                        var ok by remember { mutableStateOf(false) }
                        GoldButton("انتهت الطباعة", icon = Icons.Rounded.CheckCircle, success = ok, loading = vm.busy && !ok, modifier = Modifier.fillMaxWidth(),
                            onClick = { vm.act(onDone = { e -> if (e == null) ok = true else show(e) }) { Pro.finishPrinting(o.id) } })
                    }
                }
            }
            item { SectionTitle("طابور الطباعة") }
            if (queue.isEmpty()) item { EmptyState(Icons.Rounded.CheckCircle, "الطابور فارغ", "ستظهر هنا الملفات الجاهزة للطباعة مباشرة") }
            itemsIndexed(queue, key = { _, o -> "q" + o.id }) { i, o ->
                val blocked = cur == null || cur.status == "down" || cur.status == "maintenance"
                LuxCard(Modifier.fillMaxWidth().staggerIn(i), highlight = i == 0) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text("طلبية CMD${o.label}", style = MaterialTheme.typography.titleMedium)
                            Text("${o.clientName ?: ""} · ينتظر ${dur(minsSince(o.updatedAt))}", color = Lux.Muted, style = MaterialTheme.typography.bodySmall)
                        }
                        Text(m2(o.billedMeters), color = Lux.GoldLight, style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.ExtraBold)
                    }
                    Spacer(Modifier.height(10.dp)); ThumbStrip(o.id)
                    o.clientNote?.let { Text(it, color = Lux.Muted, style = MaterialTheme.typography.bodySmall, modifier = Modifier.padding(top = 6.dp)) }
                    Spacer(Modifier.height(12.dp))
                    GoldButton("اطبع على ${cur?.name ?: "..."}", icon = Icons.Rounded.PlayArrow, enabled = !blocked && !vm.busy, modifier = Modifier.fillMaxWidth(),
                        onClick = { vm.act(onDone = { e -> show(e ?: "سُجّل بدء الطباعة — الخصم حسب إعداد PrintExp") }) { Pro.startPrinting(o.id, cur?.id) } })
                }
            }
        }
        Snack(snack, Modifier.align(Alignment.BottomCenter))
    }
    sheetMachine?.let { id -> MachineSheet(vm, id) { sheetMachine = null } }
}

/** Carte vivante d'une machine. */
@Composable
internal fun MachineCard(m: Machine, big: Boolean = false, px: PxCard? = null, onClick: () -> Unit) {
    val st = mstate(m.status); val rd = readiness(m)
    LuxCard(Modifier.fillMaxWidth(), highlight = px?.printing == true || (px == null && m.status == "running"), onClick = onClick) {
      Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            StatusDot(px?.takeIf { it.linked }?.color ?: st.color, px?.printing == true || (px == null && m.status == "running") || m.status == "down")
            Column(Modifier.weight(1f)) {
                Text(m.name, style = MaterialTheme.typography.titleMedium, maxLines = 2, overflow = TextOverflow.Ellipsis)
                Text("${m.model ?: "DTF"} · الحالة الإدارية: ${st.label}", style = MaterialTheme.typography.labelMedium, color = Lux.Muted)
            }
            val physical = px?.takeIf { it.state != "unlinked" && !rd.block }
            val badgeColor = physical?.color ?: rd.color
            if (px == null || rd.block || px.state == "unlinked") Text(rd.label, color = badgeColor, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.labelSmall,
                modifier = Modifier.weight(.85f).clip(RoundedCornerShape(12.dp)).background(badgeColor.copy(alpha = .14f)).padding(horizontal = 8.dp, vertical = 6.dp))
        }
        if (px != null) PxCardPanel(px)
        if (px == null || px.state == "unlinked" || rd.block || rd.why != null || (m.status == "running" && m.jobCode != null)) {
        Box(Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(Lux.Night2).padding(12.dp)) {
            when {
                m.status == "running" && m.jobCode != null -> Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("طلبية قيد الطباعة (إدارياً)", style = MaterialTheme.typography.labelSmall, color = Lux.Muted)
                        Text("طلبية ${m.jobCode} · ${m2(m.jobMeters)}", fontWeight = FontWeight.Bold)
                    }
                    LiveClock(m.jobStarted, if (big) MaterialTheme.typography.headlineMedium else MaterialTheme.typography.titleLarge)
                }
                rd.why != null -> Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.Warning, null, tint = rd.color); Spacer(Modifier.width(8.dp))
                    Text(rd.why, color = rd.color, fontWeight = FontWeight.SemiBold, modifier = Modifier.weight(1f))
                    if (rd.block) Text("منذ ${dur(minsSince(m.statusSince))}", color = Lux.Muted, style = MaterialTheme.typography.labelMedium)
                }
                else -> Text("جاهزة — في انتظار ملف · منذ ${dur(minsSince(m.statusSince))}", color = Lux.Ivory, style = MaterialTheme.typography.bodyMedium)
            }
        }
        }
        val low = m.rollCode != null && (m.rollRemaining ?: 0.0) <= (m.alertM ?: 0.0)
        Column(Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(Lux.Night2).padding(12.dp), verticalArrangement = Arrangement.spacedBy(7.dp)) {
            Text(if (m.rollCode != null) "الرولو ${m.rollCode} · رصيد المخزون" else "لا يوجد رولو مركّب", style = MaterialTheme.typography.labelMedium, color = Lux.Muted)
            if (m.rollCode != null) Text(com.mydtf.core.ltr("%.1f / %.0f م".format(m.rollRemaining ?: 0.0, m.rollLength ?: 0.0)), style = MaterialTheme.typography.titleMedium, color = if (low) Lux.Danger else Lux.Ivory)
            Gauge(if (m.rollCode != null) ((m.rollRemaining ?: 0.0) / (m.rollLength?.takeIf { it > 0 } ?: 1.0)).toFloat() else 0f, low)
        }
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            Column(Modifier.weight(1f)) { Text("إنتاج اليوم", color = Lux.Muted, style = MaterialTheme.typography.labelSmall); Text(m2(m.metersToday), color = Lux.Success, fontWeight = FontWeight.Bold) }
            Column(Modifier.weight(1f)) { Text("الهدر", color = Lux.Muted, style = MaterialTheme.typography.labelSmall); Text(m2(m.wasteToday), color = if (m.wasteToday > 0) Lux.Danger else Lux.Ivory, fontWeight = FontWeight.Bold) }
        }
        if (!m.operatorName.isNullOrBlank()) Text("المشغّل: ${m.operatorName}", color = Lux.Muted, style = MaterialTheme.typography.labelSmall)
      }
    }
}

/** Fiche machine : état, rouleau, gâche. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MachineSheet(vm: ProViewModel, id: String, onEdit: ((Machine) -> Unit)? = null, onClose: () -> Unit) {
    val m = vm.board.firstOrNull { it.id == id } ?: return
    var mode by remember { mutableStateOf("") }
    var note by remember { mutableStateOf("") }
    var meters by remember { mutableStateOf("") }
    var faultType by remember { mutableStateOf("أخرى") }
    var err by remember { mutableStateOf<String?>(null) }
    val detail: @Composable () -> Unit = {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp).navigationBarsPadding().imePadding(), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            MachineCard(m, big = true, px = vm.pxCard(m)) {}
            if(com.mydtf.client.BuildConfig.ADMIN && vm.role=="admin") IndustrialAssignment(vm,m)
            IndustrialLiveDetails(vm,m)
            IndustrialHistory(vm,m)
            if (com.mydtf.client.BuildConfig.ADMIN) {
                SectionTitle("إنتاج الآلة")
                LuxCard(Modifier.fillMaxWidth()) {
                    Text("آخر 7 أيام", color = Lux.Muted)
                    Text(m2(m.meters7d), style = MaterialTheme.typography.headlineSmall, color = Lux.GoldLight)
                    Text("إنتاج اليوم: ${m2(m.metersToday)} · هدر: ${m2(m.wasteToday)}", color = Lux.Muted)
                }
                SectionTitle("إدارة الآلة")
            }
            if (com.mydtf.client.BuildConfig.ADMIN && onEdit != null) GhostButton("تعديل الآلة (الاسم، العرض، الموديل)", { onEdit(m) }, Modifier.fillMaxWidth())
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                if (m.status == "down" || m.status == "maintenance")
                    GoldButton("عادت للعمل", modifier = Modifier.weight(1f), onClick = { vm.act(onDone = { err = it }) { Pro.machineStatus(id, "idle", null) } })
                else GhostButton("صيانة", { mode = "maintenance" }, Modifier.weight(1f), Icons.Rounded.Build)
                GhostButton("عطل", { mode = "down" }, Modifier.weight(1f), Icons.Rounded.Warning)
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                GhostButton("تركيب رولو", { mode = "roll" }, Modifier.weight(1f), Icons.Rounded.Refresh)
                GhostButton("هدر", { mode = "waste" }, Modifier.weight(1f), Icons.Rounded.ContentCut)
            }
            when (mode) {
                "maintenance", "down" -> {
                    Row(Modifier.horizontalScroll(rememberScrollState()),horizontalArrangement=Arrangement.spacedBy(6.dp)){
                        listOf("الحبر","رأس الطباعة","الفيلم","الحرارة","الاتصال","تنظيف","أخرى").forEach{t->TextButton(onClick={faultType=t}){Text(t,color=if(faultType==t)Lux.GoldLight else Lux.Muted)}}
                    }
                    LuxField(note, { note = it }, "وصف المشكلة")
                    GoldButton("تأكيد", enabled = note.isNotBlank(), modifier = Modifier.fillMaxWidth(),
                        onClick = { vm.act(onDone = { e -> err = e; if (e == null) { mode = ""; note = "" } }) { Pro.machineStatus(id, mode, "$faultType: $note") } })
                }
                "roll" -> {
                    Text(if (m.rollCode != null) "الرولو ${m.rollCode} الحالي سيُعتبر منتهياً، ويُركَّب أقدم رولو من المخزون." else "يُركَّب أقدم رولو من المخزون.", color = Lux.Muted)
                    GoldButton("تركيب الرولو التالي", modifier = Modifier.fillMaxWidth(), onClick = { vm.act(onDone = { e -> err = e; if (e == null) mode = "" }) { Pro.mountRoll(id) } })
                }
                "waste" -> {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        listOf("0.5", "1", "2").forEach { v -> GhostButton("$v م", { meters = v }, Modifier.weight(1f)) }
                    }
                    LuxField(meters, { meters = it }, "الأمتار", keyboard = KeyboardType.Decimal)
                    LuxField(note, { note = it }, "السبب (تجربة، خطأ، تنظيف...)")
                    val v = meters.replace(',', '.').toDoubleOrNull() ?: 0.0
                    GoldButton("تسجيل الهدر · ${m.name}", enabled = v.isFinite() && v > 0 && v<=500 && !vm.busy, modifier = Modifier.fillMaxWidth(),
                        onClick = { vm.act(onDone = { e -> err = e; if (e == null) { mode = ""; meters = ""; note = "" } }) { Pro.waste(v, note.ifBlank { null }, id) } })
                }
            }
            err?.let { Text(it, color = Lux.Danger) }
            Spacer(Modifier.height(20.dp))
        }
    }
    if (com.mydtf.client.BuildConfig.ADMIN) {
        Dialog(onDismissRequest = onClose, properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)) {
            Column(Modifier.fillMaxSize().background(Lux.nightBrush).statusBarsPadding()) {
                Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) { Text(m.name, style = MaterialTheme.typography.titleLarge); Text("مركز مراقبة الآلة", color = Lux.Muted) }
                    TextButton(onClick = onClose) { Text("رجوع", color = Lux.GoldLight) }
                }
                Box(Modifier.weight(1f)) { detail() }
            }
        }
    } else ModalBottomSheet(onDismissRequest = onClose, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = Lux.Night2) { detail() }
}

@Composable
fun MachinesScreen(vm: ProViewModel,initialId:String?=null,onOpened:()->Unit={}) {
    var sheet by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(initialId){if(initialId!=null){sheet=vm.board.firstOrNull{it.id==initialId}?.id;onOpened()}}
    var form by remember { mutableStateOf<Machine?>(null) }
    var adding by remember { mutableStateOf(false) }
    LazyColumn(contentPadding = PaddingValues(16.dp, 4.dp, 16.dp, 24.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        if (com.mydtf.client.BuildConfig.ADMIN) item { GoldButton("إضافة آلة", onClick = { adding = true }, modifier = Modifier.fillMaxWidth()) }
        if (vm.board.isEmpty()) item { EmptyState(Icons.Rounded.Build, "لا توجد آلات", if (com.mydtf.client.BuildConfig.ADMIN) "أضف أول آلة بالزر أعلاه" else if(vm.role=="printer") "بانتظار تعيين المدير" else "تُضاف الآلات من الموقع الإداري") }
        itemsIndexed(vm.board, key = { _, m -> m.id }) { i, m ->
            Column(Modifier.staggerIn(i),verticalArrangement=Arrangement.spacedBy(12.dp)) {
                if(vm.role=="printer")SectionTitle("LIVE PRINTING · V7")
                MachineCard(m,big=vm.role=="printer",px=vm.pxCard(m)){sheet=m.id}
                if(vm.role=="printer"){
                    IndustrialLiveDetails(vm,m)
                    GhostButton("سجل الطباعة والصيانة وتفاصيل الآلة",{sheet=m.id},Modifier.fillMaxWidth())
                }
            }
        }
    }
    sheet?.let { MachineSheet(vm, it, onEdit = { m -> sheet = null; form = m }) { sheet = null } }
    if (adding || form != null) MachineFormDialog(vm, form) { adding = false; form = null }
}

// =========================== Bureau du designer ===========================
@Composable
fun DesignerDesk(vm: ProViewModel,initialId:String?=null,onOpened:()->Unit={}) {
    var query by remember { mutableStateOf("") }
    var oldest by remember { mutableStateOf(true) }
    val all = vm.work.filter { it.status == "in_design" }
    val todo = all.filter { query.isBlank() || com.mydtf.core.TitaniumRules.matches(query,it.code.toString(),it.clientName) }
        .let { if(oldest)it.sortedBy{it.updatedAt} else it.sortedByDescending{it.updatedAt} }
    val today = java.time.LocalDate.now()
    val sent = vm.work.filter { it.status != "in_design" && parseTs(it.updatedAt)?.toLocalDate() == today }
    var open by remember { mutableStateOf<WorkOrder?>(null) }
    LaunchedEffect(initialId){if(initialId!=null){open=all.firstOrNull{it.id==initialId};onOpened()}}
    LaunchedEffect(vm.tick) { Thumbs.load(todo.map { it.id }) }
    LazyColumn(contentPadding = PaddingValues(16.dp, 4.dp, 16.dp, 24.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        item {
            LuxCard(Modifier.fillMaxWidth(), highlight = true) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    val total = sent.size + all.size
                    Box(Modifier.size(84.dp), contentAlignment = Alignment.Center) {
                        androidx.compose.material3.CircularProgressIndicator(
                            progress = { if (total == 0) 0f else sent.size.toFloat() / total }, modifier = Modifier.size(84.dp), color = Lux.Gold, trackColor = Lux.Surface2, strokeWidth = 8.dp)
                        Text("${sent.size}/$total", fontWeight = FontWeight.ExtraBold)
                    }
                    Spacer(Modifier.width(14.dp))
                    Column {
                        Text("تقدّم اليوم", style = MaterialTheme.typography.titleLarge)
                        Text("أرسلت ${sent.size} ملف (${m2(sent.sumOf { it.billedMeters })}) · بقي ${all.size}", color = Lux.Muted, style = MaterialTheme.typography.bodySmall)
                    }
                }
            }
        }
        item { SectionTitle("ملفات تنتظر التصميم · ${all.size}")
            LuxField(query,{query=it},"بحث برقم الطلبية أو اسم الزبون")
            TextButton(onClick={oldest=!oldest}){Text(if(oldest)"الأقدم أولاً" else "الأحدث أولاً")}
        }
        if (todo.isEmpty()) item { EmptyState(Icons.Rounded.CheckCircle, if (all.isEmpty()) "لا توجد ملفات" else "لا توجد نتائج", if (all.isEmpty()) "ستظهر الملفات الجديدة هنا مباشرة" else "جرّب البحث برقم آخر أو امسح البحث") }
        itemsIndexed(todo, key = { _, o -> o.id }) { i, o ->
            val w = minsSince(o.updatedAt)
            val c = when { w > 240 -> Lux.Danger; w > 120 -> Color(0xFFFBBF24); else -> Lux.Success }
            LuxCard(Modifier.fillMaxWidth().staggerIn(i), onClick = { open = o }) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("طلبية CMD${o.label}", style = MaterialTheme.typography.titleMedium)
                        Text("${o.clientName ?: ""} · تقديري ${com.mydtf.core.ltr("%.1f".format(o.estimatedLengthCm))} سم", color = Lux.Muted, style = MaterialTheme.typography.bodySmall)
                    }
                    Box(Modifier.size(52.dp), contentAlignment = Alignment.Center) {
                        androidx.compose.material3.CircularProgressIndicator(progress = { (w / 240f).coerceIn(0f, 1f) }, modifier = Modifier.size(52.dp), color = c, trackColor = Lux.Surface2, strokeWidth = 5.dp)
                        Text(dur(w), style = MaterialTheme.typography.labelSmall, color = c)
                    }
                }
                Spacer(Modifier.height(10.dp)); ThumbStrip(o.id, 62)
                o.clientNote?.let { Text(it, color = Lux.GoldLight, style = MaterialTheme.typography.bodySmall, modifier = Modifier.padding(top = 6.dp)) }
            }
        }
    }
    open?.let { DesignSheet(vm, it) { open = null } }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun DesignSheet(vm: ProViewModel, o: WorkOrder, onClose: () -> Unit) {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    val imgs = Thumbs.imgs[o.id].orEmpty()
    var len by remember { mutableStateOf("") }
    var err by remember { mutableStateOf<String?>(null) }
    var dl by remember { mutableStateOf<String?>(null) }
    var ok by remember { mutableStateOf(false) }
    val result = remember(imgs) {
        if (!com.mydtf.client.BuildConfig.ADMIN || imgs.isEmpty()) null else runCatching { NestingEngine(58.0, 0.3, true).nest(imgs.mapIndexed { i, im -> NestItem("$i", im.widthCm, im.heightCm, im.quantity) }) }.getOrNull()
    }
    LaunchedEffect(result) { if (len.isEmpty() && result != null) len = "%.1f".format(java.util.Locale.US, result.lengthCm) }
    ModalBottomSheet(onDismissRequest = onClose, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true), containerColor = Lux.Night2) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp).navigationBarsPadding(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Text("طلبية CMD${o.label}", style = MaterialTheme.typography.headlineSmall)
            Text("احتفظ بالرمز CMD${o.code} في اسم ملف الطباعة ليتم تتبع الطلبية تلقائياً.", color = Lux.Muted)
            o.clientNote?.let { Text("ملاحظة الزبون: $it", color = Lux.GoldLight) }
            result?.let { r ->
                Text("ترتيب مقترح · ${com.mydtf.core.ltr("%.1f".format(r.lengthCm))} سم · امتلاء ${com.mydtf.core.ltr("${(r.fillRatio * 100).toInt()}%")}", color = Lux.Muted, style = MaterialTheme.typography.bodySmall)
                FilmPreview(r, { previewPalette[(it.toIntOrNull() ?: 0) % previewPalette.size] }, { "${(it.toIntOrNull() ?: 0) + 1}" }, height = 300.dp)
            }
            if (!com.mydtf.client.BuildConfig.ADMIN) {
                Text("ملفات الطلبية الأصلية · التصميم وفحص الجودة في Photoshop على الكمبيوتر",color=Lux.Muted)
                WorkforceTimer(vm,o.id)
            }
            imgs.forEachIndexed { i, im ->
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(70.dp).clip(RoundedCornerShape(12.dp)).background(Lux.Surface2)) {
                        AsyncImage(Thumbs.urls[im.thumbPath ?: im.storagePath], null, contentScale = ContentScale.Fit, modifier = Modifier.fillMaxSize().padding(3.dp))
                    }
                    Spacer(Modifier.width(10.dp))
                    Column(Modifier.weight(1f)) {
                        Text("صورة ${i + 1}", fontWeight = FontWeight.Bold)
                        Text(com.mydtf.client.ui.sizeCm("%.1f".format(im.widthCm), "%.1f".format(im.heightCm)) + " × ${im.quantity}", color = Lux.Muted, style = MaterialTheme.typography.bodySmall)
                    }
                }
            }
            if (imgs.isEmpty()) Text("بانتظار تحميل الملفات الأصلية",color=Lux.Muted)
            GhostButton(dl ?: "تحميل كل الصور الأصلية", {
                scope.launch {
                    var n = 0
                    imgs.forEachIndexed { i, im ->
                        dl = "تحميل ${i + 1}/${imgs.size}..."
                        runCatching {
                            val bytes = Pro.download(im.storagePath)
                            val name = "DTF_${o.code}_${i + 1}_" + im.storagePath.substringAfterLast('/').substringAfter('_')
                            val cv = ContentValues().apply {
                                put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                                put(MediaStore.MediaColumns.MIME_TYPE, if (name.endsWith(".png", true)) "image/png" else "image/jpeg")
                                if (Build.VERSION.SDK_INT >= 29) put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/MyDTF")
                            }
                            ctx.contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, cv)?.let { uri -> ctx.contentResolver.openOutputStream(uri)?.use { it.write(bytes) }; n++ }
                        }
                    }
                    dl = "حُفظت $n صورة في Pictures/MyDTF"
                }
            }, Modifier.fillMaxWidth(), Icons.Rounded.Download)
            LuxField(len, { len = it }, "الطول الحقيقي بعد فوتوشوب (سم)", keyboard = KeyboardType.Decimal)
            if (!com.mydtf.client.BuildConfig.ADMIN) Text("أدخل القياس الحقيقي بعد إنهاء التصميم على الكمبيوتر، ثم أرسل الطلبية للطباعة.",color=Lux.Muted,style=MaterialTheme.typography.bodySmall)
            val L = len.replace(',', '.').toDoubleOrNull() ?: 0.0
            err?.let { Text(it, color = Lux.Danger) }
            GoldButton("جاهز للطباعة", icon = Icons.Rounded.CheckCircle, success = ok, enabled = L > 0, loading = vm.busy && !ok, modifier = Modifier.fillMaxWidth(),
                onClick = { vm.act(onDone = { e -> err = e; if (e == null) { ok = true; scope.launch { kotlinx.coroutines.delay(900); onClose() } } }) { Pro.designDone(o.id, L) } })
            Spacer(Modifier.height(20.dp))
        }
    }
}
