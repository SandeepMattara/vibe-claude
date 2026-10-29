package com.hung.notificationhub.data

import androidx.room.Dao
import androidx.room.Entity
import androidx.room.Query
import androidx.room.PrimaryKey
import androidx.room.Upsert

/** Kết quả tóm tắt theo cuộc chat. `id` là hash nội dung lô tin, nên tin mới -> id mới -> tóm tắt lại. */
@Entity(tableName = "summary_cache")
data class SummaryCacheEntity(
    @PrimaryKey val id: String,
    val summary: String,
    val createdAt: Long,
)

@Dao
interface SummaryCacheDao {
    @Query("SELECT * FROM summary_cache WHERE id IN (:ids)")
    suspend fun get(ids: List<String>): List<SummaryCacheEntity>

    @Upsert
    suspend fun upsert(items: List<SummaryCacheEntity>)

    @Query("DELETE FROM summary_cache WHERE createdAt < :before")
    suspend fun deleteOlderThan(before: Long)

    @Query("DELETE FROM summary_cache")
    suspend fun deleteAll()
}
