package com.leicalook.app.toon

import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.round
import kotlin.math.sqrt
import kotlin.math.tanh

/** Các phép xử lý ảnh trên mảng float phẳng (w*h), giá trị 0..1. */
object Fx {
    /** Làm mờ hộp bán kính r (biên kẹp), cộng dồn trượt nên chi phí không phụ thuộc r. */
    fun box(src: FloatArray, w: Int, h: Int, r: Int): FloatArray {
        if (r <= 0) return src.copyOf()
        val tmp = FloatArray(w * h); val out = FloatArray(w * h)
        val inv = 1f / (2 * r + 1)
        for (y in 0 until h) {
            val o = y * w
            var s = 0f
            for (k in -r..r) s += src[o + k.coerceIn(0, w - 1)]
            tmp[o] = s * inv
            for (x in 1 until w) {
                s += src[o + min(x + r, w - 1)] - src[o + max(x - r - 1, 0)]
                tmp[o + x] = s * inv
            }
        }
        val acc = FloatArray(w)
        for (k in -r..r) { val o = k.coerceIn(0, h - 1) * w; for (x in 0 until w) acc[x] += tmp[o + x] }
        for (x in 0 until w) out[x] = acc[x] * inv
        for (y in 1 until h) {
            val add = min(y + r, h - 1) * w; val sub = max(y - r - 1, 0) * w; val o = y * w
            for (x in 0 until w) { acc[x] += tmp[add + x] - tmp[sub + x]; out[o + x] = acc[x] * inv }
        }
        return out
    }

    /** Gauss xấp xỉ bằng 3 lần làm mờ hộp. */
    fun gauss(src: FloatArray, w: Int, h: Int, sigma: Float): FloatArray {
        if (sigma < 0.35f) return src.copyOf()
        val n = 3
        val wi = sqrt(12f * sigma * sigma / n + 1f)
        var wl = floor(wi).toInt(); if (wl % 2 == 0) wl--
        val wu = wl + 2
        val m = round((12f * sigma * sigma - n * wl * wl - 4f * n * wl - 3f * n) / (-4f * wl - 4f)).toInt()
        var cur = src
        for (i in 0 until n) cur = box(cur, w, h, ((if (i < m) wl else wu) - 1) / 2)
        return cur
    }

    /** Guided filter (hướng dẫn xám). */
    fun guided(guide: FloatArray, p: FloatArray, w: Int, h: Int, r: Int, eps: Float): FloatArray {
        val n = w * h
        val mI = box(guide, w, h, r); val mp = box(p, w, h, r)
        val ip = FloatArray(n) { guide[it] * p[it] }; val ii = FloatArray(n) { guide[it] * guide[it] }
        val mip = box(ip, w, h, r); val mii = box(ii, w, h, r)
        val a = FloatArray(n); val b = FloatArray(n)
        for (i in 0 until n) {
            val cov = mip[i] - mI[i] * mp[i]; val v = mii[i] - mI[i] * mI[i]
            a[i] = cov / (v + eps); b[i] = mp[i] - a[i] * mI[i]
        }
        val ma = box(a, w, h, r); val mb = box(b, w, h, r)
        return FloatArray(n) { ma[it] * guide[it] + mb[it] }
    }

    /** XDoG: nét viền mực. Trả 1 = giấy trắng, 0 = nét. */
    fun xdog(g: FloatArray, w: Int, h: Int, sigma: Float, k: Float, p: Float, eps: Float, phi: Float): FloatArray {
        val a = gauss(g, w, h, sigma); val b = gauss(g, w, h, sigma * k)
        return FloatArray(w * h) { val d = (1 + p) * a[it] - p * b[it]; if (d >= eps) 1f else 1f + tanh(phi * (d - eps)) }
    }

    fun luma(r: FloatArray, g: FloatArray, b: FloatArray): FloatArray = FloatArray(r.size) { 0.299f * r[it] + 0.587f * g[it] + 0.114f * b[it] }

    fun clamp01(v: Float) = if (v < 0f) 0f else if (v > 1f) 1f else v
    fun smooth(e0: Float, e1: Float, x: Float): Float { val t = clamp01((x - e0) / (e1 - e0)); return t * t * (3 - 2 * t) }

