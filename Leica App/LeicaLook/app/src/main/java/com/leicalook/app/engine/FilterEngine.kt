package com.leicalook.app.engine

import android.graphics.Bitmap
import com.leicalook.app.model.FilterParams
import java.util.Random
import java.util.stream.IntStream
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Bản đồ glow độ phân giải thấp (aura + halo), lấy mẫu song tuyến tính cho từng điểm ảnh. */
class GlowMap(val w: Int, val h: Int, val aura: FloatArray, val halo: FloatArray)

private fun parallelFor(n: Int, body: (Int) -> Unit) {
    if (n <= 1) { if (n == 1) body(0); return }
    IntStream.range(0, n).parallel().forEach { body(it) }
}

class FilterEngine(val params: FilterParams) {
    private val lut = ColorLut.build(params)
    private val N = ColorLut.N
    private val needGlow = params.aura > 0 || params.halo > 0

    companion object {
        private const val NOISE = 512
        private val noise: FloatArray by lazy {
            val rnd = Random(20260101L)
            FloatArray(NOISE * NOISE) { (rnd.nextFloat() * 2f - 1f) * 1.73f }
        }

        fun sharpRadius(w: Int, h: Int) = max(1, (max(w, h) / 1500f).roundToInt())
        fun textureRadius(w: Int, h: Int) = max(2, (max(w, h) / 450f).roundToInt())
        fun chromaRadius(w: Int, h: Int) = max(2, (max(w, h) / 500f).roundToInt())
        fun clarityRadius(w: Int, h: Int) = max(4, (max(w, h) / 70f).roundToInt())
        fun grainCell(w: Int, h: Int) = max(1, (max(w, h) / 1400f).roundToInt())

        /** Số hàng ảnh xử lý mỗi dải sao cho bộ nhớ làm việc ~ vài chục MB. */
        fun bandRows(w: Int) = (3_000_000 / max(w, 1)).coerceIn(64, 512)
    }

    /** kind: 0 = làm nét, 1 = texture, 2 = clarity. Bán kính tỉ lệ theo cạnh dài => preview và ảnh gốc nhất quán. */
    class DetailOp(val kind: Int, val radius: Int, val amount: Float)

    fun detailOps(w: Int, h: Int): List<DetailOp> {
        val p = params
        val ops = ArrayList<DetailOp>(3)
        if (p.sharpness != 0) ops.add(DetailOp(0, sharpRadius(w, h), if (p.sharpness >= 0) p.sharpness / 100f * 1.2f else p.sharpness / 100f * 0.7f))
        if (p.texture != 0) ops.add(DetailOp(1, textureRadius(w, h), p.texture / 100f * 0.9f))
        if (p.clarity != 0) ops.add(DetailOp(2, clarityRadius(w, h), p.clarity / 100f * 0.7f))
        return ops
    }

    fun detailMargin(w: Int, h: Int): Int = max(detailOps(w, h).maxOfOrNull { it.radius + 1 } ?: 0, if (params.denoise > 0) chromaRadius(w, h) + 1 else 0)

    // ------------------------------------------------------------------ LUT

    private fun applyLut(src: IntArray, so: Int, dst: IntArray, d0: Int, count: Int) {
        val sc = (N - 1) / 255f
        val dR = 3; val dG = N * 3; val dB = N * N * 3
        val lut = lut
        for (i in 0 until count) {
            val c = src[so + i]
            val r = ((c shr 16) and 255) * sc
            val g = ((c shr 8) and 255) * sc
            val b = (c and 255) * sc
            val r0 = min(r.toInt(), N - 2); val g0 = min(g.toInt(), N - 2); val b0 = min(b.toInt(), N - 2)
            val fr = r - r0; val fg = g - g0; val fb = b - b0
            val o = ((b0 * N + g0) * N + r0) * 3
            var res = (c ushr 24) shl 24
            for (ch in 0..2) {
                val i0 = o + ch
                val c00 = lut[i0] + (lut[i0 + dR] - lut[i0]) * fr
                val c10 = lut[i0 + dG] + (lut[i0 + dG + dR] - lut[i0 + dG]) * fr
                val c01 = lut[i0 + dB] + (lut[i0 + dB + dR] - lut[i0 + dB]) * fr
                val c11 = lut[i0 + dB + dG] + (lut[i0 + dB + dG + dR] - lut[i0 + dB + dG]) * fr
                val c0 = c00 + (c10 - c00) * fg
                val c1 = c01 + (c11 - c01) * fg
                val v = ((c0 + (c1 - c0) * fb) * 255f + 0.5f).toInt()
                res = res or ((if (v < 0) 0 else if (v > 255) 255 else v) shl (16 - 8 * ch))
            }
            dst[d0 + i] = res
        }
    }

