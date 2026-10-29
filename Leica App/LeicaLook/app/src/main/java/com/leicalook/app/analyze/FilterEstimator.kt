package com.leicalook.app.analyze

import android.graphics.Bitmap
import com.leicalook.app.model.Base
import com.leicalook.app.model.FilterParams
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

/**
 * Ước lượng filter từ một hoặc nhiều ảnh đã qua cùng một kiểu filter.
 *
 * Không có ảnh gốc để so sánh nên đây là ước lượng thống kê: đo độ tương phản, độ rực,
 * lệch màu, vùng tối/sáng, hạt, độ nét, vignette... của từng ảnh rồi lấy trung vị giữa các ảnh.
 * Càng nhiều ảnh (nội dung khác nhau) thì ảnh hưởng của nội dung càng giảm => càng chính xác.
 */
object FilterEstimator {

    class Result(val params: FilterParams, val imageCount: Int, val confidence: Int)

    private class Stats(
        val p02: Float, val p10: Float, val p50: Float, val p90: Float, val p98: Float, val std: Float,
        val sat: Float, val warm: Float, val tint: Float, val vig: Float, val noise: Float, val edge: Float,
        val shadowHue: Float, val highlightHue: Float, val toneSplit: Float,
    )

    fun estimate(images: List<Bitmap>): Result? {
        if (images.isEmpty()) return null
        val stats = images.map { analyze(it) }
        fun med(f: (Stats) -> Float): Float {
            val v = stats.map(f).sorted()
            return if (v.size % 2 == 1) v[v.size / 2] else (v[v.size / 2 - 1] + v[v.size / 2]) / 2f
        }
        fun spread(f: (Stats) -> Float): Float {
            if (stats.size < 2) return 0.5f
            val v = stats.map(f); val m = v.average().toFloat()
            return sqrt(v.map { (it - m) * (it - m) }.average().toFloat())
        }

        val sat = med { it.sat }
        val p02 = med { it.p02 }; val p10 = med { it.p10 }; val p50 = med { it.p50 }
        val p90 = med { it.p90 }; val p98 = med { it.p98 }; val std = med { it.std }
        val warm = med { it.warm }; val tint = med { it.tint }
        val vig = med { it.vig }; val noise = med { it.noise }; val edge = med { it.edge }

        val isBw = sat < 0.045f

        // "ảnh tự nhiên" điển hình: std ~0.24, sat ~0.30, p50 ~0.42, p10 ~0.06, p90 ~0.82
        val tone = ((std - 0.24f) / 0.24f * 85f).roundToInt()
        val color = if (isBw) 0 else ((sat - 0.30f) / 0.30f * 80f).roundToInt()
        val exposure = ((p50 - 0.42f) * 40f).roundToInt()
        val shadows = ((p10 - 0.06f) * 400f).roundToInt()
        val highlights = ((p90 - 0.82f) * 350f).roundToInt()
        val fade = if (p02 > 0.06f) ((p02 - 0.04f) * 600f).roundToInt() else 0
        val warmth = (warm * 260f).roundToInt()
        val tintV = (tint * 260f).roundToInt()
        val vignette = ((vig - 0.04f) * 220f).roundToInt()
        val grain = when {
            noise > 0.030f -> 3; noise > 0.019f -> 2; noise > 0.010f -> 1; else -> 0
        }
        val sharp = ((edge - 0.075f) / 0.075f * 60f).roundToInt()

        var p = FilterParams(
            base = if (isBw) Base.BW else if (tone > 35 && color > 25) Base.POSITIVE else if (tone < -25) Base.NEGATIVE else Base.REFINED,
            tone = tone, color = color, exposure = exposure, shadows = shadows, highlights = highlights,
            fade = fade, warmth = warmth, tint = tintV, vignette = vignette, grain = grain, sharpness = sharp,
            warmBoost = if (warmth > 25) 1 else 0, coolBoost = if (warmth < -25) 1 else 0,
        )

        // split-toning: màu vùng tối vs vùng sáng chênh nhau rõ
        val sp = med { it.toneSplit }
        if (!isBw && sp > 0.05f) {
            p = p.copy(
                splitAmount = (min(sp, 0.30f) / 0.30f * 70f).roundToInt(),
                shadowHue = med { it.shadowHue }.roundToInt(), highlightHue = med { it.highlightHue }.roundToInt(),
            )
        }
        if (isBw) {
            val warmTone = warm
            p = p.copy(color = 0, warmth = 0, tint = 0, sepia = if (warmTone > 0.03f) min(100, (warmTone * 600f).roundToInt()) else 0)
        }

        // độ tin cậy: tăng theo số ảnh, giảm nếu các ảnh chênh nhau nhiều
        val consistency = 1f - min(1f, (spread { it.std } / 0.12f + spread { it.warm } / 0.10f) / 2f)
        val conf = ((min(images.size, 12) / 12f * 0.6f + consistency * 0.4f) * 100f).roundToInt().coerceIn(15, 95)
        return Result(p.sanitized(), images.size, conf)
    }

