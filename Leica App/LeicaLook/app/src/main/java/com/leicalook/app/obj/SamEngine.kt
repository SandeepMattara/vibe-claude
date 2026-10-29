package com.leicalook.app.obj

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtSession
import android.content.Context
import android.graphics.Bitmap
import java.nio.FloatBuffer
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * MobileSAM (bộ mã hoá 1024px + bộ giải mã 1 điểm chạm): chạm vào đối tượng là ra mặt nạ.
 * Bộ mã hoá chạy một lần cho mỗi ảnh; mỗi lần chạm chỉ chạy bộ giải mã (rất nhanh).
 */
class SamEngine(private val ctx: Context) {
    private var enc: OrtSession? = null
    private var dec: OrtSession? = null
    private var emb: FloatArray? = null
    private var pw = 0; private var ph = 0; private var s = 1f
    val hasImage get() = emb != null

    private fun encoder() = enc ?: Ort.session(ModelStore.file(ctx, "mobilesam/encoder.onnx")).also { enc = it }
    private fun decoder() = dec ?: Ort.session(ModelStore.file(ctx, "mobilesam/decoder.onnx"), 2).also { dec = it }

    /** Mã hoá ảnh làm việc [bmp] (kích thước bất kỳ). */
    fun encode(bmp: Bitmap) {
        pw = bmp.width; ph = bmp.height
        s = 1024f / max(pw, ph)
        val nw = max(1, (pw * s).roundToInt()); val nh = max(1, (ph * s).roundToInt())
        val scaled = Bitmap.createScaledBitmap(bmp, nw, nh, true)
        val px = IntArray(nw * nh); scaled.getPixels(px, 0, nw, 0, 0, nw, nh)
        if (scaled !== bmp) scaled.recycle()
        val plane = 1024 * 1024
        val data = FloatArray(3 * plane)               // phần đệm = 0 (đúng chuẩn SAM)
        for (y in 0 until nh) for (x in 0 until nw) {
            val c = px[y * nw + x]; val i = y * 1024 + x
            data[i] = ((c shr 16) and 255) / 255f
            data[plane + i] = ((c shr 8) and 255) / 255f
            data[2 * plane + i] = (c and 255) / 255f
        }
        OnnxTensor.createTensor(Ort.env, FloatBuffer.wrap(data), longArrayOf(1, 3, 1024, 1024)).use { t ->
            encoder().run(mapOf("image" to t)).use { r ->
                val ot = r[0] as OnnxTensor
                val fb = ot.floatBuffer; val arr = FloatArray(fb.remaining()); fb.get(arr); emb = arr
            }
        }
    }

    /** Toạ độ (x,y) tính theo điểm ảnh của ảnh đã đưa vào [encode]. Trả về mặt nạ alpha thô cùng cỡ ảnh. */
    fun decode(x: Float, y: Float): FloatArray {
        val e = emb ?: error("Chưa mã hoá ảnh")
        val logits = FloatArray(256 * 256)
        OnnxTensor.createTensor(Ort.env, FloatBuffer.wrap(e), longArrayOf(1, 256, 64, 64)).use { te ->
            OnnxTensor.createTensor(Ort.env, FloatBuffer.wrap(floatArrayOf(x * s, y * s)), longArrayOf(1, 1, 2)).use { tc ->
                OnnxTensor.createTensor(Ort.env, FloatBuffer.wrap(floatArrayOf(1f)), longArrayOf(1, 1)).use { tl ->
                    decoder().run(mapOf("image_embeddings" to te, "point_coords" to tc, "point_labels" to tl)).use { r ->
                        val fb = (r[0] as OnnxTensor).floatBuffer; fb.get(logits)
                    }
                }
            }
        }
        // logits 256x256 nằm trong khung 1024 (đệm phải/dưới): mỗi ô = 4 điểm ảnh khung 1024
        val out = FloatArray(pw * ph)
        for (yy in 0 until ph) {
            val v = ((yy + 0.5f) * s) / 4f - 0.5f
            val y0 = v.toInt().coerceIn(0, 255); val y1 = min(y0 + 1, 255); val fy = (v - y0).coerceIn(0f, 1f)
            for (xx in 0 until pw) {
                val u = ((xx + 0.5f) * s) / 4f - 0.5f
                val x0 = u.toInt().coerceIn(0, 255); val x1 = min(x0 + 1, 255); val fx = (u - x0).coerceIn(0f, 1f)
                val t = logits[y0 * 256 + x0] * (1 - fx) + logits[y0 * 256 + x1] * fx
                val b = logits[y1 * 256 + x0] * (1 - fx) + logits[y1 * 256 + x1] * fx
                val l = t * (1 - fy) + b * fy
                val q = ((l + 1.5f) / 3f).coerceIn(0f, 1f)
                out[yy * pw + xx] = q * q * (3f - 2f * q)
            }
        }
        return out
    }

    fun release() { enc?.close(); dec?.close(); enc = null; dec = null; emb = null }
}