    // ------------------------------------------------------------------ Glow

    /** Gom ảnh về bản nhỏ (<=320px) rồi tính aura/halo trên bản đã qua LUT. */
    class SmallAccum(private val imgW: Int, private val imgH: Int) {
        val sw: Int; val sh: Int
        private val sum: FloatArray; private val cnt: IntArray
        init {
            val long = max(imgW, imgH)
            val scale = min(1f, 320f / long)
            sw = max(1, (imgW * scale).roundToInt()); sh = max(1, (imgH * scale).roundToInt())
            sum = FloatArray(sw * sh * 3); cnt = IntArray(sw * sh)
        }
        fun addRows(px: IntArray, off: Int, rows: Int, y0: Int) {
            for (ry in 0 until rows) {
                val sy = min(sh - 1, (y0 + ry).toLong().times(sh).div(imgH).toInt())
                val row = off + ry * imgW
                for (x in 0 until imgW) {
                    val sx = min(sw - 1, (x.toLong() * sw / imgW).toInt())
                    val c = px[row + x]; val si = sy * sw + sx
                    sum[si * 3] += ((c shr 16) and 255).toFloat()
                    sum[si * 3 + 1] += ((c shr 8) and 255).toFloat()
                    sum[si * 3 + 2] += (c and 255).toFloat()
                    cnt[si]++
                }
            }
        }
        fun toInts(): IntArray = IntArray(sw * sh) {
            val n = max(1, cnt[it])
            (0xFF shl 24) or ((sum[it * 3] / n).roundToInt() shl 16) or ((sum[it * 3 + 1] / n).roundToInt() shl 8) or (sum[it * 3 + 2] / n).roundToInt()
        }
    }

    private fun blurF(src: FloatArray, w: Int, h: Int, r: Int, passes: Int): FloatArray {
        var a = src
        repeat(passes) {
            val t = FloatArray(a.size); val o = FloatArray(a.size)
            val k = 2 * r + 1
            for (y in 0 until h) for (c in 0..2) {
                var s = 0f
                for (d in -r..r) s += a[(y * w + d.coerceIn(0, w - 1)) * 3 + c]
                for (x in 0 until w) {
                    t[(y * w + x) * 3 + c] = s / k
                    s += a[(y * w + min(x + r + 1, w - 1)) * 3 + c] - a[(y * w + max(x - r, 0)) * 3 + c]
                }
            }
            for (x in 0 until w) for (c in 0..2) {
                var s = 0f
                for (d in -r..r) s += t[(d.coerceIn(0, h - 1) * w + x) * 3 + c]
                for (y in 0 until h) {
                    o[(y * w + x) * 3 + c] = s / k
                    s += t[(min(y + r + 1, h - 1) * w + x) * 3 + c] - t[(max(y - r, 0) * w + x) * 3 + c]
                }
            }
            a = o
        }
        return a
    }

    fun buildGlow(acc: SmallAccum): GlowMap? {
        if (!needGlow) return null
        val small = acc.toInts()
        val filtered = IntArray(small.size)
        applyLut(small, 0, filtered, 0, small.size)
        val sw = acc.sw; val sh = acc.sh
        val long = max(sw, sh)
        val rgb = FloatArray(sw * sh * 3)
        val hi = FloatArray(sw * sh * 3)
        for (i in 0 until sw * sh) {
            val c = filtered[i]
            val r = ((c shr 16) and 255) / 255f; val g = ((c shr 8) and 255) / 255f; val b = (c and 255) / 255f
            rgb[i * 3] = r; rgb[i * 3 + 1] = g; rgb[i * 3 + 2] = b
            val l = 0.2126f * r + 0.7152f * g + 0.0722f * b
            val m = ((l - 0.62f) / 0.38f).coerceIn(0f, 1f)
            val mm = m * m
            hi[i * 3] = r * mm; hi[i * 3 + 1] = g * mm; hi[i * 3 + 2] = b * mm
        }
        val aura = if (params.aura > 0) blurF(rgb, sw, sh, max(2, (long * 0.035f).roundToInt()), 2) else rgb
        val halo = if (params.halo > 0) blurF(hi, sw, sh, max(2, (long * 0.05f).roundToInt()), 2) else hi
        return GlowMap(sw, sh, aura, halo)
    }

