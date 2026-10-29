package com.hung.notificationhub.data

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(
    tableName = "notification",
    indices = [Index("notificationKey"), Index("postTime"), Index("packageName")],
)
data class NotificationEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val packageName: String,
    val appLabel: String,
    /** Người gửi hoặc tên cuộc chat (EXTRA_CONVERSATION_TITLE ưu tiên hơn EXTRA_TITLE). */
    val title: String,
    val text: String,
    val postTime: Long,
    @ColumnInfo(defaultValue = "0") val isRead: Boolean = false,
    val notificationKey: String,
)
