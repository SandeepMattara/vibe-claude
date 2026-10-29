package com.hung.vibefood.data

import com.hung.vibefood.util.normalizeVi
import org.json.JSONArray
import org.json.JSONObject

/**
 * Nhận dạng danh sách quán từ một đoạn text dài: JSON (mảng/đối tượng lồng nhau),
 * bảng copy từ Google Sheets/Excel (cột cách nhau bằng Tab), CSV, hoặc text tự do.
 * Kết quả cùng format với quán nhập tay.
 */
object Importer {
    data class Draft(
        val name: String,
        val address: String,
        val phone: String? = null,
        val category: String = "Quán ăn",
        val lat: Double? = null,
        val lng: Double? = null,
        val note: String? = null,
        val score: Int? = null,
    )

    fun parse(raw: String): List<Draft> {
        val text = raw.trim().removePrefix("```json").removePrefix("```").removeSuffix("```").trim()
        if (text.startsWith("[") || text.startsWith("{")) runCatching { return fromJson(text) }
        val lines = text.lines().filter { it.isNotBlank() }
        if (lines.count { '\t' in it } >= lines.size / 2 && lines.isNotEmpty()) return fromTable(lines.map { it.split('\t') })
        if (lines.size > 1 && lines.count { it.count { c -> c == ',' } >= 2 } >= lines.size * 0.8) {
            val rows = lines.map(::splitCsv)
            if (header(rows.first()) != null) return fromTable(rows)
        }
        return fromFreeText(text)
    }

    // ---------- Khóa / tên cột → trường ----------

    private enum class F { NAME, DISH, KIND, ADDRESS, DISTRICT, CITY, PHONE, LAT, LNG, NOTE, SCORE }

    private fun field(key: String): F? {
        val k = key.normalizeVi().replace(Regex("[^a-z ]"), " ").replace(Regex("\\s+"), " ").trim()
        return when {
            k in setOf("stt", "id", "no", "index") -> null
            k.contains("phan loai") || k == "type" || k == "kind" || k == "group" -> F.KIND
            k.contains("ten mon") || k == "mon" || k.contains("mon an") || k == "dish" || k.contains("category") || k == "loai" -> F.DISH
            k.contains("ten quan") || k == "name" || k == "title" || k == "ten" || k.contains("quan an") || k == "place" -> F.NAME
            k.contains("dia chi") || k.contains("address") || k.contains("ten duong") || k == "duong" || k == "street" -> F.ADDRESS
            k == "quan" || k.contains("district") || k == "huyen" -> F.DISTRICT
            k == "city" || k.contains("thanh pho") || k == "tinh" -> F.CITY
            k.contains("phone") || k == "sdt" || k.contains("dien thoai") || k == "tel" -> F.PHONE
            k == "lat" || k == "latitude" -> F.LAT
            k == "lng" || k == "lon" || k == "long" || k == "longitude" -> F.LNG
            k.contains("note") || k.contains("ghi chu") || k.contains("mo ta") || k == "description" -> F.NOTE
            k.contains("score") || k.contains("diem") || k.contains("rating") || k == "totalscore" -> F.SCORE
            else -> null
        }
    }

    private fun build(values: Map<F, String>): Draft? {
        fun v(f: F) = values[f]?.trim()?.takeIf { it.isNotEmpty() && it != "null" }
        val name = v(F.NAME) ?: return null
        val address = listOfNotNull(v(F.ADDRESS), v(F.DISTRICT), v(F.CITY))
            .fold(listOf<String>()) { acc, part ->
                // Bỏ phần lặp (ví dụ địa chỉ đã có sẵn "Quận 4")
                if (acc.any { it.normalizeVi().contains(part.normalizeVi()) }) acc else acc + part
            }.joinToString(", ")
        val dish = v(F.DISH)
        val kind = v(F.KIND)
        return Draft(
            name = name,
            address = address,
            phone = v(F.PHONE),
            category = dish ?: kind ?: "Quán ăn",
            lat = v(F.LAT)?.replace(',', '.')?.toDoubleOrNull(),
            lng = v(F.LNG)?.replace(',', '.')?.toDoubleOrNull(),
            note = listOfNotNull(kind?.takeIf { dish != null }, v(F.NOTE)).joinToString(" · ").ifBlank { null },
            score = v(F.SCORE)?.replace(',', '.')?.toDoubleOrNull()?.let { Math.round(it).toInt().coerceIn(1, 5) },
        )
    }

    // ---------- JSON ----------

    private fun fromJson(text: String): List<Draft> {
        val out = mutableListOf<Draft>()
        fun walk(any: Any?) {
            when (any) {
                is JSONArray -> for (i in 0 until any.length()) walk(any.get(i))
                is JSONObject -> {
                    val d = fromObject(any)
                    if (d != null) out += d else any.keys().forEach { walk(any.get(it)) }
                }
            }
        }
        walk(if (text.startsWith("[")) JSONArray(text) else JSONObject(text))
        return out
    }

