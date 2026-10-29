package com.hung.notificationhub.data

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query
import kotlinx.coroutines.flow.Flow

@Dao
interface NotificationDao {

    @Insert
    suspend fun insert(item: NotificationEntity): Long

    @Query("SELECT * FROM notification ORDER BY postTime DESC")
    fun observeAll(): Flow<List<NotificationEntity>>

    @Query("SELECT COUNT(*) FROM notification WHERE isRead = 0")
    fun observeUnreadCount(): Flow<Int>

    @Query("SELECT * FROM notification WHERE notificationKey = :key ORDER BY postTime DESC LIMIT 1")
    suspend fun latestByKey(key: String): NotificationEntity?

    @Query("UPDATE notification SET isRead = 1 WHERE notificationKey = :key AND isRead = 0")
    suspend fun markReadByKey(key: String)

    @Query("UPDATE notification SET isRead = 1 WHERE packageName = :packageName AND title = :title AND isRead = 0")
    suspend fun markConversationRead(packageName: String, title: String)

    @Query("UPDATE notification SET isRead = 1 WHERE isRead = 0")
    suspend fun markAllRead()

    @Query("SELECT * FROM notification WHERE isRead = 0 ORDER BY postTime DESC")
    suspend fun unread(): List<NotificationEntity>

    @Query("DELETE FROM notification WHERE postTime < :before")
    suspend fun deleteOlderThan(before: Long): Int

    @Query("DELETE FROM notification")
    suspend fun deleteAll()
}
