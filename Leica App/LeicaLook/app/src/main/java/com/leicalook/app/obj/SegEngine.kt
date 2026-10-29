package com.leicalook.app.obj

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtSession
import android.content.Context
import android.graphics.Bitmap
import java.nio.FloatBuffer
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Nhóm lớp có thể chọn nhanh (SegFormer quần áo 18 lớp + mô hình bầu trời). */
enum class Part(val label: String, val classes: Set<Int>, val sky: Boolean = false) {
    CLOTHES("Áo", setOf(4, 7)),
    BOTTOM("Quần/váy", setOf(5, 6)),
    HAIR("Tóc", setOf(2)),
    SKIN("Da", setOf(11, 12, 13, 14, 15)),
    HAT("Mũ/khăn", setOf(1, 17)),
    SHOES("Giày/túi", setOf(9, 10, 16, 8)),
    SUNGLASSES("Kính", setOf(3)),
    SKY("Bầu trời", emptySet(), sky = true),
}

/** SegFormer b2 (quần áo/tóc/da…) và SegFormer b2 (trời/nước). Chạy ở 768px GIỮ ĐÚNG TỈ LỆ ảnh (không ép vuông), xác suất lớp lưu theo ảnh để chọn nhiều nhóm không phải chạy lại. */
class SegEngine(private val ctx: Context) {
    private val mc = MultiClassEngine(ctx)
    private var cloth: OrtSession? = null
    private var sky: OrtSession? = null
    private var clothProbs: FloatArray? = null     // [18][cw*ch]
    private var cw = 0; private var chh = 0
    private var skyProbs: FloatArray? = null       // [sw*sh] xác suất trời
    private var sw = 0; private var sh = 0
    private val mean = floatArrayOf(0.485f, 0.456f, 0.406f)
    private val std = floatArrayOf(0.229f, 0.224f, 0.225f)

    fun reset() { clothProbs = null; skyProbs = null; mc.reset() }

    private fun size(bmp: Bitmap, long: Int): Pair<Int, Int> {
        val s = long.toFloat() / max(bmp.width, bmp.height)
        fun r32(v: Float) = max(64, ((v / 32f).roundToInt()) * 32)
        return r32(bmp.width * s) to r32(bmp.height * s)
    }

    private fun input(bmp: Bitmap, nw: Int, nh: Int): FloatArray {
        val sc = Bitmap.createScaledBitmap(bmp, nw, nh, true)
        val px = IntArray(nw * nh); sc.getPixels(px, 0, nw, 0, 0, nw, nh)
        if (sc !== bmp) sc.recycle()
        val plane = nw * nh; val d = FloatArray(3 * plane)
        for (i in 0 until plane) {
            val c = px[i]
            d[i] = (((c shr 16) and 255) / 255f - mean[0]) / std[0]
            d[plane + i] = (((c shr 8) and 255) / 255f - mean[1]) / std[1]
            d[2 * plane + i] = ((c and 255) / 255f - mean[2]) / std[2]
        }
        return d
    }

    private fun softmax(logits: FloatArray, classes: Int, n: Int): FloatArray {
        val out = FloatArray(classes * n)
        for (i in 0 until n) {
            var m = -1e30f
            for (c in 0 until classes) m = max(m, logits[c * n + i])
            var sum = 0f
            for (c in 0 until classes) { val e = exp(logits[c * n + i] - m); out[c * n + i] = e; sum += e }
            for (c in 0 until classes) out[c * n + i] /= sum
        }
        return out
    }

    private fun ensureCloth(bmp: Bitmap) {
        if (clothProbs != null) return
        val s = cloth ?: Ort.session(ModelStore.file(ctx, "segformer_clothes.onnx")).also { cloth = it }
        val (nw, nh) = size(bmp, 768)
        OnnxTensor.createTensor(Ort.env, FloatBuffer.wrap(input(bmp, nw, nh)), longArrayOf(1, 3, nh.toLong(), nw.toLong())).use { t ->
            s.run(mapOf("pixel_values" to t)).use { r ->
                val o = r[0] as OnnxTensor
                val shape = o.info.shape                       // [1,18,h/4,w/4]
                chh = shape[2].toInt(); cw = shape[3].toInt()
                val fb = o.floatBuffer; val lg = FloatArray(fb.remaining()); fb.get(lg)
                clothProbs = softmax(lg, 18, cw * chh)
            }
        }
    }

    private fun ensureSky(bmp: Bitmap) {
        if (skyProbs != null) return
        val s = sky ?: Ort.session(ModelStore.file(ctx, "skywater.onnx")).also { sky = it }
        val (nw, nh) = size(bmp, 768)
        OnnxTensor.createTensor(Ort.env, FloatBuffer.wrap(input(bmp, nw, nh)), longArrayOf(1, 3, nh.toLong(), nw.toLong())).use { t ->
            s.run(mapOf("input" to t)).use { r ->
                val o = r[0] as OnnxTensor
                val shape = o.info.shape                       // [1,4,h,w]
                sh = shape[2].toInt(); sw = shape[3].toInt()
                val fb = o.floatBuffer; val lg = FloatArray(fb.remaining()); fb.get(lg)
                val p = softmax(lg, 4, sw * sh)
                skyProbs = p.copyOfRange(sw * sh, 2 * sw * sh)    // lớp 1 = trời
            }
        }
    }

    /** Xác suất thô (cùng cỡ ảnh [bmp]) cho nhóm [part]; còn phải qua [Matte.refine] để ra mặt nạ chi tiết. */
    fun probMask(bmp: Bitmap, part: Part): FloatArray {
        val w = bmp.width; val h = bmp.height
        val out = FloatArray(w * h)
        if (part.sky) {
            ensureSky(bmp); bilinear(skyProbs!!, sw, sh, w, h, out)
        } else {
            ensureCloth(bmp); val p = clothProbs!!; val n = cw * chh
            val sum = FloatArray(n)
            for (c in part.classes) for (i in 0 until n) sum[i] += p[c * n + i]
            bilinear(sum, cw, chh, w, h, out)
            // kết hợp thêm model selfie_multiclass (phân biệt tai/da/tóc/áo tốt hơn): lấy trung bình hai nhận định
            val mcClasses = when (part) { Part.HAIR -> setOf(1); Part.CLOTHES -> setOf(4); Part.SKIN -> setOf(2, 3); else -> null }
            if (mcClasses != null) {
                val q = try { mc.prob(bmp, mcClasses, w, h) } catch (e: Throwable) { null }
                if (q != null) for (i in out.indices) out[i] = 0.5f * out[i] + 0.5f * q[i]
            }
        }
        return out
    }

    private fun bilinear(src: FloatArray, sw: Int, sh: Int, w: Int, h: Int, out: FloatArray) {
        for (y in 0 until h) {
            val v = ((y + 0.5f) * sh / h - 0.5f).coerceIn(0f, sh - 1f); val y0 = v.toInt(); val y1 = min(y0 + 1, sh - 1); val fy = v - y0
            for (x in 0 until w) {
                val u = ((x + 0.5f) * sw / w - 0.5f).coerceIn(0f, sw - 1f); val x0 = u.toInt(); val x1 = min(x0 + 1, sw - 1); val fx = u - x0
                val t = src[y0 * sw + x0] * (1 - fx) + src[y0 * sw + x1] * fx
                val b = src[y1 * sw + x0] * (1 - fx) + src[y1 * sw + x1] * fx
                out[y * w + x] = t * (1 - fy) + b * fy
            }
        }
    }

    fun release() { cloth?.close(); sky?.close(); mc.release(); cloth = null; sky = null; reset() }
}
