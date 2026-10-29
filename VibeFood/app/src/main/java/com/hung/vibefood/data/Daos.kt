package com.hung.vibefood.data

import androidx.room.Dao
import androidx.room.Delete
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.Transaction
import androidx.room.Update
import kotlinx.coroutines.flow.Flow

@Dao
interface PlaceDao {
    /** Lọc sơ bằng bounding box; khoảng cách thật tính haversine ở tầng trên. */
    @Query("SELECT * FROM places WHERE lat BETWEEN :minLat AND :maxLat AND lng BETWEEN :minLng AND :maxLng")
    suspend fun inBox(minLat: Double, maxLat: Double, minLng: Double, maxLng: Double): List<PlaceEntity>

    @Query("SELECT * FROM places WHERE is_favorite = 1")
    suspend fun favorites(): List<PlaceEntity>

    @Query("SELECT * FROM places WHERE place_id IN (:ids)")
    suspend fun byIds(ids: List<String>): List<PlaceEntity>

    @Query("SELECT * FROM places WHERE place_id = :id")
    suspend fun byId(id: String): PlaceEntity?

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertAll(items: List<PlaceEntity>)

    @Update
    suspend fun update(item: PlaceEntity)

    /**
     * Upsert giữ nguyên dữ liệu của tôi: is_favorite, my_note, my_score, first_seen,
     * và category nếu tôi đã sửa tay.
     */
    @Transaction
    suspend fun upsertFromGoogle(fresh: List<PlaceEntity>) {
        if (fresh.isEmpty()) return
        val old = byIds(fresh.map { it.placeId }).associateBy { it.placeId }
        insertAll(fresh.map { f ->
            val o = old[f.placeId] ?: return@map f
            f.copy(
                firstSeen = o.firstSeen,
                isFavorite = o.isFavorite,
                myNote = o.myNote,
                myScore = o.myScore,
                category = if (o.categoryEdited) o.category else f.category,
                categoryEdited = o.categoryEdited,
            )
        })
    }

    @Query("DELETE FROM places WHERE last_updated < :before AND is_favorite = 0")
    suspend fun deleteOlderThan(before: Long): Int

    @Query("DELETE FROM places")
    suspend fun deleteAll()

    @Query("SELECT COUNT(*) FROM places")
    fun count(): Flow<Int>
}

@Dao
interface ScanLogDao {
    @Insert
    suspend fun insert(log: ScanLog)

    @Query("SELECT * FROM scan_log WHERE filter = :filter ORDER BY scanned_at DESC LIMIT 200")
    suspend fun recentFor(filter: String): List<ScanLog>

    @Query("SELECT MAX(scanned_at) FROM scan_log")
    fun latestTime(): Flow<Long?>

    @Query("DELETE FROM scan_log")
    suspend fun deleteAll()
}

@Dao
interface ManualPlaceDao {
    @Query("SELECT * FROM manual_places ORDER BY created_at DESC")
    fun all(): Flow<List<ManualPlace>>

    @Query("SELECT * FROM manual_places")
    suspend fun allOnce(): List<ManualPlace>

    @Query("SELECT * FROM manual_places WHERE id = :id")
    suspend fun byId(id: Long): ManualPlace?

    @Insert
    suspend fun insert(p: ManualPlace): Long

    @Update
    suspend fun update(p: ManualPlace)

    @Delete
    suspend fun delete(p: ManualPlace)

    @Query("DELETE FROM manual_places")
    suspend fun deleteAll()
}
