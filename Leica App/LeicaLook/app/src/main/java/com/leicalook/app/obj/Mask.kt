package com.leicalook.app.obj

import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

/**
 * Mặt nạ alpha (0..1) phủ toàn ảnh, độ phân giải [w]x[h] (cùng tỉ lệ ảnh). Lấy mẫu bằng toạ độ chuẩn hoá
 * nên dùng được cho ảnh xem trước, ảnh 4096px lẫn ảnh gốc.
 */
class Mask(val w: Int, val h: Int, val a: FloatArray) {
    /** Lấy mẫu song tuyến tại toạ độ chuẩn hoá (u,v) trong [0,1]. */
    fun sample(u: Float, v: Float): Float {
        val x = (u * w - 0.5f).coerceIn(0f, w - 1f); val y = (v * h - 0.5f).coerceIn(0f, h - 1f)
        val x0 = x.toInt(); val y0 = y.toInt(); val x1 = min(x0 + 1, w - 1); val y1 = min(y0 + 1, h - 1)
        val fx = x - x0; val fy = y - y0
        val t = a[y0 * w + x0] * (1 - fx) + a[y0 * w + x1] * fx
        val b = a[y1 * w + x0] * (1 - fx) + a[y1 * w + x1] * fx
        return t * (1 - fy) + b * fy
    }

    fun isEmpty(): Boolean { for (v in a) if (v > 0.5f) return false; return true }

    fun coverage(): Float { var c = 0; for (v in a) if (v > 0.5f) c++; return c.toFloat() / a.size }

    /** Hộp bao (toạ độ chuẩn hoá) của vùng alpha > 0.5; null nếu rỗng. */
    fun bounds(): FloatArray? {
        var x0 = w; var y0 = h; var x1 = -1; var y1 = -1
        for (y in 0 until h) for (x in 0 until w) if (a[y * w + x] > 0.5f) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y }
        if (x1 < 0) return null
        return floatArrayOf(x0.toFloat() / w, y0.toFloat() / h, (x1 + 1f) / w, (y1 + 1f) / h)
    }

    fun union(o: Mask) = Mask(w, h, FloatArray(a.size) { max(a[it], o.a[it]) })
    fun minus(o: Mask) = Mask(w, h, FloatArray(a.size) { (a[it] * (1f - o.a[it])).coerceIn(0f, 1f) })

    /** Nở vùng chọn [r] điểm ảnh (nở tròn gần đúng bằng 2 lượt cực đại ngang/dọc), giữ mép mềm. */
    fun dilated(r: Int): Mask {
        if (r <= 0) return this
        val t = FloatArray(a.size); val o = FloatArray(a.size)
        for (y in 0 until h) {
            val row = y * w
            for (x in 0 until w) {
                var m = 0f
                for (d in -r..r) { val xx = x + d; if (xx in 0 until w) { val v = a[row + xx]; if (v > m) m = v } }
                t[row + x] = m
            }
        }
        for (x in 0 until w) for (y in 0 until h) {
            var m = 0f
            for (d in -r..r) { val yy = y + d; if (yy in 0 until h) { val v = t[yy * w + x]; if (v > m) m = v } }
            o[y * w + x] = m
        }
        return Mask(w, h, o)
    }

    /** Làm mềm biên bằng lọc hộp (r điểm ảnh) — dùng làm viền chuyển mượt khi ghép vùng đã vá. */
    fun feathered(r: Int): Mask = if (r <= 0) this else Mask(w, h, Refine.boxMean(a, w, h, r))
}

