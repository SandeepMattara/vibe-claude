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

    /** Từ khóa (không dấu) trong loại thô của các nguồn → tên loại tiếng Việt. */
    private val typeWords = listOf(
        "Cafe" to listOf("cafe", "coffee", "ca phe"),
        "Tiệm bánh" to listOf("bakery", "pastry", "banh ngot", "tiem banh"),
        "Trà sữa" to listOf("bubble_tea", "tea", "tra sua"),
        "Quán nhậu" to listOf("bar", "pub", "beer", "nhau"),
        "Quán ăn" to listOf("restaurant", "fast_food", "food", "nha hang", "quan an", "catering"),
    )

    /** Chuyển loại thô của nguồn (OSM/Geoapify/TomTom/Foursquare/Google Maps) sang tên tiếng Việt. */
    fun fromTypes(primary: String?, types: List<String>): String {
        val all = (listOfNotNull(primary) + types).map { it.normalizeVi() }
        for ((label, words) in typeWords) if (all.any { t -> words.any { t.contains(it) } }) return label
        return "Quán ăn"
    }

    /**
     * Gán loại theo thứ tự ưu tiên: (1) từ khóa món đã dùng khi quét,
     * (2) tên món có trong tên quán, (3) loại của nguồn dữ liệu.
     */
    fun assign(scanKeyword: String?, placeName: String, primary: String?, types: List<String>, list: List<String>): String {
        if (scanKeyword != null && !isGeneric(scanKeyword)) return scanKeyword
        val n = placeName.normalizeVi()
        list.filterNot { isGeneric(it) }.sortedByDescending { it.length }
            .firstOrNull { n.contains(it.normalizeVi()) }?.let { return it }
        return fromTypes(primary, types)
    }

    /** Quán có thuộc bộ lọc [filter] không (áp dụng cho cả hai nguồn). */
    fun matches(filter: String, category: String, name: String): Boolean {
        if (filter == ALL) return true
        if (category == filter) return true
        return !isGeneric(filter) && name.normalizeVi().contains(filter.normalizeVi())
    }
}
