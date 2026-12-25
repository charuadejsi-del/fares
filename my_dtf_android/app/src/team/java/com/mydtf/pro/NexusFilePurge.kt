package com.mydtf.pro

import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import com.mydtf.client.data.Supa
import com.mydtf.client.data.friendlyError
import com.mydtf.client.ui.components.LuxCard
import com.mydtf.client.ui.theme.Lux
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.postgrest
import io.github.jan.supabase.storage.storage
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch
import kotlinx.serialization.json.*

// Independent MY DTF NEXUS only: the admin frees storage once printing is over or the order is cancelled.
private val PURGE_STATUS = setOf("printed", "ready_pickup", "shipped", "delivered", "cancelled")

private data class PurgeItem(val bucket: String, val path: String, val thumb: String?, val label: String)

private fun JsonObject.ps(k: String): String = (this[k] as? JsonPrimitive)?.contentOrNull.orEmpty()

@Composable
fun NexusFilePurge(orderId: String, status: String) {
    if (status !in PURGE_STATUS) return
    val sb = Supa.client
    val scope = rememberCoroutineScope()
    var items by remember(orderId) { mutableStateOf<List<PurgeItem>>(emptyList()) }
    var busy by remember(orderId) { mutableStateOf(false) }
    var msg by remember(orderId) { mutableStateOf("") }
    var ask by remember(orderId) { mutableStateOf<List<PurgeItem>?>(null) }

    suspend fun load() {
        val board = sb.postgrest.rpc("dtf_nexus_file_board", buildJsonObject { put("p_order", orderId) }).decodeAs<JsonElement>()
        val files = (board as? JsonArray)?.mapNotNull { it as? JsonObject }?.firstOrNull { it.ps("id") == orderId }?.get("files") as? JsonArray
        val images = sb.from("dtf_order_images").select { filter { eq("order_id", orderId) } }.decodeList<JsonObject>()
        items = files.orEmpty().mapNotNull { it as? JsonObject }.filter { it.ps("deleted_at").isEmpty() }
            .map { PurgeItem("dtf-production-files", it.ps("path"), null, it.ps("name")) } +
            images.filter { it.ps("deleted_at").isEmpty() }
                .mapIndexed { i, im -> PurgeItem(Supa.BUCKET, im.ps("storage_path"), im.ps("thumb_path").ifEmpty { null }, "صورة ${i + 1} · ${im.ps("width_cm")}×${im.ps("height_cm")} سم") }
    }
    LaunchedEffect(orderId) {
        try { load() } catch (e: CancellationException) { throw e } catch (e: Exception) { msg = friendlyError(e) }
    }
    fun purge(list: List<PurgeItem>) {
        if (busy) return
        busy = true; msg = ""
        scope.launch {
            try {
                list.groupBy { it.bucket }.forEach { (bucket, group) ->
                    sb.storage.from(bucket).delete(group.flatMap { listOfNotNull(it.path, it.thumb) })
                    sb.postgrest.rpc("dtf_nexus_files_purged", buildJsonObject {
                        put("p_order", orderId)
                        put("p_paths", buildJsonArray { group.forEach { add(JsonPrimitive(it.path)) } })
                    })
                }
                msg = "✓ تم الحذف"
                load()
            } catch (e: CancellationException) { throw e } catch (e: Exception) { msg = friendlyError(e) } finally { busy = false }
        }
    }
    if (items.isEmpty() && msg.isEmpty()) return
    LuxCard(Modifier.fillMaxWidth()) {
        Text("ملفات الطلبية المحفوظة (${items.size})", style = MaterialTheme.typography.titleSmall)
        items.forEach { f ->
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Text(f.label, Modifier.weight(1f), color = Lux.Muted, style = MaterialTheme.typography.bodySmall)
                Spacer(Modifier.width(8.dp))
                TextButton(enabled = !busy, onClick = { ask = listOf(f) }) { Text("حذف", color = Lux.Danger) }
            }
        }
        if (items.size > 1) OutlinedButton(enabled = !busy, onClick = { ask = items }, modifier = Modifier.fillMaxWidth()) { Text("حذف كل الملفات", color = Lux.Danger) }
        if (msg.isNotEmpty()) Text(msg, color = if (msg.startsWith("✓")) Lux.GoldLight else Lux.Danger)
    }
    ask?.let { list ->
        AlertDialog(
            onDismissRequest = { ask = null },
            title = { Text("حذف نهائي") },
            text = { Text((if (list.size == 1) "حذف «${list[0].label}»" else "حذف ${list.size} ملفات") + " من التخزين؟ لا يمكن الاسترجاع. تبقى الطلبية وسعرها كما هي.") },
            confirmButton = { TextButton(onClick = { ask = null; purge(list) }) { Text("حذف", color = Lux.Danger) } },
            dismissButton = { TextButton(onClick = { ask = null }) { Text("إلغاء") } },
        )
    }
}
