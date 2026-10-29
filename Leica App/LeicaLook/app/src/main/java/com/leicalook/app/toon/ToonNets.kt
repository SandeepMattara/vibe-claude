package com.leicalook.app.toon

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtSession
import android.content.Context
import android.graphics.Bitmap
import com.leicalook.app.obj.ModelStore
import com.leicalook.app.obj.Ort
import org.tensorflow.lite.Interpreter
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import kotlin.math.max
import kotlin.math.roundToInt

/** Ảnh RGB dạng 3 mặt phẳng float 0..1, kích thước riêng của mạng. */
class Rgb(val w: Int, val h: Int, val r: FloatArray, val g: FloatArray, val b: FloatArray)

/** AnimeGANv2 Hayao / Shinkai (ONNX, chạy mọi kích thước, NHWC, -1..1) và White-box Cartoonization (LiteRT, 512x512). */
class ToonNets(private val ctx: Context) {
    private var hayao: OrtSession? = null
    private var shinkai: OrtSession? = null
    private var whitebox: Interpreter? = null

    private fun scaled(bmp: Bitmap, nw: Int, nh: Int): IntArray {
        val sc = if (bmp.width == nw && bmp.height == nh) bmp else Bitmap.createScaledBitmap(bmp, nw, nh, true)
        val px = IntArray(nw * nh); sc.getPixels(px, 0, nw, 0, 0, nw, nh)
        if (sc !== bmp) sc.recycle()
        return px
    }

    /** Chạy AnimeGAN ở cạnh dài [longSide] (làm tròn bội số 8). Trả ảnh ở đúng kích thước mạng. */
    fun anime(bmp: Bitmap, shin: Boolean, longSide: Int, onStep: () -> Unit = {}): Rgb {
        val s = longSide.toFloat() / max(bmp.width, bmp.height)
        fun r8(v: Float) = max(64, (v / 8f).roundToInt() * 8)
        val nw = r8(bmp.width * s); val nh = r8(bmp.height * s)
        val px = scaled(bmp, nw, nh)
        // đệm phản chiếu 16px quanh ảnh: mạng sinh vệt ở mép do padding, đệm rồi cắt bỏ để mép sạch
        val pad = 16; val pw = nw + 2 * pad; val ph = nh + 2 * pad
        fun refl(v: Int, n: Int): Int { var t = v; if (t < 0) t = -t; if (t >= n) t = 2 * (n - 1) - t; return t.coerceIn(0, n - 1) }
        val inp = FloatBuffer.allocate(pw * ph * 3)
        for (y in 0 until ph) {
            val sy = refl(y - pad, nh)
            for (x in 0 until pw) {
                val c = px[sy * nw + refl(x - pad, nw)]
                inp.put(((c shr 16) and 255) / 127.5f - 1f); inp.put(((c shr 8) and 255) / 127.5f - 1f); inp.put((c and 255) / 127.5f - 1f)
            }
        }
        inp.rewind()
        val sess = (if (shin) shinkai else hayao) ?: Ort.session(ModelStore.file(ctx, if (shin) "cartoon/shinkai.onnx" else "cartoon/hayao.onnx"), 4)
            .also { if (shin) shinkai = it else hayao = it }
        onStep()
        OnnxTensor.createTensor(Ort.env, inp, longArrayOf(1, ph.toLong(), pw.toLong(), 3)).use { t ->
            sess.run(mapOf(sess.inputNames.first() to t)).use { res ->
                val o = (res[0] as OnnxTensor).floatBuffer
                val n = nw * nh
                val rr = FloatArray(n); val gg = FloatArray(n); val bb = FloatArray(n)
                for (y in 0 until nh) for (x in 0 until nw) {
                    val i = y * nw + x; val j = ((y + pad) * pw + (x + pad)) * 3
                    rr[i] = ((o.get(j) + 1f) * 0.5f).coerceIn(0f, 1f)
                    gg[i] = ((o.get(j + 1) + 1f) * 0.5f).coerceIn(0f, 1f)
                    bb[i] = ((o.get(j + 2) + 1f) * 0.5f).coerceIn(0f, 1f)
                }
                return Rgb(nw, nh, rr, gg, bb)
            }
        }
    }

    /** White-box cartoonization: nhận 512x512 cố định (ảnh được ép vuông rồi lấy mẫu lại theo toạ độ chuẩn hoá). */
    fun cartoon(bmp: Bitmap): Rgb {
        val it = whitebox ?: Interpreter(ModelStore.file(ctx, "cartoon/whitebox.tflite"), Interpreter.Options().apply { setNumThreads(4) }).also { whitebox = it }
        val px = scaled(bmp, 512, 512)
        val inb = ByteBuffer.allocateDirect(4 * 512 * 512 * 3).order(ByteOrder.nativeOrder())
        for (c in px) { inb.putFloat(((c shr 16) and 255) / 127.5f - 1f); inb.putFloat(((c shr 8) and 255) / 127.5f - 1f); inb.putFloat((c and 255) / 127.5f - 1f) }
        inb.rewind()
        val outb = ByteBuffer.allocateDirect(4 * 512 * 512 * 3).order(ByteOrder.nativeOrder())
        it.run(inb, outb); outb.rewind()
        val o = outb.asFloatBuffer(); val n = 512 * 512
        val rr = FloatArray(n); val gg = FloatArray(n); val bb = FloatArray(n)
        for (i in 0 until n) {
            rr[i] = ((o.get(i * 3) + 1f) * 0.5f).coerceIn(0f, 1f)
            gg[i] = ((o.get(i * 3 + 1) + 1f) * 0.5f).coerceIn(0f, 1f)
            bb[i] = ((o.get(i * 3 + 2) + 1f) * 0.5f).coerceIn(0f, 1f)
        }
        return Rgb(512, 512, rr, gg, bb)
    }

    fun release() { hayao?.close(); shinkai?.close(); whitebox?.close(); hayao = null; shinkai = null; whitebox = null }
}
