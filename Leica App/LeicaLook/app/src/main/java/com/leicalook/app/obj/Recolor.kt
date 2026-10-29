package com.leicalook.app.obj

import android.graphics.Bitmap
import kotlin.math.max
import kotlin.math.min

/** Đổi màu theo mặt nạ: xoay hue hoặc "tô màu" (đặt hue đích, giữ nguyên sáng tối nên không mất chi tiết/nếp vải). */
object Recolor {
    fun apply(bmp: Bitmap, mask: Mask, colorize: Boolean, hue: Int, sat: Int, light: Int) {
        val w = bmp.width; val h = bmp.height
        val band = 128
        val buf = IntArray(w * band)
        val hShift = hue / 360f
        val satK = sat / 100f; val litK = light / 100f
        val tHue = ((hue % 360) + 360) % 360 / 360f
        var y0 = 0
        while (y0 < h) {
            val rows = min(band, h - y0)
            bmp.getPixels(buf, 0, w, 0, y0, w, rows)
            var changed = false
            for (ry in 0 until rows) {
                val v = (y0 + ry + 0.5f) / h
                for (x in 0 until w) {
                    val a = mask.sample((x + 0.5f) / w, v)
                    if (a < 0.004f) continue
                    val c = buf[ry * w + x]
                    val r = ((c shr 16) and 255) / 255f; val g = ((c shr 8) and 255) / 255f; val b = (c and 255) / 255f
                    val mx = max(r, max(g, b)); val mn = min(r, min(g, b)); val d = mx - mn
                    var hh = 0f
                    if (d > 1e-5f) {
                        hh = when (mx) { r -> ((g - b) / d) % 6f; g -> (b - r) / d + 2f; else -> (r - g) / d + 4f } / 6f
                        if (hh < 0f) hh += 1f
                    }
                    var s = if (mx > 0f) d / mx else 0f
                    var vv = mx
                    if (colorize) {
                        hh = tHue
                        s = (0.35f + 0.65f * (0.25f + 0.75f * min(1f, s * 2.5f + 0.35f))).coerceIn(0f, 1f) * (if (satK >= 0f) 1f else 1f + satK) 
                        if (satK > 0f) s = min(1f, s + (1f - s) * satK * 0.5f)
                    } else {
                        hh = (hh + hShift + 1f) % 1f
                        s = if (satK >= 0f) min(1f, s * (1f + satK)) else s * (1f + satK)
                    }
                    vv = if (litK >= 0f) vv + (1f - vv) * litK * 0.6f else vv * (1f + litK * 0.8f)
                    vv = vv.coerceIn(0f, 1f); s = s.coerceIn(0f, 1f)
                    // HSV -> RGB
                    val hh6 = hh * 6f; val i = hh6.toInt() % 6; val f = hh6 - hh6.toInt()
                    val p = vv * (1f - s); val q = vv * (1f - s * f); val t = vv * (1f - s * (1f - f))
                    val nr: Float; val ng: Float; val nb: Float
                    when (i) { 0 -> { nr = vv; ng = t; nb = p }; 1 -> { nr = q; ng = vv; nb = p }; 2 -> { nr = p; ng = vv; nb = t }
                        3 -> { nr = p; ng = q; nb = vv }; 4 -> { nr = t; ng = p; nb = vv }; else -> { nr = vv; ng = p; nb = q } }
                    val or = ((r + (nr - r) * a) * 255f + 0.5f).toInt().coerceIn(0, 255)
                    val og = ((g + (ng - g) * a) * 255f + 0.5f).toInt().coerceIn(0, 255)
                    val ob = ((b + (nb - b) * a) * 255f + 0.5f).toInt().coerceIn(0, 255)
                    buf[ry * w + x] = (c and (0xFF shl 24)) or (or shl 16) or (og shl 8) or ob
                    changed = true
                }
            }
            if (changed) bmp.setPixels(buf, 0, w, 0, y0, w, rows)
            y0 += rows
        }
    }
}
