package com.hung.notificationhub.util

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.hung.notificationhub.MainActivity
import com.hung.notificationhub.R

/**
 * Android không cho app tự đặt số trên icon: launcher lấy số từ notification đang hiện
 * (`setNumber`). Nên giữ một notification im lặng "N tin chưa xử lý"; về 0 thì huỷ.
 */
object BadgeNotifier {
    private const val CHANNEL_ID = "unread_badge"
    private const val NOTIFICATION_ID = 1

    fun update(context: Context, unread: Int) {
        val manager = NotificationManagerCompat.from(context)
        if (unread <= 0) {
            manager.cancel(NOTIFICATION_ID)
            return
        }
        // Android 13+: chưa cấp POST_NOTIFICATIONS thì không hiện được
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED && android.os.Build.VERSION.SDK_INT >= 33
        ) return

        ensureChannel(context)
        val open = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_hub)
            .setContentTitle("$unread tin chưa xử lý")
            .setContentText("Bấm để mở Notification Hub")
            .setNumber(unread)
            .setBadgeIconType(NotificationCompat.BADGE_ICON_SMALL)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setContentIntent(open)
            .build()
        runCatching { manager.notify(NOTIFICATION_ID, notification) }
    }

    private fun ensureChannel(context: Context) {
        val nm = context.getSystemService(NotificationManager::class.java)
        if (nm.getNotificationChannel(CHANNEL_ID) != null) return
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL_ID, "Số tin chưa đọc", NotificationManager.IMPORTANCE_LOW).apply {
                setShowBadge(true)
                description = "Hiện số tin chưa xử lý trên icon app"
            },
        )
    }
}
