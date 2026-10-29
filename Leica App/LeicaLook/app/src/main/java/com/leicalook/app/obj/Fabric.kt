package com.leicalook.app.obj

import android.graphics.Bitmap
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt

/** Kiểu chất liệu / hoạ tiết áo, quần. Hoạ tiết sinh bằng công thức nên không phụ thuộc độ phân giải ảnh. */
enum class FabricStyle(val label: String, val usesB: Boolean, val gamma: Float) {
    DENIM("Jean", false, 1.0f),
    STRIPE_H("Sọc ngang", true, 1.0f),
    STRIPE_V("Sọc dọc", true, 1.0f),
    PLAID("Caro", true, 1.0f),
    POLKA("Chấm bi", true, 1.0f),
    FLORAL("Hoa", true, 1.0f),
    LEATHER("Da", false, 1.45f),
    SATIN("Satin", false, 1.9f),
    SEQUIN("Kim tuyến", true, 0.85f),
    CAMO("Rằn ri", true, 1.0f),
    KNIT("Len đan", false, 1.0f),
}

/** Bảng màu dùng chung cho áo/quần. */
object FabricColors {
    val names = listOf("Trắng", "Đen", "Đỏ", "Hồng", "Cam", "Vàng", "Xanh lá", "Xanh ngọc", "Xanh dương", "Navy", "Tím", "Nâu", "Be", "Xám")
    val colors = intArrayOf(
        0xFFF2F2F2.toInt(), 0xFF141414.toInt(), 0xFFB3262E.toInt(), 0xFFF4A6C8.toInt(), 0xFFE9822B.toInt(), 0xFFE8C53A.toInt(), 0xFF2E7D4F.toInt(),
        0xFF1FA3A0.toInt(), 0xFF2F6FDB.toInt(), 0xFF1B2A49.toInt(), 0xFF7B3FB0.toInt(), 0xFF6B4226.toInt(), 0xFFE7D9C4.toInt(), 0xFF7C7F85.toInt(),
    )
}

/** Cấu hình một lần áp chất liệu. */
data class FabricSpec(val style: FabricStyle, val colorA: Int, val colorB: Int, val scale: Int = 100, val strength: Int = 100)

/** Kiểu có sẵn (tên + chất liệu + màu) — chỉ đổi chất liệu/hoạ tiết, KHÔNG đổi dáng quần áo. */
data class FabricPreset(val name: String, val spec: FabricSpec)
val FABRIC_PRESETS = listOf(
    FabricPreset("Jean", FabricSpec(FabricStyle.DENIM, 0xFF3B5B8C.toInt(), 0xFF3B5B8C.toInt(), 100)),
    FabricPreset("Sơ mi caro", FabricSpec(FabricStyle.PLAID, 0xFFF2F2F2.toInt(), 0xFFB3262E.toInt(), 110)),
    FabricPreset("Sọc hải quân", FabricSpec(FabricStyle.STRIPE_H, 0xFFF2F2F2.toInt(), 0xFF1B2A49.toInt(), 100)),
    FabricPreset("Sơ mi sọc dọc", FabricSpec(FabricStyle.STRIPE_V, 0xFFDCE6F2.toInt(), 0xFF4A6FA5.toInt(), 90)),
    FabricPreset("Hoa vintage", FabricSpec(FabricStyle.FLORAL, 0xFF1F3A2E.toInt(), 0xFFE98AA4.toInt(), 110)),
    FabricPreset("Chấm bi", FabricSpec(FabricStyle.POLKA, 0xFF141414.toInt(), 0xFFF2F2F2.toInt(), 100)),
    FabricPreset("Áo da", FabricSpec(FabricStyle.LEATHER, 0xFF1A1A1A.toInt(), 0xFF1A1A1A.toInt(), 100)),
    FabricPreset("Đầm satin đỏ", FabricSpec(FabricStyle.SATIN, 0xFFB0122B.toInt(), 0xFFB0122B.toInt(), 100)),
    FabricPreset("Công chúa hồng", FabricSpec(FabricStyle.SEQUIN, 0xFFF4A6C8.toInt(), 0xFFFFFFFF.toInt(), 100)),
    FabricPreset("Kim tuyến vàng", FabricSpec(FabricStyle.SEQUIN, 0xFFD4AF37.toInt(), 0xFFFFE9A0.toInt(), 100)),
    FabricPreset("Rằn ri", FabricSpec(FabricStyle.CAMO, 0xFF4B5320.toInt(), 0xFF8A7F4A.toInt(), 120)),
    FabricPreset("Áo len kem", FabricSpec(FabricStyle.KNIT, 0xFFE7D9C4.toInt(), 0xFFE7D9C4.toInt(), 100)),
)

