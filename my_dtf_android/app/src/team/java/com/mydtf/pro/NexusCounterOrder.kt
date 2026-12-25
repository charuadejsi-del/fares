package com.mydtf.pro

import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.mydtf.client.data.Supa
import com.mydtf.client.ui.theme.Lux
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.functions.functions
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.postgrest
import io.github.jan.supabase.postgrest.query.Columns
import io.github.jan.supabase.postgrest.query.Order as SortOrder
import io.github.jan.supabase.storage.storage
import io.ktor.client.statement.bodyAsText
import io.ktor.http.ContentType
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.*
import java.net.HttpURLConnection
import java.net.URL
import java.security.SecureRandom
import java.util.UUID
import kotlin.math.ceil

// Independent MY DTF NEXUS only: counter order (existing client / guest), delivery, photos -> designer, ready file -> printer.
private const val READY_MAX = 500L * 1024 * 1024
private const val PHOTO_MAX = 40L * 1024 * 1024
private val READY_EXT = Regex("\\.(png|jpe?g|pdf|psd|ai|tiff?)$", RegexOption.IGNORE_CASE)

private fun JsonElement?.cRows(): List<JsonObject> = (this as? JsonArray)?.mapNotNull { it as? JsonObject }.orEmpty()
private fun JsonObject.cs(k: String): String = (this[k] as? JsonPrimitive)?.contentOrNull.orEmpty()
private fun cDec(s: String): Double? {
    val t = s.trim().replace(',', '.')
    return if (Regex("^\\d+(?:\\.\\d{1,2})?$").matches(t)) t.toDoubleOrNull()?.takeIf { it.isFinite() } else null
}
private fun cPhone(v: String): String {
    var t = v.replace(Regex("[\\s().-]"), "")
    if (Regex("^(\\+213|00213|213)[567]\\d{8}$").matches(t)) t = "0" + t.takeLast(9)
    return t
}
private fun cPhoneOk(v: String) = Regex("^0[567]\\d{8}$").matches(cPhone(v))

private class NxPhoto(val uri: Uri, val name: String, val mime: String, val size: Long) {
    val id: String = UUID.randomUUID().toString()
    var w by mutableStateOf("")
    var h by mutableStateOf("")
    var qty by mutableStateOf("1")
}

private fun cMeta(ctx: Context, uri: Uri): Pair<String, Long> {
    var name = ""
    var size = -1L
    ctx.contentResolver.query(uri, null, null, null, null)?.use { c ->
        val ni = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
        val si = c.getColumnIndex(OpenableColumns.SIZE)
        if (c.moveToFirst()) {
            if (ni >= 0 && !c.isNull(ni)) name = c.getString(ni).orEmpty()
            if (si >= 0 && !c.isNull(si)) size = c.getLong(si)
        }
    }
    return name to size
}

// Streams the file from disk (no full copy in memory) to the Storage REST endpoint.
private suspend fun cUploadBig(ctx: Context, uri: Uri, path: String, size: Long, mime: String) {
    val token = Supa.client.auth.currentAccessTokenOrNull() ?: throw IllegalStateException("انتهت الجلسة، أعد تسجيل الدخول")
    withContext(Dispatchers.IO) {
        val url = URL(com.mydtf.client.BuildConfig.SUPABASE_URL.trimEnd('/') + "/storage/v1/object/dtf-production-files/" + path)
        val c = url.openConnection() as HttpURLConnection
        try {
            c.requestMethod = "POST"
            c.doOutput = true
            c.setFixedLengthStreamingMode(size)
            c.connectTimeout = 30000
            c.readTimeout = 600000
            c.setRequestProperty("Authorization", "Bearer $token")
            c.setRequestProperty("apikey", com.mydtf.client.BuildConfig.SUPABASE_ANON_KEY)
            c.setRequestProperty("Content-Type", mime)
            c.setRequestProperty("x-upsert", "false")
            val input = ctx.contentResolver.openInputStream(uri) ?: throw IllegalStateException("تعذر فتح الملف")
            input.use { i -> c.outputStream.use { o -> i.copyTo(o, 64 * 1024) } }
            val code = c.responseCode
            if (code !in 200..299) throw IllegalStateException("فشل رفع الملف ($code)")
        } finally {
            c.disconnect()
        }
    }
}

