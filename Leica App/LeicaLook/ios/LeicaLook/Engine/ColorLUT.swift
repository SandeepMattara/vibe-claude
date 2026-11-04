import Foundation

/// Chuyển toàn bộ phần "màu" của filter (không phụ thuộc vị trí điểm ảnh) thành 3D LUT.
/// Dùng chung cho preview và ảnh gốc độ phân giải cao => kết quả giống hệt nhau.
enum ColorLUT {
    static let N = 40

    private struct BaseLook {
        var k: Float, sat: Float, lift: Float, shoulder: Float
        var gr: Float = 1, gg: Float = 1, gb: Float = 1, gamma: Float = 1
    }

    private static func look(_ base: Int) -> BaseLook {
        switch base {
        case Base.refined: return BaseLook(k: 0.12, sat: 1.03, lift: 0, shoulder: 0)
        case Base.positive: return BaseLook(k: 0.24, sat: 1.12, lift: 0, shoulder: 0)
        case Base.negative: return BaseLook(k: -0.10, sat: 0.94, lift: 0.025, shoulder: 0.05)
        case Base.textured: return BaseLook(k: 0.32, sat: 0.95, lift: 0, shoulder: 0)
        case Base.sunlit: return BaseLook(k: 0.06, sat: 1.08, lift: 0, shoulder: 0, gr: 1.035, gg: 1, gb: 0.955, gamma: 0.92)
        case Base.rich: return BaseLook(k: 0.20, sat: 1.30, lift: 0, shoulder: 0)
        default: return BaseLook(k: 0, sat: 1, lift: 0, shoulder: 0)
        }
    }

    /// Trọng số kênh khi chuyển đen trắng với bộ lọc màu (vàng/cam/đỏ/xanh lá/xanh dương)
    private static let bwMix: [[Float]] = [
        [0.30, 0.59, 0.11], [0.45, 0.48, 0.07], [0.62, 0.36, 0.02],
        [0.85, 0.18, -0.03], [0.12, 0.78, 0.10], [0.05, 0.22, 0.73],
    ]

    @inline(__always) private static func lin(_ c: Float) -> Float { c <= 0.04045 ? c / 12.92 : powf((c + 0.055) / 1.055, 2.4) }
    @inline(__always) private static func gam(_ c: Float) -> Float {
        let x = min(max(c, 0), 1)
        return x <= 0.0031308 ? x * 12.92 : 1.055 * powf(x, 1 / 2.4) - 0.055
    }
    @inline(__always) private static func curve(_ x: Float, _ k: Float) -> Float {
        let c = min(max(x, 0), 1)
        let s = c * c * (3 - 2 * c)
        return c + min(max(k, -0.95), 0.95) * (s - c)
    }
    @inline(__always) private static func c01(_ x: Float) -> Float { x < 0 ? 0 : (x > 1 ? 1 : x) }

    private static func hueRgb(_ h: Float) -> [Float] {
        let hh = (h.truncatingRemainder(dividingBy: 360)) / 60
        let f = hh - Float(Int(hh))
        let q = 1 - f
        switch Int(hh) % 6 {
        case 0: return [1, f, 0]
        case 1: return [q, 1, 0]
        case 2: return [0, 1, f]
        case 3: return [0, q, 1]
        case 4: return [f, 0, 1]
        default: return [1, 0, q]
        }
    }