/** Lọc dẫn hướng (guided filter): làm mép mặt nạ bám theo biên thật của ảnh ở độ phân giải đầy đủ của ảnh làm việc. */
object Refine {
    fun boxMean(src: FloatArray, w: Int, h: Int, r: Int): FloatArray {
        val tmp = FloatArray(src.size); val out = FloatArray(src.size)
        val k = (2 * r + 1).toFloat()
        for (y in 0 until h) {
            val row = y * w
            var s = 0f
            for (d in -r..r) s += src[row + d.coerceIn(0, w - 1)]
            for (x in 0 until w) {
                tmp[row + x] = s / k
                s += src[row + min(x + r + 1, w - 1)] - src[row + max(x - r, 0)]
            }
        }
        for (x in 0 until w) {
            var s = 0f
            for (d in -r..r) s += tmp[d.coerceIn(0, h - 1) * w + x]
            for (y in 0 until h) {
                out[y * w + x] = s / k
                s += tmp[min(y + r + 1, h - 1) * w + x] - tmp[max(y - r, 0) * w + x]
            }
        }
        return out
    }

    /** [guide] = độ sáng 0..1 của ảnh, [p] = alpha thô. */
    fun guided(guide: FloatArray, p: FloatArray, w: Int, h: Int, r: Int, eps: Float): FloatArray {
        val n = p.size
        val mI = boxMean(guide, w, h, r); val mP = boxMean(p, w, h, r)
        val ip = FloatArray(n) { guide[it] * p[it] }; val ii = FloatArray(n) { guide[it] * guide[it] }
        val cIP = boxMean(ip, w, h, r); val cII = boxMean(ii, w, h, r)
        val a = FloatArray(n); val b = FloatArray(n)
        for (i in 0 until n) {
            val varI = cII[i] - mI[i] * mI[i]; val cov = cIP[i] - mI[i] * mP[i]
            a[i] = cov / (varI + eps); b[i] = mP[i] - a[i] * mI[i]
        }
        val mA = boxMean(a, w, h, r); val mB = boxMean(b, w, h, r)
        return FloatArray(n) { (mA[it] * guide[it] + mB[it]).coerceIn(0f, 1f) }
    }

    /** Làm sắc mép: đẩy alpha về 0/1 quanh ngưỡng 0.5 nhưng vẫn mềm vài điểm ảnh. */
    fun sharpen(p: FloatArray, lo: Float = 0.35f, hi: Float = 0.65f): FloatArray = FloatArray(p.size) {
        val t = ((p[it] - lo) / (hi - lo)).coerceIn(0f, 1f); t * t * (3f - 2f * t)
    }

    fun luminance(px: IntArray): FloatArray = FloatArray(px.size) {
        val c = px[it]; ((((c shr 16) and 255) * 54 + ((c shr 8) and 255) * 183 + (c and 255) * 19) shr 8) / 255f
    }

    @Suppress("unused") fun len(x: Float, y: Float) = sqrt(x * x + y * y)
}


/**
 * Làm sắc mặt nạ bằng MÀU THẬT của ảnh: ở vùng sát biên, ước lượng màu "đối tượng" và màu "nền" lân cận,
 * rồi tính độ trong suốt từng điểm ảnh theo vị trí màu của điểm đó nằm giữa hai màu ấy (giữ được sợi tóc, viền áo mảnh).
 * Vùng xa biên giữ nguyên quyết định của model. Ước lượng màu chạy ở độ phân giải thấp (1/4) nên nhẹ bộ nhớ.
 */
object Matte {
    private fun smooth(x: Float, lo: Float, hi: Float): Float { val t = ((x - lo) / (hi - lo)).coerceIn(0f, 1f); return t * t * (3f - 2f * t) }

