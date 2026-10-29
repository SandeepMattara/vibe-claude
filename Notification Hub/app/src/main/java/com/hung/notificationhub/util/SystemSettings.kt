package com.hung.notificationhub.util

import android.annotation.SuppressLint
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat

/** Các lối tắt mở trang cài đặt hệ thống. Mọi hàm đều tự dự phòng nếu ROM không có trang đó. */
object SystemSettings {

    /** Kiểm tra quyền đọc notification đã được bật cho app này chưa. */
    fun hasListenerAccess(context: Context): Boolean =
        NotificationManagerCompat.getEnabledListenerPackages(context).contains(context.packageName)

    fun openListenerSettings(context: Context) {
        start(context, Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)) ||
            openAppDetails(context)
    }

    /** Trang Thông tin ứng dụng: nơi có menu 3 chấm -> "Cho phép cài đặt bị hạn chế". */
    fun openAppDetails(context: Context): Boolean =
        start(
            context,
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${context.packageName}")),
        )

    fun isIgnoringBatteryOptimizations(context: Context): Boolean =
        context.getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(context.packageName)

    @SuppressLint("BatteryLife") // app cá nhân, cần chạy nền liên tục
    fun requestIgnoreBatteryOptimizations(context: Context) {
        start(
            context,
            Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:${context.packageName}")),
        ) || start(context, Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)) ||
            openAppDetails(context)
    }

    /** Trang tự khởi động / chạy nền của vivo (tên activity khác nhau giữa các bản Origin/Funtouch). */
    fun openVivoAutoStart(context: Context) {
        val candidates = listOf(
            ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"),
            ComponentName("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.BgStartUpManager"),
            ComponentName("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"),
            ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.PurviewTabActivity"),
        )
        for (component in candidates) {
            if (start(context, Intent().setComponent(component))) return
        }
        openAppDetails(context)
    }

    /** Trang pin của app (trên Origin OS có mục "Cho phép hoạt động nền cao"). */
    fun openBatteryUsage(context: Context) {
        start(
            context,
            Intent("android.settings.VIEW_ADVANCED_POWER_USAGE_DETAIL", Uri.parse("package:${context.packageName}")),
        ) || openAppDetails(context)
    }

    private fun start(context: Context, intent: Intent): Boolean = try {
        context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (e: ActivityNotFoundException) {
        false
    } catch (e: SecurityException) {
        false
    }
}
