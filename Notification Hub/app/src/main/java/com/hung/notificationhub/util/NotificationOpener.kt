package com.hung.notificationhub.util

import android.app.ActivityOptions
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import com.hung.notificationhub.data.NotificationEntity
import com.hung.notificationhub.service.HubNotificationListener
import com.hung.notificationhub.service.PendingIntentStore

enum class OpenResult { OPENED_EXACT, OPENED_APP_FALLBACK, FAILED }

object NotificationOpener {

    fun open(context: Context, item: NotificationEntity): OpenResult {
        // 1) PendingIntent gốc: giữ trong RAM, hoặc lấy lại từ notification còn hiển thị
        val pending = PendingIntentStore.get(item.notificationKey)
            ?: HubNotificationListener.activeContentIntent(item.notificationKey)
        if (pending != null && send(context, pending)) return OpenResult.OPENED_EXACT

        // 2) Dự phòng: PendingIntent hết hạn/bị huỷ -> mở app gốc bằng launch intent
        val launch = context.packageManager.getLaunchIntentForPackage(item.packageName)
            ?: return OpenResult.FAILED
        return runCatching {
            context.startActivity(launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            OpenResult.OPENED_APP_FALLBACK
        }.getOrDefault(OpenResult.FAILED)
    }

    /**
     * Gửi PendingIntent của app khác. Từ Android 14, bên gửi phải chủ động cho phép
     * "background activity start" thì activity của app gốc mới được mở.
     */
    private fun send(context: Context, pending: PendingIntent): Boolean = try {
        val options = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ActivityOptions.makeBasic().apply {
                @Suppress("DEPRECATION")
                setPendingIntentBackgroundActivityStartMode(
                    ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED,
                )
            }.toBundle()
        } else {
            null
        }
        pending.send(context, 0, null, null, null, null, options)
        true
    } catch (e: PendingIntent.CanceledException) {
        false
    } catch (e: SecurityException) {
        false
    }
}
