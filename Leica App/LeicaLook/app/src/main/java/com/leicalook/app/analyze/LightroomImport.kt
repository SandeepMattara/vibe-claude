package com.leicalook.app.analyze

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.Rect
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import com.leicalook.app.model.FilterParams
import com.leicalook.app.model.HSL_COLORS
import com.leicalook.app.model.LEVEL4
import java.text.Normalizer
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Một dòng thông số đọc được từ ảnh Lightroom, để hiển thị cho người dùng kiểm tra. */
data class ParsedRow(val label: String, val raw: String, val mapped: String, val status: Status) {
    enum class Status { OK, APPROX, IGNORED }
}

/**
 * Đọc ảnh chụp bảng "Chỉnh sửa" của Lightroom (tiếng Việt hoặc tiếng Anh) và tạo filter tương ứng.
 * OCR chạy trên máy. Hỗ trợ: Exposure/Contrast/Highlights/Shadows/Whites/Blacks, Temp (±100 hoặc Kelvin), Tint,
 * Vibrance, Saturation, Texture, Clarity, Dehaze, Vignette, Grain, Sharpening và Bộ pha màu (H/S/L theo từng màu,
 * nhận màu từ vòng tròn bên trái từng dòng). Các mục không hỗ trợ (đường cong, mặt nạ, giảm nhiễu...) được liệt kê là "bỏ qua".
 */
object LightroomImport {

    class Result(val params: FilterParams, val rows: List<ParsedRow>) {
        val usedCount get() = rows.count { it.status != ParsedRow.Status.IGNORED }
    }

    private class El(val text: String, val box: Rect)
    private class Row(val els: List<El>) {
        val top get() = els.minOf { it.box.top }
        val bottom get() = els.maxOf { it.box.bottom }
        val text get() = els.joinToString(" ") { it.text }
    }

    private val NUM = Regex("""[+\-−–—]?\s?\d+(?:[.,]\d+)?""")
    private val HSL_ROW = Regex("""[Hh]\s*([+\-−–—]?\s?[\dOo]+)\s*[Ss5]\s*([+\-−–—]?\s?[\dOo]+)\s*[LlIi1|]\s*([+\-−–—]?\s?[\dOo]+)""")

    /** (khoá, từ khoá đã bỏ dấu & viết thường). Thứ tự quan trọng khi một nhãn có thể khớp nhiều khoá. */
    private val KEYS = listOf(
        "saturation" to listOf("do bao hoa", "saturation"),
        "vibrance" to listOf("do ruc", "vibrance"),
        "tint" to listOf("sac do", "sac thai", "tint"),
        "temp" to listOf("nhiet do", "temperature", "temp"),
        "exposure" to listOf("phoi sang", "exposure"),
        "contrast" to listOf("tuong p", "contrast"),                 // "Độ tương p…" bị cắt chữ
        "highlights" to listOf("vung sang", "highlights"),
        "shadows" to listOf("vung toi", "shadows"),
        "whites" to listOf("mau trang", "whites"),
        "blacks" to listOf("mau den", "blacks"),
        "texture" to listOf("ket cau", "texture"),
        "clarity" to listOf("do net", "do ro", "clarity"),
        "dehaze" to listOf("giam mo", "khu mu", "dehaze"),
        "vignette" to listOf("lam mo net", "vien", "vignett"),
        "sharpening" to listOf("lam sac net", "sharpen"),
        "denoise" to listOf("giam nhie", "noise"),                   // "Giảm nhiễ…" bị cắt chữ
        "grain" to listOf("grain"),                                  // "Hạt" xử lý riêng (từ ngắn)
    )

    /** Mục nhận ra nhưng app không hỗ trợ. */
    private val IGNORE = listOf(
        "duong cong" to "Đường cong", "tone curve" to "Đường cong", "point curve" to "Đường cong",
        "quang sai" to "Khử quang sai màu", "chromatic" to "Khử quang sai màu",
        "ong kinh" to "Chỉnh ống kính", "lens" to "Chỉnh ống kính",
        "mascara" to "Mặt nạ", "maske" to "Mặt nạ", "mask" to "Mặt nạ",
        "hinh hoc" to "Hình học", "geometry" to "Hình học", "upright" to "Hình học",
        "chinh mau" to "Color Grading (đang thu gọn — mở rộng để đọc số)", "color grading" to "Color Grading (đang thu gọn — mở rộng để đọc số)", "phan cap" to "Color Grading (đang thu gọn — mở rộng để đọc số)",
        "nhu khi chup" to "Như khi chụp", "as shot" to "Như khi chụp",
    )

