package com.mydtf.pro

import android.os.Bundle
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import kotlinx.coroutines.launch
import androidx.lifecycle.lifecycleScope
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Mail
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.DisposableEffect
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.mydtf.client.ui.components.GoldButton
import com.mydtf.client.ui.components.Intro
import com.mydtf.client.ui.components.LuxCard
import com.mydtf.client.ui.components.LuxField
import com.mydtf.client.ui.components.staggerIn
import com.mydtf.client.ui.theme.Lux
import com.mydtf.client.ui.theme.AdminAppearance
import com.mydtf.client.ui.theme.MyDtfTheme

class ProActivity : ComponentActivity() {
    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.getStringExtra(NexusAlerts.ROUTE)?.takeIf{com.mydtf.client.BuildConfig.ADMIN||it in setOf("machines","eco")}?.let{NexusAlerts.destination.value=it}
    }
    override fun onResume() {
        super.onResume()
        com.mydtf.client.update.NexusUpdate.check(this)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        installSplashScreen()
        super.onCreate(savedInstanceState)
        intent.getStringExtra(NexusAlerts.ROUTE)?.takeIf{com.mydtf.client.BuildConfig.ADMIN||it in setOf("machines","eco")}?.let{NexusAlerts.destination.value=it}
        com.mydtf.client.ui.components.TitaniumPrefs.load(this)
        if (com.mydtf.client.BuildConfig.ADMIN || com.mydtf.client.BuildConfig.APPLICATION_ID.endsWith(".pro")) {
            val saved = getSharedPreferences("nexus_appearance", MODE_PRIVATE).getString("theme", if(com.mydtf.client.BuildConfig.ADMIN)AdminAppearance.GOLD.name else AdminAppearance.NEXUS.name)
            Lux.selectAdminAppearance(AdminAppearance.entries.firstOrNull { it.name == saved } ?: AdminAppearance.NEXUS)
        }
        enableEdgeToEdge(SystemBarStyle.dark(Lux.Night.toArgb()), SystemBarStyle.dark(Lux.Night.toArgb()))
        lifecycleScope.launch { com.mydtf.client.data.Repo.loadShipping() }
        setContent {
            val light = Lux.isAdminLight
            LaunchedEffect(light) {
                val style = if (light) SystemBarStyle.light(Lux.Night.toArgb(), Lux.Night.toArgb()) else SystemBarStyle.dark(Lux.Night.toArgb())
                enableEdgeToEdge(style, style)
            }
            MyDtfTheme { ProRoot() }
        }
    }
}

private var introShown = false

@Composable
private fun ProRoot() {
    val vm: ProViewModel = viewModel()
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    DisposableEffect(lifecycle, vm) {
        val observer = LifecycleEventObserver { _, event ->
            when (event) {
                Lifecycle.Event.ON_START -> vm.onForegroundChanged(true)
                Lifecycle.Event.ON_STOP -> vm.onForegroundChanged(false)
                else -> Unit
            }
        }
        lifecycle.addObserver(observer)
        vm.onForegroundChanged(lifecycle.currentState.isAtLeast(Lifecycle.State.STARTED))
        onDispose { lifecycle.removeObserver(observer); vm.onForegroundChanged(false) }
    }
    var intro by remember { mutableStateOf(!introShown) }
    LaunchedEffect(Unit) { if (vm.stage == Stage.Loading) vm.boot() }
    if (intro) { Intro(subtitle = if (com.mydtf.client.BuildConfig.ADMIN) "NEXUS PRO · INDUSTRIAL MANAGEMENT" else "NEXUS X · WORKFORCE COMPANION") { introShown = true; intro = false }; return }
    val motion=com.mydtf.client.ui.components.motionEnabled()
    AnimatedContent(
        targetState = vm.stage,
        transitionSpec = { if(motion)(fadeIn() + scaleIn(initialScale = 0.96f)) togetherWith fadeOut() else androidx.compose.animation.EnterTransition.None togetherWith androidx.compose.animation.ExitTransition.None },
        label = "stage",
    ) { st ->
        val first = vm.me?.fullName?.firstOrNull()?.toString() ?: "?"
        when (st) {
            Stage.Loading -> Box(Modifier.fillMaxSize().background(Lux.nightBrush))
            Stage.Login -> ProLogin(vm)
            Stage.PinSetup -> PinScreen("اختر رمزك السري", "4 إلى 6 أرقام — تستعمله لتسجيل الدخول والخروج كل يوم", first, vm.pinError, vm.pinShake, { vm.onPin(it) })
            Stage.PinConfirm -> PinScreen("أعد كتابة الرمز", "للتأكيد", first, vm.pinError, vm.pinShake, { vm.onPin(it) })
            Stage.ClockIn -> PinScreen("صباح الخير ${vm.me?.fullName?.substringBefore(' ') ?: ""}", "أدخل رمزك لتسجيل الحضور", first, vm.pinError, vm.pinShake, { vm.onPin(it) }) {
                TextButton(onClick = { vm.logout() }) { Text("تغيير الحساب", color = Lux.Muted) }
            }
            Stage.App -> ProShell(vm)
            Stage.Bye -> ByeScreen(vm)
        }
    }
}

