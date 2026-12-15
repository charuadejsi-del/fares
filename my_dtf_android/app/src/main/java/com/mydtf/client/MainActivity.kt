package com.mydtf.client

import android.os.Bundle
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import kotlinx.coroutines.launch
import androidx.lifecycle.lifecycleScope
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Dashboard
import androidx.compose.material.icons.rounded.ReceiptLong
import androidx.compose.material.icons.rounded.Print
import androidx.compose.material.icons.rounded.Chat
import androidx.compose.material.icons.rounded.Person
import androidx.navigation.compose.currentBackStackEntryAsState
import com.mydtf.client.ui.components.TitaniumTab
import com.mydtf.client.ui.components.TitaniumBar
import com.mydtf.client.ui.components.TitaniumPrefs
import com.mydtf.client.ui.components.motionEnabled
import com.mydtf.client.ui.theme.AdminAppearance
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.toArgb
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.navArgument
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import com.mydtf.client.data.Supa
import com.mydtf.client.ui.MainViewModel
import com.mydtf.client.ui.auth.AuthScreen
import com.mydtf.client.ui.home.HomeScreen
import com.mydtf.client.ui.more.ArchiveScreen
import com.mydtf.client.ui.more.ChatScreen
import com.mydtf.client.ui.more.CompleteProfileScreen
import com.mydtf.client.ui.more.NotificationsScreen
import com.mydtf.client.ui.more.ProfileScreen
import com.mydtf.client.ui.order.NewOrderScreen
import com.mydtf.client.ui.order.OrderDetailScreen
import com.mydtf.client.ui.theme.Lux
import com.mydtf.client.ui.theme.MyDtfTheme
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.auth.status.SessionStatus

class MainActivity : ComponentActivity() {
    override fun onResume() {
        super.onResume()
        com.mydtf.client.update.NexusUpdate.check(this)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        installSplashScreen()
        super.onCreate(savedInstanceState)
        TitaniumPrefs.load(this)
        val saved=getSharedPreferences("nexus_appearance",MODE_PRIVATE).getString("theme",AdminAppearance.GOLD.name)
        Lux.selectAdminAppearance(AdminAppearance.entries.firstOrNull{it.name==saved}?:AdminAppearance.GOLD)
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(Lux.Night.toArgb()),
            navigationBarStyle = SystemBarStyle.dark(Lux.Night.toArgb()),
        )
        lifecycleScope.launch { com.mydtf.client.data.Repo.loadShipping() }
        setContent { val light=Lux.isAdminLight;LaunchedEffect(light){val style=if(light)SystemBarStyle.light(Lux.Night.toArgb(),Lux.Night.toArgb()) else SystemBarStyle.dark(Lux.Night.toArgb());enableEdgeToEdge(style,style)};MyDtfTheme { Root() } }
    }
}

private var introShown = false

@Composable
private fun Root() {
    var intro by androidx.compose.runtime.remember { androidx.compose.runtime.mutableStateOf(!introShown) }
    if (intro) { com.mydtf.client.ui.components.Intro { introShown = true; intro = false }; return }
    val status by Supa.client.auth.sessionStatus.collectAsState()
    when (status) {
        is SessionStatus.Authenticated -> ClientNav()
        is SessionStatus.NotAuthenticated -> AuthScreen(if (com.mydtf.client.ui.StaffFlag.blocked) com.mydtf.client.data.Repo.STAFF_ONLY else null)
        else -> Box(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background), contentAlignment = Alignment.Center) {
            CircularProgressIndicator(color = Lux.Gold)
        }
    }
}

@Composable
private fun ClientNav() {
    val main: MainViewModel = viewModel()
    LaunchedEffect(Unit) { main.start() }
    com.mydtf.client.push.PersonalPushEffect(main.profile?.id,main.profile?.role)
    if (main.needsProfile) { CompleteProfileScreen(main); return }
    val nav = rememberNavController()
    val entry by nav.currentBackStackEntryAsState()
    val route=entry?.destination?.route?.substringBefore('?')
    val tabs=listOf(TitaniumTab("home","الرئيسية",Icons.Rounded.Dashboard),TitaniumTab("archive","طلباتي",Icons.Rounded.ReceiptLong),TitaniumTab("eco","Eco",Icons.Rounded.Print),TitaniumTab("chat","الدردشة",Icons.Rounded.Chat,main.unreadChat),TitaniumTab("profile","حسابي",Icons.Rounded.Person))
    val motion=motionEnabled()
    Column(Modifier.fillMaxSize().background(Lux.nightBrush)){
    NavHost(
        nav, startDestination = "home",
        modifier = Modifier.weight(1f).background(MaterialTheme.colorScheme.background),
        enterTransition = { if(motion) slideInHorizontally { -it / 8 } + fadeIn() else androidx.compose.animation.EnterTransition.None },
        exitTransition = { if(motion) fadeOut() else androidx.compose.animation.ExitTransition.None },
        popEnterTransition = { if(motion) fadeIn() else androidx.compose.animation.EnterTransition.None },
        popExitTransition = { if(motion) slideOutHorizontally { -it / 8 } + fadeOut() else androidx.compose.animation.ExitTransition.None },
    ) {
        composable("home") {
            HomeScreen(
                main,
                onNewOrder = { nav.navigate("new") },
                onOrder = { nav.navigate("order/$it") },
                onNotifications = { nav.navigate("notifs") },
                onProfile = { nav.navigate("profile") },
                onChat = { nav.navigate("chat") },
                onArchive = { nav.navigate("archive") },
                onEco = { nav.navigate("eco") },
            )
        }
        composable("eco") { com.mydtf.client.ui.eco.EcoScreen("client",main.profile?.id,onBack={nav.popBackStack()}) }
        composable("new?from={from}", arguments = listOf(navArgument("from") { type = NavType.StringType; nullable = true; defaultValue = null })) { entry ->
            NewOrderScreen(main, onClose = { nav.popBackStack() }, onCreated = { id ->
                main.refresh()
                nav.navigate("order/$id") { popUpTo("home") }
            }, fromOrder = entry.arguments?.getString("from"))
        }
        composable("order/{id}") { entry ->
            OrderDetailScreen(entry.arguments?.getString("id")!!, main, onBack = { nav.popBackStack() },
                onReorder = { nav.navigate("new?from=$it") }, onChat = { nav.navigate("chat?order=$it") })
        }
        composable("chat?order={order}", arguments = listOf(navArgument("order") { type = NavType.StringType; nullable = true; defaultValue = null })) { entry ->
            ChatScreen(main, onBack = { nav.popBackStack() }, presetOrder = entry.arguments?.getString("order"))
        }
        composable("archive") {
            ArchiveScreen(main, onBack = { nav.popBackStack() }, onOrder = { nav.navigate("order/$it") })
        }
        composable("notifs") {
            NotificationsScreen(main, onBack = { nav.popBackStack() }, onOrder = { nav.navigate("order/$it") })
        }
        composable("profile") {
            ProfileScreen(main, onBack = { nav.popBackStack() }, onSignedOut = {})
        }
    }
    if(tabs.any{it.id==route})TitaniumBar(tabs,route.orEmpty(),onSelect={dest->
        nav.navigate(dest){popUpTo("home"){saveState=true};launchSingleTop=true;restoreState=true}
    })
    }
}
