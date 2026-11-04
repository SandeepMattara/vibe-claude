package com.hdc.leicalook.engine

import com.hdc.leicalook.model.Base
import com.hdc.leicalook.model.FilterParams
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin

/**
 * Chuyển toàn bộ phần "màu" của filter (không phụ thuộc vị trí điểm ảnh) thành 3D LUT.
 * Dùng chung cho preview và ảnh gốc độ phân giải cao => kết quả giống hệt nhau.
 */
object ColorLut {
    const val N = 40

    private class BaseLook(
        val k: Float, val sat: Float, val lift: Float, val shoulder: Float,
        val gr: Float = 1f, val gg: Float = 1f, val gb: Float = 1f, val gamma: Float = 1f,
    )

    private fun look(base: Int) = when (base) {
        Base.REFINED -> BaseLook(0.12f, 1.03f, 0f, 0f)
        Base.POSITIVE -> BaseLook(0.24f, 1.12f, 0f, 0f)
        Base.NEGATIVE -> BaseLook(-0.10f, 0.94f, 0.025f, 0.05f)
        Base.TEXTURED -> BaseLook(0.32f, 0.95f, 0f, 0f)
        Base.SUNLIT -> BaseLook(0.06f, 1.08f, 0f, 0f, 1.035f, 1f, 0.955f, 0.92f)
        Base.RICH -> BaseLook(0.20f, 1.30f, 0f, 0f)
        else -> BaseLook(0f, 1f, 0f, 0f)
    }

    // Trọng số kênh khi chuyển đen trắng với bộ lọc màu (vàng/cam/đỏ/xanh lá/xanh dương)
    private val bwMix = arrayOf(
        floatArrayOf(0.30f, 0.59f, 0.11f),
        floatArrayOf(0.45f, 0.48f, 0.07f),
        floatArrayOf(0.62f, 0.36f, 0.02f),
        floatArrayOf(0.85f, 0.18f, -0.03f),
        floatArrayOf(0.12f, 0.78f, 0.10f),
        floatArrayOf(0.05f, 0.22f, 0.73f),
    )

    private fun lin(c: Float) = if (c <= 0.04045f) c / 12.92f else ((c + 0.055f) / 1.055f).pow(2.4f)
    private fun gam(c: Float): Float {
        val x = c.coerceIn(0f, 1f)
        return if (x <= 0.0031308f) x * 12.92f else 1.055f * x.pow(1f / 2.4f) - 0.055f
    }
    private fun curve(x: Float, k: Float): Float {
        val c = x.coerceIn(0f, 1f)
        val s = c * c * (3f - 2f * c)
        return c + k.coerceIn(-0.95f, 0.95f) * (s - c)
    }
    private fun c01(x: Float) = if (x < 0f) 0f else if (x > 1f) 1f else x

    private fun hueRgb(h: Float): FloatArray {
        val hh = (h % 360f) / 60f
        val f = hh - hh.toInt()
        val q = 1f - f
        return when (hh.toInt() % 6) {
            0 -> floatArrayOf(1f, f, 0f); 1 -> floatArrayOf(q, 1f, 0f); 2 -> floatArrayOf(0f, 1f, f)
            3 -> floatArrayOf(0f, q, 1f); 4 -> floatArrayOf(f, 0f, 1f); else -> floatArrayOf(1f, 0f, q)
        }
    }