object FabricPaint {
    private fun fract(x: Float) = x - floor(x)
    private fun ss(lo: Float, hi: Float, x: Float): Float { val t = ((x - lo) / (hi - lo)).coerceIn(0f, 1f); return t * t * (3f - 2f * t) }
    private fun hash(x: Int, y: Int): Float {
        var h = x * 374761393 + y * 668265263
        h = (h xor (h ushr 13)) * 1274126177
        h = h xor (h ushr 16)
        return (h and 0xFFFFFF) / 16777215f
    }
    private fun vnoise(x: Float, y: Float): Float {
        val xi = floor(x).toInt(); val yi = floor(y).toInt(); val fx = fract(x); val fy = fract(y)
        val sx = fx * fx * (3 - 2 * fx); val sy = fy * fy * (3 - 2 * fy)
        val a = hash(xi, yi); val b = hash(xi + 1, yi); val c = hash(xi, yi + 1); val d = hash(xi + 1, yi + 1)
        return (a + (b - a) * sx) * (1 - sy) + (c + (d - c) * sx) * sy
    }
    private fun mix(a: Float, b: Float, t: Float) = a + (b - a) * t

    /** Màu hoạ tiết tại (x,y) đơn vị "ô" (đã chia kích thước ô). Trả [r,g,b] 0..1 vào [o]. */
    fun sample(style: FabricStyle, x: Float, y: Float, a: IntArray3, b: IntArray3, o: FloatArray) {
        var t = 0f              // 0 → màu A, 1 → màu B
        var bright = 1f         // hệ số sáng/tối vi mô
        var spark = 0f
        when (style) {
            FabricStyle.DENIM -> {
                val twill = sin((x + y) * 7.5f) * 0.5f + 0.5f
                bright = 0.90f + 0.12f * twill + (hash((x * 4f).toInt(), (y * 4f).toInt()) - 0.5f) * 0.14f
                t = 0f
            }
            FabricStyle.STRIPE_H -> { val f = fract(y * 0.55f); t = ss(0.46f, 0.5f, f) * (1f - ss(0.96f, 1.0f, f)) }
            FabricStyle.STRIPE_V -> { val f = fract(x * 0.45f); t = if (f < 0.14f) 1f else 0f; t *= ss(0f, 0.02f, f) * (1f - ss(0.12f, 0.14f, f)) + 0f; t = if (f < 0.12f) 1f else 0f }
            FabricStyle.PLAID -> {
                val wx = if (fract(x * 0.25f) < 0.5f) 1f else 0f; val wy = if (fract(y * 0.25f) < 0.5f) 1f else 0f
                t = 0.5f * wx + 0.5f * wy
                val thin = if (fract(x * 0.125f) < 0.06f || fract(y * 0.125f) < 0.06f) 0.15f else 0f
                t = min(1f, t + thin)
            }
            FabricStyle.POLKA -> {
                val row = floor(y / 2.2f).toInt(); val ox = if (row % 2 == 0) 0f else 1.1f
                val cx = fract((x + ox) / 2.2f) - 0.5f; val cy = fract(y / 2.2f) - 0.5f
                val d = sqrt(cx * cx + cy * cy) * 2.2f
                t = 1f - ss(0.50f, 0.58f, d)
            }
            FabricStyle.FLORAL -> {
                val cs = 5.5f
                var best = 0f; var tone = 0f; var centre = 0f
                for (dy in -1..1) for (dx in -1..1) {
                    val gx = floor(x / cs).toInt() + dx; val gy = floor(y / cs).toInt() + dy
                    val px = (gx + 0.2f + 0.6f * hash(gx, gy)) * cs; val py = (gy + 0.2f + 0.6f * hash(gy + 77, gx - 31)) * cs
                    val ddx = x - px; val ddy = y - py
                    val r = sqrt(ddx * ddx + ddy * ddy); val th = atan2(ddy, ddx)
                    val size = 1.5f + 0.9f * hash(gx + 5, gy + 9)
                    val rad = size * (0.62f + 0.38f * cos(5f * th + hash(gx, gy + 3) * 6.28f))
                    val inside = 1f - ss(rad - 0.12f, rad, r)
                    if (inside > best) { best = inside; tone = hash(gx + 13, gy + 17) }
                    if (r < size * 0.22f) centre = 1f
                }
                t = best * 0.6f + best * 0.4f * tone
                bright = 1f + (if (centre > 0f) 0.4f else 0f) * best
                if (centre > 0f && best > 0.5f) { t = 0.15f; bright = 1.7f }
            }
            FabricStyle.LEATHER -> {
                bright = 0.93f + (vnoise(x * 3.2f, y * 3.2f) - 0.5f) * 0.20f + (vnoise(x * 11f, y * 11f) - 0.5f) * 0.10f
            }
            FabricStyle.SATIN -> { bright = 1f }
            FabricStyle.SEQUIN -> {
                val cs = 0.62f
                val gx = floor(x / cs).toInt(); val gy = floor(y / cs).toInt()
                val cx = fract(x / cs) - 0.5f; val cy = fract(y / cs) - 0.5f
                val d = sqrt(cx * cx + cy * cy)
                val hv = hash(gx, gy)
                t = if (hv > 0.62f) 0.7f else 0f
                bright = (if (d < 0.43f) 0.7f + 0.65f * hv else 0.28f)
                if (d < 0.43f && hv > 0.93f) spark = 0.85f
            }
            FabricStyle.CAMO -> {
                val n = vnoise(x * 0.18f, y * 0.18f) * 0.65f + vnoise(x * 0.43f + 9f, y * 0.43f - 4f) * 0.35f
                t = when { n < 0.38f -> 0f; n < 0.52f -> 0.5f; n < 0.64f -> 1f; else -> -0.5f }
            }
            FabricStyle.KNIT -> {
                val fx = fract(x * 0.9f); val ry = fract(y * 0.62f)
                val s = abs(fx - 0.5f) * 2f
                val v = abs(ry - (1f - s))
                bright = 0.68f + 0.42f * ss(0.0f, 0.35f, v) + (hash((x * 0.9f).toInt(), (y * 0.62f).toInt()) - 0.5f) * 0.10f
            }
        }
        val tc = t
        for (c in 0..2) {
            val aa = a[c]; val bb = b[c]
            var v = if (tc >= 0f) mix(aa, bb, tc) else aa * (1f + tc * 0.6f)   // t<0: tối hơn (camo)
            v = v * bright + spark
            o[c] = v
        }
    }
}

