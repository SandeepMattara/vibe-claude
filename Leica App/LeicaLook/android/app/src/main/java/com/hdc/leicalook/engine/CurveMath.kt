package com.hdc.leicalook.engine

import kotlin.math.sqrt

/** Nội suy đường cong đơn điệu (Fritsch–Carlson) — dùng chung cho engine và trình chỉnh đường cong. */
object CurveMath {
    /** [flat] = x0,y0,x1,y1,... (0..255). Trả về 256 giá trị 0..1; null nếu là đường thẳng/không hợp lệ. */
    fun table(flat: List<Int>): FloatArray? {
        if (flat.size < 4) return null
        val n = flat.size / 2
        val xs = FloatArray(n) { flat[it * 2].toFloat() }
        val ys = FloatArray(n) { flat[it * 2 + 1].toFloat() }
        val t = tangents(xs, ys)
        return FloatArray(256) { (evalAt(xs, ys, t, it.toFloat()) / 255f).coerceIn(0f, 1f) }
    }

    /** Giá trị y (0..255) của đường cong tại x (0..255). */
    fun eval(flat: List<Int>, x: Float): Float {
        if (flat.size < 4) return x
        val n = flat.size / 2
        val xs = FloatArray(n) { flat[it * 2].toFloat() }
        val ys = FloatArray(n) { flat[it * 2 + 1].toFloat() }
        return evalAt(xs, ys, tangents(xs, ys), x)
    }

    private fun tangents(xs: FloatArray, ys: FloatArray): FloatArray {
        val n = xs.size
        val d = FloatArray(n - 1) { (ys[it + 1] - ys[it]) / (xs[it + 1] - xs[it]).coerceAtLeast(1e-3f) }
        val t = FloatArray(n)
        t[0] = d[0]; t[n - 1] = d[n - 2]
        for (k in 1 until n - 1) t[k] = if (d[k - 1] * d[k] > 0f) (d[k - 1] + d[k]) / 2f else 0f
        for (k in 0 until n - 1) {
            if (d[k] == 0f) { t[k] = 0f; t[k + 1] = 0f; continue }
            val a = t[k] / d[k]; val b = t[k + 1] / d[k]
            val s = a * a + b * b
            if (s > 9f) { val tau = 3f / sqrt(s); t[k] = tau * a * d[k]; t[k + 1] = tau * b * d[k] }
        }
        return t
    }

    private fun evalAt(xs: FloatArray, ys: FloatArray, t: FloatArray, x: Float): Float {
        val n = xs.size
        if (x <= xs[0]) return ys[0]
        if (x >= xs[n - 1]) return ys[n - 1]
        var k = 0
        while (k < n - 2 && x > xs[k + 1]) k++
        val h = xs[k + 1] - xs[k]
        val u = (x - xs[k]) / h
        val u2 = u * u; val u3 = u2 * u
        return (2 * u3 - 3 * u2 + 1) * ys[k] + (u3 - 2 * u2 + u) * h * t[k] + (-2 * u3 + 3 * u2) * ys[k + 1] + (u3 - u2) * h * t[k + 1]
    }
}
