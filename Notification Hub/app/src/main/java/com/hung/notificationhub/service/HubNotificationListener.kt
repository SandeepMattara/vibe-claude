package com.hung.notificationhub.service

import android.app.Notification
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import androidx.core.app.NotificationCompat
import com.hung.notificationhub.data.NotificationEntity
import com.hung.notificationhub.hubApp
import com.hung.notificationhub.util.OtpDetector
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch

class HubNotificationListener : NotificationListenerService() {

    override fun onListenerConnected() {
        super.onListenerConnected()
        instance = this
        _connected.value = true
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        instance = null
        _connected.value = false
        // Origin OS hay ngắt service nền; xin hệ thống bind lại
        requestRebind(componentName(this))
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        val app = hubApp
        val settings = app.settings.settings.value

        // LỌC ALLOWLIST: kiểm tra ĐẦU TIÊN, đọc từ RAM. App ngoài danh sách bị bỏ ngay,
        // không đọc nội dung, không lưu, không log.
        if (sbn.packageName !in settings.allowlist) return
        if (sbn.packageName == packageName) return

        val n = sbn.notification
        if (n.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        // Bỏ notification chạy nền: nhạc, cuộc gọi, tải file, foreground service...
        if (sbn.isOngoing || n.flags and Notification.FLAG_FOREGROUND_SERVICE != 0) return
        if (n.category in SKIPPED_CATEGORIES) return

        val (title, text) = extractContent(n) ?: return
        if (settings.filterOtp && OtpDetector.looksLikeOtp("$title $text")) return

        n.contentIntent?.let { PendingIntentStore.put(sbn.key, it) }

        val entity = NotificationEntity(
            packageName = sbn.packageName,
            appLabel = app.installedApps.labelOf(sbn.packageName),
            title = title,
            text = text,
            postTime = sbn.postTime,
            notificationKey = sbn.key,
        )
        app.appScope.launch(Dispatchers.IO) { app.notifications.save(entity) }
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification) {
        val app = hubApp
        if (sbn.packageName !in app.settings.settings.value.allowlist) return
        // Không xoá khỏi lịch sử, chỉ coi như đã xử lý/đã đọc
        app.appScope.launch(Dispatchers.IO) { app.notifications.markReadByKey(sbn.key) }
    }

    /** Trả về (người gửi/cuộc chat, nội dung) hoặc null nếu notification rỗng. */
    private fun extractContent(n: Notification): Pair<String, String>? {
        val extras = n.extras
        val conversationTitle = extras.getCharSequence(Notification.EXTRA_CONVERSATION_TITLE)?.toString()
        val plainTitle = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()
        val plainText = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()

        var text = bigText?.takeIf { it.isNotBlank() } ?: plainText.orEmpty()

        // MessagingStyle (Messenger, Zalo...): lấy tin cuối và tên người gửi
        val lastMessage = NotificationCompat.MessagingStyle
            .extractMessagingStyleFromNotification(n)
            ?.messages?.lastOrNull()
        if (lastMessage?.text != null && bigText.isNullOrBlank()) {
            val sender = lastMessage.person?.name?.toString()
            text = if (conversationTitle != null && !sender.isNullOrBlank()) {
                "$sender: ${lastMessage.text}"
            } else {
                lastMessage.text.toString()
            }
        }

        val title = (conversationTitle ?: plainTitle).orEmpty().trim()
        text = text.trim()
        if (title.isEmpty() && text.isEmpty()) return null
        return title.ifEmpty { "(không tiêu đề)" } to text
    }

    companion object {
        private val SKIPPED_CATEGORIES = setOf(
            Notification.CATEGORY_CALL,
            Notification.CATEGORY_TRANSPORT,
            Notification.CATEGORY_PROGRESS,
            Notification.CATEGORY_SERVICE,
            Notification.CATEGORY_STOPWATCH,
        )

        private val _connected = MutableStateFlow(false)
        /** Service có đang được hệ thống bind hay không. */
        val connected: StateFlow<Boolean> = _connected.asStateFlow()

        @Volatile private var instance: HubNotificationListener? = null

        fun componentName(context: Context) =
            ComponentName(context, HubNotificationListener::class.java)

        /**
         * Kết nối lại service khi bị ngắt (Origin OS force-stop app khi vuốt khỏi đa nhiệm).
         * Sau force-stop, requestRebind trên vivo thường không có tác dụng, nên tắt/bật lại
         * component: hệ thống coi như listener vừa thay đổi và bind lại — giống bật/tắt quyền tay.
         */
        fun rebind(context: Context) {
            if (_connected.value) return
            val component = componentName(context)
            runCatching { requestRebind(component) }
            val pm = context.packageManager
            runCatching {
                pm.setComponentEnabledSetting(
                    component,
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP,
                )
                pm.setComponentEnabledSetting(
                    component,
                    PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                    PackageManager.DONT_KILL_APP,
                )
            }
        }

        /** Lấy lại contentIntent từ notification còn đang hiện trên thanh trạng thái. */
        fun activeContentIntent(key: String): PendingIntent? = runCatching {
            instance?.getActiveNotifications(arrayOf(key))?.firstOrNull()?.notification?.contentIntent
        }.getOrNull()
    }
}