@Composable
private fun ProLogin(vm: ProViewModel) {
    var email by remember { mutableStateOf("") }
    var pass by remember { mutableStateOf("") }
    Box(Modifier.fillMaxSize().background(Lux.nightBrush).imePadding(), contentAlignment = Alignment.Center) {
        LuxCard(Modifier.padding(20.dp).widthIn(max = 460.dp).fillMaxWidth().staggerIn(0), highlight = true) {
            Text(if (com.mydtf.client.BuildConfig.ADMIN) "${com.mydtf.client.BuildConfig.APP_NAME} Nexus Pro" else "NEXUS X · Workforce", style = MaterialTheme.typography.headlineMedium)
            Text(if (com.mydtf.client.BuildConfig.ADMIN) "تطبيق المدير — كل الورشة بين يديك" else "تطبيق فريق الورشة", color = Lux.Muted, style = MaterialTheme.typography.bodyMedium)
            Spacer(Modifier.height(18.dp))
            LuxField(email, { email = it }, "البريد الإلكتروني", leading = Icons.Rounded.Mail, keyboard = KeyboardType.Email)
            Spacer(Modifier.height(10.dp))
            LuxField(pass, { pass = it }, "كلمة السر", leading = Icons.Rounded.Lock, keyboard = KeyboardType.Password, visual = PasswordVisualTransformation())
            vm.error?.let { Text(it, color = Lux.Danger, style = MaterialTheme.typography.bodySmall, modifier = Modifier.padding(top = 8.dp)) }
            Spacer(Modifier.height(16.dp))
            GoldButton("دخول", onClick = { vm.login(email, pass) }, loading = vm.busy, enabled = email.isNotBlank() && pass.length >= 6, modifier = Modifier.fillMaxWidth())
        }
    }
}

@Composable
private fun ByeScreen(vm: ProViewModel) {
    Column(Modifier.fillMaxSize().background(Lux.nightBrush).padding(30.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
        com.mydtf.client.ui.components.Confetti(Modifier.fillMaxWidth().height(200.dp), pieces = 60)
        Text("إلى اللقاء 👋", style = MaterialTheme.typography.headlineMedium)
        vm.byeMinutes?.let { Text("عملت اليوم ${dur(it.toLong())}", color = Lux.GoldLight, style = MaterialTheme.typography.titleMedium) }
        Spacer(Modifier.height(20.dp))
        GoldButton("تسجيل حضور جديد", onClick = { vm.boot() }, modifier = Modifier.fillMaxWidth())
        TextButton(onClick = { vm.logout() }) { Text("الخروج من الحساب", color = Lux.Muted) }
    }
}
