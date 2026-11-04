import Foundation
import CoreGraphics

/// Điểm ảnh RGBA dạng mảng + tiện ích màu dùng cho các bộ phân tích (OCR Lightroom, đồ thị đường cong, QR).
struct Bitmap {
    let w: Int, h: Int
    var px: [UInt32]            // 0xAARRGGBB

    init?(_ cg: CGImage, maxSide: Int = 0, minUpscaleTo: Int = 0) {
        var w = cg.width, h = cg.height
        let long = max(w, h)
        var k: Double = 1
        if maxSide > 0 && long > maxSide { k = Double(maxSide) / Double(long) }
        else if minUpscaleTo > 0 && long < 1400 { k = min(4, Double(minUpscaleTo) / Double(long)); if k < 1.05 { k = 1 } }
        w = max(1, Int((Double(w) * k).rounded())); h = max(1, Int((Double(h) * k).rounded()))
        let buf = Buf<UInt32>(w * h, zero: 0)
        var out: [UInt32]? = nil
        withExtendedLifetime(buf) {
            guard let ctx = CGContext(data: buf.p, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: PhotoIO.srgb, bitmapInfo: PhotoIO.bitmapInfo) else { return }
            ctx.interpolationQuality = .high
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            for i in 0..<(w * h) { buf.p[i] |= 0xFF00_0000 }
            out = Array(UnsafeBufferPointer(start: buf.p, count: w * h))
        }
        guard let px = out else { return nil }
        self.w = w; self.h = h
        self.px = px
    }

    func cgImage() -> CGImage? { PhotoIO.cgImage(px, w, h) }
    @inline(__always) func lum(_ i: Int) -> Int {
        let c = px[i]
        let r = Int((c >> 16) & 255), g = Int((c >> 8) & 255), b = Int(c & 255)
        return (r * 54 + g * 183 + b * 19) >> 8
    }
}

/// RGB (0..255 ARGB) -> HSV với H 0..360, S/V 0..1 (giống android.graphics.Color.colorToHSV).
func colorToHSV(_ c: UInt32) -> (h: Float, s: Float, v: Float) {
    let r = Float((c >> 16) & 255) / 255, g = Float((c >> 8) & 255) / 255, b = Float(c & 255) / 255
    let mx = max(r, g, b), mn = min(r, g, b), d = mx - mn
    var h: Float = 0
    if d > 0 {
        if mx == r { h = ((g - b) / d).truncatingRemainder(dividingBy: 6) }
        else if mx == g { h = (b - r) / d + 2 }
        else { h = (r - g) / d + 4 }
        h *= 60; if h < 0 { h += 360 }
    }
    return (h, mx == 0 ? 0 : d / mx, mx)
}
