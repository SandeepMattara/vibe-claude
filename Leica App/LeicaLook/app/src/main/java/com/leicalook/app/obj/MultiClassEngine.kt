package com.leicalook.app.obj

import android.content.Context
import android.graphics.Bitmap
import org.tensorflow.lite.Interpreter
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min

/** selfie_multiclass_256x256: 0 nền, 1 tóc, 2 da người, 3 da mặt, 4 quần áo, 5 phụ kiện. Dùng để "phủ quyết" các nhận diện nhầm (vd. tai bị coi là tóc). */
class MultiClassEngine(private val ctx: Context) {
    private var interp: Interpreter? = null
    private var probs: FloatArray? = null          // [256*256][6]
    fun reset() { probs = null }

    private fun run(bmp: Bitmap) {
        if (probs != null) return
        val it = interp ?: Interpreter(ModelStore.file(ctx, "selfie_multiclass.tflite"), Interpreter.Options().apply { setNumThreads(4) }).also { interp = it }
        val sc = Bitmap.createScaledBitmap(bmp, 256, 256, true)
        val px = IntArray(256 * 256); sc.getPixels(px, 0, 256, 0, 0, 256, 256)
        if (sc !== bmp) sc.recycle()
        val inb = ByteBuffer.allocateDirect(4 * 256 * 256 * 3).order(ByteOrder.nativeOrder())
        for (c in px) { inb.putFloat(((c shr 16) and 255) / 255f); inb.putFloat(((c shr 8) and 255) / 255f); inb.putFloat((c and 255) / 255f) }
        inb.rewind()
        val outb = ByteBuffer.allocateDirect(4 * 256 * 256 * 6).order(ByteOrder.nativeOrder())
        it.run(inb, outb); outb.rewind()
        val p = FloatArray(256 * 256 * 6); outb.asFloatBuffer().get(p)
        for (i in 0 until 256 * 256) {      // softmax (nếu đầu ra là logit)
            var m = -1e30f; for (c in 0..5) m = max(m, p[i * 6 + c])
            var s = 0f; for (c in 0..5) { val e = exp(p[i * 6 + c] - m); p[i * 6 + c] = e; s += e }
            for (c in 0..5) p[i * 6 + c] /= s
        }
        probs = p
    }

    /** Xác suất gộp các lớp [classes], lấy mẫu song tuyến lên w x h. */
    fun prob(bmp: Bitmap, classes: Set<Int>, w: Int, h: Int): FloatArray {
        run(bmp)
        val p = probs!!
        val s = FloatArray(256 * 256) { i -> var v = 0f; for (c in classes) v += p[i * 6 + c]; v }
        val out = FloatArray(w * h)
        for (y in 0 until h) {
            val v = ((y + 0.5f) * 256f / h - 0.5f).coerceIn(0f, 255f); val y0 = v.toInt(); val y1 = min(y0 + 1, 255); val fy = v - y0
            for (x in 0 until w) {
                val u = ((x + 0.5f) * 256f / w - 0.5f).coerceIn(0f, 255f); val x0 = u.toInt(); val x1 = min(x0 + 1, 255); val fx = u - x0
                val t = s[y0 * 256 + x0] * (1 - fx) + s[y0 * 256 + x1] * fx
                val b = s[y1 * 256 + x0] * (1 - fx) + s[y1 * 256 + x1] * fx
                out[y * w + x] = t * (1 - fy) + b * fy
            }
        }
        return out
    }

    fun release() { interp?.close(); interp = null; probs = null }
}