    private fun norm(s: String) = Normalizer.normalize(s.lowercase(), Normalizer.Form.NFD)
        .replace(Regex("\\p{M}+"), "").replace('đ', 'd')

    private fun toNum(raw: String): Float? =
        raw.replace('−', '-').replace('–', '-').replace('—', '-').replace(" ", "").replace(',', '.').replace('O', '0').replace('o', '0').toFloatOrNull()

    private val TARGET_HUES = floatArrayOf(0f, 35f, 58f, 120f, 175f, 228f, 280f, 325f)
    private fun hueIndex(h: Float): Int {
        var best = 0; var bd = 999f
        for (i in TARGET_HUES.indices) {
            var d = abs(h - TARGET_HUES[i]); if (d > 180f) d = 360f - d
            if (d < bd) { bd = d; best = i }
        }
        return best
    }

    private fun cgZone(label: String): Int? = when {
        Regex("toan cuc|global|\\bchung\\b").containsMatchIn(label) -> 3
        Regex("vung toi|shadow|bong toi").containsMatchIn(label) -> 0
        Regex("vung giua|tong giua|midtone|\\bmid\\b").containsMatchIn(label) -> 1
        Regex("vung sang|highlight").containsMatchIn(label) -> 2
        else -> null
    }

    /** Chỉ số trong p.cal: 0 tint vùng tối, 1..6 = Đỏ H/S, Lá H/S, Dương H/S. */
    private fun calIndex(label: String): Int? {
        if (Regex("shadows? tint|tint (vung toi|shadows)|sac thai vung toi|sac do vung toi").containsMatchIn(label)) return 0
        val hasPrimary = Regex("primary|chu dao|co ban|hieu chuan|calibration").containsMatchIn(label) ||
            Regex("^(red|green|blue) (hue|saturation)").containsMatchIn(label)
        if (!hasPrimary) return null
        val c = when {
            Regex("red|\\bdo\\b").containsMatchIn(label) -> 0
            Regex("green|xanh la|luc").containsMatchIn(label) -> 1
            Regex("blue|xanh duong|\\blam\\b").containsMatchIn(label) -> 2
            else -> return null
        }
        val kind = when {
            Regex("saturation|bao hoa").containsMatchIn(label) -> 1
            Regex("hue|sac do|sac thai|\\bmau\\b").containsMatchIn(label) -> 0
            else -> return null
        }
        return 1 + c * 2 + kind
    }

    private fun profileIndex(v: String): Int? {
        val n = norm(v)
        return when {
            "vivid" in n || "ruc ro" in n || "song dong" in n -> 2
            "portrait" in n || "chan dung" in n -> 3
            "landscape" in n || "phong canh" in n -> 4
            "neutral" in n || "trung tinh" in n -> 5
            "mau sac" in n || "color" in n || "adaptive" in n -> 1
            "chuan" in n || "standard" in n -> 0
            else -> null
        }
    }

    private fun sg(v: Int) = if (v > 0) "+$v" else "$v"
    private fun fmt(v: Float) = if (v == v.roundToInt().toFloat()) v.roundToInt().toString() else "%.2f".format(v)

