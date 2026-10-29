package com.leicalook.app.engine

import com.leicalook.app.model.FilterItem
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/**
 * Chấm điểm "độ đẹp" của một filter TRÊN CHÍNH ẢNH ĐANG CHỌN rồi chọn ra N filter tốt nhất.
 * Không dùng AI/mạng: chỉ đo các tiêu chí thẩm mỹ cơ bản trên bản thu nhỏ của ảnh sau khi áp filter.
 */
object Aesthetics {
    class Stats(
        val meanL: Float, val stdL: Float, val p02: Float, val p98: Float, val clip: Float,
        val sat: Float, val r: Float, val g: Float, val b: Float,
    )

    private fun clamp01(x: Float) = if (x < 0f) 0f else if (x > 1f) 1f else x

    fun stats(px: IntArray): Stats {
        val n = px.size
        val hist = IntArray(256)
        var sl = 0.0; var sl2 = 0.0; var sr = 0.0; var sg = 0.0; var sb = 0.0; var ss = 0.0; var clip = 0
        for (c in px) {
            val r = (c shr 16) and 255; val g = (c shr 8) and 255; val b = c and 255
            val l = (r * 54 + g * 183 + b * 19) shr 8
            hist[l]++
            val lf = l / 255.0
            sl += lf; sl2 += lf * lf; sr += r / 255.0; sg += g / 255.0; sb += b / 255.0
            val mx = max(r, max(g, b)); val mn = min(r, min(g, b))
            if (mx > 0) ss += (mx - mn).toDouble() / mx
            if (l < 3 || l > 252) clip++
        }
        val mean = sl / n
        val std = sqrt(max(0.0, sl2 / n - mean * mean))
        fun pct(q: Float): Float { var acc = 0; val t = (q * n).toInt(); for (i in 0..255) { acc += hist[i]; if (acc >= t) return i / 255f }; return 1f }
        return Stats(mean.toFloat(), std.toFloat(), pct(0.02f), pct(0.98f), clip.toFloat() / n,
            (ss / n).toFloat(), (sr / n).toFloat(), (sg / n).toFloat(), (sb / n).toFloat())
    }

    private fun meanAbsDiff(a: IntArray, b: IntArray): Float {
        var s = 0L
        for (i in a.indices) {
            val x = a[i]; val y = b[i]
            s += abs(((x shr 16) and 255) - ((y shr 16) and 255)) + abs(((x shr 8) and 255) - ((y shr 8) and 255)) + abs((x and 255) - (y and 255))
        }
        return s.toFloat() / (a.size * 3 * 255f)
    }

    /** Điểm 0..~1.2: càng cao càng đẹp. */
    fun score(orig: Stats, res: Stats, change: Float): Float {
        // phơi sáng: gần mức cân bằng, nhưng tôn trọng ảnh gốc tối/sáng (cảnh đêm không bị ép sáng)
        val target = 0.46f * 0.6f + orig.meanL * 0.4f
        val expo = 1f - clamp01(abs(res.meanL - target) / 0.30f)
        val contrast = 1f - clamp01(abs(res.stdL - 0.23f) / 0.15f)
        val range = clamp01((res.p98 - res.p02) / 0.80f)
        val satTarget = max(0.28f, min(0.45f, orig.sat * 1.15f))
        val colour = 1f - clamp01(abs(res.sat - satTarget) / 0.25f)
        val clipPen = clamp01((res.clip - orig.clip) * 6f)
        val cast = abs(res.r - res.b); val castOrig = abs(orig.r - orig.b)
        val castPen = clamp01((cast - castOrig - 0.04f) / 0.15f)
        // mức thay đổi: đủ thấy rõ nhưng không phá ảnh
        val m = when {
            change < 0.04f -> change / 0.04f * 0.5f
            change <= 0.16f -> 1f
            else -> 1f - clamp01((change - 0.16f) / 0.14f)
        }
        return 0.25f * expo + 0.20f * contrast + 0.15f * range + 0.15f * colour + 0.25f * m - 0.35f * clipPen - 0.20f * castPen
    }

    private class Scored(val item: FilterItem, val score: Float, val st: Stats)

    /**
     * Chấm điểm mọi filter trên ảnh [src] (nên ≤ ~256px) và chọn [count] filter tốt nhất,
     * có giới hạn mỗi nhóm tối đa 3 và loại bớt kết quả quá giống nhau để danh sách gợi ý đa dạng.
     */
    suspend fun suggest(
        items: List<FilterItem>, src: IntArray, w: Int, h: Int,
        usage: (String) -> Int, isFav: (String) -> Boolean, count: Int = 10,
    ): List<FilterItem> {
        if (items.isEmpty()) return emptyList()
        val orig = stats(src)
        val scored: List<Scored> = coroutineScope {
            items.chunked(10).map { chunk ->
                async(Dispatchers.Default) {
                    chunk.map { f ->
                        val out = FilterEngine(f.params).renderSmall(src, w, h, 1f)
                        val st = stats(out)
                        var sc = score(orig, st, meanAbsDiff(src, out))
                        sc += min(usage(f.id), 5) * 0.01f + (if (isFav(f.id)) 0.03f else 0f)   // ưu tiên nhẹ filter bạn hay dùng
                        Scored(f, sc, st)
                    }
                }
            }.awaitAll().flatten()
        }
        val sorted = scored.sortedByDescending { it.score }
        val chosen = ArrayList<Scored>()
        fun dist(a: Stats, b: Stats) = abs(a.meanL - b.meanL) + abs(a.stdL - b.stdL) + abs(a.sat - b.sat) + abs(a.r - b.r) + abs(a.g - b.g) + abs(a.b - b.b)
        for (pass in 0..2) {
            val maxPerGroup = if (pass == 0) 3 else if (pass == 1) 4 else 99
            val minDist = if (pass == 0) 0.06f else if (pass == 1) 0.02f else 0f
            for (s in sorted) {
                if (chosen.size >= count) break
                if (chosen.any { it.item.id == s.item.id }) continue
                if (chosen.count { it.item.group == s.item.group } >= maxPerGroup) continue
                if (chosen.any { dist(it.st, s.st) < minDist }) continue
                chosen.add(s)
            }
        }
        return chosen.sortedByDescending { it.score }.map { it.item }
    }
}
