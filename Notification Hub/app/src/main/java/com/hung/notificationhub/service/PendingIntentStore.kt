package com.hung.notificationhub.service

import android.app.PendingIntent

/**
 * PendingIntent không lưu được vào Room (là token của hệ thống), nên giữ trong RAM
 * theo notificationKey. Mất khi process bị kill -> lúc đó NotificationOpener sẽ thử
 * lấy lại từ notification còn đang hiển thị, rồi mới dự phòng mở app gốc.
 */
object PendingIntentStore {
    private const val MAX_ENTRIES = 500

    private val map = object : LinkedHashMap<String, PendingIntent>(64, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, PendingIntent>?) =
            size > MAX_ENTRIES
    }

    @Synchronized fun put(key: String, intent: PendingIntent) { map[key] = intent }
    @Synchronized fun get(key: String): PendingIntent? = map[key]
    @Synchronized fun clear() = map.clear()
}