    static func build(_ p: FilterParams) -> [Float] {
        let N = Self.N
        var out = [Float](repeating: 0, count: N * N * N * 3)
        let bl = look(p.base)
        let bw = p.isBw
        let ev = powf(2, Float(p.exposure) / 10)
        let w = Float(p.warmth) / 100
        let wbR = 1 + 0.22 * w
        let wbB = 1 - 0.30 * w
        let wbG = 1 - 0.15 * (Float(p.tint) / 100)
        // profile kiểu Adobe (xấp xỉ): (độ tương phản thêm, hệ số bão hòa)
        let prof: (Float, Float)
        switch p.profile {
        case 1: prof = (0.12, 1.08); case 2: prof = (0.22, 1.25); case 3: prof = (-0.04, 0.94)
        case 4: prof = (0.16, 1.18); case 5: prof = (-0.12, 0.94); default: prof = (0, 1)
        }
        let kTone = bl.k + prof.0 + Float(p.tone) / 100 * 0.85
        let fade = Float(p.fade) / 100 * 0.12
        let shK = Float(p.shadows) / 100 * 0.30
        let hiK = Float(p.highlights) / 100 * (p.highlights < 0 ? 0.22 : 0.20)
        let cl = Float(p.color) / 100
        let satBase = bl.sat * prof.1
        let ang = Double(p.hue) / 100.0 * 22.0 * Double.pi / 180.0
        let cosA = Float(cos(ang)), sinA = Float(sin(ang))
        let aw: Float = [0, 0.15, 0.30][min(max(p.warmBoost, 0), 2)]
        let ac: Float = [0, 0.15, 0.30][min(max(p.coolBoost, 0), 2)]
        let split = Float(p.splitAmount) / 100
        let shTint = hueRgb(Float(p.shadowHue))
        let hiTint = hueRgb(Float(p.highlightHue))
        let sepia = Float(p.sepia) / 100
        let mix = bwMix[min(max(p.bwFilter, 0), 5)]
        let mixSum = mix.reduce(0, +)
        let inv = 1 / Float(N - 1)
        let whitesK = Float(p.whites) / 100 * 0.18
        let blacksK = Float(p.blacks) / 100 * 0.14
        let vib = Float(p.vibrance) / 100
        let sat2 = Float(p.saturation) / 100
        let useHsl = p.hasHsl
        // --- Calibration: đổi 3 màu cơ bản (primaries) -> ma trận 3x3
        let useCal = p.hasCal
        func primary(_ b: [Float], _ hDeg: Float, _ sSh: Float) -> [Float] {
            let y = 0.299 * b[0] + 0.587 * b[1] + 0.114 * b[2]
            let i = 0.596 * b[0] - 0.274 * b[1] - 0.322 * b[2]
            let q = 0.211 * b[0] - 0.523 * b[1] + 0.312 * b[2]
            let a = Double(hDeg) * Double.pi / 180
            let ca = Float(cos(a)), sa = Float(sin(a))
            let i2 = i * ca - q * sa, q2 = i * sa + q * ca
            let v: [Float] = [y + 0.956 * i2 + 0.621 * q2, y - 0.272 * i2 - 0.647 * q2, y - 1.106 * i2 + 1.703 * q2]
            let l = 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2]
            return [l + (v[0] - l) * (1 + sSh), l + (v[1] - l) * (1 + sSh), l + (v[2] - l) * (1 + sSh)]
        }
        let calTint = Float(p.cal[0]) / 100
        let pr = primary([1, 0, 0], Float(p.cal[1]) / 100 * 35, Float(p.cal[2]) / 100 * 0.6)
        let pg = primary([0, 1, 0], Float(p.cal[3]) / 100 * 35, Float(p.cal[4]) / 100 * 0.6)
        let pb = primary([0, 0, 1], Float(p.cal[5]) / 100 * 35, Float(p.cal[6]) / 100 * 0.6)
        // --- đường cong điểm
        let cvM = CurveMath.table(p.curves[0]), cvR = CurveMath.table(p.curves[1])
        let cvG = CurveMath.table(p.curves[2]), cvB = CurveMath.table(p.curves[3])
        let useCurves = cvM != nil || cvR != nil || cvG != nil || cvB != nil
        func lk(_ t: [Float]?, _ v: Float) -> Float {
            guard let t = t else { return v }
            let f = min(max(v, 0), 1) * 255
            let i0 = min(Int(f), 254)
            return t[i0] + (t[i0 + 1] - t[i0]) * (f - Float(i0))
        }
        // --- Color Grading 4 vùng
        let useCg = p.hasCg
        let cgCol: [[Float]] = (0..<4).map { hueRgb(Float(p.cg[$0 * 3])) }
        let cgLum: [Float] = (0..<4).map { 0.2126 * cgCol[$0][0] + 0.7152 * cgCol[$0][1] + 0.0722 * cgCol[$0][2] }
        let cgPivot = 0.5 - Float(p.cgBalance) / 100 * 0.25
        let cgWidth = 0.12 + 0.38 * Float(p.cgBlend) / 100
        let dz = Float(p.dehaze) / 100
        let hslCenters: [Float] = [0, 30, 60, 120, 180, 240, 275, 320]

