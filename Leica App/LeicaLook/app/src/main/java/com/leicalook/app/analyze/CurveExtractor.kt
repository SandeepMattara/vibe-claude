package com.leicalook.app.analyze

import android.graphics.Bitmap
import android.graphics.Color
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

/**
 * Đọc đường cong điểm từ ảnh chụp ĐỒ THỊ đường cong của Lightroom (khung vuông có lưới).
 * Lần theo nét đường cong theo từng màu (trắng = RGB, đỏ, xanh lá, xanh dương) rồi rút gọn thành vài điểm.
 * Chỉ trả kết quả khi đường cong liền mạch và khác đường thẳng; ảnh bảng thông số (có chữ) sẽ bị loại.
 */
object CurveExtractor {
    class Found(val channel: Int, val flat: List<Int>)

    fun extract(src: Bitmap): List<Found> {
        val long = max(src.width, src.height)
        val s = if (long > 700) 700f / long else 1f
        val bmp = if (s < 1f) Bitmap.createScaledBitmap(src, (src.width * s).roundToInt(), (src.height * s).roundToInt(), true) else src
        val w = bmp.width; val h = bmp.height
        val aspect = w.toFloat() / h
        if (aspect < 0.6f || aspect > 1.7f || w < 80 || h < 80) return emptyList()
        val px = IntArray(w * h).also { bmp.getPixels(it, 0, w, 0, 0, w, h) }
        fun lum(c: Int) = (((c shr 16) and 255) * 54 + ((c shr 8) and 255) * 183 + (c and 255) * 19) shr 8

        // 1) khung đồ thị = vùng khác màu nền ở các góc ảnh
        val corners = intArrayOf(0, 0, w - 6, 0, 0, h - 6, w - 6, h - 6)
        val cl = ArrayList<Int>()
        for (k in 0 until 4) for (dy in 0 until 6) for (dx in 0 until 6) cl.add(lum(px[(corners[k * 2 + 1] + dy) * w + corners[k * 2] + dx]))
        val cornerLum = cl.sorted()[cl.size / 2]
        val colFrac = FloatArray(w); val rowFrac = FloatArray(h)
        for (y in 0 until h) for (x in 0 until w) if (abs(lum(px[y * w + x]) - cornerLum) > 18) { colFrac[x] += 1f / h; rowFrac[y] += 1f / w }
        val left = (0 until w).firstOrNull { colFrac[it] > 0.08f } ?: return emptyList()
        val right = (w - 1 downTo 0).firstOrNull { colFrac[it] > 0.08f } ?: return emptyList()
        val top = (0 until h).firstOrNull { rowFrac[it] > 0.08f } ?: return emptyList()
        val bottom = (h - 1 downTo 0).firstOrNull { rowFrac[it] > 0.08f } ?: return emptyList()
        val bw = right - left; val bh = bottom - top
        if (bw < 60 || bh < 60 || abs(bw - bh) > 0.35f * max(bw, bh)) return emptyList()

        // nền trong khung
        val hist = IntArray(256)
        for (y in top..bottom) for (x in left..right) hist[lum(px[y * w + x])]++
        var acc = 0; var bgLum = 0
        for (i in 0..255) { acc += hist[i]; if (acc >= (bw + 1) * (bh + 1) / 2) { bgLum = i; break } }

        val hsv = FloatArray(3)
        fun matches(c: Int, ch: Int): Boolean {
            Color.colorToHSV(c, hsv)
            return when (ch) {
                0 -> lum(c) > bgLum + 100 && hsv[1] < 0.25f
                1 -> hsv[2] > 0.55f && hsv[1] > 0.55f && (hsv[0] < 18f || hsv[0] > 342f)
                2 -> hsv[2] > 0.45f && hsv[1] > 0.5f && hsv[0] in 80f..165f
                else -> hsv[2] > 0.55f && hsv[1] > 0.5f && hsv[0] in 195f..265f
            }
        }

        val out = ArrayList<Found>()
        for (ch in 0..3) {
            val samples = 28
            val pts = ArrayList<Pair<Float, Float>>()
            var prevY = -1f
            for (i in 0 until samples) {
                val xs = left + ((0.03f + 0.94f * i / (samples - 1)) * bw).roundToInt()
                val ys = ArrayList<Int>()
                for (dx in -1..1) for (y in top + 2..bottom - 2) { val xx = (xs + dx).coerceIn(0, w - 1); if (matches(px[y * w + xx], ch)) ys.add(y) }
                if (ys.isEmpty()) continue
                val y = ys.sorted()[ys.size / 2].toFloat()
                if (prevY >= 0f && abs(y - prevY) > 0.35f * bh) continue   // không liền mạch -> bỏ mẫu
                prevY = y
                pts.add((xs - left) * 255f / bw to (1f - (y - top) / bh) * 255f)
            }
            if (pts.size < samples * 0.8f) continue
            // thêm hai đầu bằng ngoại suy tuyến tính
            fun ext(a: Pair<Float, Float>, b: Pair<Float, Float>, x: Float): Float =
                if (abs(b.first - a.first) < 1e-3f) a.second else (a.second + (b.second - a.second) * (x - a.first) / (b.first - a.first)).coerceIn(0f, 255f)
            val full = ArrayList<Pair<Float, Float>>()
            full.add(0f to ext(pts[0], pts[1], 0f)); full.addAll(pts); full.add(255f to ext(pts[pts.size - 2], pts[pts.size - 1], 255f))
            if (full.all { abs(it.second - it.first) < 10f }) continue    // gần như đường thẳng
            val simp = douglasPeucker(full, 6f).take(16)
            out.add(Found(ch, simp.flatMap { listOf(it.first.roundToInt().coerceIn(0, 255), it.second.roundToInt().coerceIn(0, 255)) }))
        }
        return out
    }

    private fun douglasPeucker(pts: List<Pair<Float, Float>>, eps: Float): List<Pair<Float, Float>> {
        if (pts.size < 3) return pts
        val a = pts.first(); val b = pts.last()
        var maxD = 0f; var idx = 0
        val dx = b.first - a.first; val dy = b.second - a.second
        val len = sqrt(dx * dx + dy * dy).coerceAtLeast(1e-3f)
        for (i in 1 until pts.size - 1) {
            val d = abs(dy * (pts[i].first - a.first) - dx * (pts[i].second - a.second)) / len
            if (d > maxD) { maxD = d; idx = i }
        }
        return if (maxD > eps) douglasPeucker(pts.subList(0, idx + 1), eps).dropLast(1) + douglasPeucker(pts.subList(idx, pts.size), eps)
        else listOf(a, b)
    }
}
