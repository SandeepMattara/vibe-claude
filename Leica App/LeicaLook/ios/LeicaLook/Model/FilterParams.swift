import Foundation

/// Các "nền" (Base) của vivo. Số id trùng với mã vivo để import mã/QR vivo chính xác.
enum Base {
    static let bw = 1, textured = 3, refined = 4, negative = 5, sunlit = 6, positive = 7, rich = 8, natural = 10
    static let all: [(id: Int, name: String)] = [
        (natural, "Natural"), (refined, "Refined"), (positive, "Positive"), (negative, "Negative"),
        (textured, "Textured"), (sunlit, "Sunlit"), (rich, "Rich"), (bw, "B/W"),
    ]
    static func label(_ id: Int) -> String { all.first { $0.id == id }?.name ?? "Natural" }
    static func isKnown(_ id: Int) -> Bool { all.contains { $0.id == id } }
}

let LEVEL3 = ["Off", "Low", "High"]
let LEVEL4 = ["Off", "Low", "Medium", "High"]
var HSL_COLORS: [String] { ["Đỏ", "Cam", "Vàng", "Xanh lá", "Aqua", "Xanh dương", "Tím", "Hồng"].map(L) }
var BW_FILTERS: [String] { ["Không", "Vàng", "Cam", "Đỏ", "Xanh lá", "Xanh dương"].map(L) }
var CG_ZONES: [String] { ["Vùng tối", "Vùng giữa", "Vùng sáng", "Toàn cục"].map(L) }
var CURVE_NAMES: [String] { ["RGB", "Đỏ", "Xanh lá", "Xanh dương"].map(L) }
/// Profile kiểu Adobe (xấp xỉ).
var PROFILES: [String] { ["Adobe Chuẩn", "Adobe Color", "Adobe Vivid", "Adobe Portrait", "Adobe Landscape", "Adobe Neutral"].map(L) }

private func clamp(_ v: Int, _ lo: Int, _ hi: Int) -> Int { min(max(v, lo), hi) }
private func wrap360(_ v: Int) -> Int { ((v % 360) + 360) % 360 }

/// Bộ thông số filter. 15 thông số đầu trùng với thẻ vivo X300; phần sau là mở rộng của app.
struct FilterParams: Equatable {
    static let hslSize = 24, coreSize = 22, cgSize = 12, calSize = 7, maxCurvePoints = 16
    static let curvesAt = coreSize + 4 + hslSize + 3 + cgSize + 4 + calSize   // 76
    static let size = curvesAt + 4 * (1 + 2 * maxCurvePoints)
    static let basicSize = 15

    var base = Base.natural
    var tone = 0, color = 0, exposure = 0, aura = 0, halo = 0, grain = 0
    var warmth = 0, hue = 0, highlights = 0, shadows = 0, warmBoost = 0, coolBoost = 0
    var sharpness = 0, vignette = 0
    var tint = 0, fade = 0, splitAmount = 0, shadowHue = 210, highlightHue = 40
    var bwFilter = 0, sepia = 0
    var whites = 0, blacks = 0, vibrance = 0, saturation = 0
    var hsl = [Int](repeating: 0, count: FilterParams.hslSize)
    var dehaze = 0, clarity = 0, texture = 0
    var cg = [Int](repeating: 0, count: FilterParams.cgSize)
    var cgBlend = 50, cgBalance = 0
    var profile = 0, denoise = 0
    var cal = [Int](repeating: 0, count: FilterParams.calSize)
    var curves: [[Int]] = [[], [], [], []]

    var hasHsl: Bool { hsl.contains { $0 != 0 } }
    var hasCg: Bool { cg.contains { $0 != 0 } }
    var hasCal: Bool { cal.contains { $0 != 0 } }
    var hasCurves: Bool { curves.contains { $0.count >= 4 } }
    var isBw: Bool { base == Base.bw }

