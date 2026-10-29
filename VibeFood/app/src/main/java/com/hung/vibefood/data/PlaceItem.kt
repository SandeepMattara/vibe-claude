package com.hung.vibefood.data

enum class Source(val label: String) { GOOGLE("Google"), MANUAL("Tự thêm") }

/** Model hiển thị chung cho cả quán Google và quán tự thêm. */
data class PlaceItem(
    val source: Source,
    /** place_id (Google) hoặc id dạng chuỗi (tự thêm). */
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
)
