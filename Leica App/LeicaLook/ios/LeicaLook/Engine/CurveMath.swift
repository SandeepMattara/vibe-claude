import Foundation

/// Nội suy đường cong đơn điệu (Fritsch–Carlson) — dùng chung cho engine và trình chỉnh đường cong.
enum CurveMath {
    /// [flat] = x0,y0,x1,y1,... (0..255). Trả về 256 giá trị 0..1; nil nếu là đường thẳng/không hợp lệ.
    static func table(_ flat: [Int]) -> [Float]? {
        if flat.count < 4 { return nil }
        let n = flat.count / 2
        let xs = (0..<n).map { Float(flat[$0 * 2]) }
        let ys = (0..<n).map { Float(flat[$0 * 2 + 1]) }
        let t = tangents(xs, ys)
        return (0..<256).map { min(max(evalAt(xs, ys, t, Float($0)) / 255, 0), 1) }
    }

    /// Giá trị y (0..255) của đường cong tại x (0..255).
    static func eval(_ flat: [Int], _ x: Float) -> Float {
        if flat.count < 4 { return x }
        let n = flat.count / 2
        let xs = (0..<n).map { Float(flat[$0 * 2]) }
        let ys = (0..<n).map { Float(flat[$0 * 2 + 1]) }
        return evalAt(xs, ys, tangents(xs, ys), x)
    }

    private static func tangents(_ xs: [Float], _ ys: [Float]) -> [Float] {
        let n = xs.count
        var d = [Float](repeating: 0, count: n - 1)
        for i in 0..<(n - 1) { let dx: Float = max(xs[i + 1] - xs[i], 1e-3); d[i] = (ys[i + 1] - ys[i]) / dx }
        var t = [Float](repeating: 0, count: n)
        t[0] = d[0]; t[n - 1] = d[n - 2]
        if n > 2 { for k in 1..<(n - 1) { t[k] = d[k - 1] * d[k] > 0 ? (d[k - 1] + d[k]) / 2 : 0 } }
        for k in 0..<(n - 1) {
            if d[k] == 0 { t[k] = 0; t[k + 1] = 0; continue }
            let a = t[k] / d[k], b = t[k + 1] / d[k]
            let s = a * a + b * b
            if s > 9 { let tau: Float = 3 / s.squareRoot(); t[k] = tau * a * d[k]; t[k + 1] = tau * b * d[k] }
        }
        return t
    }

    private static func evalAt(_ xs: [Float], _ ys: [Float], _ t: [Float], _ x: Float) -> Float {
        let n = xs.count
        if x <= xs[0] { return ys[0] }
        if x >= xs[n - 1] { return ys[n - 1] }
        var k = 0
        while k < n - 2 && x > xs[k + 1] { k += 1 }
        let h = xs[k + 1] - xs[k]
        let u = (x - xs[k]) / h
        let u2 = u * u, u3 = u2 * u
        return (2 * u3 - 3 * u2 + 1) * ys[k] + (u3 - 2 * u2 + u) * h * t[k] + (-2 * u3 + 3 * u2) * ys[k + 1] + (u3 - u2) * h * t[k + 1]
    }
}
