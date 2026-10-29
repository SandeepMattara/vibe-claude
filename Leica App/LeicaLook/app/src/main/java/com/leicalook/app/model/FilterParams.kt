package com.leicalook.app.model

import org.json.JSONObject

/** Các "nền" (Base) của vivo. Số id trùng với mã vivo để import mã/QR vivo chính xác. */
object Base {
    const val BW = 1
    const val TEXTURED = 3
    const val REFINED = 4
    const val NEGATIVE = 5
    const val SUNLIT = 6
    const val POSITIVE = 7
    const val RICH = 8
    const val NATURAL = 10

    val all = listOf(
        NATURAL to "Natural", REFINED to "Refined", POSITIVE to "Positive", NEGATIVE to "Negative",
        TEXTURED to "Textured", SUNLIT to "Sunlit", RICH to "Rich", BW to "B/W",
    )

    fun label(id: Int) = all.firstOrNull { it.first == id }?.second ?: "Natural"
    fun isKnown(id: Int) = all.any { it.first == id }
}

val LEVEL3 = listOf("Off", "Low", "High")
val LEVEL4 = listOf("Off", "Low", "Medium", "High")
val HSL_COLORS = listOf("Đỏ", "Cam", "Vàng", "Xanh lá", "Aqua", "Xanh dương", "Tím", "Hồng")
val BW_FILTERS = listOf("Không", "Vàng", "Cam", "Đỏ", "Xanh lá", "Xanh dương")
val CG_ZONES = listOf("Vùng tối", "Vùng giữa", "Vùng sáng", "Toàn cục")
val CURVE_NAMES = listOf("RGB", "Đỏ", "Xanh lá", "Xanh dương")
/** Profile kiểu Adobe (xấp xỉ): 0 Chuẩn, 1 Color, 2 Vivid, 3 Portrait, 4 Landscape, 5 Neutral. */
val PROFILES = listOf("Adobe Chuẩn", "Adobe Color", "Adobe Vivid", "Adobe Portrait", "Adobe Landscape", "Adobe Neutral")

/**
 * Bộ thông số filter. 15 thông số đầu trùng hoàn toàn với thẻ vivo X300; phần sau là
 * mở rộng của app (tông tint, split-toning, bộ lọc màu đen-trắng, sepia...).
 */