    // ------------------------------------------------------------------ Dải ảnh

    private fun boxBlurLum(lum: IntArray, w: Int, h: Int, r: Int, tmp: IntArray, out: IntArray) {
        val k = 2 * r + 1
        parallelFor(h) { y ->
            val row = y * w
            var s = 0
            for (d in -r..r) s += lum[row + d.coerceIn(0, w - 1)]
            for (x in 0 until w) {
                tmp[row + x] = s / k
                s += lum[row + min(x + r + 1, w - 1)] - lum[row + max(x - r, 0)]
            }
        }
        val chunks = max(1, min(Runtime.getRuntime().availableProcessors(), w / 64))
        parallelFor(chunks) { ci ->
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

    /**
     * Xử lý một dải ảnh.
     * [src] gồm [inRows] hàng, trong đó [topMargin] hàng đầu (và phần dư cuối) chỉ để làm hàng xóm cho làm nét.
     * Trả về [outRows] hàng kết quả bắt đầu từ hàng toàn cục [y0].
     */
    fun processBand(
        src: IntArray, w: Int, inRows: Int, topMargin: Int, outRows: Int, y0: Int,
        imgW: Int, imgH: Int, glow: GlowMap?, intensity: Float,
    ): IntArray {
        val p = params
        val colored = IntArray(inRows * w)
        val lutChunks = max(1, inRows)
        parallelFor(min(lutChunks, 64)) { ci ->
            val a = inRows * ci / min(lutChunks, 64); val b = inRows * (ci + 1) / min(lutChunks, 64)
            applyLut(src, a * w, colored, a * w, (b - a) * w)
        }

        // giảm nhiễu MÀU: làm mịn hai kênh màu (R-L, B-L), giữ nguyên độ sáng => không mất chi tiết
        if (p.denoise > 0) {
            val nPx = colored.size
            val dr = IntArray(nPx); val db = IntArray(nPx); val lm = IntArray(nPx)
            parallelFor(min(inRows, 64)) { ci ->
                val a = inRows * ci / min(inRows, 64) * w; val b = inRows * (ci + 1) / min(inRows, 64) * w
                for (i in a until b) {
                    val c = colored[i]; val r = (c shr 16) and 255; val g = (c shr 8) and 255; val bl = c and 255
                    val l = (r * 54 + g * 183 + bl * 19) shr 8
                    lm[i] = l; dr[i] = r - l; db[i] = bl - l
                }
            }
            val tmpD = IntArray(nPx); val bdr = IntArray(nPx); val bdb = IntArray(nPx)
            val rad = chromaRadius(imgW, imgH)
            boxBlurLum(dr, w, inRows, rad, tmpD, bdr); boxBlurLum(db, w, inRows, rad, tmpD, bdb)
            val amt = p.denoise / 100f * 0.85f
            parallelFor(min(inRows, 64)) { ci ->
                val a = inRows * ci / min(inRows, 64) * w; val b = inRows * (ci + 1) / min(inRows, 64) * w
                for (i in a until b) {
                    val l = lm[i]
                    val r = (l + dr[i] + (bdr[i] - dr[i]) * amt).roundToInt().coerceIn(0, 255)
                    val bl = (l + db[i] + (bdb[i] - db[i]) * amt).roundToInt().coerceIn(0, 255)
                    val g = ((l * 256 - r * 54 - bl * 19) / 183).coerceIn(0, 255)
                    colored[i] = (colored[i] and (0xFF shl 24)) or (r shl 16) or (g shl 8) or bl
                }
            }
        }

        val ops = detailOps(imgW, imgH)
        var lum: IntArray? = null
        val blurs = ArrayList<IntArray>(ops.size)
        if (ops.isNotEmpty()) {
            val l = IntArray(inRows * w)
            parallelFor(min(inRows, 64)) { ci ->
                val a = inRows * ci / min(inRows, 64) * w; val b = inRows * (ci + 1) / min(inRows, 64) * w
                for (i in a until b) {
                    val c = colored[i]
                    l[i] = (((c shr 16) and 255) * 54 + ((c shr 8) and 255) * 183 + (c and 255) * 19) shr 8
                }
            }
            val tmp = IntArray(l.size)
            for (op in ops) { val bl = IntArray(l.size); boxBlurLum(l, w, inRows, op.radius, tmp, bl); blurs.add(bl) }
            lum = l
        }

        val out = IntArray(outRows * w)
        val auraW = floatArrayOf(0f, 0.35f, 0.70f)[p.aura.coerceIn(0, 2)]
        val haloW = floatArrayOf(0f, 0.55f, 1.0f)[p.halo.coerceIn(0, 2)]
        val grainAmp = floatArrayOf(0f, 0.025f, 0.045f, 0.075f)[p.grain.coerceIn(0, 3)] * 255f
        val cell = grainCell(imgW, imgH).toFloat()
        val vig = p.vignette / 100f
        val cx = (imgW - 1) / 2f; val cy = (imgH - 1) / 2f
        val noise = noise
        val doGlow = glow != null && (auraW > 0f || haloW > 0f)
        val chunks = min(outRows, 64)

        parallelFor(chunks) { ci ->
            val ra = outRows * ci / chunks; val rb = outRows * (ci + 1) / chunks
            for (ry in ra until rb) {
                val gy = y0 + ry
                val inRow = (ry + topMargin) * w
                // glow: hàng lấy mẫu
                var gy0 = 0; var gy1 = 0; var gfy = 0f
                if (doGlow) {
                    val fy = ((gy + 0.5f) * glow!!.h / imgH - 0.5f).coerceIn(0f, glow.h - 1f)
                    gy0 = fy.toInt(); gy1 = min(gy0 + 1, glow.h - 1); gfy = fy - gy0
                }
                val nv = gy / cell
                val niy = nv.toInt(); val nfy = nv - niy
                val ny0 = (niy % NOISE) * NOISE; val ny1 = ((niy + 1) % NOISE) * NOISE
                val dy = (gy - cy) / max(cy, 1f)
                for (x in 0 until w) {
                    val c = colored[inRow + x]
                    var r = ((c shr 16) and 255).toFloat()
                    var g = ((c shr 8) and 255).toFloat()
                    var b = (c and 255).toFloat()

                    if (doGlow) {
                        val gm = glow!!
                        val fx = ((x + 0.5f) * gm.w / imgW - 0.5f).coerceIn(0f, gm.w - 1f)
                        val gx0 = fx.toInt(); val gx1 = min(gx0 + 1, gm.w - 1); val gfx = fx - gx0
                        for (ch in 0..2) {
                            val cv = when (ch) { 0 -> r; 1 -> g; else -> b } / 255f
                            var res = cv
                            if (auraW > 0f) {
                                val a = bil(gm.aura, gm.w, gx0, gx1, gy0, gy1, gfx, gfy, ch)
                                val screen = 1f - (1f - cv) * (1f - a)
                                res += (screen - cv) * auraW
                            }
                            if (haloW > 0f) res += bil(gm.halo, gm.w, gx0, gx1, gy0, gy1, gfx, gfy, ch) * haloW
                            val v = res * 255f
                            when (ch) { 0 -> r = v; 1 -> g = v; else -> b = v }
                        }
                    }

                    if (ops.isNotEmpty()) {
                        val lv = lum!![inRow + x]
                        var add = 0f
                        for (j in ops.indices) {
                            val op = ops[j]
                            var d = (lv - blurs[j][inRow + x]).toFloat()
                            if (op.kind == 0 && op.amount > 0f) d = if (d > 1.5f) d - 1.5f else if (d < -1.5f) d + 1.5f else 0f
                            else if (op.kind == 2) { val m = lv / 127.5f - 1f; d *= (1f - m * m) }   // clarity tác động vùng giữa
                            add += d * op.amount
                        }
                        r += add; g += add; b += add
                    }

                    if (grainAmp > 0f) {
                        val nu = x / cell
                        val nix = nu.toInt(); val nfx = nu - nix
                        val x0 = nix % NOISE; val x1 = (nix + 1) % NOISE
                        val n0 = noise[ny0 + x0] + (noise[ny0 + x1] - noise[ny0 + x0]) * nfx
                        val n1 = noise[ny1 + x0] + (noise[ny1 + x1] - noise[ny1 + x0]) * nfx
                        val n = (n0 + (n1 - n0) * nfy) * 1.5f
                        val l = (0.2126f * r + 0.7152f * g + 0.0722f * b) / 255f
                        val mask = 1f - 0.7f * abs(2f * l - 1f)
                        val add = n * grainAmp * mask
                        r += add; g += add * 0.95f; b += add * 1.05f
                    }

                    if (vig != 0f) {
                        val dx = (x - cx) / max(cx, 1f)
                        val d2 = ((dx * dx + dy * dy) * 0.5f).coerceIn(0f, 1f)
                        val t = ((d2 - 0.25f) / 0.75f).coerceIn(0f, 1f)
                        val f = t * t * (3f - 2f * t)
                        if (vig > 0f) { val m = 1f - vig * 0.7f * f; r *= m; g *= m; b *= m }
                        else { val m = -vig * 0.6f * f; r += (255f - r) * m; g += (255f - g) * m; b += (255f - b) * m }
                    }

                    if (intensity < 0.999f) {
                        val o = src[inRow + x]
                        val or = ((o shr 16) and 255).toFloat(); val og = ((o shr 8) and 255).toFloat(); val ob = (o and 255).toFloat()
                        r = or + (r - or) * intensity; g = og + (g - og) * intensity; b = ob + (b - ob) * intensity
                    }

                    val ri = (r + 0.5f).toInt().coerceIn(0, 255)
                    val gi = (g + 0.5f).toInt().coerceIn(0, 255)
                    val bi = (b + 0.5f).toInt().coerceIn(0, 255)
                    out[ry * w + x] = (c and (0xFF shl 24)) or (ri shl 16) or (gi shl 8) or bi
                }
            }
        }
        return out
    }

    private fun bil(a: FloatArray, gw: Int, x0: Int, x1: Int, y0: Int, y1: Int, fx: Float, fy: Float, ch: Int): Float {
        val p00 = a[(y0 * gw + x0) * 3 + ch]; val p10 = a[(y0 * gw + x1) * 3 + ch]
        val p01 = a[(y1 * gw + x0) * 3 + ch]; val p11 = a[(y1 * gw + x1) * 3 + ch]
        val t = p00 + (p10 - p00) * fx; val bt = p01 + (p11 - p01) * fx
        return t + (bt - t) * fy
    }

    // ------------------------------------------------------------------ API

    /** Dùng cho preview/thumbnail: xử lý nguyên ảnh nhỏ trong một dải. */
    fun renderSmall(pixels: IntArray, w: Int, h: Int, intensity: Float): IntArray {
        val glow = if (needGlow) SmallAccum(w, h).also { it.addRows(pixels, 0, h, 0) }.let { buildGlow(it) } else null
        return processBand(pixels, w, h, 0, h, 0, w, h, glow, intensity)
    }

    /**
     * Áp filter trực tiếp lên bitmap gốc (mutable, ARGB_8888) theo từng dải hàng —
     * không resize, không nén trung gian => giữ nguyên độ phân giải & chi tiết.
     */
    fun applyInPlace(bmp: Bitmap, intensity: Float, onProgress: (Float) -> Unit = {}) {
        val w = bmp.width; val h = bmp.height
        val bandH = max(bandRows(w), detailMargin(w, h) * 2 + 8)
        val margin = detailMargin(w, h)

        var glow: GlowMap? = null
        if (needGlow) {
            val acc = SmallAccum(w, h)
            val buf = IntArray(bandH * w)
            var y = 0
            while (y < h) {
                val rows = min(bandH, h - y)
                bmp.getPixels(buf, 0, w, 0, y, w, rows)
                acc.addRows(buf, 0, rows, y)
                y += rows
            }
            glow = buildGlow(acc)
        }

        var prevTail: IntArray? = null  // `margin` hàng GỐC cuối của dải trước
        var y0 = 0
        while (y0 < h) {
            val rows = min(bandH, h - y0)
            val inRows = rows + 2 * margin
            val buf = IntArray(inRows * w)
            bmp.getPixels(buf, margin * w, w, 0, y0, w, rows)
            if (margin > 0) {
                // hàng đệm phía trên
                if (y0 > 0 && prevTail != null) System.arraycopy(prevTail, 0, buf, 0, margin * w)
                else for (m in 0 until margin) System.arraycopy(buf, margin * w, buf, m * w, w)
                // hàng đệm phía dưới
                val yb = y0 + rows
                for (m in 0 until margin) {
                    val dst = (margin + rows + m) * w
                    if (yb + m < h) bmp.getPixels(buf, dst, w, 0, yb + m, w, 1)
                    else System.arraycopy(buf, (margin + rows - 1) * w, buf, dst, w)
                }
                prevTail = IntArray(margin * w).also { System.arraycopy(buf, rows * w, it, 0, margin * w) }
            }
            val out = processBand(buf, w, inRows, margin, rows, y0, w, h, glow, intensity)
            bmp.setPixels(out, 0, w, 0, y0, w, rows)
            y0 += rows
            onProgress(y0.toFloat() / h)
        }
    }
}