@Composable
private fun CChoose(choices: List<Pair<String, String>>, selected: String, enabled: Boolean, onSelect: (String) -> Unit) {
    Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        choices.forEach { (id, label) -> if (id == selected) Button(enabled = enabled, onClick = {}) { Text(label) } else OutlinedButton(enabled = enabled, onClick = { onSelect(id) }) { Text(label) } }
    }
}

@Composable
fun NexusCounterManualOrder(role: String, owner: String?, onChanged: () -> Unit) {
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    val sb = Supa.client
    var clients by remember { mutableStateOf<List<StaffLite>>(emptyList()) }
    var guests by remember { mutableStateOf<List<JsonObject>>(emptyList()) }
    var designers by remember { mutableStateOf<List<StaffLite>>(emptyList()) }
    var printers by remember { mutableStateOf<List<StaffLite>>(emptyList()) }
    var rates by remember { mutableStateOf<List<JsonObject>>(emptyList()) }
    var communes by remember { mutableStateOf<List<JsonObject>>(emptyList()) }
    var dtfWidth by remember { mutableStateOf(58.0) }
    var services by remember { mutableStateOf<List<com.mydtf.client.data.PrintService>>(emptyList()) }
    var serviceId by remember { mutableStateOf("") }
    val service = services.firstOrNull { it.id == serviceId }
    val filmWidth = service?.filmWidthCm ?: dtfWidth
    var who by remember { mutableStateOf("existing") }
    var query by remember { mutableStateOf("") }
    var clientId by remember { mutableStateOf("") }
    var gName by remember { mutableStateOf("") }
    var gPhone by remember { mutableStateOf("") }
    var delivery by remember { mutableStateOf("pickup") }
    var wilaya by remember { mutableStateOf("") }
    var commune by remember { mutableStateOf("") }
    var address by remember { mutableStateOf("") }
    var shipName by remember { mutableStateOf("") }
    var shipPhone by remember { mutableStateOf("") }
    var route by remember { mutableStateOf("photos") }
    var designerId by remember { mutableStateOf("") }
    var printerId by remember { mutableStateOf("") }
    var length by remember { mutableStateOf("") }
    var note by remember { mutableStateOf("") }
    val photos = remember { mutableStateListOf<NxPhoto>() }
    var readyUri by remember { mutableStateOf<Uri?>(null) }
    var readyName by remember { mutableStateOf("") }
    var readySize by remember { mutableStateOf(0L) }
    var busy by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf("") }
    var info by remember { mutableStateOf("") }
    var resumeOrder by remember { mutableStateOf("") }
    var reqId by remember { mutableStateOf(UUID.randomUUID().toString()) }
    var reqSig by remember { mutableStateOf("") }
    var guestReq by remember { mutableStateOf(UUID.randomUUID().toString()) }
    var guestSig by remember { mutableStateOf("") }
    val uploaded = remember { mutableSetOf<String>() }
    val readyState = remember { mutableMapOf<String, String>() } // order -> "id|path|uploaded|registered"
    var reload by remember { mutableIntStateOf(0) }
    // quick account
    var qaFor by remember { mutableStateOf("") }
    var qaEmail by remember { mutableStateOf("") }
    var qaPassword by remember { mutableStateOf("") }
    var qaShow by remember { mutableStateOf(false) }
    var qaOk by remember { mutableStateOf(false) }
    var qaDone by remember { mutableStateOf("") }
    var guestQuery by remember { mutableStateOf("") }
    val isAdmin = role == "admin"

    LaunchedEffect(owner, reload) {
        try {
            clients = sb.from("dtf_profiles").select(columns = Columns.list("id", "role", "full_name", "active")) { filter { eq("role", "client"); eq("active", true); eq("is_guest", false) }; order("full_name", SortOrder.ASCENDING); limit(1000) }.decodeList<StaffLite>()
            guests = sb.postgrest.rpc("dtf_nexus_counter_guests").decodeAs<JsonElement>().cRows()
            val staff = Admin.team().filter { it.active }
            designers = staff.filter { it.role == "designer" }.map { StaffLite(it.id, it.role, it.fullName, it.active) }
            printers = staff.filter { it.role == "printer" }.map { StaffLite(it.id, it.role, it.fullName, it.active) }
            rates = sb.from("dtf_ship_rates").select(columns = Columns.list("wilaya_code", "name", "home", "desk")) { filter { eq("carrier", "dhd") }; order("wilaya_code", SortOrder.ASCENDING) }.decodeList<JsonObject>()
            sb.from("dtf_settings").select(columns = Columns.list("film_width_cm")) { filter { eq("id", 1) } }.decodeList<JsonObject>().firstOrNull()?.cs("film_width_cm")?.toDoubleOrNull()?.takeIf { it > 0 }?.let { dtfWidth = it }
            services = com.mydtf.client.data.Repo.printServices()
        } catch (e: CancellationException) { throw e } catch (e: Exception) { error = e.message ?: "تعذر تحميل البيانات" }
    }
    LaunchedEffect(wilaya) {
        commune = ""
        communes = emptyList()
        val code = wilaya.toIntOrNull() ?: return@LaunchedEffect
        try {
            communes = sb.from("dtf_ship_communes").select(columns = Columns.list("name", "has_desk")) { filter { eq("carrier", "dhd"); eq("wilaya_code", code) }; order("name", SortOrder.ASCENDING) }.decodeList<JsonObject>()
        } catch (e: CancellationException) { throw e } catch (e: Exception) { error = e.message ?: "تعذر تحميل البلديات" }
    }
    val photoPicker = rememberLauncherForActivityResult(ActivityResultContracts.GetMultipleContents()) { uris ->
        error = ""
        uris.forEach { u ->
            if (photos.size >= 40) { error = "40 صورة كحد أقصى"; return@forEach }
            val (n, s) = cMeta(ctx, u)
            val mime = ctx.contentResolver.getType(u).orEmpty()
            if (mime !in listOf("image/png", "image/jpeg", "image/webp")) { error = "PNG / JPG / WEBP فقط"; return@forEach }
            if (s <= 0 || s > PHOTO_MAX) { error = "حجم الصورة بين 1 بايت و 40 MB"; return@forEach }
            photos.add(NxPhoto(u, n.ifBlank { "photo" }, mime, s))
        }
    }
    val readyPicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { u ->
        if (u != null) {
            val (n, s) = cMeta(ctx, u)
            if (!READY_EXT.containsMatchIn(n)) { error = "الصيغ المقبولة: PDF · AI · PNG · TIFF · PSD"; return@rememberLauncherForActivityResult }
            if (s <= 0 || s > READY_MAX) { error = "حجم الملف بين 1 بايت و 500 MB"; return@rememberLauncherForActivityResult }
            error = ""
            readyUri = u; readyName = n; readySize = s
        }
    }

    val rate = rates.firstOrNull { it.cs("wilaya_code") == wilaya }
    val deliveryFee = when (delivery) { "home" -> rate?.cs("home")?.toDoubleOrNull(); "stopdesk" -> rate?.cs("desk")?.toDoubleOrNull(); else -> 0.0 }
    val availableCommunes = communes.filter { delivery != "stopdesk" || it.cs("has_desk") == "true" }
    val recipient = shipName.trim().ifBlank { if (who == "guest") gName.trim() else "" }
    val recipientPhone = shipPhone.trim().ifBlank { if (who == "guest") gPhone.trim() else "" }
    val deliveryValid = delivery == "pickup" || (rate != null && deliveryFee != null && availableCommunes.any { it.cs("name") == commune } &&
        recipient.length >= 2 && cPhoneOk(recipientPhone) && (delivery == "stopdesk" || address.trim().isNotEmpty()))
    val whoValid = if (who == "guest") gName.trim().length >= 2 && cPhoneOk(gPhone) else clientId.isNotEmpty()
    val photoItems = photos.map { Triple(cDec(it.w), cDec(it.h), it.qty.trim().toIntOrNull()) }
    val photosValid = photos.isNotEmpty() && photoItems.all { (w, h, q) -> w != null && w > 0 && w <= 9999 && h != null && h > 0 && h <= 9999 && q != null && q in 1..1000 }
    val minLengthCm = if (photosValid) ceil(photoItems.sumOf { (w, h, q) -> w!! * h!! * q!! } / filmWidth * 100.0 - 1e-6) / 100.0 else 0.0
    val lengthM = cDec(length)
    val lengthCm = lengthM?.let { Math.round(it * 10000.0) / 100.0 }
    val lengthValid = lengthCm != null && lengthCm > 0 && lengthCm <= 100000 && (photos.isEmpty() || lengthCm + 0.001 >= minLengthCm)
    val routeValid = if (route == "ready") readyUri != null && photos.isEmpty() else (photos.isEmpty() || (photosValid && designerId.isNotEmpty()))
    val canCreate = !busy && resumeOrder.isEmpty() && owner != null && whoValid && deliveryValid && lengthValid && routeValid && note.length <= 450

    suspend fun routeStep(order: String) {
        if (route == "ready") {
            val uri = readyUri ?: throw IllegalStateException("الملف الجاهز غير محدد")
            val uid = Pro.uid ?: throw IllegalStateException("انتهت الجلسة")
            var st = readyState[order]
            if (st == null) {
                val fid = UUID.randomUUID().toString()
                val clean = readyName.replace(Regex("[^a-zA-Z0-9._-]"), "_").takeLast(180)
                st = "$fid|$uid/$fid/$clean|0|0"
            }
            var (fid, path, up, reg) = st.split("|").let { listOf(it[0], it[1], it[2], it[3]) }
            readyState[order] = st
            if (up != "1") {
                info = "رفع الملف الجاهز… (" + (readySize / 1048576 + 1) + " MB)"
                cUploadBig(ctx, uri, path, readySize, ctx.contentResolver.getType(uri) ?: "application/octet-stream")
                up = "1"; readyState[order] = "$fid|$path|$up|$reg"
            }
            if (reg != "1") {
                sb.postgrest.rpc("dtf_nexus_file_register", buildJsonObject { put("p_id", fid); put("p_order", order); put("p_path", path); put("p_name", readyName); put("p_kind", "source"); put("p_note", note.trim()) })
                reg = "1"; readyState[order] = "$fid|$path|$up|$reg"
            }
            sb.postgrest.rpc("dtf_nexus_counter_ready", buildJsonObject { put("p_order", order); put("p_printer", if (printerId.isEmpty()) JsonNull else JsonPrimitive(printerId)) })
        } else if (designerId.isNotEmpty()) {
            sb.postgrest.rpc("dtf_assign_designer", buildJsonObject { put("p_order", order); put("p_designer", designerId) })
        }
    }
    fun resetForm() {
        serviceId = ""; clientId = ""; gName = ""; gPhone = ""; delivery = "pickup"; wilaya = ""; commune = ""; address = ""; shipName = ""; shipPhone = ""
        designerId = ""; printerId = ""; length = ""; note = ""; photos.clear(); readyUri = null; readyName = ""; readySize = 0L
        resumeOrder = ""; uploaded.clear(); readyState.clear(); reqId = UUID.randomUUID().toString(); reqSig = ""; guestReq = UUID.randomUUID().toString(); guestSig = ""
    }
    fun create() {
        if (!canCreate) return
        busy = true; error = ""; info = ""
        scope.launch {
            try {
                val sig = listOf(who, clientId, gName.trim(), cPhone(gPhone), delivery, wilaya, commune, address.trim(), recipient, cPhone(recipientPhone), route, serviceId, lengthCm.toString(), note.trim(),
                    photos.joinToString(",") { it.id + ":" + it.w + "x" + it.h + "x" + it.qty }).joinToString("|")
                if (sig != reqSig) { reqSig = sig; reqId = UUID.randomUUID().toString() }
                var client = clientId
                if (who == "guest") {
                    val gs = gName.trim() + "|" + cPhone(gPhone)
                    if (gs != guestSig) { guestSig = gs; guestReq = UUID.randomUUID().toString() }
                    client = Pro.nexusJson("dtf_nexus_counter_guest", buildJsonObject { put("p_id", guestReq); put("p_name", gName.trim()); put("p_phone", cPhone(gPhone)) }).jsonPrimitive.content
                }
                val ship = buildJsonObject {
                    put("mode", delivery)
                    if (delivery != "pickup") {
                        put("carrier", "dhd"); put("wilaya_code", wilaya.toInt()); put("commune", commune)
                        put("address", if (delivery == "home") address.trim() else ""); put("name", recipient); put("phone", cPhone(recipientPhone))
                    }
                }
                var images: JsonElement = JsonNull
                if (photos.isNotEmpty()) {
                    val arr = buildJsonArray {
                        photos.forEachIndexed { i, p ->
                            val ext = when (p.mime) { "image/png" -> "png"; "image/webp" -> "webp"; else -> "jpg" }
                            val path = "$client/$reqId/counter_${p.id}.$ext"
                            if (path !in uploaded) {
                                info = "رفع الصور: ${i + 1} / ${photos.size}"
                                val bytes = withContext(Dispatchers.IO) { ctx.contentResolver.openInputStream(p.uri)?.use { it.readBytes() } } ?: throw IllegalStateException("تعذر قراءة الصورة")
                                sb.storage.from(Supa.BUCKET).upload(path, bytes) { upsert = false; contentType = ContentType.parse(p.mime) }
                                uploaded.add(path)
                            }
                            add(buildJsonObject { put("storage_path", path); put("width_cm", photoItems[i].first!!); put("height_cm", photoItems[i].second!!); put("quantity", photoItems[i].third!!) })
                        }
                    }
                    images = arr
                }
                val order = sb.postgrest.rpc("dtf_nexus_counter_fulfillment_v2", buildJsonObject {
                    put("p_service", if (serviceId.isEmpty()) JsonNull else JsonPrimitive(serviceId))
                    put("p_request", reqId); put("p_client", client); put("p_length_cm", lengthCm!!); put("p_note", note.trim()); put("p_images", images); put("p_delivery", ship)
                }).decodeAs<JsonElement>().jsonPrimitive.content
                resumeOrder = order
                routeStep(order)
                resetForm(); info = "تم إنشاء الطلبية"; reload++; onChanged()
            } catch (e: CancellationException) { throw e } catch (e: Exception) {
                error = (if (resumeOrder.isNotEmpty()) "أُنشئت الطلبية لكن لم يكتمل التوجيه: " else "") + (e.message ?: "تعذر حفظ الطلبية. أعد المحاولة بنفس البيانات.")
            } finally { busy = false }
        }
    }
    fun resume() {
        if (busy || resumeOrder.isEmpty()) return
        busy = true; error = ""; info = ""
        scope.launch {
            try { routeStep(resumeOrder); resetForm(); info = "اكتمل توجيه الطلبية"; reload++; onChanged() }
            catch (e: CancellationException) { throw e } catch (e: Exception) { error = "لم يكتمل التوجيه: " + (e.message ?: "أعد المحاولة") }
            finally { busy = false }
        }
    }
    fun quickAccount(id: String) {
        if (busy || !isAdmin) return
        busy = true; error = ""
        scope.launch {
            try {
                val r = sb.functions.invoke("dtf-nexus-counter-client", buildJsonObject { put("promote_id", id); put("email", qaEmail.trim()); put("password", qaPassword); put("email_verified", true) })
                val err = runCatching { Json.parseToJsonElement(r.bodyAsText()).jsonObject["error"]?.jsonPrimitive?.contentOrNull }.getOrNull()
                if (err != null) throw IllegalStateException(err)
                qaDone = qaEmail.trim(); qaFor = ""; reload++
            } catch (e: CancellationException) { throw e } catch (e: Exception) { error = e.message ?: "تعذر إنشاء الحساب" }
            finally { busy = false }
        }
    }

    Text("طلبية يدوية", style = MaterialTheme.typography.titleSmall)
    CChoose(listOf("existing" to "زبون لديه حساب", "guest" to "زبون عابر"), who, !busy && resumeOrder.isEmpty()) { who = it; clientId = "" }
    if (who == "guest") {
        OutlinedTextField(gName, { gName = it.take(120) }, label = { Text("الاسم الكامل") }, enabled = !busy, singleLine = true, modifier = Modifier.fillMaxWidth())
        OutlinedTextField(gPhone, { gPhone = it.take(30) }, label = { Text("الهاتف") }, enabled = !busy, singleLine = true, modifier = Modifier.fillMaxWidth())
    } else {
        OutlinedTextField(query, { query = it }, label = { Text("بحث عن الزبون") }, enabled = !busy, singleLine = true, modifier = Modifier.fillMaxWidth())
        clients.firstOrNull { it.id == clientId }?.let { Text(it.fullName, color = Lux.GoldLight) }
        CChoose(clients.filter { it.fullName.contains(query, ignoreCase = true) }.take(20).map { it.id to it.fullName }, clientId, !busy) { clientId = it }
    }
    Text("طريقة الاستلام")
    CChoose(listOf("pickup" to "في الورشة", "home" to "توصيل للمنزل", "stopdesk" to "مكتب التوصيل"), delivery, !busy) { delivery = it; if (!availableCommunes.any { c -> c.cs("name") == commune }) commune = "" }
    if (delivery != "pickup") {
        OutlinedTextField(shipName, { shipName = it.take(120) }, label = { Text("اسم المستلم" + if (recipient.isNotEmpty() && shipName.isBlank()) " ($recipient)" else "") }, enabled = !busy, singleLine = true, modifier = Modifier.fillMaxWidth())
        OutlinedTextField(shipPhone, { shipPhone = it.take(30) }, label = { Text("هاتف المستلم") }, enabled = !busy, singleLine = true, modifier = Modifier.fillMaxWidth())
        Text("الولاية: " + (rate?.let { it.cs("wilaya_code") + " · " + it.cs("name") } ?: "اختر"))
        CChoose(rates.map { it.cs("wilaya_code") to (it.cs("wilaya_code") + " · " + it.cs("name")) }, wilaya, !busy) { wilaya = it }
        if (wilaya.isNotEmpty()) {
            Text("البلدية: " + commune.ifEmpty { "اختر" })
            CChoose(availableCommunes.map { it.cs("name") to it.cs("name") }, commune, !busy) { commune = it }
        }
        if (delivery == "home") OutlinedTextField(address, { address = it.take(250) }, label = { Text("العنوان الكامل") }, enabled = !busy, modifier = Modifier.fillMaxWidth())
        Text(if (deliveryFee == null) "اختر ولاية ذات تعريفة متاحة" else "مصاريف التوصيل: " + deliveryFee.toLong() + " دج")
    }
    Text("نوع الطباعة")
    CChoose(listOf("" to "DTF") + services.map { it.id to it.name }, serviceId, !busy && resumeOrder.isEmpty()) { serviceId = it }
    service?.let { Text("سعر المتر: ${it.pricePerMeter.toLong()} دج · الحد الأدنى: ${it.minOrderAmount.toLong()} دج · تذهب إلى آلة ${it.name} فقط", color = Lux.GoldLight) }
    Text("نوع الطلب والتوجيه")
    CChoose(listOf("photos" to "صور ← المصمم", "ready" to "ملف جاهز ← الآلة"), route, !busy && resumeOrder.isEmpty()) { route = it; if (it == "ready") photos.clear() else { readyUri = null; readyName = ""; readySize = 0L } }
    if (route == "photos") {
        Text("المصمم" + if (designerId.isEmpty()) " (إلزامي مع الصور)" else "")
        CChoose(designers.map { it.id to it.fullName }, designerId, !busy) { designerId = it }
        if (isAdmin) {
            OutlinedButton(enabled = !busy && resumeOrder.isEmpty(), onClick = { photoPicker.launch("image/*") }) { Text("＋ إضافة صور (${photos.size})") }
            photos.toList().forEachIndexed { i, p ->
                Text("${i + 1}. ${p.name}")
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    OutlinedTextField(p.w, { p.w = it }, label = { Text("عرض سم") }, enabled = !busy, singleLine = true, modifier = Modifier.weight(1f))
                    OutlinedTextField(p.h, { p.h = it }, label = { Text("طول سم") }, enabled = !busy, singleLine = true, modifier = Modifier.weight(1f))
                    OutlinedTextField(p.qty, { p.qty = it.filter(Char::isDigit).take(4) }, label = { Text("الكمية") }, enabled = !busy, singleLine = true, modifier = Modifier.weight(1f))
                }
                TextButton(enabled = !busy && resumeOrder.isEmpty(), onClick = { photos.remove(p) }) { Text("حذف الصورة") }
            }
            if (photos.isNotEmpty() && !photosValid) Text("تحقق من المقاسات والكميات", color = Lux.Danger)
            else if (photosValid) Text("الحد الأدنى للطول: ${minLengthCm} سم (عرض الفيلم ${filmWidth} سم)")
        }
    } else {
        Text("عامل الآلة (اختياري: أول عامل متاح)")
        CChoose(listOf("" to "أول متاح") + printers.map { it.id to it.fullName }, printerId, !busy) { printerId = it }
        OutlinedButton(enabled = !busy && resumeOrder.isEmpty(), onClick = { readyPicker.launch(arrayOf("application/pdf", "image/png", "image/jpeg", "image/tiff", "image/vnd.adobe.photoshop", "application/postscript", "application/illustrator", "application/octet-stream", "*/*")) }) {
            Text(if (readyUri == null) "＋ اختيار الملف الجاهز (حتى 500 MB)" else "$readyName · ${readySize / 1048576 + 1} MB")
        }
    }
    OutlinedTextField(length, { length = it.take(12) }, label = { Text("طول الطباعة بالمتر") }, enabled = !busy && resumeOrder.isEmpty(), singleLine = true, modifier = Modifier.fillMaxWidth())
    OutlinedTextField(note, { note = it.take(450) }, label = { Text("ملاحظة") }, enabled = !busy && resumeOrder.isEmpty(), modifier = Modifier.fillMaxWidth())
    if (info.isNotEmpty()) Text(info, color = Lux.GoldLight)
    if (error.isNotEmpty()) Text(error, color = Lux.Danger)
    if (resumeOrder.isNotEmpty()) Button(enabled = !busy, onClick = { resume() }) { Text("إعادة محاولة التوجيه") }
    else Button(enabled = canCreate, onClick = { create() }) { Text(if (busy) "جارٍ الحفظ…" else "إنشاء الطلبية") }

    if (isAdmin) {
        Spacer(Modifier.height(10.dp))
        Text("الزبائن العابرون · حساب سريع", style = MaterialTheme.typography.titleSmall)
        if (qaDone.isNotEmpty()) {
            Text("تم إنشاء الحساب: $qaDone", color = Lux.GoldLight)
            if (qaPassword.isNotEmpty()) Text(if (qaShow) qaPassword else "••••••••••••")
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                OutlinedButton(onClick = { qaShow = !qaShow }) { Text(if (qaShow) "إخفاء" else "إظهار") }
                OutlinedButton(onClick = { qaPassword = ""; qaShow = false; qaDone = ""; qaEmail = ""; qaOk = false }) { Text("تم التسليم — مسح") }
            }
        }
        OutlinedTextField(guestQuery, { guestQuery = it }, label = { Text("بحث في العابرين") }, enabled = !busy, singleLine = true, modifier = Modifier.fillMaxWidth())
        guests.filter { guestQuery.isBlank() || it.cs("full_name").contains(guestQuery, true) || it.cs("phone").contains(guestQuery) }.take(30).forEach { g ->
            val id = g.cs("id")
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text(g.cs("full_name") + " · " + g.cs("phone") + " · " + g.cs("orders") + " طلبية")
                OutlinedButton(enabled = !busy, onClick = { qaFor = if (qaFor == id) "" else id; qaEmail = ""; qaPassword = ""; qaShow = false; qaOk = false; qaDone = "" }) { Text("حساب سريع") }
            }
            if (qaFor == id) {
                OutlinedTextField(qaEmail, { qaEmail = it.take(254) }, label = { Text("البريد الإلكتروني") }, enabled = !busy, singleLine = true, modifier = Modifier.fillMaxWidth())
                OutlinedTextField(qaPassword, { qaPassword = it.take(72) }, label = { Text("كلمة السر (12 حرفاً على الأقل)") }, enabled = !busy, singleLine = true, modifier = Modifier.fillMaxWidth())
                OutlinedButton(enabled = !busy, onClick = {
                    val b = ByteArray(24).also { SecureRandom().nextBytes(it) }
                    qaPassword = b.joinToString("") { "%02x".format(it) } + "!Aa1"; qaShow = true
                }) { Text("توليد كلمة سر قوية") }
                Row { Checkbox(checked = qaOk, onCheckedChange = { qaOk = it }, enabled = !busy); Text("الزبون موافق وأنا متأكد من بريده") }
                Button(enabled = !busy && qaOk && qaPassword.length >= 12 && Regex("^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$").matches(qaEmail.trim()), onClick = { quickAccount(id) }) { Text("إنشاء الحساب") }
            }
        }
    }
}