    /// Ép mọi giá trị về khoảng hợp lệ — dùng cho mọi dữ liệu từ bên ngoài (QR, file JSON).
    func sanitized() -> FilterParams {
        var p = self
        p.base = Base.isKnown(base) ? base : Base.natural
        p.tone = clamp(tone, -100, 100); p.color = clamp(color, -100, 100)
        p.exposure = clamp(exposure, -30, 30)
        p.aura = clamp(aura, 0, 2); p.halo = clamp(halo, 0, 2); p.grain = clamp(grain, 0, 3)
        p.warmth = clamp(warmth, -100, 100); p.hue = clamp(hue, -100, 100)
        p.highlights = clamp(highlights, -100, 100); p.shadows = clamp(shadows, -100, 100)
        p.warmBoost = clamp(warmBoost, 0, 2); p.coolBoost = clamp(coolBoost, 0, 2)
        p.sharpness = clamp(sharpness, -100, 100); p.vignette = clamp(vignette, -100, 100)
        p.tint = clamp(tint, -100, 100); p.fade = clamp(fade, 0, 100)
        p.splitAmount = clamp(splitAmount, 0, 100)
        p.shadowHue = wrap360(shadowHue); p.highlightHue = wrap360(highlightHue)
        p.bwFilter = clamp(bwFilter, 0, 5); p.sepia = clamp(sepia, 0, 100)
        p.whites = clamp(whites, -100, 100); p.blacks = clamp(blacks, -100, 100)
        p.vibrance = clamp(vibrance, -100, 100); p.saturation = clamp(saturation, -100, 100)
        p.hsl = (0..<Self.hslSize).map { clamp($0 < hsl.count ? hsl[$0] : 0, -100, 100) }
        p.dehaze = clamp(dehaze, -100, 100); p.clarity = clamp(clarity, -100, 100); p.texture = clamp(texture, -100, 100)
        p.cg = (0..<Self.cgSize).map { i in
            let v = i < cg.count ? cg[i] : 0
            switch i % 3 { case 0: return wrap360(v); case 1: return clamp(v, 0, 100); default: return clamp(v, -100, 100) }
        }
        p.cgBlend = clamp(cgBlend, 0, 100); p.cgBalance = clamp(cgBalance, -100, 100)
        p.profile = clamp(profile, 0, PROFILES.count - 1); p.denoise = clamp(denoise, 0, 100)
        p.cal = (0..<Self.calSize).map { clamp($0 < cal.count ? cal[$0] : 0, -100, 100) }
        p.curves = (0..<4).map { Self.cleanCurve($0 < curves.count ? curves[$0] : []) }
        return p
    }

    /// Ghi đầy đủ rồi cắt các số 0 ở cuối (phần thiếu mặc định là 0) để mã QR luôn ngắn.
    func toArray() -> [Int] {
        var full: [Int] = [
            base, tone, color, exposure, aura, halo, grain, warmth, hue, highlights, shadows,
            warmBoost, coolBoost, sharpness, vignette, tint, fade, splitAmount, shadowHue, highlightHue,
            bwFilter, sepia, whites, blacks, vibrance, saturation,
        ]
        full += hsl + [dehaze, clarity, texture] + cg + [cgBlend - 50, cgBalance, profile, denoise] + cal
        for c in curves { if c.count >= 4 { full.append(c.count / 2); full += c } else { full.append(0) } }
        var n = full.count
        while n > Self.coreSize && full[n - 1] == 0 { n -= 1 }
        return Array(full[0..<n])
    }

    /// Làm sạch một đường cong: kẹp 0..255, sắp theo x, bỏ x trùng, tối đa 16 điểm; không hợp lệ/đường thẳng -> rỗng.
    static func cleanCurve(_ flat: [Int]) -> [Int] {
        var pts = (0..<(flat.count / 2)).map { (clamp(flat[$0 * 2], 0, 255), clamp(flat[$0 * 2 + 1], 0, 255)) }
        pts.sort { $0.0 < $1.0 }
        var acc: [(Int, Int)] = []
        for p in pts { if let l = acc.last, l.0 == p.0 { acc[acc.count - 1] = p } else { acc.append(p) } }
        acc = Array(acc.prefix(maxCurvePoints))
        if acc.count < 2 { return [] }
        if acc.allSatisfy({ $0.0 == $0.1 }) { return [] }
        return acc.flatMap { [$0.0, $0.1] }
    }