    private fun fromObject(o: JSONObject): Draft? {
        val values = mutableMapOf<F, String>()
        o.keys().forEach { key ->
            val value = o.get(key)
            when {
                value is JSONObject && key.normalizeVi().let { it == "location" || it == "geometry" || it == "position" || it == "toa do" } -> {
                    val loc = value.optJSONObject("location") ?: value
                    (loc.opt("lat") ?: loc.opt("latitude"))?.let { values[F.LAT] = it.toString() }
                    (loc.opt("lng") ?: loc.opt("lon") ?: loc.opt("longitude"))?.let { values[F.LNG] = it.toString() }
                }
                value is JSONObject || value is JSONArray -> Unit
                else -> field(key)?.let { f -> if (f !in values) values[f] = value.toString() }
            }
        }
        return build(values)
    }

    // ---------- Bảng (Tab / CSV) ----------

    private fun header(row: List<String>): Map<Int, F>? {
        val m = row.mapIndexedNotNull { i, h -> field(h)?.let { i to it } }.toMap()
        return m.takeIf { F.NAME in m.values }
    }

    private fun fromTable(rows: List<List<String>>): List<Draft> {
        val h = header(rows.first())
        val cols = h ?: defaultColumns(rows.first().size)
        val body = if (h != null) rows.drop(1) else rows
        return body.mapNotNull { r -> build(cols.mapNotNull { (i, f) -> r.getOrNull(i)?.let { f to it } }.toMap()) }
    }

    /** Không có dòng tiêu đề: đoán theo thứ tự [STT,] Tên quán, Tên món, Phân loại, Địa chỉ, Quận. */
    private fun defaultColumns(n: Int): Map<Int, F> {
        val order = listOf(F.NAME, F.DISH, F.KIND, F.ADDRESS, F.DISTRICT)
        return order.take(n).withIndex().associate { it.index to it.value }
    }

    private fun splitCsv(line: String): List<String> {
        val out = mutableListOf<String>(); val sb = StringBuilder(); var q = false
        for (c in line) when {
            c == '"' -> q = !q
            c == ',' && !q -> { out += sb.toString(); sb.clear() }
            else -> sb.append(c)
        }
        out += sb.toString()
        return out
    }

    // ---------- Text tự do ----------

    private val phoneRe = Regex("(?:\\+84|0)[ .]?\\d{2,3}[ .]?\\d{3}[ .]?\\d{3,4}")
    private val addrRe = Regex("(^\\d+[A-Za-z]?[/\\d]*\\s)|(\\b(đường|hẻm|phường|quận|p\\.|q\\.|tp\\.|huyện|xã|ngõ|ngách|số)\\b)", RegexOption.IGNORE_CASE)

    private fun fromFreeText(text: String): List<Draft> {
        val blocks = text.split(Regex("\\n\\s*\\n")).map { it.lines().map(String::trim).filter(String::isNotEmpty) }.filter { it.isNotEmpty() }
        // Mỗi khối 1 quán; nếu chỉ có 1 khối thì mỗi dòng 1 quán ("Tên - địa chỉ")
        val items = if (blocks.size > 1) blocks else blocks.flatten().map { listOf(it) }
        return items.mapNotNull { lines ->
            val clean = lines.map { it.replace(Regex("^(\\d+[.)]|[-*•])\\s*"), "") }
            if (clean.size == 1) {
                val parts = clean[0].split(Regex("\\s+[-–|:]\\s+|\\t"), limit = 2)
                val name = parts[0].trim()
                val rest = parts.getOrNull(1).orEmpty()
                val phone = phoneRe.find(rest)?.value
                Draft(name = name, address = rest.replace(phone ?: "\u0000", "").trim(' ', ',', '-'), phone = phone)
                    .takeIf { name.length >= 2 }
            } else {
                val name = clean.first()
                val rest = clean.drop(1)
                val phone = rest.firstNotNullOfOrNull { phoneRe.find(it)?.value }
                val addr = rest.firstOrNull { addrRe.containsMatchIn(it) && phoneRe.find(it)?.value != it }.orEmpty()
                val note = rest.filter { it != addr && phoneRe.find(it)?.value != it }.joinToString(" · ").ifBlank { null }
                Draft(name = name, address = addr, phone = phone, note = note)
            }
        }
    }

    fun Draft.toManual(now: Long) = ManualPlace(
        name = name, address = address, phone = phone, category = category,
        lat = lat, lng = lng, note = note, myScore = score, createdAt = now,
    )
}