    private fun analyze(src: Bitmap): Stats {
        val long = max(src.width, src.height)
        val s = if (long > 512) 512f / long else 1f
        val bmp = if (s < 1f) Bitmap.createScaledBitmap(src, max(1, (src.width * s).roundToInt()), max(1, (src.height * s).roundToInt()), true) else src
        val w = bmp.width; val h = bmp.height
        val px = IntArray(w * h); bmp.getPixels(px, 0, w, 0, 0, w, h)
        val lum = FloatArray(w * h)
        val hist = IntArray(256)
        var sumSat = 0.0; var satN = 0
        var wr = 0.0; var wb = 0.0; var wg = 0.0; var wn = 0
        var shR = 0.0; var shG = 0.0; var shB = 0.0; var shN = 0
        var hiR = 0.0; var hiG = 0.0; var hiB = 0.0; var hiN = 0
        for (i in px.indices) {
            val c = px[i]
            val r = ((c shr 16) and 255) / 255f; val g = ((c shr 8) and 255) / 255f; val b = (c and 255) / 255f
            val l = 0.2126f * r + 0.7152f * g + 0.0722f * b
            lum[i] = l; hist[(l * 255f).toInt().coerceIn(0, 255)]++
            val mx = max(r, max(g, b)); val mn = min(r, min(g, b))
            if (mx > 0.15f) { sumSat += (mx - mn) / mx; satN++ }
            val sat = if (mx > 0f) (mx - mn) / mx else 0f
            if (l in 0.2f..0.8f && sat < 0.40f) { wr += r; wb += b; wg += g; wn++ }
            if (l < 0.25f) { shR += r; shG += g; shB += b; shN++ }
            if (l > 0.70f) { hiR += r; hiG += g; hiB += b; hiN++ }
        }
        fun pct(q: Float): Float {
            val target = (q * px.size).toInt(); var acc = 0
            for (i in 0..255) { acc += hist[i]; if (acc >= target) return i / 255f }
            return 1f
        }
        val mean = lum.average().toFloat()
        val std = sqrt(lum.map { (it - mean) * (it - mean) }.average().toFloat())
        val warm = if (wn > 0) ((wr - wb) / wn).toFloat() else 0f
        val tint = if (wn > 0) ((wg - (wr + wb) / 2) / wn).toFloat() else 0f

        // vignette: góc so với tâm
        fun region(x0: Int, y0: Int, x1: Int, y1: Int): Float {
            var s = 0.0; var n = 0
            for (y in y0 until y1) for (x in x0 until x1) { s += lum[y * w + x]; n++ }
            return if (n > 0) (s / n).toFloat() else 0f
        }
        val cw = max(1, w / 6); val ch = max(1, h / 6)
        val corner = (region(0, 0, cw, ch) + region(w - cw, 0, w, ch) + region(0, h - ch, cw, h) + region(w - cw, h - ch, w, h)) / 4f
        val center = region(w / 3, h / 3, 2 * w / 3, 2 * h / 3)
        val vig = if (center > 0.05f) ((center - corner) / center).coerceIn(-0.6f, 0.9f) else 0f

        // nhiễu: trung vị |lum - trung bình 3x3| (trung vị -> chọn vùng phẳng, bỏ qua cạnh)
        val hn = IntArray(256); var nn = 0
        var edgeSum = 0.0; var edgeN = 0
        val edges = ArrayList<Float>()
        for (y in 1 until h - 1 step 2) for (x in 1 until w - 1 step 2) {
            val i = y * w + x
            val avg = (lum[i - 1] + lum[i + 1] + lum[i - w] + lum[i + w] + lum[i - w - 1] + lum[i - w + 1] + lum[i + w - 1] + lum[i + w + 1]) / 8f
            hn[(abs(lum[i] - avg) * 255f * 4f).toInt().coerceIn(0, 255)]++; nn++
            val gx = lum[i + 1] - lum[i - 1]; val gy = lum[i + w] - lum[i - w]
            edges.add(sqrt(gx * gx + gy * gy))
        }
        var acc = 0; var noiseBin = 0
        for (i in 0..255) { acc += hn[i]; if (acc >= nn / 2) { noiseBin = i; break } }
        val noise = noiseBin / (255f * 4f)
        edges.sort()
        val edge = if (edges.isEmpty()) 0.075f else edges[(edges.size * 0.95f).toInt().coerceAtMost(edges.size - 1)]

        // split toning: hue vùng tối / vùng sáng
        var shHue = 210f; var hiHue = 40f; var split = 0f
        if (shN > 50 && hiN > 50) {
            val sr = (shR / shN).toFloat(); val sg2 = (shG / shN).toFloat(); val sb = (shB / shN).toFloat()
            val hr = (hiR / hiN).toFloat(); val hg = (hiG / hiN).toFloat(); val hb = (hiB / hiN).toFloat()
            val sC = chromaOf(sr, sg2, sb); val hC = chromaOf(hr, hg, hb)
            shHue = hueOf(sr, sg2, sb); hiHue = hueOf(hr, hg, hb)
            val dr = abs((sr - sb) - (hr - hb)) // chênh lệch ấm/lạnh giữa vùng tối và sáng
            split = if (sC > 0.04f || hC > 0.04f) dr else 0f
        }
        return Stats(pct(0.02f), pct(0.10f), pct(0.50f), pct(0.90f), pct(0.98f), std,
            if (satN > 0) (sumSat / satN).toFloat() else 0f, warm, tint, vig, noise, edge, shHue, hiHue, split)
    }

    private fun chromaOf(r: Float, g: Float, b: Float) = max(r, max(g, b)) - min(r, min(g, b))
    private fun hueOf(r: Float, g: Float, b: Float): Float {
        val mx = max(r, max(g, b)); val mn = min(r, min(g, b)); val d = mx - mn
        if (d < 1e-4f) return 0f
        val h = when (mx) {
            r -> ((g - b) / d) % 6f
            g -> (b - r) / d + 2f
            else -> (r - g) / d + 4f
        } * 60f
        return if (h < 0) h + 360f else h
    }
}