    /// Nhận mảng 15..208 phần tử (thiếu phần mở rộng thì dùng mặc định). Luôn sanitize.
    static func fromArray(_ a: [Int]) -> FilterParams? {
        if a.count < basicSize || a.count > size { return nil }
        func g(_ i: Int, _ def: Int) -> Int { i < a.count ? a[i] : def }
        let d = FilterParams()
        var p = FilterParams()
        p.base = a[0]; p.tone = a[1]; p.color = a[2]; p.exposure = a[3]; p.aura = a[4]; p.halo = a[5]; p.grain = a[6]
        p.warmth = a[7]; p.hue = a[8]; p.highlights = a[9]; p.shadows = a[10]; p.warmBoost = a[11]; p.coolBoost = a[12]
        p.sharpness = a[13]; p.vignette = a[14]
        p.tint = g(15, d.tint); p.fade = g(16, d.fade); p.splitAmount = g(17, d.splitAmount)
        p.shadowHue = g(18, d.shadowHue); p.highlightHue = g(19, d.highlightHue)
        p.bwFilter = g(20, d.bwFilter); p.sepia = g(21, d.sepia)
        p.whites = g(22, 0); p.blacks = g(23, 0); p.vibrance = g(24, 0); p.saturation = g(25, 0)
        p.hsl = (0..<hslSize).map { g(26 + $0, 0) }
        p.dehaze = g(50, 0); p.clarity = g(51, 0); p.texture = g(52, 0)
        p.cg = (0..<cgSize).map { g(53 + $0, 0) }
        p.cgBlend = 50 + g(65, 0); p.cgBalance = g(66, 0); p.profile = g(67, 0); p.denoise = g(68, 0)
        p.cal = (0..<calSize).map { g(69 + $0, 0) }
        var pos = curvesAt
        var cs: [[Int]] = []
        for _ in 0..<4 {
            let n = g(pos, 0); pos += 1
            if n >= 2 && n <= maxCurvePoints && pos + n * 2 <= a.count {
                cs.append(Array(a[pos..<(pos + n * 2)])); pos += n * 2
            } else { cs.append([]) }
        }
        p.curves = cs
        return p.sanitized()
    }

    /// Dùng cho builtin_vivo.json (object có tên trường).
    static func fromVivoObject(_ o: [String: Any]) -> FilterParams {
        func i(_ k: String, _ def: Int = 0) -> Int { (o[k] as? NSNumber)?.intValue ?? def }
        var p = FilterParams()
        p.base = i("base", Base.natural); p.tone = i("tone"); p.color = i("color"); p.exposure = i("exposure")
        p.aura = i("aura"); p.halo = i("halo"); p.grain = i("grain"); p.warmth = i("warmth"); p.hue = i("hue")
        p.highlights = i("highlights"); p.shadows = i("shadows"); p.warmBoost = i("warmBoost"); p.coolBoost = i("coolBoost")
        p.sharpness = i("sharpness"); p.vignette = i("vignette")
        return p.sanitized()
    }
}

struct FilterItem: Identifiable, Equatable {
    var id: String
    var name: String
    var group: String
    var params: FilterParams
    var builtin: Bool
}

enum Groups {
    static let favorites = "Yêu thích"
    static let suggest = "Gợi ý"
    static let mine = "Của tôi"
    static let bw = "B&W"
    static let builtin = ["Leica", "Fujifilm", "Kodak", "Ricoh", "Cinematic", "Vintage", "Portrait", "Food", "Travel", "Indoor", "Outdoor", bw]
    static let all = builtin + [mine]
}
