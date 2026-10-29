package com.hung.vibefood.data

import androidx.room.ColumnInfo
import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

/**
 * Quán lấy từ các nguồn API (OSM, Geoapify, TomTom, Foursquare, Apify), đã gộp trùng.
 * Các trường "của tôi" không bao giờ bị lần quét ghi đè.
 */
@Entity(tableName = "places", indices = [Index("lat"), Index("lng")])
data class PlaceEntity(
    @PrimaryKey @ColumnInfo(name = "place_id") val placeId: String,
    val name: String,
    val address: String,
    val lat: Double,
    val lng: Double,
    val rating: Double?,
    @ColumnInfo(name = "user_rating_count") val userRatingCount: Int?,
    val phone: String?,
    /** Các loại thô từ nguồn, nối bằng dấu phẩy. */
    val types: String,
    /** Tên các nguồn đã thấy quán này, ví dụ "OSM,TomTom". */
    val sources: String,
    /** Mọi id ngoài của quán (để gộp trùng giữa các nguồn), nối bằng dấu phẩy. */
    @ColumnInfo(name = "external_ids") val externalIds: String,
    val category: String,
    @ColumnInfo(name = "category_edited") val categoryEdited: Boolean = false,
    @ColumnInfo(name = "first_seen") val firstSeen: Long,
    @ColumnInfo(name = "last_updated") val lastUpdated: Long,
    @ColumnInfo(name = "is_favorite") val isFavorite: Boolean = false,
    @ColumnInfo(name = "my_note") val myNote: String? = null,
    @ColumnInfo(name = "my_score") val myScore: Int? = null,
)

@Entity(tableName = "scan_log")
data class ScanLog(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val lat: Double,
    val lng: Double,
    @ColumnInfo(name = "radius_m") val radiusM: Int,
    /** Tên loại/món đã quét (khóa của bộ lọc). */
    val filter: String,
    @ColumnInfo(name = "scanned_at") val scannedAt: Long,
)

/** Quán tôi tự nhập. Quét API không bao giờ đụng tới bảng này. */
@Entity(tableName = "manual_places")
data class ManualPlace(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val name: String,
    val address: String,
    val phone: String? = null,
    val category: String,
    val lat: Double? = null,
    val lng: Double? = null,
    val note: String? = null,
    @ColumnInfo(name = "my_score") val myScore: Int? = null,
    @ColumnInfo(name = "created_at") val createdAt: Long,
)
