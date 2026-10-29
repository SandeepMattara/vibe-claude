package com.hung.vibefood.data

import org.json.JSONArray
import org.json.JSONObject

/**
 * Xuất quán ra JSON hoặc bảng (Tab) cùng format với quán nhập tay, để dán sang máy khác
 * bằng "Nhập từ text". Quán lấy từ API được xuất kèm điểm/ghi chú của tôi và tên nguồn.
 */
object Exporter {
    data class Row(
        val name: String, val category: String, val address: String, val phone: String?,
        val lat: Double?, val lng: Double?, val score: Int?, val note: String?,
    )

    fun rows(manual: List<ManualPlace>, api: List<PlaceEntity>): List<Row> =
        manual.sortedBy { it.createdAt }.map { Row(it.name, it.category, it.address, it.phone, it.lat, it.lng, it.myScore, it.note) } +
            api.map {
                val note = listOfNotNull(
                    "Nguồn: ${it.sources.replace(",", ", ")}",
                    it.rating?.let { r -> "Rating $r (${it.userRatingCount ?: 0})" },
                    it.myNote,
                    "Yêu thích".takeIf { _ -> it.isFavorite },
                ).joinToString(" · ")
                Row(it.name, it.category, it.address, it.phone, it.lat, it.lng, it.myScore, note)
            }

    fun json(rows: List<Row>): String = JSONArray().apply {
        rows.forEach { r ->
            put(JSONObject().apply {
                put("name", r.name); put("category", r.category); put("address", r.address)
                r.phone?.let { put("phone", it) }
                r.lat?.let { put("lat", it) }; r.lng?.let { put("lng", it) }
                r.score?.let { put("score", it) }; r.note?.let { put("note", it) }
            })
        }
    }.toString(2)

    fun table(rows: List<Row>): String {
        fun c(v: Any?) = v?.toString()?.replace(Regex("[\\t\\r\\n]+"), " ").orEmpty()
        return buildString {
            appendLine("Tên quán\tTên món\tĐịa chỉ\tSĐT\tLat\tLng\tĐiểm\tNote")
            rows.forEach { r -> appendLine(listOf(r.name, r.category, r.address, r.phone, r.lat, r.lng, r.score, r.note).joinToString("\t") { c(it) }) }
        }
    }
}
