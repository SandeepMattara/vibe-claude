package com.leicalook.app.engine

import android.graphics.Bitmap
import java.util.stream.IntStream
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Làm nét ảnh bị rung/mờ bằng multi-scale adaptive unsharp mask.
 * Khác với sharpness của filter (nhẹ, bán kính nhỏ): deblur dùng nhiều tầng bán kính lớn,
 * có nhận diện cạnh để tránh halo, và mạnh hơn đáng kể.
 */
object Deblur {

    /** Áp deblur lên mảng pixel ARGB. strength: 1..100. */
    fun apply(px: IntArray, w: Int, h: Int, strength: Int, onProgress: (Float) -> Unit = {}) {
        val str = max(1, min(strength, 100)) / 100f
        val n = w * h
        val lum = IntArray(n)
        val tmp = IntArray(n)
        val ch = min(max(1, n / 60000), 64)

        par(ch) { ci ->
            val a = n * ci / ch; val b = n * (ci + 1) / ch
            for (i in a until b) {
                val c = px[i]
                lum[i] = (((c shr 16) and 255) * 54 + ((c shr 8) and 255) * 183 + (c and 255) * 19) shr 8
            }
        }
        onProgress(0.05f)

        val maxSide = max(w, h)
        val scales = arrayOf(
            max(1, (maxSide / 1200f).roundToInt()) to 1.0f * str,
            max(2, (maxSide / 400f).roundToInt()) to 0.6f * str,
            max(4, (maxSide / 120f).roundToInt()) to 0.35f * str,
        )

        val totalAdd = FloatArray(n)

        for ((si, scale) in scales.withIndex()) {
            val (radius, gain) = scale
            val blurred = IntArray(n)
            boxBlur(lum, w, h, radius, tmp, blurred)

            par(ch) { ci ->
                val a = n * ci / ch; val b = n * (ci + 1) / ch
                for (i in a until b) {
                    var detail = (lum[i] - blurred[i]).toFloat()
                    val absD = abs(detail)
                    if (absD > 40f) {
                        detail *= max(0.2f, 1f - (absD - 40f) / 80f)
                    }
                    totalAdd[i] += detail * gain
                }
            }
            onProgress(0.05f + (si + 1f) / scales.size * 0.85f)
        }

        par(ch) { ci ->
            val a = n * ci / ch; val b = n * (ci + 1) / ch
            for (i in a until b) {
                val c = px[i]
                val add = totalAdd[i]
                val r = clamp255((((c shr 16) and 255) + add).roundToInt())
                val g = clamp255((((c shr 8) and 255) + add).roundToInt())
                val bl = clamp255(((c and 255) + add).roundToInt())
                px[i] = (c and (0xFF shl 24)) or (r shl 16) or (g shl 8) or bl
            }
        }
        onProgress(1f)
    }

    /** Áp deblur trực tiếp lên Bitmap (mutable, ARGB_8888). */
    fun applyBitmap(bmp: Bitmap, strength: Int, onProgress: (Float) -> Unit = {}) {
        val w = bmp.width; val h = bmp.height
        val px = IntArray(w * h)
        bmp.getPixels(px, 0, w, 0, 0, w, h)
        apply(px, w, h, strength, onProgress)
        bmp.setPixels(px, 0, w, 0, 0, w, h)
    }

    private fun clamp255(v: Int) = if (v < 0) 0 else if (v > 255) 255 else v

    private fun par(n: Int, body: (Int) -> Unit) {
        if (n <= 1) { if (n == 1) body(0); return }
        IntStream.range(0, n).parallel().forEach { body(it) }
    }

    private fun boxBlur(src: IntArray, w: Int, h: Int, r: Int, tmp: IntArray, out: IntArray) {
        val k = 2 * r + 1
        par(h) { y ->
            val row = y * w
            var s = 0
            for (d in -r..r) s += src[row + d.coerceIn(0, w - 1)]
            for (x in 0 until w) {
                tmp[row + x] = s / k
                s += src[row + min(x + r + 1, w - 1)] - src[row + max(x - r, 0)]
            }
        }
        val chunks = max(1, min(Runtime.getRuntime().availableProcessors(), w / 64))
        par(chunks) { ci ->
            val x0 = w * ci / chunks; val x1 = w * (ci + 1) / chunks
            val sums = IntArray(x1 - x0)
            for (x in x0 until x1) { var s = 0; for (d in -r..r) s += tmp[d.coerceIn(0, h - 1) * w + x]; sums[x - x0] = s }
            for (y in 0 until h) {
                val yAdd = min(y + r + 1, h - 1) * w; val ySub = max(y - r, 0) * w
                for (x in x0 until x1) {
                    out[y * w + x] = sums[x - x0] / k
                    sums[x - x0] += tmp[yAdd + x] - tmp[ySub + x]
                }
            }
        }
    }
}