    /** Chấm bán sắc (halftone) theo toạ độ TOÀN ẢNH (các mảnh ghép khớp nhau). 1 = giấy, 0 = chấm. */
    fun halftone(g: Float, x: Float, y: Float, cell: Float, c: Float, s: Float): Float {
        val u = (x * c + y * s) / cell; val v = (-x * s + y * c) / cell
        val du = u - floor(u) - 0.5f; val dv = v - floor(v) - 0.5f
        val d = sqrt(du * du + dv * dv)
        val rad = sqrt(max(0f, 1f - g)) * 0.70f
        return ((d - rad) * cell * 1.2f + 0.5f).coerceIn(0f, 1f)
    }

    /** Lấy mẫu một mặt phẳng nhỏ (lw*lh) lên vùng (x0,y0,tw,th) của ảnh lớn fw*fh. cubic=Catmull-Rom. */
    fun resample(src: FloatArray, lw: Int, lh: Int, fw: Int, fh: Int, x0: Int, y0: Int, tw: Int, th: Int, cubic: Boolean): FloatArray {
        val out = FloatArray(tw * th)
        val sx = lw.toFloat() / fw; val sy = lh.toFloat() / fh
        for (y in 0 until th) {
            val v = ((y0 + y + 0.5f) * sy - 0.5f)
            val yi = floor(v).toInt(); val fy = v - yi
            for (x in 0 until tw) {
                val u = ((x0 + x + 0.5f) * sx - 0.5f)
                val xi = floor(u).toInt(); val fx = u - xi
                out[y * tw + x] = if (cubic) cub(src, lw, lh, xi, yi, fx, fy) else lin(src, lw, lh, xi, yi, fx, fy)
            }
        }
        return out
    }

    private fun at(s: FloatArray, w: Int, h: Int, x: Int, y: Int) = s[y.coerceIn(0, h - 1) * w + x.coerceIn(0, w - 1)]
    private fun lin(s: FloatArray, w: Int, h: Int, x: Int, y: Int, fx: Float, fy: Float): Float {
        val a = at(s, w, h, x, y); val b = at(s, w, h, x + 1, y); val c = at(s, w, h, x, y + 1); val d = at(s, w, h, x + 1, y + 1)
        return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy
    }
    private fun wt(t: Float, o: Int): Float {   // Catmull-Rom
        val a = if (o < 0) 0f else 0f; val x = kotlin.math.abs(t - o)
        return if (x < 1f) 1.5f * x * x * x - 2.5f * x * x + 1f else if (x < 2f) -0.5f * x * x * x + 2.5f * x * x - 4f * x + 2f else a
    }
    private fun cub(s: FloatArray, w: Int, h: Int, x: Int, y: Int, fx: Float, fy: Float): Float {
        var acc = 0f
        for (j in -1..2) {
            val wy = wt(fy, j); var row = 0f
            for (i in -1..2) row += at(s, w, h, x + i, y + j) * wt(fx, i)
            acc += row * wy
        }
        return acc
    }
}

/** Nhiễu giá trị tất định theo toạ độ toàn ảnh: cùng kết quả dù chia ảnh thành mảnh nào. */
object Noise {
    private fun hash(x: Int, y: Int, seed: Int): Float {
        var h = x * 374761393 + y * 668265263 + seed * 1274126177
        h = (h xor (h ushr 13)) * 1274126177
        h = h xor (h ushr 16)
        return (h and 0xFFFFFF) / 8388607.5f - 1f      // -1..1
    }

    /** Nhiễu trơn với ô lưới [cell] pixel; độ lệch chuẩn ~1. */
    fun value(x: Float, y: Float, cell: Float, seed: Int): Float {
        val u = x / cell; val v = y / cell
        val xi = floor(u).toInt(); val yi = floor(v).toInt()
        var fx = u - xi; var fy = v - yi
        fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy)
        val a = hash(xi, yi, seed); val b = hash(xi + 1, yi, seed); val c = hash(xi, yi + 1, seed); val d = hash(xi + 1, yi + 1, seed)
        return ((a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy) * 1.9f
    }
}