    fun refine(px: IntArray, w: Int, h: Int, p: FloatArray): FloatArray {
        val n = w * h
        val L = max(w, h)
        val f = 4
        val lw = (w + f - 1) / f; val lh = (h + f - 1) / f; val ln = lw * lh
        val lr = FloatArray(ln); val lg = FloatArray(ln); val lb = FloatArray(ln); val lp = FloatArray(ln); val cnt = IntArray(ln)
        for (y in 0 until h) {
            val row = (y / f) * lw
            for (x in 0 until w) {
                val i = row + x / f; val c = px[y * w + x]
                lr[i] += ((c shr 16) and 255) / 255f; lg[i] += ((c shr 8) and 255) / 255f; lb[i] += (c and 255) / 255f
                lp[i] += p[y * w + x]; cnt[i]++
            }
        }
        for (i in 0 until ln) { val k = 1f / max(1, cnt[i]); lr[i] *= k; lg[i] *= k; lb[i] *= k; lp[i] *= k }

        // vùng sát biên (cách biên <= rBand): có cả đối tượng lẫn nền trong bán kính
        val hard = FloatArray(ln) { if (lp[it] > 0.5f) 1f else 0f }
        val inv = FloatArray(ln) { 1f - hard[it] }
        val rBand = max(2, (L * 0.007f / f).roundToInt())
        val dil = Mask(lw, lh, hard).dilated(rBand).a; val dilInv = Mask(lw, lh, inv).dilated(rBand).a
        val band = BooleanArray(ln) { dil[it] > 0.5f && dilInv[it] > 0.5f }

        // màu đối tượng (F) và màu nền (B) quanh biên
        val fgW = FloatArray(ln) { if (lp[it] > 0.9f) 1f else 0f }; val bgW = FloatArray(ln) { if (lp[it] < 0.1f) 1f else 0f }
        val R = max(3, (max(lw, lh) * 0.012f).roundToInt())
        val denF = Refine.boxMean(fgW, lw, lh, R); val denB = Refine.boxMean(bgW, lw, lh, R)
        fun mean(ch: FloatArray, wt: FloatArray, den: FloatArray): FloatArray {
            val m = Refine.boxMean(FloatArray(ln) { ch[it] * wt[it] }, lw, lh, R)
            return FloatArray(ln) { m[it] / max(den[it], 1e-4f) }
        }
        val fr = mean(lr, fgW, denF); val fgc = mean(lg, fgW, denF); val fb = mean(lb, fgW, denF)
        val br = mean(lr, bgW, denB); val bgc = mean(lg, bgW, denB); val bb = mean(lb, bgW, denB)
        val okRaw = FloatArray(ln) { if (denF[it] > 0.04f && denB[it] > 0.04f) 1f else 0f }
        val ok = Refine.boxMean(okRaw, lw, lh, 1)

        // alpha cơ sở: lọc dẫn hướng theo độ sáng ở độ phân giải đầy đủ
        val gl = Refine.luminance(px)
        val gd = Refine.guided(gl, p, w, h, max(2, (L * 0.0015f).roundToInt()), 1e-4f)

        val out = FloatArray(n)
        for (y in 0 until h) {
            val fy = ((y + 0.5f) / f - 0.5f).coerceIn(0f, lh - 1f); val y0 = fy.toInt(); val y1 = min(y0 + 1, lh - 1); val wy = fy - y0
            for (x in 0 until w) {
                val i = y * w + x
                val lx = x / f; val ly = y / f
                if (!band[ly * lw + lx]) { out[i] = if (p[i] > 0.5f) 1f else 0f; continue }
                val fx = ((x + 0.5f) / f - 0.5f).coerceIn(0f, lw - 1f); val x0 = fx.toInt(); val x1 = min(x0 + 1, lw - 1); val wx = fx - x0
                fun s(a: FloatArray): Float {
                    val t = a[y0 * lw + x0] * (1 - wx) + a[y0 * lw + x1] * wx
                    val b = a[y1 * lw + x0] * (1 - wx) + a[y1 * lw + x1] * wx
                    return t * (1 - wy) + b * wy
                }
                val dr = s(fr) - s(br); val dg = s(fgc) - s(bgc); val db = s(fb) - s(bb)
                val dd = dr * dr + dg * dg + db * db
                val c = px[i]
                val cr = ((c shr 16) and 255) / 255f - s(br); val cg = ((c shr 8) and 255) / 255f - s(bgc); val cb = (c and 255) / 255f - s(bb)
                val t = ((cr * dr + cg * dg + cb * db) / max(dd, 1e-5f)).coerceIn(0f, 1f)
                val sep = ((sqrt(dd) - 0.12f) / 0.25f).coerceIn(0f, 1f) * s(ok)
                val base = smooth(gd[i], 0.25f, 0.75f)
                out[i] = (base * (1f - sep) + t * sep).coerceIn(0f, 1f)
            }
        }
        return out
    }
}
