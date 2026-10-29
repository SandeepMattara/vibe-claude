package com.hung.notificationhub

import android.app.ActivityManager
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.lifecycle.lifecycleScope
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import com.hung.notificationhub.service.HubNotificationListener
import com.hung.notificationhub.ui.apps.AppPickerScreen
import com.hung.notificationhub.ui.home.HomeScreen
import com.hung.notificationhub.ui.settings.SettingsScreen
import com.hung.notificationhub.ui.setup.BackgroundGuideScreen
import com.hung.notificationhub.ui.setup.PermissionScreen
import com.hung.notificationhub.ui.summary.SummaryScreen
import com.hung.notificationhub.ui.theme.NotificationHubTheme
import com.hung.notificationhub.util.SystemSettings
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch

private object Routes {
    const val PERMISSION = "permission"
    const val HOME = "home"
    const val APPS = "apps"
    const val SETTINGS = "settings"
    const val BACKGROUND = "background"
    const val SUMMARY = "summary"
}

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        // Chưa có quyền đọc notification thì vào màn hình cấp quyền trước
        val start = if (SystemSettings.hasListenerAccess(this)) Routes.HOME else Routes.PERMISSION

        // Ẩn/hiện app trong đa nhiệm theo Cài đặt (áp dụng ngay khi đổi công tắc)
        lifecycleScope.launch {
            hubApp.settings.settings.map { it.hideFromRecents }.distinctUntilChanged().collect { hide ->
                getSystemService(ActivityManager::class.java).appTasks.forEach {
                    runCatching { it.setExcludeFromRecents(hide) }
                }
            }
        }

        setContent {
            NotificationHubTheme {
                val nav = rememberNavController()
                NavHost(navController = nav, startDestination = start) {
                    composable(Routes.PERMISSION) {
                        PermissionScreen(onGranted = {
                            nav.navigate(Routes.HOME) { popUpTo(Routes.PERMISSION) { inclusive = true } }
                        })
                    }
                    composable(Routes.HOME) {
                        HomeScreen(
                            onOpenApps = { nav.navigate(Routes.APPS) },
                            onOpenSettings = { nav.navigate(Routes.SETTINGS) },
                            onOpenBackgroundGuide = { nav.navigate(Routes.BACKGROUND) },
                            onOpenSummary = { nav.navigate(Routes.SUMMARY) },
                        )
                    }
                    composable(Routes.SUMMARY) {
                        SummaryScreen(onBack = { nav.popBackStack() }, onOpenSettings = { nav.navigate(Routes.SETTINGS) })
                    }
                    composable(Routes.APPS) { AppPickerScreen(onBack = { nav.popBackStack() }) }
                    composable(Routes.SETTINGS) {
                        SettingsScreen(
                            onBack = { nav.popBackStack() },
                            onOpenApps = { nav.navigate(Routes.APPS) },
                            onOpenBackgroundGuide = { nav.navigate(Routes.BACKGROUND) },
                        )
                    }
                    composable(Routes.BACKGROUND) { BackgroundGuideScreen(onBack = { nav.popBackStack() }) }
                }
            }
        }
    }

    override fun onResume() {
        super.onResume()
        // Service có thể bị Origin OS / force-stop ngắt. Chờ chút cho hệ thống tự bind;
        // nếu vẫn chưa kết nối thì chủ động kết nối lại.
        if (!SystemSettings.hasListenerAccess(this)) return
        lifecycleScope.launch {
            delay(1_500)
            HubNotificationListener.rebind(this@MainActivity)
        }
    }
}
