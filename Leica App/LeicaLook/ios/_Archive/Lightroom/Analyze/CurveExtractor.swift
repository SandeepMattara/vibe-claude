import Foundation
import CoreGraphics

/// Đọc đường cong điểm từ ảnh chụp ĐỒ THỊ đường cong của Lightroom (khung vuông có lưới).
/// Lần theo nét đường cong theo từng màu (trắng = RGB, đỏ, xanh lá, xanh dương) rồi rút gọn thành vài điểm.
enum CurveExtractor {
    struct Found { let channel: Int; let flat: [Int] }

    static func extract(_ src: CGImage) -> [Found] {
        guard let bmp = Bitmap(src, maxSide: 700) else { return [] }
        let w = bmp.w, h = bmp.h
        let aspect = Float(w) / Float(h)
        if aspect < 0.6 || aspect > 1.7 || w < 80 || h < 80 { return [] }
        let px = bmp.px

        // 1) khung đồ thị = vùng khác màu nền ở các góc ảnh
        let corners = [0, 0, w - 6, 0, 0, h - 6, w - 6, h - 6]
        var cl: [Int] = []
        for k in 0..<4 { for dy in 0..<6 { for dx in 0..<6 { cl.append(bmp.lum((corners[k * 2 + 1] + dy) * w + corners[k * 2] + dx)) } } }
        let cornerLum = cl.sorted()[cl.count / 2]
        var colFrac = [Float](repeating: 0, count: w), rowFrac = [Float](repeating: 0, count: h)
        for y in 0..<h { for x in 0..<w where abs(bmp.lum(y * w + x) - cornerLum) > 18 { colFrac[x] += 1 / Float(h); rowFrac[y] += 1 / Float(w) } }
        guard let left = (0..<w).first(where: { colFrac[$0] > 0.08 }),
              let right = (0..<w).reversed().first(where: { colFrac[$0] > 0.08 }),
              let top = (0..<h).first(where: { rowFrac[$0] > 0.08 }),
              let bottom = (0..<h).reversed().first(where: { rowFrac[$0] > 0.08 }) else { return [] }
        let bw = right - left, bh = bottom - top
        if bw < 60 || bh < 60 || Float(abs(bw - bh)) > 0.35 * Float(max(bw, bh)) { return [] }

        var hist = [Int](repeating: 0, count: 256)
        for y in top...bottom { for x in left...right { hist[bmp.lum(y * w + x)] += 1 } }
        var acc = 0, bgLum = 0
        for i in 0...255 { acc += hist[i]; if acc >= (bw + 1) * (bh + 1) / 2 { bgLum = i; break } }

        func matches(_ c: UInt32, _ ch: Int) -> Bool {
            let hsv = colorToHSV(c)
            let cr = Int((c >> 16) & 255), cg = Int((c >> 8) & 255), cb = Int(c & 255)
            let l = (cr * 54 + cg * 183 + cb * 19) >> 8
            switch ch {
            case 0: return l > bgLum + 100 && hsv.s < 0.25
            case 1: return hsv.v > 0.55 && hsv.s > 0.55 && (hsv.h < 18 || hsv.h > 342)
            case 2: return hsv.v > 0.45 && hsv.s > 0.5 && hsv.h >= 80 && hsv.h <= 165
            default: return hsv.v > 0.55 && hsv.s > 0.5 && hsv.h >= 195 && hsv.h <= 265
            }
        }

        var out: [Found] = []
        for ch in 0...3 {
            let samples = 28
            var pts: [(Float, Float)] = []
            var prevY: Float = -1
            for i in 0..<samples {
                let xs = left + Int(((0.03 + 0.94 * Float(i) / Float(samples - 1)) * Float(bw)).rounded())
                var ys: [Int] = []
                for dx in -1...1 { for y in (top + 2)...(bottom - 2) {
                    let xx = min(max(xs + dx, 0), w - 1)
                    if matches(px[y * w + xx], ch) { ys.append(y) }
                } }
                if ys.isEmpty { continue }
                let y = Float(ys.sorted()[ys.count / 2])
                if prevY >= 0 && abs(y - prevY) > 0.35 * Float(bh) { continue }   // không liền mạch -> bỏ mẫu
                prevY = y
                pts.append((Float(xs - left) * 255 / Float(bw), (1 - (y - Float(top)) / Float(bh)) * 255))
            }
            if Float(pts.count) < Float(samples) * 0.8 { continue }
            func ext(_ a: (Float, Float), _ b: (Float, Float), _ x: Float) -> Float {
                abs(b.0 - a.0) < 1e-3 ? a.1 : min(max(a.1 + (b.1 - a.1) * (x - a.0) / (b.0 - a.0), 0), 255)
            }
            var full: [(Float, Float)] = [(0, ext(pts[0], pts[1], 0))]
            full += pts
            full.append((255, ext(pts[pts.count - 2], pts[pts.count - 1], 255)))
            if full.allSatisfy({ abs($0.1 - $0.0) < 10 }) { continue }       // gần như đường thẳng
            let simp = Array(douglasPeucker(full, 6).prefix(16))
            out.append(Found(channel: ch, flat: simp.flatMap { [min(max(Int($0.0.rounded()), 0), 255), min(max(Int($0.1.rounded()), 0), 255)] }))
        }
        return out
    }

    private static func douglasPeucker(_ pts: [(Float, Float)], _ eps: Float) -> [(Float, Float)] {
        if pts.count < 3 { return pts }
        let a = pts.first!, b = pts.last!
        var maxD: Float = 0, idx = 0
        let dx = b.0 - a.0, dy = b.1 - a.1
        let len = max((dx * dx + dy * dy).squareRoot(), 1e-3)
        for i in 1..<(pts.count - 1) {
            let d = abs(dy * (pts[i].0 - a.0) - dx * (pts[i].1 - a.1)) / len
            if d > maxD { maxD = d; idx = i }
        }
        if maxD > eps {
            return Array(douglasPeucker(Array(pts[0...idx]), eps).dropLast()) + douglasPeucker(Array(pts[idx...]), eps)
        }
        return [a, b]
    }
}
