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
        if (lines.count { '\t' in it } >= lines.size / 2 && lines.isNotEmpty()) return fromTable(splitDelimited(text, '\t'))
        if (lines.size > 1 && lines.count { it.count { c -> c == ',' } >= 2 } >= lines.size * 0.8) {
            val rows = splitDelimited(text, ',')
            if (header(rows.first()) != null) return fromTable(rows)
        }
        return fromFreeText(text)
    }

    // ---------- Khóa / tên cột → trường ----------

    private enum class F { NAME, DISH, KIND, ADDRESS, DISTRICT, CITY, PHONE, LAT, LNG, NOTE, SCORE, HOURS, PRICE }

    private fun field(key: String): F? {
        val k = key.normalizeVi().replace(Regex("[^a-z ]"), " ").replace(Regex("\\s+"), " ").trim()
        return when {
            k in setOf("stt", "id", "no", "index") -> null
            k.contains("gio mo") || k.contains("gio") || k.contains("hours") || k.contains("opening") -> F.HOURS
            k.contains("gia") && !k.contains("dia") || k.contains("price") -> F.PRICE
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

    private val coordRe = Regex("!3d(-?\\d+\\.\\d+)!4d(-?\\d+\\.\\d+)|@(-?\\d+\\.\\d+),(-?\\d+\\.\\d+)")

    private fun build(values: Map<F, String>): Draft? {
        fun v(f: F) = values[f]?.trim()?.trim('"')?.trim()?.replace(Regex("\\s*\\n\\s*"), "\n")?.takeIf { it.isNotEmpty() && it != "null" }
        val name = v(F.NAME)?.replace('\n', ' ') ?: return null
        // Ô ghi chú lẫn vào cột tên (đoạn văn dài) → bỏ qua
        if (name.length > 100) return null
        var rawAddr = v(F.ADDRESS)
        var lat = v(F.LAT)?.replace(',', '.')?.toDoubleOrNull()
        var lng = v(F.LNG)?.replace(',', '.')?.toDoubleOrNull()
        // Địa chỉ là link Google Maps → lấy tọa độ trong link
        if (rawAddr != null && rawAddr.startsWith("http")) {
            coordRe.findAll(rawAddr).lastOrNull()?.let { m ->
                val g = m.groupValues
                lat = (g[1].ifEmpty { g[3] }).toDoubleOrNull(); lng = (g[2].ifEmpty { g[4] }).toDoubleOrNull()
            }
            rawAddr = null
        }
        // Nhiều chi nhánh (mỗi dòng một địa chỉ) → dòng đầu là địa chỉ, còn lại vào ghi chú
        val addrLines = rawAddr?.lines()?.map { it.replace(Regex("^[\\s▪️📍•-]+"), "").trim() }?.filter { it.isNotEmpty() }.orEmpty()
        val branches = addrLines.drop(1)
        val address = listOfNotNull(addrLines.firstOrNull()?.trimEnd(',', ' '), v(F.DISTRICT), v(F.CITY))
            .fold(listOf<String>()) { acc, part ->
                // Bỏ phần lặp (ví dụ địa chỉ đã có sẵn "Quận 4")
                if (acc.any { it.normalizeVi().contains(part.normalizeVi()) }) acc else acc + part
            }.joinToString(", ")
        val dish = v(F.DISH)?.replace('\n', ' ')
        val kind = v(F.KIND)
        return Draft(
            name = name,
            address = address,
            phone = v(F.PHONE),
            category = dish ?: kind ?: "Quán ăn",
            lat = lat,
            lng = lng,
            note = listOfNotNull(
                kind?.takeIf { dish != null },
                v(F.HOURS)?.let { "Giờ: ${it.replace('\n', ' ')}" },
                v(F.PRICE)?.let { "Giá: ${it.replace('\n', ' ')}" },
                v(F.NOTE)?.replace('\n', ' '),
                branches.takeIf { it.isNotEmpty() }?.let { "Chi nhánh khác: ${it.joinToString("; ")}" },
            ).joinToString(" · ").ifBlank { null },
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
        var body = if (h != null) rows.drop(1) else rows
        // Có cột STT: dòng không có STT là phần tràn của ô xuống dòng (không bọc "…") → nối lại vào dòng trước
        if (rows.first().firstOrNull()?.normalizeVi()?.trim() == "stt") {
            val merged = mutableListOf<List<String>>()
            for (r in body) {
                val prev = merged.lastOrNull()
                if (r.first().isBlank() && prev != null) {
                    merged[merged.lastIndex] = prev.dropLast(1) + (prev.last() + "\n" + r.first()) + r.drop(1)
                } else merged += r
            }
            body = merged
        }
        return body.mapNotNull { r -> build(cols.mapNotNull { (i, f) -> r.getOrNull(i)?.let { f to it } }.toMap()) }
    }

    /** Không có dòng tiêu đề: đoán theo thứ tự [STT,] Tên quán, Tên món, Phân loại, Địa chỉ, Quận. */
    private fun defaultColumns(n: Int): Map<Int, F> {
        val order = listOf(F.NAME, F.DISH, F.KIND, F.ADDRESS, F.DISTRICT)
        return order.take(n).withIndex().associate { it.index to it.value }
    }

    /**
     * Tách bảng copy từ Sheets/Excel/CSV: ô có xuống dòng được bọc trong "…", dấu " trong ô viết là "".
     * Dòng trống hoàn toàn bị bỏ.
     */
    private fun splitDelimited(text: String, sep: Char): List<List<String>> {
        val rows = mutableListOf<List<String>>()
        var row = mutableListOf<String>()
        val cell = StringBuilder()
        var q = false
        var i = 0
        fun endRow() { row += cell.toString(); cell.clear(); if (row.any { it.isNotBlank() }) rows += row; row = mutableListOf() }
        while (i < text.length) {
            val c = text[i]
            when {
                q && c == '"' && text.getOrNull(i + 1) == '"' -> { cell.append('"'); i++ }
                q && c == '"' -> q = false
                !q && c == '"' && cell.isEmpty() -> q = true
                !q && c == sep -> { row += cell.toString(); cell.clear() }
                !q && c == '\r' -> Unit
                !q && c == '\n' -> endRow()
                else -> cell.append(c)
            }
            i++
        }
        endRow()
        return rows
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