        var idx = 0
        for bi in 0..<N { for gi in 0..<N { for ri in 0..<N {
            var r = Float(ri) * inv, g = Float(gi) * inv, b = Float(bi) * inv

            // --- phơi sáng + cân bằng trắng trong không gian tuyến tính
            r = gam(lin(r) * ev * wbR); g = gam(lin(g) * ev * wbG); b = gam(lin(b) * ev * wbB)

            if useCal {
                let nr = r * pr[0] + g * pg[0] + b * pb[0]
                let ng = r * pr[1] + g * pg[1] + b * pb[1]
                let nb = r * pr[2] + g * pg[2] + b * pb[2]
                r = c01(nr); g = c01(ng); b = c01(nb)
                if calTint != 0 { let lt = 0.2126 * r + 0.7152 * g + 0.0722 * b; g = c01(g - calTint * 0.10 * (1 - lt) * (1 - lt)) }
            }

            if bw {
                let l = c01((mix[0] * r + mix[1] * g + mix[2] * b) / mixSum)
                r = l; g = l; b = l
            }

            // --- base look
            if bl.gamma != 1 { r = powf(r, bl.gamma); g = powf(g, bl.gamma); b = powf(b, bl.gamma) }
            r = c01(r * bl.gr); g = c01(g * bl.gg); b = c01(b * bl.gb)
            if bl.lift > 0 { r = bl.lift + r * (1 - bl.lift); g = bl.lift + g * (1 - bl.lift); b = bl.lift + b * (1 - bl.lift) }
            if bl.shoulder > 0 { r *= 1 - bl.shoulder * r * r; g *= 1 - bl.shoulder * g * g; b *= 1 - bl.shoulder * b * b }

            // --- vùng tối / vùng sáng
            var l = 0.2126 * r + 0.7152 * g + 0.0722 * b
            let dsh = shK * (1 - l) * (1 - l)
            let dhi = hiK * l * l
            r += dsh + dhi; g += dsh + dhi; b += dsh + dhi

            // --- tone (đường cong S) + fade
            r = curve(r, kTone); g = curve(g, kTone); b = curve(b, kTone)
            if fade > 0 { r = fade + r * (1 - fade); g = fade + g * (1 - fade); b = fade + b * (1 - fade) }

            // --- whites / blacks
            if whitesK != 0 || blacksK != 0 {
                r += whitesK * r * r * r + blacksK * (1 - r) * (1 - r) * (1 - r)
                g += whitesK * g * g * g + blacksK * (1 - g) * (1 - g) * (1 - g)
                b += whitesK * b * b * b + blacksK * (1 - b) * (1 - b) * (1 - b)
            }

            // --- dehaze
            if dz != 0 {
                let air: Float = 0.92, dd = abs(dz) * 0.36
                if dz > 0 { r = c01((r - air * dd) / (1 - dd)); g = c01((g - air * dd) / (1 - dd)); b = c01((b - air * dd) / (1 - dd)) }
                else { r = r * (1 - dd) + air * dd; g = g * (1 - dd) + air * dd; b = b * (1 - dd) + air * dd }
                if !bw {
                    let ld = 0.2126 * r + 0.7152 * g + 0.0722 * b
                    let sd = 1 + dz * 0.30
                    r = ld + (r - ld) * sd; g = ld + (g - ld) * sd; b = ld + (b - ld) * sd
                }
            }

            // --- đường cong điểm (RGB rồi từng kênh)
            if useCurves { r = lk(cvR, lk(cvM, r)); g = lk(cvG, lk(cvM, g)); b = lk(cvB, lk(cvM, b)) }

            if !bw {
                l = 0.2126 * r + 0.7152 * g + 0.0722 * b
                // --- độ rực (vibrance khi tăng)
                let chroma = max(r, g, b) - min(r, g, b)
                var s = satBase * (cl >= 0 ? 1 + 0.8 * cl * (1 - 0.5 * chroma) : 1 + cl)
                if s < 0 { s = 0 }
                r = l + (r - l) * s; g = l + (g - l) * s; b = l + (b - l) * s

                // --- vibrance / saturation kiểu Lightroom
                if vib != 0 || sat2 != 0 {
                    l = 0.2126 * r + 0.7152 * g + 0.0722 * b
                    let ch2 = max(r, g, b) - min(r, g, b)
                    var s2: Float = 1 + sat2
                    s2 *= vib >= 0 ? 1 + vib * 0.9 * (1 - ch2) : 1 + vib * (0.5 + 0.5 * (1 - ch2))
                    if s2 < 0 { s2 = 0 }
                    r = l + (r - l) * s2; g = l + (g - l) * s2; b = l + (b - l) * s2
                }

                // --- lệch sắc độ (xoay trong YIQ)
                if p.hue != 0 {
                    let y = 0.299 * r + 0.587 * g + 0.114 * b
                    let i = 0.596 * r - 0.274 * g - 0.322 * b
                    let q = 0.211 * r - 0.523 * g + 0.312 * b
                    let i2 = i * cosA - q * sinA
                    let q2 = i * sinA + q * cosA
                    r = y + 0.956 * i2 + 0.621 * q2
                    g = y - 0.272 * i2 - 0.647 * q2
                    b = y - 1.106 * i2 + 1.703 * q2
                }

                // --- bộ pha màu HSL theo từng màu
                if useHsl {
                    let rr = c01(r), gg = c01(g), bb = c01(b)
                    let mx = max(rr, gg, bb), mn = min(rr, gg, bb), d = mx - mn
                    if d > 1e-4 {
                        var h: Float
                        if mx == rr { h = ((gg - bb) / d).truncatingRemainder(dividingBy: 6) }
                        else if mx == gg { h = (bb - rr) / d + 2 }
                        else { h = (rr - gg) / d + 4 }
                        h *= 60
                        if h < 0 { h += 360 }
                        let sHsv = d / mx
                        var dh: Float = 0, ds: Float = 0, dl: Float = 0
                        for k in 0..<8 {
                            var diff = abs(h - hslCenters[k]); if diff > 180 { diff = 360 - diff }
                            let wk = min(max(1 - diff / 50, 0), 1)
                            if wk > 0 {
                                dh += wk * Float(p.hsl[k * 3]) / 100 * 30
                                ds += wk * Float(p.hsl[k * 3 + 1]) / 100
                                dl += wk * Float(p.hsl[k * 3 + 2]) / 100
                            }
                        }
                        var h2 = (h + dh).truncatingRemainder(dividingBy: 360); if h2 < 0 { h2 += 360 }
                        let s3 = min(max(sHsv * (1 + ds), 0), 1)
                        var v3 = mx
                        v3 = dl >= 0 ? v3 + (1 - v3) * dl * 0.5 * sHsv : v3 + v3 * dl * 0.6 * sHsv
                        v3 = c01(v3)
                        let hh = h2 / 60
                        let f = hh - Float(Int(hh))
                        let q = v3 * (1 - s3), pp = v3 * (1 - s3 * f), tt = v3 * (1 - s3 * (1 - f))
                        switch Int(hh) % 6 {
                        case 0: r = v3; g = tt; b = q
                        case 1: r = pp; g = v3; b = q
                        case 2: r = q; g = v3; b = tt
                        case 3: r = q; g = pp; b = v3
                        case 4: r = tt; g = q; b = v3
                        default: r = v3; g = q; b = pp
                        }
                    }
                }

                // --- warm boost / cool boost
                if aw > 0 || ac > 0 {
                    let ww = c01((r - b) * 2.5), wc = c01((b - r) * 2.5)
                    let sb = 1 + aw * ww * 1.2 + ac * wc * 1.2
                    l = 0.2126 * r + 0.7152 * g + 0.0722 * b
                    r = l + (r - l) * sb; g = l + (g - l) * sb; b = l + (b - l) * sb
                    r += aw * ww * 0.07 - ac * wc * 0.04
                    b += -aw * ww * 0.07 + ac * wc * 0.08
                }
            }

            // --- Color Grading (vùng tối / giữa / sáng / toàn cục)
            if useCg {
                let lg = c01(0.2126 * r + 0.7152 * g + 0.0722 * b)
                let x = min(max((lg - (cgPivot - cgWidth)) / (2 * cgWidth), 0), 1)
                let wz: [Float] = [(1 - x) * (1 - x), 4 * x * (1 - x), x * x, 1]
                for z in 0..<4 {
                    let sat = Float(p.cg[z * 3 + 1]) / 100, lum = Float(p.cg[z * 3 + 2]) / 100, wgt = wz[z]
                    if sat > 0 {
                        let k2 = sat * 0.35 * wgt
                        r += (cgCol[z][0] - cgLum[z]) * k2; g += (cgCol[z][1] - cgLum[z]) * k2; b += (cgCol[z][2] - cgLum[z]) * k2
                    }
                    if lum != 0 { let d = lum * 0.15 * wgt; r += d; g += d; b += d }
                }
            }

            // --- split toning
            if split > 0 {
                l = c01(0.2126 * r + 0.7152 * g + 0.0722 * b)
                let ws = (1 - l) * (1 - l) * split * 0.20
                let wh = l * l * split * 0.20
                r += (shTint[0] - 0.5) * ws + (hiTint[0] - 0.5) * wh
                g += (shTint[1] - 0.5) * ws + (hiTint[1] - 0.5) * wh
                b += (shTint[2] - 0.5) * ws + (hiTint[2] - 0.5) * wh
            }

            // --- sepia
            if sepia > 0 {
                l = c01(0.299 * r + 0.587 * g + 0.114 * b)
                let sr = c01(l * 1.07 + 0.02), sg = c01(l * 0.88), sb2 = c01(l * 0.62)
                r += (sr - r) * sepia; g += (sg - g) * sepia; b += (sb2 - b) * sepia
            }

            out[idx] = c01(r); out[idx + 1] = c01(g); out[idx + 2] = c01(b)
            idx += 3
        } } }
        return out
    }
}
