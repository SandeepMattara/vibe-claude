package com.hung.vibefood.data

import com.hung.vibefood.util.normalizeVi

/**
 * Loại chung → Nearby Search với includedTypes.
 * Mọi tên khác trong danh sách loại món được coi là món cụ thể → Text Search.
 */
object Categories {
    const val ALL = "Tất cả"

    val generic: Map<String, List<String>> = mapOf(
        "Quán ăn" to listOf("restaurant"),
        "Cafe" to listOf("cafe", "coffee_shop"),
        "Tiệm bánh" to listOf("bakery"),
    )

    val defaults = listOf("Quán ăn", "Cafe", "Tiệm bánh", "Bún bò", "Phở", "Cơm tấm", "Bánh mì", "Trà sữa", "Lẩu", "Ốc")

    fun isGeneric(name: String) = name in generic

    /** Chuyển loại chính của Google sang tên tiếng Việt. */
    fun fromGoogleTypes(primary: String?, types: List<String>): String {
        val all = listOfNotNull(primary) + types
        for (t in all) {
            generic.entries.firstOrNull { t in it.value }?.let { return it.key }
        }
        return when {
            all.any { it.contains("bar") || it.contains("pub") } -> "Quán nhậu"
            all.any { it.contains("tea") } -> "Trà sữa"
            all.any { it.contains("dessert") || it.contains("ice_cream") } -> "Tráng miệng"
            else -> "Quán ăn"
        }
    }

    /**
     * Gán loại theo thứ tự ưu tiên: (1) từ khóa món đã dùng khi quét,
     * (2) tên món có trong tên quán, (3) loại chính của Google.
     */
    fun assign(scanKeyword: String?, placeName: String, primary: String?, types: List<String>, list: List<String>): String {
        if (scanKeyword != null && !isGeneric(scanKeyword)) return scanKeyword
        val n = placeName.normalizeVi()
        list.filterNot { isGeneric(it) }.sortedByDescending { it.length }
            .firstOrNull { n.contains(it.normalizeVi()) }?.let { return it }
        return fromGoogleTypes(primary, types)
    }

    /** Quán có thuộc bộ lọc [filter] không (áp dụng cho cả hai nguồn). */
    fun matches(filter: String, category: String, name: String): Boolean {
        if (filter == ALL) return true
        if (category == filter) return true
        return !isGeneric(filter) && name.normalizeVi().contains(filter.normalizeVi())
    }
}