    fun recognize(src: Bitmap): Result? {
        val long = max(src.width, src.height)
        val k = if (long < 1400) min(4f, 1800f / long) else 1f
        val bmp = if (k > 1.05f) Bitmap.createScaledBitmap(src, (src.width * k).roundToInt(), (src.height * k).roundToInt(), true) else src

        val rec = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
        val text = try { Tasks.await(rec.process(InputImage.fromBitmap(bmp, 0))) } finally { rec.close() }
        val els = text.textBlocks.flatMap { b -> b.lines.flatMap { l -> l.elements } }
            .mapNotNull { e -> e.boundingBox?.let { El(e.text, it) } }
        if (els.isEmpty()) return null

        // gom các phần tử cùng một dòng theo toạ độ y
        val medH = els.map { it.box.height() }.sorted()[els.size / 2].coerceAtLeast(1)
        val groups = ArrayList<MutableList<El>>()
        for (e in els.sortedBy { it.box.centerY() }) {
            val r = groups.lastOrNull()
            if (r != null && abs(e.box.centerY() - r.map { it.box.centerY() }.average()) < medH * 0.6) r.add(e) else groups.add(mutableListOf(e))
        }
        val lines = groups.map { Row(it.sortedBy { e -> e.box.left }) }

        var p = FilterParams()
        val rows = ArrayList<ParsedRow>()
        val hsl = IntArray(FilterParams.HSL_SIZE)
        var hslCount = 0
        val cgv = IntArray(FilterParams.CG_SIZE); var cgCount = 0
        val calv = IntArray(FilterParams.CAL_SIZE); var calCount = 0
        fun ok(l: String, raw: String, m: String) = rows.add(ParsedRow(l, raw, m, ParsedRow.Status.OK))
        fun approx(l: String, raw: String, m: String) = rows.add(ParsedRow(l, raw, m, ParsedRow.Status.APPROX))
        fun ignore(l: String, raw: String, why: String = "bỏ qua (chưa hỗ trợ)") = rows.add(ParsedRow(l, raw, why, ParsedRow.Status.IGNORED))

        for (row in lines) {
            val t = row.text
            val firstNum = NUM.find(t)
            val labelRaw = t.substringBefore(firstNum?.value ?: "\u0000").trim().ifBlank { t.trim() }
            val label = norm(labelRaw)

            // ---------- Bộ pha màu (H S L) ----------
            val m = HSL_ROW.find(t)
            if (m != null) {
                val zone = if (Regex("pha mau|mixer").containsMatchIn(label)) null else cgZone(label)
                if (zone != null) {
                    val h = (toNum(m.groupValues[1]) ?: 0f).roundToInt().coerceIn(0, 359)
                    val sa = (toNum(m.groupValues[2]) ?: 0f).roundToInt().coerceIn(0, 100)
                    val lu = (toNum(m.groupValues[3]) ?: 0f).roundToInt().coerceIn(-100, 100)
                    cgv[zone * 3] = h; cgv[zone * 3 + 1] = sa; cgv[zone * 3 + 2] = lu; cgCount++
                    ok("Color Grading · ${com.leicalook.app.model.CG_ZONES[zone]}", "H $h  S $sa  L ${sg(lu)}", "Grading ${com.leicalook.app.model.CG_ZONES[zone]}: Hue ${h}° · Sat $sa · Lum ${sg(lu)}")
                    continue
                }
                val vals = (1..3).map { (toNum(m.groupValues[it]) ?: 0f).roundToInt().coerceIn(-100, 100) }
                // OCR hay gộp vòng tròn màu với chữ H thành "OH"/"0H"
                val hEl = row.els.firstOrNull { Regex("^\\W*[A-Za-z0]?[Hh]$").matches(it.text.trim()) }
                val idx = if (hEl != null) circleColor(bmp, row, hEl) else -1
                val raw = "H ${sg(vals[0])}  S ${sg(vals[1])}  L ${sg(vals[2])}"
                if (idx >= 0) {
                    for (i in 0..2) hsl[idx * 3 + i] = vals[i]
                    hslCount++
                    ok("Bộ pha màu · ${HSL_COLORS[idx]}", raw, "HSL ${HSL_COLORS[idx]}: H ${sg(vals[0])} · S ${sg(vals[1])} · L ${sg(vals[2])}")
                } else ignore("Bộ pha màu", raw, "bỏ qua (không nhận ra màu của vòng tròn)")
                continue
            }

            // ---------- Cấu hình (profile) ----------
            if (Regex("cau hinh|profile").containsMatchIn(label)) {
                val li = row.els.indexOfLast { norm(it.text).trim('.', ':') in setOf("hinh", "profile") }
                val value = (if (li >= 0) row.els.drop(li + 1).joinToString(" ") { it.text } else "").trim().ifBlank { "—" }
                val idx = profileIndex(value)
                if (idx != null) { p = p.copy(profile = idx); approx("Cấu hình", value, "Profile ${com.leicalook.app.model.PROFILES[idx]} (xấp xỉ)") }
                else ignore("Cấu hình (profile)", value, "bỏ qua (profile không nhận ra)")
                continue
            }

            // ---------- thanh trượt có giá trị số ----------
            val nums = NUM.findAll(t).toList()
            val valueRaw = nums.lastOrNull()?.value?.trim()
            val v = valueRaw?.let { toNum(it) }

            val words = label.split(Regex("[^a-z0-9]+")).filter { it.isNotEmpty() }
            if (v != null && valueRaw != null) {
                val iv0 = v.roundToInt()
                val lb = label.trim()
                if (lb == "can bang" || lb == "balance") { p = p.copy(cgBalance = iv0); ok(labelRaw, valueRaw, "Color Grading Balance ${sg(iv0)}"); continue }
                if (lb == "hoa tron" || lb == "blending") { p = p.copy(cgBlend = iv0); ok(labelRaw, valueRaw, "Color Grading Blending $iv0"); continue }
                val ci = calIndex(label)
                if (ci != null) {
                    calv[ci] = iv0.coerceIn(-100, 100); calCount++
                    ok(labelRaw, valueRaw, "Calibration ${listOf("Tint vùng tối", "Đỏ Hue", "Đỏ Sat", "Xanh lá Hue", "Xanh lá Sat", "Xanh dương Hue", "Xanh dương Sat")[ci]} ${sg(iv0)}")
                    continue
                }
            }
            var key = KEYS.firstOrNull { (kk, ws) -> kk != "grain" && ws.any { label.contains(it) } }?.first
            if (key == null && (words.firstOrNull() == "hat" || label.contains("grain"))) key = "grain"

            if (key != null && v != null && valueRaw != null) {
                val iv = v.roundToInt()
                when (key) {
                    "exposure" -> { p = p.copy(exposure = (v * 10f).roundToInt().coerceIn(-30, 30)); ok(labelRaw, valueRaw, "Exposure ${"%+.1f".format(v)} EV") }
                    "contrast" -> { p = p.copy(tone = iv); ok(labelRaw, valueRaw, "Tone (tương phản) ${sg(iv)}") }
                    "highlights" -> { p = p.copy(highlights = iv); ok(labelRaw, valueRaw, "Highlights ${sg(iv)}") }
                    "shadows" -> { p = p.copy(shadows = iv); ok(labelRaw, valueRaw, "Shadows ${sg(iv)}") }
                    "whites" -> { p = p.copy(whites = iv); ok(labelRaw, valueRaw, "Whites ${sg(iv)}") }
                    "blacks" -> { p = p.copy(blacks = iv); ok(labelRaw, valueRaw, "Blacks ${sg(iv)}") }
                    "vibrance" -> { p = p.copy(vibrance = iv); ok(labelRaw, valueRaw, "Vibrance ${sg(iv)}") }
                    "saturation" -> { p = p.copy(saturation = iv); ok(labelRaw, valueRaw, "Saturation ${sg(iv)}") }
                    "tint" -> { val t2 = (v * 100f / 150f).roundToInt(); p = p.copy(tint = t2); ok(labelRaw, valueRaw, "Tint ${sg(t2)}") }
                    "temp" ->
                        if (abs(v) <= 150f) { p = p.copy(warmth = iv); ok(labelRaw, valueRaw, "Warmth ${sg(iv)}") }
                        else {
                            // Kelvin (ảnh RAW): không biết nhiệt độ gốc của ảnh nên lấy mốc ánh sáng ban ngày 5500K, giảm độ mạnh
                            val w2 = ((v - 5500f) / 50f).roundToInt().coerceIn(-100, 100)
                            p = p.copy(warmth = w2); approx(labelRaw, valueRaw + "K", "Warmth ${sg(w2)} (xấp xỉ, mốc 5500K)")
                        }
                    "texture" -> { p = p.copy(texture = iv); ok(labelRaw, valueRaw, "Texture ${sg(iv)}") }
                    "clarity" -> { p = p.copy(clarity = iv); ok(labelRaw, valueRaw, "Clarity ${sg(iv)}") }
                    "dehaze" -> { p = p.copy(dehaze = iv); ok(labelRaw, valueRaw, "Dehaze ${sg(iv)}") }
                    "vignette" -> { p = p.copy(vignette = (-iv).coerceIn(-100, 100)); approx(labelRaw, valueRaw, "Vignette ${sg(-iv)} (đảo dấu theo app)") }
                    "sharpening" -> { val s2 = (v * 0.6f).roundToInt().coerceIn(0, 100); p = p.copy(sharpness = s2); approx(labelRaw, valueRaw, "Sharpness +$s2 (quy đổi)") }
                    "denoise" -> { p = p.copy(denoise = iv.coerceIn(0, 100)); approx(labelRaw, valueRaw, "Giảm nhiễu màu $iv (chỉ khử nhiễu màu, giữ chi tiết)") }
                    "grain" -> {
                        val lv = when { iv <= 0 -> 0; iv <= 25 -> 1; iv <= 60 -> 2; else -> 3 }
                        p = p.copy(grain = lv); approx(labelRaw, valueRaw, "Grain ${LEVEL4[lv]} (quy đổi)")
                    }
                }
                continue
            }

            // ---------- các mục nhận ra nhưng không hỗ trợ ----------
            val ig = IGNORE.firstOrNull { label.contains(it.first) } ?: IGNORE.firstOrNull { it.first.length >= 4 && words.any { w -> w == it.first } }
            if (ig != null) {
                val shown = t.removePrefix(labelRaw).trim().ifBlank { "—" }
                val why = when (ig.second) {
                    "Chỉnh ống kính", "Khử quang sai màu", "Hình học", "Như khi chụp" -> "bỏ qua (không ảnh hưởng màu)"
                    "Mặt nạ" -> "bỏ qua (chỉnh cục bộ chưa hỗ trợ)"
                    "Đường cong" -> "bỏ qua (chỉ có biểu tượng; chụp đồ thị đường cong để đọc)"
                    else -> "bỏ qua (chưa hỗ trợ)"
                }
                ignore(ig.second, shown, why)
                continue
            }
            if (Regex("\\bcat\\b").containsMatchIn(label)) ignore("Cắt", t.removePrefix(labelRaw).trim().ifBlank { "—" }, "bỏ qua (không ảnh hưởng màu)")
        }
        if (hslCount > 0) p = p.copy(hsl = hsl.toList())
        if (cgCount > 0) p = p.copy(cg = cgv.toList())
        if (calCount > 0) p = p.copy(cal = calv.toList())
        if (rows.none { it.status != ParsedRow.Status.IGNORED }) return null
        return Result(p.sanitized(), rows)
    }

