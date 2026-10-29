package com.hung.notificationhub.data

import java.util.concurrent.TimeUnit
import kotlinx.coroutines.flow.Flow

class NotificationRepository(private val dao: NotificationDao) {

    fun observeAll(): Flow<List<NotificationEntity>> = dao.observeAll()
    fun observeUnreadCount(): Flow<Int> = dao.observeUnreadCount()

    /**
     * Lưu một notification. App chat hay "cập nhật" lại cùng một key với cùng nội dung
     * (ví dụ khi đổi trạng thái), nên bỏ qua nếu bản gần nhất của key đó giống hệt.
     */
    suspend fun save(item: NotificationEntity) {
        val last = dao.latestByKey(item.notificationKey)
        if (last != null && last.title == item.title && last.text == item.text) return
        dao.insert(item)
    }

    suspend fun markReadByKey(key: String) = dao.markReadByKey(key)
    suspend fun markConversationRead(packageName: String, title: String) =
        dao.markConversationRead(packageName, title)
    suspend fun markAllRead() = dao.markAllRead()
    suspend fun unread(): List<NotificationEntity> = dao.unread()

    suspend fun purgeOlderThan(days: Int) {
        val before = System.currentTimeMillis() - TimeUnit.DAYS.toMillis(days.toLong())
        dao.deleteOlderThan(before)
    }

    suspend fun deleteAll() = dao.deleteAll()
}
