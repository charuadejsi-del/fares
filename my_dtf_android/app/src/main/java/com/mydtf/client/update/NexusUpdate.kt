package com.mydtf.client.update

import android.app.AlertDialog
import android.content.Intent
import android.net.Uri
import androidx.activity.ComponentActivity
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import com.mydtf.client.BuildConfig
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

/** Independent MY DTF release channel. No Supabase calls or background polling. */
object NexusUpdate {
    private const val BASE = "https://github.com/charuadejsi-del/fares/releases/download/"
    private const val MANIFEST = BASE + "my-dtf-android-latest/android-update.json"
    private const val CHECK_INTERVAL = 6L * 60 * 60 * 1000
    private const val RETRY_INTERVAL = 30L * 60 * 1000

    fun check(activity: ComponentActivity) {
        val asset = when (activity.packageName) {
            "com.mydtf.independent.client" -> "My-DTF.apk"
            "com.mydtf.independent.pro" -> "My-DTF-Pro.apk"
            "com.mydtf.independent.admin" -> "My-DTF-Admin.apk"
            else -> return
        }
        if (BuildConfig.DEBUG) return
        val prefs = activity.getSharedPreferences("nexus_independent_updates", 0)
        val now = System.currentTimeMillis()
        val last = prefs.getLong("last_success", 0)
        val attempted = prefs.getLong("last_attempt", 0)
        if (now >= last && now - last < CHECK_INTERVAL) return
        if (now >= attempted && now - attempted < RETRY_INTERVAL) return
        prefs.edit().putLong("last_attempt", now).apply()
        activity.lifecycleScope.launch {
            val version = withContext(Dispatchers.IO) { fetchVersion() } ?: return@launch
            if (activity.isFinishing || activity.isDestroyed ||
                !activity.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)) return@launch
            prefs.edit().putLong("last_success", System.currentTimeMillis()).apply()
            if (version <= BuildConfig.VERSION_CODE) return@launch
            val url = BASE + "my-dtf-android-v1.0." + version + "/" + asset
            AlertDialog.Builder(activity)
                .setTitle("تحديث جديد متوفر")
                .setMessage("يتوفر إصدار جديد من MY DTF. يمكنك تنزيله الآن أو المتابعة والتحديث لاحقًا.")
                .setNegativeButton("لاحقًا", null)
                .setPositiveButton("تحميل التحديث") { _, _ ->
                    runCatching { activity.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
                }.show()
        }
    }

    private fun fetchVersion(): Int? = runCatching {
        val connection = URL(MANIFEST).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 8000
            connection.readTimeout = 8000
            connection.instanceFollowRedirects = true
            connection.useCaches = false
            if (connection.responseCode != 200 || connection.url.protocol != "https") return null
            val payload = connection.inputStream.bufferedReader(Charsets.UTF_8).use { reader ->
                val text = StringBuilder()
                val buffer = CharArray(1024)
                while (true) {
                    val count = reader.read(buffer)
                    if (count < 0) break
                    if (text.length + count > 4096) return null
                    text.append(buffer, 0, count)
                }
                text.toString()
            }
            val manifest = JSONObject(payload)
            if (manifest.getInt("schema") != 1 ||
                manifest.getString("channel") != "mydtf-independent") return null
            val version = manifest.getInt("versionCode")
            if (version <= 0 || manifest.getString("tag") != "my-dtf-android-v1.0." + version) return null
            version
        } finally {
            connection.disconnect()
        }
    }.getOrNull()
}