data class FilterParams(
    val base: Int = Base.NATURAL,
    val tone: Int = 0,          // -100..100  tương phản đường cong chữ S
    val color: Int = 0,         // -100..100  độ rực
    val exposure: Int = 0,      // -30..30    đơn vị 0.1 EV
    val aura: Int = 0,          // 0..2       ánh sáng lan nhẹ toàn ảnh
    val halo: Int = 0,          // 0..2       quầng sáng quanh vùng sáng
    val grain: Int = 0,         // 0..3       hạt phim
    val warmth: Int = 0,        // -100..100  nhiệt độ màu
    val hue: Int = 0,           // -100..100  lệch sắc độ
    val highlights: Int = 0,    // -100..100
    val shadows: Int = 0,       // -100..100
    val warmBoost: Int = 0,     // 0..2
    val coolBoost: Int = 0,     // 0..2
    val sharpness: Int = 0,     // -100..100
    val vignette: Int = 0,      // -100..100  (+ tối góc, - sáng góc)
    // ---- mở rộng của app ----
    val tint: Int = 0,          // -100..100  xanh lá <-> magenta
    val fade: Int = 0,          // 0..100     nhấc điểm đen (matte)
    val splitAmount: Int = 0,   // 0..100     cường độ split-toning
    val shadowHue: Int = 210,   // 0..359     màu vùng tối
    val highlightHue: Int = 40, // 0..359     màu vùng sáng
    val bwFilter: Int = 0,      // 0..5       bộ lọc màu khi đen trắng
    val sepia: Int = 0,         // 0..100
    // ---- kiểu Lightroom ----
    val whites: Int = 0,        // -100..100
    val blacks: Int = 0,        // -100..100
    val vibrance: Int = 0,      // -100..100
    val saturation: Int = 0,    // -100..100
    /** Bộ pha màu 8 màu x (H, S, L): [red, orange, yellow, green, aqua, blue, purple, magenta]. */
    val hsl: List<Int> = List(HSL_SIZE) { 0 },
    val dehaze: Int = 0,        // -100..100  (thêm sau để tương thích ngược: nằm cuối mảng)
    val clarity: Int = 0,       // -100..100  tương phản vùng giữa (bán kính lớn)
    val texture: Int = 0,       // -100..100  chi tiết nhỏ (bán kính trung bình)
    /** Color Grading: 4 vùng [tối, giữa, sáng, toàn cục] x (Hue 0..359, Sat 0..100, Lum -100..100). */
    val cg: List<Int> = List(CG_SIZE) { 0 },
    val cgBlend: Int = 50,      // 0..100  độ hoà trộn giữa các vùng (mặc định 50 như Lightroom)
    val cgBalance: Int = 0,     // -100..100  dịch ranh giới tối/sáng
    val profile: Int = 0,       // 0..5  profile màu kiểu Adobe (xấp xỉ)
    val denoise: Int = 0,       // 0..100  giảm nhiễu MÀU (không làm mờ chi tiết)
    /** Calibration: [tint vùng tối, Red H, Red S, Green H, Green S, Blue H, Blue S] (-100..100). */
    val cal: List<Int> = List(CAL_SIZE) { 0 },
    /** Đường cong điểm: [RGB, R, G, B]; mỗi đường là danh sách phẳng x0,y0,x1,y1... (0..255); rỗng = đường thẳng. */
    val curves: List<List<Int>> = List(4) { emptyList() },
) {
    val hasHsl get() = hsl.any { it != 0 }
    val hasCg get() = cg.any { it != 0 }
    val hasCal get() = cal.any { it != 0 }
    val hasCurves get() = curves.any { it.size >= 4 }

    val isBw get() = base == Base.BW

    /** Ép mọi giá trị về khoảng hợp lệ — dùng cho mọi dữ liệu từ bên ngoài (QR, file JSON). */
    fun sanitized() = FilterParams(
        base = if (Base.isKnown(base)) base else Base.NATURAL,
        tone = tone.coerceIn(-100, 100), color = color.coerceIn(-100, 100),
        exposure = exposure.coerceIn(-30, 30),
        aura = aura.coerceIn(0, 2), halo = halo.coerceIn(0, 2), grain = grain.coerceIn(0, 3),
        warmth = warmth.coerceIn(-100, 100), hue = hue.coerceIn(-100, 100),
        highlights = highlights.coerceIn(-100, 100), shadows = shadows.coerceIn(-100, 100),
        warmBoost = warmBoost.coerceIn(0, 2), coolBoost = coolBoost.coerceIn(0, 2),
        sharpness = sharpness.coerceIn(-100, 100), vignette = vignette.coerceIn(-100, 100),
        tint = tint.coerceIn(-100, 100), fade = fade.coerceIn(0, 100),
        splitAmount = splitAmount.coerceIn(0, 100),
        shadowHue = ((shadowHue % 360) + 360) % 360, highlightHue = ((highlightHue % 360) + 360) % 360,
        bwFilter = bwFilter.coerceIn(0, 5), sepia = sepia.coerceIn(0, 100),
        whites = whites.coerceIn(-100, 100), blacks = blacks.coerceIn(-100, 100),
        vibrance = vibrance.coerceIn(-100, 100), saturation = saturation.coerceIn(-100, 100),
        hsl = List(HSL_SIZE) { hsl.getOrElse(it) { 0 }.coerceIn(-100, 100) },
        dehaze = dehaze.coerceIn(-100, 100), clarity = clarity.coerceIn(-100, 100), texture = texture.coerceIn(-100, 100),
        cg = List(CG_SIZE) { i ->
            val v = cg.getOrElse(i) { 0 }
            when (i % 3) { 0 -> ((v % 360) + 360) % 360; 1 -> v.coerceIn(0, 100); else -> v.coerceIn(-100, 100) }
        },
        cgBlend = cgBlend.coerceIn(0, 100), cgBalance = cgBalance.coerceIn(-100, 100),
        profile = profile.coerceIn(0, PROFILES.size - 1), denoise = denoise.coerceIn(0, 100),
        cal = List(CAL_SIZE) { cal.getOrElse(it) { 0 }.coerceIn(-100, 100) },
        curves = List(4) { cleanCurve(curves.getOrElse(it) { emptyList() }) },
    )

    /** Ghi đầy đủ rồi cắt các số 0 ở cuối (phần thiếu mặc định là 0) để mã QR luôn ngắn. */
    fun toArray(): IntArray {
        val full = intArrayOf(
            base, tone, color, exposure, aura, halo, grain, warmth, hue, highlights, shadows,
            warmBoost, coolBoost, sharpness, vignette, tint, fade, splitAmount, shadowHue, highlightHue,
            bwFilter, sepia, whites, blacks, vibrance, saturation,
        ) + hsl.toIntArray() + intArrayOf(dehaze, clarity, texture) +
            cg.toIntArray() + intArrayOf(cgBlend - 50, cgBalance, profile, denoise) + cal.toIntArray() +
            curves.flatMap { c -> if (c.size >= 4) listOf(c.size / 2) + c else listOf(0) }.toIntArray()
        var n = full.size
        while (n > CORE_SIZE && full[n - 1] == 0) n--
        return full.copyOf(n)
    }

    fun toJson() = JSONObject().apply { put("p", org.json.JSONArray(toArray().toList())) }

    companion object {
        const val HSL_SIZE = 24
        const val CORE_SIZE = 22
        const val CG_SIZE = 12
        const val CAL_SIZE = 7
        const val MAX_CURVE_POINTS = 16
        const val CURVES_AT = CORE_SIZE + 4 + HSL_SIZE + 3 + CG_SIZE + 4 + CAL_SIZE   // = 76
        const val SIZE = CURVES_AT + 4 * (1 + 2 * MAX_CURVE_POINTS)
        const val BASIC_SIZE = 15

        /** Làm sạch một đường cong: kẹp 0..255, sắp theo x, bỏ x trùng, tối đa 16 điểm; không hợp lệ/đường thẳng -> rỗng. */
        fun cleanCurve(flat: List<Int>): List<Int> {
            val pts = (0 until flat.size / 2).map { flat[it * 2].coerceIn(0, 255) to flat[it * 2 + 1].coerceIn(0, 255) }
                .sortedBy { it.first }.fold(ArrayList<Pair<Int, Int>>()) { acc, p ->
                    if (acc.isNotEmpty() && acc.last().first == p.first) acc[acc.size - 1] = p else acc.add(p); acc
                }.take(MAX_CURVE_POINTS)
            if (pts.size < 2) return emptyList()
            if (pts.all { it.first == it.second }) return emptyList()
            return pts.flatMap { listOf(it.first, it.second) }
        }

        /** Nhận mảng 15..208 phần tử (thiếu phần mở rộng thì dùng mặc định). Luôn sanitize. */
        fun fromArray(a: IntArray): FilterParams? {
            if (a.size < BASIC_SIZE || a.size > SIZE) return null
            val d = FilterParams()
            fun g(i: Int, def: Int) = if (i < a.size) a[i] else def
            return FilterParams(
                a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9], a[10], a[11], a[12], a[13], a[14],
                g(15, d.tint), g(16, d.fade), g(17, d.splitAmount), g(18, d.shadowHue), g(19, d.highlightHue),
                g(20, d.bwFilter), g(21, d.sepia),
                g(22, 0), g(23, 0), g(24, 0), g(25, 0),
                List(HSL_SIZE) { g(26 + it, 0) },
                g(50, 0), g(51, 0), g(52, 0),
                List(CG_SIZE) { g(53 + it, 0) }, 50 + g(65, 0), g(66, 0), g(67, 0), g(68, 0),
                List(CAL_SIZE) { g(69 + it, 0) },
                run {
                    var pos = CURVES_AT
                    List(4) {
                        val n = g(pos, 0); pos++
                        if (n in 2..MAX_CURVE_POINTS && pos + n * 2 <= a.size) {
                            val c = List(n * 2) { k -> a[pos + k] }; pos += n * 2; c
                        } else emptyList()
                    }
                },
            ).sanitized()
        }

        fun fromJson(o: JSONObject): FilterParams? {
            val arr = o.optJSONArray("p") ?: return null
            if (arr.length() < BASIC_SIZE || arr.length() > SIZE) return null
            return fromArray(IntArray(arr.length()) { arr.optInt(it) })
        }

        /** Dùng cho builtin_vivo.json (object có tên trường). */
        fun fromVivoObject(o: JSONObject) = FilterParams(
            base = o.optInt("base", Base.NATURAL), tone = o.optInt("tone"), color = o.optInt("color"),
            exposure = o.optInt("exposure"), aura = o.optInt("aura"), halo = o.optInt("halo"),
            grain = o.optInt("grain"), warmth = o.optInt("warmth"), hue = o.optInt("hue"),
            highlights = o.optInt("highlights"), shadows = o.optInt("shadows"),
            warmBoost = o.optInt("warmBoost"), coolBoost = o.optInt("coolBoost"),
            sharpness = o.optInt("sharpness"), vignette = o.optInt("vignette"),
        ).sanitized()
    }
}

data class FilterItem(
    val id: String,
    val name: String,
    val group: String,
    val params: FilterParams,
    val builtin: Boolean,
)

object Groups {
    const val FAVORITES = "Yêu thích"
    const val SUGGEST = "Gợi ý"
    const val MINE = "Của tôi"
    const val BW = "B&W"
    val builtin = listOf("Leica", "Fujifilm", "Kodak", "Ricoh", "Cinematic", "Vintage", "Portrait", "Food", "Travel", "Indoor", "Outdoor", BW)
    val all = builtin + MINE
}