/** Mảng 3 số float (r,g,b) — tránh cấp phát. */
typealias IntArray3 = FloatArray

/**
 * Áp chất liệu lên vùng [mask] của [bmp]. Để không lộ hoạ tiết SẴN CÓ của áo gốc (sọc, caro...), độ sáng gốc được tách thành
 * phần LỚN (bóng đổ, nếp gấp — làm mờ rộng, chỉ tính trong vùng chọn) được giữ lại, còn chi tiết nhỏ chỉ giữ một phần rất nhẹ.
 */
object FabricApply {
    fun apply(bmp: Bitmap, mask: Mask, spec: FabricSpec) {
        val w = bmp.width; val h = bmp.height
        val L = max(w, h)
        val cell = max(3f, L * 0.0105f * spec.scale / 100f)
        val a = floatArrayOf(((spec.colorA shr 16) and 255) / 255f, ((spec.colorA shr 8) and 255) / 255f, (spec.colorA and 255) / 255f)
        val b = floatArrayOf(((spec.colorB shr 16) and 255) / 255f, ((spec.colorB shr 8) and 255) / 255f, (spec.colorB and 255) / 255f)
        val gamma = spec.style.gamma
        val str = spec.strength / 100f

        // ---- lượt 1: độ sáng nền (low-res) chỉ lấy trong vùng chọn
        val f = max(1, (L / 384f).toInt())
        val lw = (w + f - 1) / f; val lh = (h + f - 1) / f
        val num = FloatArray(lw * lh); val den = FloatArray(lw * lh)
        var sum = 0.0; var cnt = 0
        run {
            val row = IntArray(w)
            var y = 0
            while (y < h) {
                bmp.getPixels(row, 0, w, 0, y, w, 1)
                val v = (y + 0.5f) / h; val ly = y / f
                var x = 0
                while (x < w) {
                    val al = mask.sample((x + 0.5f) / w, v)
                    if (al > 0.02f) {
                        val c = row[x]; val lum = (((c shr 16) and 255) * 54 + ((c shr 8) and 255) * 183 + (c and 255) * 19 shr 8).toFloat()
                        val i = ly * lw + x / f
                        num[i] += lum * al; den[i] += al
                        if (al > 0.5f) { sum += lum; cnt++ }
                    }
                    x += 2
                }
                y += 2
            }
        }
        val meanL = if (cnt > 0) (sum / cnt).toFloat().coerceAtLeast(20f) else 128f
        val rad = max(2, (max(lw, lh) * 0.08f).toInt())
        var bn = Refine.boxMean(num, lw, lh, rad); var bd = Refine.boxMean(den, lw, lh, rad)
        bn = Refine.boxMean(bn, lw, lh, rad); bd = Refine.boxMean(bd, lw, lh, rad)
        val soft = FloatArray(lw * lh) { if (bd[it] > 1e-4f) bn[it] / bd[it] else meanL }

        // ---- lượt 2: áp hoạ tiết
        val o = FloatArray(3)
        val band = 128
        val buf = IntArray(w * band)
        var y0 = 0
        while (y0 < h) {
            val rows = min(band, h - y0)
            bmp.getPixels(buf, 0, w, 0, y0, w, rows)
            var changed = false
            for (ry in 0 until rows) {
                val yy = y0 + ry
                val v = (yy + 0.5f) / h
                val fy = ((yy + 0.5f) / f - 0.5f).coerceIn(0f, lh - 1f); val ya = fy.toInt(); val yb = min(ya + 1, lh - 1); val wy = fy - ya
                for (x in 0 until w) {
                    val al = mask.sample((x + 0.5f) / w, v)
                    if (al < 0.004f) continue
                    val c = buf[ry * w + x]
                    val lum = (((c shr 16) and 255) * 54 + ((c shr 8) and 255) * 183 + (c and 255) * 19 shr 8).toFloat()
                    val fx = ((x + 0.5f) / f - 0.5f).coerceIn(0f, lw - 1f); val xa = fx.toInt(); val xb = min(xa + 1, lw - 1); val wx = fx - xa
                    val sl = (soft[ya * lw + xa] * (1 - wx) + soft[ya * lw + xb] * wx) * (1 - wy) + (soft[yb * lw + xa] * (1 - wx) + soft[yb * lw + xb] * wx) * wy
                    val baseShade = (sl / meanL).coerceIn(0.25f, 2.0f).pow(gamma)
                    val fine = ((lum - sl) / meanL).coerceIn(-0.6f, 0.6f)          // chi tiết nhỏ (nếp vải mịn), giữ rất ít để không lộ hoạ tiết cũ
                    val shade = (baseShade + 0.10f * fine).coerceIn(0.15f, 2.4f)
                    FabricPaint.sample(spec.style, x / cell, yy / cell, a, b, o)
                    val k = al * str
                    val r = (((c shr 16) and 255) * (1 - k) + (o[0] * shade).coerceIn(0f, 1f) * 255f * k + 0.5f).toInt().coerceIn(0, 255)
                    val g = (((c shr 8) and 255) * (1 - k) + (o[1] * shade).coerceIn(0f, 1f) * 255f * k + 0.5f).toInt().coerceIn(0, 255)
                    val bl = ((c and 255) * (1 - k) + (o[2] * shade).coerceIn(0f, 1f) * 255f * k + 0.5f).toInt().coerceIn(0, 255)
                    buf[ry * w + x] = (c and (0xFF shl 24)) or (r shl 16) or (g shl 8) or bl
                    changed = true
                }
            }
            if (changed) bmp.setPixels(buf, 0, w, 0, y0, w, rows)
            y0 += rows
        }
    }
}