    fun build(p: FilterParams): FloatArray {
        val out = FloatArray(N * N * N * 3)
        val bl = look(p.base)
        val bw = p.isBw
        val ev = 2f.pow(p.exposure / 10f)
        val w = p.warmth / 100f
        val wbR = 1f + 0.22f * w
        val wbB = 1f - 0.30f * w
        val wbG = 1f - 0.15f * (p.tint / 100f)
        // profile kiểu Adobe (xấp xỉ): (độ tương phản thêm, hệ số bão hòa)
        val prof = when (p.profile) {
            1 -> 0.12f to 1.08f; 2 -> 0.22f to 1.25f; 3 -> -0.04f to 0.94f; 4 -> 0.16f to 1.18f; 5 -> -0.12f to 0.94f
            else -> 0f to 1f
        }
        val kTone = bl.k + prof.first + p.tone / 100f * 0.85f
        val fade = p.fade / 100f * 0.12f
        val shK = p.shadows / 100f * 0.30f
        val hiK = p.highlights / 100f * (if (p.highlights < 0) 0.22f else 0.20f)
        val cl = p.color / 100f
        val satBase = bl.sat * prof.second
        val ang = Math.toRadians(p.hue / 100.0 * 22.0)
        val cosA = cos(ang).toFloat(); val sinA = sin(ang).toFloat()
        val aw = floatArrayOf(0f, 0.15f, 0.30f)[p.warmBoost.coerceIn(0, 2)]
        val ac = floatArrayOf(0f, 0.15f, 0.30f)[p.coolBoost.coerceIn(0, 2)]
        val split = p.splitAmount / 100f
        val shTint = hueRgb(p.shadowHue.toFloat())
        val hiTint = hueRgb(p.highlightHue.toFloat())
        val sepia = p.sepia / 100f
        val mix = bwMix[p.bwFilter.coerceIn(0, 5)]
        val mixSum = mix.sum()
        val inv = 1f / (N - 1)
        val whitesK = p.whites / 100f * 0.18f
        val blacksK = p.blacks / 100f * 0.14f
        val vib = p.vibrance / 100f
        val sat2 = p.saturation / 100f
        val useHsl = p.hasHsl
        // --- Calibration: đổi 3 màu cơ bản (primaries) -> ma trận 3x3
        val useCal = p.hasCal
        fun primary(base: FloatArray, hDeg: Float, sSh: Float): FloatArray {
            val y = 0.299f * base[0] + 0.587f * base[1] + 0.114f * base[2]
            val i = 0.596f * base[0] - 0.274f * base[1] - 0.322f * base[2]
            val q = 0.211f * base[0] - 0.523f * base[1] + 0.312f * base[2]
            val a = Math.toRadians(hDeg.toDouble()); val ca = cos(a).toFloat(); val sa = sin(a).toFloat()
            val i2 = i * ca - q * sa; val q2 = i * sa + q * ca
            val v = floatArrayOf(y + 0.956f * i2 + 0.621f * q2, y - 0.272f * i2 - 0.647f * q2, y - 1.106f * i2 + 1.703f * q2)
            val l = 0.2126f * v[0] + 0.7152f * v[1] + 0.0722f * v[2]
            return floatArrayOf(l + (v[0] - l) * (1f + sSh), l + (v[1] - l) * (1f + sSh), l + (v[2] - l) * (1f + sSh))
        }
        val calTint = p.cal[0] / 100f
        val pr = primary(floatArrayOf(1f, 0f, 0f), p.cal[1] / 100f * 35f, p.cal[2] / 100f * 0.6f)
        val pg = primary(floatArrayOf(0f, 1f, 0f), p.cal[3] / 100f * 35f, p.cal[4] / 100f * 0.6f)
        val pb = primary(floatArrayOf(0f, 0f, 1f), p.cal[5] / 100f * 35f, p.cal[6] / 100f * 0.6f)
        // --- đường cong điểm
        val cvM = CurveMath.table(p.curves[0]); val cvR = CurveMath.table(p.curves[1])
        val cvG = CurveMath.table(p.curves[2]); val cvB = CurveMath.table(p.curves[3])
        val useCurves = cvM != null || cvR != null || cvG != null || cvB != null
        fun lk(t: FloatArray?, v: Float): Float {
            if (t == null) return v
            val f = v.coerceIn(0f, 1f) * 255f
            val i0 = min(f.toInt(), 254)
            return t[i0] + (t[i0 + 1] - t[i0]) * (f - i0)
        }
        // --- Color Grading 4 vùng
        val useCg = p.hasCg
        val cgCol = Array(4) { z -> hueRgb(p.cg[z * 3].toFloat()) }
        val cgLum = FloatArray(4) { z -> 0.2126f * cgCol[z][0] + 0.7152f * cgCol[z][1] + 0.0722f * cgCol[z][2] }
        val cgPivot = 0.5f - p.cgBalance / 100f * 0.25f
        val cgWidth = 0.12f + 0.38f * p.cgBlend / 100f
        val dz = p.dehaze / 100f
        val hslCenters = floatArrayOf(0f, 30f, 60f, 120f, 180f, 240f, 275f, 320f)

        var idx = 0
        for (bi in 0 until N) for (gi in 0 until N) for (ri in 0 until N) {
            var r = ri * inv; var g = gi * inv; var b = bi * inv

            // --- phơi sáng + cân bằng trắng trong không gian tuyến tính
            r = gam(lin(r) * ev * wbR); g = gam(lin(g) * ev * wbG); b = gam(lin(b) * ev * wbB)

            if (useCal) {
                val nr = r * pr[0] + g * pg[0] + b * pb[0]
                val ng = r * pr[1] + g * pg[1] + b * pb[1]
                val nb = r * pr[2] + g * pg[2] + b * pb[2]
                r = c01(nr); g = c01(ng); b = c01(nb)
                if (calTint != 0f) { val lt = 0.2126f * r + 0.7152f * g + 0.0722f * b; g = c01(g - calTint * 0.10f * (1f - lt) * (1f - lt)) }
            }

            if (bw) {
                val l = c01((mix[0] * r + mix[1] * g + mix[2] * b) / mixSum)
                r = l; g = l; b = l
            }

            // --- base look
            if (bl.gamma != 1f) { r = r.pow(bl.gamma); g = g.pow(bl.gamma); b = b.pow(bl.gamma) }
            r = c01(r * bl.gr); g = c01(g * bl.gg); b = c01(b * bl.gb)
            if (bl.lift > 0f) { r = bl.lift + r * (1f - bl.lift); g = bl.lift + g * (1f - bl.lift); b = bl.lift + b * (1f - bl.lift) }
            if (bl.shoulder > 0f) {
                r *= 1f - bl.shoulder * r * r; g *= 1f - bl.shoulder * g * g; b *= 1f - bl.shoulder * b * b
            }

            // --- vùng tối / vùng sáng
            var l = 0.2126f * r + 0.7152f * g + 0.0722f * b
            val dsh = shK * (1f - l) * (1f - l)
            val dhi = hiK * l * l
            r += dsh + dhi; g += dsh + dhi; b += dsh + dhi

            // --- tone (đường cong S) + fade
            r = curve(r, kTone); g = curve(g, kTone); b = curve(b, kTone)
            if (fade > 0f) { r = fade + r * (1f - fade); g = fade + g * (1f - fade); b = fade + b * (1f - fade) }

            // --- whites / blacks (điểm trắng, điểm đen)
            if (whitesK != 0f || blacksK != 0f) {
                r += whitesK * r * r * r + blacksK * (1f - r) * (1f - r) * (1f - r)
                g += whitesK * g * g * g + blacksK * (1f - g) * (1f - g) * (1f - g)
                b += whitesK * b * b * b + blacksK * (1f - b) * (1f - b) * (1f - b)
            }

            // --- dehaze: bỏ/thêm lớp sương mù (airlight)
            if (dz != 0f) {
                val air = 0.92f; val dd = kotlin.math.abs(dz) * 0.36f
                if (dz > 0f) { r = c01((r - air * dd) / (1f - dd)); g = c01((g - air * dd) / (1f - dd)); b = c01((b - air * dd) / (1f - dd)) }
                else { r = r * (1f - dd) + air * dd; g = g * (1f - dd) + air * dd; b = b * (1f - dd) + air * dd }
                if (!bw) {
                    val ld = 0.2126f * r + 0.7152f * g + 0.0722f * b
                    val sd = 1f + dz * 0.30f
                    r = ld + (r - ld) * sd; g = ld + (g - ld) * sd; b = ld + (b - ld) * sd
                }
            }

            // --- đường cong điểm (RGB rồi từng kênh)
            if (useCurves) {
                r = lk(cvR, lk(cvM, r)); g = lk(cvG, lk(cvM, g)); b = lk(cvB, lk(cvM, b))
            }

            if (!bw) {
                l = 0.2126f * r + 0.7152f * g + 0.0722f * b
                // --- độ rực (vibrance khi tăng)
                val chroma = max(r, max(g, b)) - min(r, min(g, b))
                var s = satBase * (if (cl >= 0f) 1f + 0.8f * cl * (1f - 0.5f * chroma) else 1f + cl)
                if (s < 0f) s = 0f
                r = l + (r - l) * s; g = l + (g - l) * s; b = l + (b - l) * s

                // --- vibrance / saturation kiểu Lightroom
                if (vib != 0f || sat2 != 0f) {
                    l = 0.2126f * r + 0.7152f * g + 0.0722f * b
                    val ch2 = max(r, max(g, b)) - min(r, min(g, b))
                    var s2 = if (sat2 >= 0f) 1f + sat2 else 1f + sat2
                    s2 *= if (vib >= 0f) 1f + vib * 0.9f * (1f - ch2) else 1f + vib * (0.5f + 0.5f * (1f - ch2))
                    if (s2 < 0f) s2 = 0f
                    r = l + (r - l) * s2; g = l + (g - l) * s2; b = l + (b - l) * s2
                }

                // --- lệch sắc độ (xoay trong YIQ)
                if (p.hue != 0) {
                    val y = 0.299f * r + 0.587f * g + 0.114f * b
                    val i = 0.596f * r - 0.274f * g - 0.322f * b
                    val q = 0.211f * r - 0.523f * g + 0.312f * b
                    val i2 = i * cosA - q * sinA
                    val q2 = i * sinA + q * cosA
                    r = y + 0.956f * i2 + 0.621f * q2
                    g = y - 0.272f * i2 - 0.647f * q2
                    b = y - 1.106f * i2 + 1.703f * q2
                }

                // --- bộ pha màu HSL theo từng màu
                if (useHsl) {
                    val rr = c01(r); val gg = c01(g); val bb = c01(b)
                    val mx = max(rr, max(gg, bb)); val mn = min(rr, min(gg, bb)); val d = mx - mn
                    if (d > 1e-4f) {
                        var h = when (mx) {
                            rr -> ((gg - bb) / d) % 6f
                            gg -> (bb - rr) / d + 2f
                            else -> (rr - gg) / d + 4f
                        } * 60f
                        if (h < 0f) h += 360f
                        val sHsv = d / mx
                        var dh = 0f; var ds = 0f; var dl = 0f
                        for (k in 0 until 8) {
                            var diff = kotlin.math.abs(h - hslCenters[k]); if (diff > 180f) diff = 360f - diff
                            val w = (1f - diff / 50f).coerceIn(0f, 1f)
                            if (w > 0f) {
                                dh += w * p.hsl[k * 3] / 100f * 30f
                                ds += w * p.hsl[k * 3 + 1] / 100f
                                dl += w * p.hsl[k * 3 + 2] / 100f
                            }
                        }
                        var h2 = (h + dh) % 360f; if (h2 < 0f) h2 += 360f
                        val s3 = (sHsv * (1f + ds)).coerceIn(0f, 1f)
                        var v3 = mx
                        v3 = if (dl >= 0f) v3 + (1f - v3) * dl * 0.5f * sHsv else v3 + v3 * dl * 0.6f * sHsv
                        v3 = c01(v3)
                        val hh = h2 / 60f; val f = hh - hh.toInt(); val q = v3 * (1f - s3); val pp = v3 * (1f - s3 * f); val tt = v3 * (1f - s3 * (1f - f))
                        when (hh.toInt() % 6) {
                            0 -> { r = v3; g = tt; b = q }; 1 -> { r = pp; g = v3; b = q }; 2 -> { r = q; g = v3; b = tt }
                            3 -> { r = q; g = pp; b = v3 }; 4 -> { r = tt; g = q; b = v3 }; else -> { r = v3; g = q; b = pp }
                        }
                    }
                }

                // --- warm boost / cool boost
                if (aw > 0f || ac > 0f) {
                    val ww = c01((r - b) * 2.5f); val wc = c01((b - r) * 2.5f)
                    val sb = 1f + aw * ww * 1.2f + ac * wc * 1.2f
                    l = 0.2126f * r + 0.7152f * g + 0.0722f * b
                    r = l + (r - l) * sb; g = l + (g - l) * sb; b = l + (b - l) * sb
                    r += aw * ww * 0.07f - ac * wc * 0.04f
                    b += -aw * ww * 0.07f + ac * wc * 0.08f
                }
            }

            // --- Color Grading (vùng tối / giữa / sáng / toàn cục)
            if (useCg) {
                val lg = c01(0.2126f * r + 0.7152f * g + 0.0722f * b)
                val x = ((lg - (cgPivot - cgWidth)) / (2f * cgWidth)).coerceIn(0f, 1f)
                val wz = floatArrayOf((1f - x) * (1f - x), 4f * x * (1f - x), x * x, 1f)
                for (z in 0 until 4) {
                    val sat = p.cg[z * 3 + 1] / 100f; val lum = p.cg[z * 3 + 2] / 100f; val w = wz[z]
                    if (sat > 0f) {
                        val k2 = sat * 0.35f * w
                        r += (cgCol[z][0] - cgLum[z]) * k2; g += (cgCol[z][1] - cgLum[z]) * k2; b += (cgCol[z][2] - cgLum[z]) * k2
                    }
                    if (lum != 0f) { val d = lum * 0.15f * w; r += d; g += d; b += d }
                }
            }

            // --- split toning
            if (split > 0f) {
                l = c01(0.2126f * r + 0.7152f * g + 0.0722f * b)
                val ws = (1f - l) * (1f - l) * split * 0.20f
                val wh = l * l * split * 0.20f
                r += (shTint[0] - 0.5f) * ws + (hiTint[0] - 0.5f) * wh
                g += (shTint[1] - 0.5f) * ws + (hiTint[1] - 0.5f) * wh
                b += (shTint[2] - 0.5f) * ws + (hiTint[2] - 0.5f) * wh
            }

            // --- sepia
            if (sepia > 0f) {
                l = c01(0.299f * r + 0.587f * g + 0.114f * b)
                val sr = c01(l * 1.07f + 0.02f); val sg = c01(l * 0.88f); val sb2 = c01(l * 0.62f)
                r += (sr - r) * sepia; g += (sg - g) * sepia; b += (sb2 - b) * sepia
            }

            out[idx++] = c01(r); out[idx++] = c01(g); out[idx++] = c01(b)
        }
        return out
    }
}