    /** Gộp thêm đường cong đọc từ đồ thị (nếu ảnh là đồ thị đường cong và chưa có bảng thông số rõ ràng). */
    fun withCurves(res: Result?, bmp: Bitmap): Result? {
        if ((res?.usedCount ?: 0) >= 4) return res
        val found = CurveExtractor.extract(bmp)
        if (found.isEmpty()) return res
        val curves = MutableList(4) { emptyList<Int>() }
        val rows = ArrayList(res?.rows ?: emptyList())
        for (f in found) {
            curves[f.channel] = f.flat
            rows.add(ParsedRow("Đường cong · ${com.leicalook.app.model.CURVE_NAMES[f.channel]}", "${f.flat.size / 2} điểm",
                "Curve ${com.leicalook.app.model.CURVE_NAMES[f.channel]}: " + (0 until f.flat.size / 2).joinToString(" ") { "(${f.flat[it * 2]},${f.flat[it * 2 + 1]})" } + " (đọc từ đồ thị, xấp xỉ)",
                ParsedRow.Status.APPROX))
        }
        return Result((res?.params ?: FilterParams()).copy(curves = curves).sanitized(), rows)
    }

    /** Màu của vòng tròn nằm giữa nhãn và chữ "H" (hoặc nằm ngay đầu phần tử "OH" nếu OCR gộp). */
    private fun circleColor(bmp: Bitmap, row: Row, hEl: El): Int {
        val merged = hEl.text.trim().length > 1
        val x0: Int; val x1: Int
        if (merged) {
            x0 = hEl.box.left - 3
            x1 = hEl.box.left + (hEl.box.height() * 1.1f).toInt()
        } else {
            val before = row.els.filter { it.box.right <= hEl.box.left + 2 && it !== hEl }
            val glyph = before.lastOrNull()?.takeIf { it.text.trim().length <= 1 && before.size >= 2 }
            val words = before.filter { it !== glyph && it.text.trim().length >= 2 }
            val labelRight = words.maxOfOrNull { it.box.right } ?: (hEl.box.left - bmp.width / 6)
            x0 = if (glyph != null) glyph.box.left - 3 else labelRight + 2
            x1 = if (glyph != null) glyph.box.right + 3 else hEl.box.left - 2
        }
        val y0 = max(0, row.top - 6); val y1 = min(bmp.height, row.bottom + 6)
        if (x1 - x0 < 6 || y1 - y0 < 6) return -1
        var sx = 0.0; var sy = 0.0; var n = 0
        val hsv = FloatArray(3)
        for (y in y0 until y1) for (x in max(0, x0) until min(bmp.width, x1)) {
            Color.colorToHSV(bmp.getPixel(x, y), hsv)
            if (hsv[1] > 0.4f && hsv[2] > 0.3f) {
                val a = Math.toRadians(hsv[0].toDouble()); sx += Math.cos(a); sy += Math.sin(a); n++
            }
        }
        if (n < 8) return -1
        var h = Math.toDegrees(Math.atan2(sy, sx)).toFloat(); if (h < 0f) h += 360f
        return hueIndex(h)
    }
}
