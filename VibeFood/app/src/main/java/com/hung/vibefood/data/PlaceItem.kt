package com.hung.vibefood.data

enum class Source { API, MANUAL }

/** Model hiển thị chung cho quán lấy từ API và quán tự thêm — cùng một format. */
data class PlaceItem(
    val source: Source,
    /** "Tự thêm" hoặc tên các nguồn, ví dụ "OSM · Geoapify". */
    val sourceLabel: String,
    /** place_id (quán API) hoặc id dạng chuỗi (tự thêm). */
    val key: String,
    val name: String,
    val category: String,
    val address: String,
    val lat: Double?,
    val lng: Double?,
    /** Mét; null nếu quán chưa có tọa độ hoặc chưa có vị trí của tôi. */
    val distance: Double?,
    val ratingText: String,
    val rating: Double? = null,
    val ratingCount: Int? = null,
    val myScore: Int? = null,
    val note: String? = null,
    val phone: String? = null,
    val isFavorite: Boolean = false,
    val isNew: Boolean = false,
    val lastUpdated: Long? = null,
    val sortScore: Double = 0.0,
    val externalIds: List<String> = emptyList(),
)
