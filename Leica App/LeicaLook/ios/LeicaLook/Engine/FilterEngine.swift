import Foundation

/// Bộ đệm cấp phát thô (an toàn khi nhiều luồng ghi vào các vùng khác nhau).
final class Buf<T> {
    let p: UnsafeMutablePointer<T>
    let count: Int
    init(_ n: Int, zero: T) { count = max(n, 1); p = .allocate(capacity: count); p.initialize(repeating: zero, count: count) }
    deinit { p.deallocate() }
}

/// Giữ nhiều bộ đệm tạm sống ĐẾN HẾT hàm (kể cả khi bản Release rút ngắn thời gian sống của đối tượng).
/// Luôn gọi `defer { withExtendedLifetime(arena) {} }` ngay sau khi tạo.
final class Arena {
    private var blocks: [(UnsafeMutableRawPointer, Int)] = []
    func make<T>(_ n: Int, zero: T) -> UnsafeMutablePointer<T> {
        let count = max(n, 1)
        let p = UnsafeMutablePointer<T>.allocate(capacity: count)
        p.initialize(repeating: zero, count: count)
        blocks.append((UnsafeMutableRawPointer(p), count))
        return p
    }
    deinit { for (p, _) in blocks { p.deallocate() } }
}

@inline(__always) func parallelFor(_ n: Int, _ body: (Int) -> Void) {
    if n <= 0 { return }
    if n == 1 { body(0); return }
    DispatchQueue.concurrentPerform(iterations: n, execute: body)
}

/// Bản đồ glow độ phân giải thấp (aura + halo), lấy mẫu song tuyến tính cho từng điểm ảnh.
final class GlowMap {
    let w: Int, h: Int
    let aura: [Float], halo: [Float]
    init(w: Int, h: Int, aura: [Float], halo: [Float]) { self.w = w; self.h = h; self.aura = aura; self.halo = halo }
}

/// Mô phỏng java.util.Random để bảng nhiễu hạt phim giống bản Android.
private struct JavaRandom {
    var seed: Int64
    init(_ s: Int64) { seed = (s ^ 0x5DEECE66D) & ((1 << 48) - 1) }
    mutating func next(_ bits: Int) -> Int32 {
        seed = (seed &* 0x5DEECE66D &+ 0xB) & ((1 << 48) - 1)
        return Int32(truncatingIfNeeded: seed >> Int64(48 - bits))
    }
    mutating func nextFloat() -> Float { Float(next(24)) / Float(1 << 24) }
}

private let NOISE = 512
private let noiseTable: UnsafeMutablePointer<Float> = {
    let p = UnsafeMutablePointer<Float>.allocate(capacity: NOISE * NOISE)
    var rnd = JavaRandom(20260101)
    for i in 0..<(NOISE * NOISE) { p[i] = (rnd.nextFloat() * 2 - 1) * 1.73 }
    return p
}()

@inline(__always) private func clampI(_ v: Int, _ lo: Int, _ hi: Int) -> Int { v < lo ? lo : (v > hi ? hi : v) }
@inline(__always) private func clampF(_ v: Float, _ lo: Float, _ hi: Float) -> Float { v < lo ? lo : (v > hi ? hi : v) }

final class FilterEngine {
    let params: FilterParams
    private let lut: [Float]
    private let N = ColorLUT.N
    private let needGlow: Bool

    init(_ params: FilterParams) {
        self.params = params
        self.lut = ColorLUT.build(params)
        self.needGlow = params.aura > 0 || params.halo > 0
    }

    static func sharpRadius(_ w: Int, _ h: Int) -> Int { max(1, Int((Float(max(w, h)) / 1500).rounded())) }
    static func textureRadius(_ w: Int, _ h: Int) -> Int { max(2, Int((Float(max(w, h)) / 450).rounded())) }
    static func chromaRadius(_ w: Int, _ h: Int) -> Int { max(2, Int((Float(max(w, h)) / 500).rounded())) }
    static func clarityRadius(_ w: Int, _ h: Int) -> Int { max(4, Int((Float(max(w, h)) / 70).rounded())) }
    static func grainCell(_ w: Int, _ h: Int) -> Int { max(1, Int((Float(max(w, h)) / 1400).rounded())) }
    /// Số hàng ảnh xử lý mỗi dải sao cho bộ nhớ làm việc ~ vài chục MB.
    static func bandRows(_ w: Int) -> Int { clampI(3_000_000 / max(w, 1), 64, 512) }

    /// kind: 0 = làm nét, 1 = texture, 2 = clarity.
    struct DetailOp { let kind: Int; let radius: Int; let amount: Float }

    func detailOps(_ w: Int, _ h: Int) -> [DetailOp] {
        let p = params
        var ops: [DetailOp] = []
        if p.sharpness != 0 { ops.append(DetailOp(kind: 0, radius: Self.sharpRadius(w, h), amount: p.sharpness >= 0 ? Float(p.sharpness) / 100 * 1.2 : Float(p.sharpness) / 100 * 0.7)) }
        if p.texture != 0 { ops.append(DetailOp(kind: 1, radius: Self.textureRadius(w, h), amount: Float(p.texture) / 100 * 0.9)) }
        if p.clarity != 0 { ops.append(DetailOp(kind: 2, radius: Self.clarityRadius(w, h), amount: Float(p.clarity) / 100 * 0.7)) }
        return ops
    }

    func detailMargin(_ w: Int, _ h: Int) -> Int {
        max((detailOps(w, h).map { $0.radius + 1 }.max() ?? 0), params.denoise > 0 ? Self.chromaRadius(w, h) + 1 : 0)
    }

    // ------------------------------------------------------------------ LUT

    private func applyLut(_ src: UnsafePointer<UInt32>, _ so: Int, _ dst: UnsafeMutablePointer<UInt32>, _ d0: Int, _ count: Int) {
        let n = N
        let sc = Float(n - 1) / 255
        let dR = 3, dG = n * 3, dB = n * n * 3
        lut.withUnsafeBufferPointer { lut in
            for i in 0..<count {
                let c = src[so + i]
                let r = Float((c >> 16) & 255) * sc
                let g = Float((c >> 8) & 255) * sc
                let b = Float(c & 255) * sc
                let r0 = min(Int(r), n - 2), g0 = min(Int(g), n - 2), b0 = min(Int(b), n - 2)
                let fr = r - Float(r0), fg = g - Float(g0), fb = b - Float(b0)
                let o = ((b0 * n + g0) * n + r0) * 3
                var res = (c >> 24) << 24
                for ch in 0...2 {
                    let i0 = o + ch
                    let c00 = lut[i0] + (lut[i0 + dR] - lut[i0]) * fr
                    let c10 = lut[i0 + dG] + (lut[i0 + dG + dR] - lut[i0 + dG]) * fr
                    let c01 = lut[i0 + dB] + (lut[i0 + dB + dR] - lut[i0 + dB]) * fr
                    let c11 = lut[i0 + dB + dG] + (lut[i0 + dB + dG + dR] - lut[i0 + dB + dG]) * fr
                    let c0 = c00 + (c10 - c00) * fg
                    let c1 = c01 + (c11 - c01) * fg
                    let v = Int((c0 + (c1 - c0) * fb) * 255 + 0.5)
                    res |= UInt32(clampI(v, 0, 255)) << UInt32(16 - 8 * ch)
                }
                dst[d0 + i] = res
            }
        }
    }

    // ------------------------------------------------------------------ Glow

    /// Gom ảnh về bản nhỏ (<=320px) rồi tính aura/halo trên bản đã qua LUT.
    final class SmallAccum {
        private let imgW: Int, imgH: Int
        let sw: Int, sh: Int
        private var sum: [Float], cnt: [Int]
        init(_ imgW: Int, _ imgH: Int) {
            self.imgW = imgW; self.imgH = imgH
            let long = max(imgW, imgH)
            let scale = min(1, 320 / Float(long))
            sw = max(1, Int((Float(imgW) * scale).rounded())); sh = max(1, Int((Float(imgH) * scale).rounded()))
            sum = [Float](repeating: 0, count: sw * sh * 3); cnt = [Int](repeating: 0, count: sw * sh)
        }
        func addRows(_ px: UnsafePointer<UInt32>, _ off: Int, _ rows: Int, _ y0: Int) {
            for ry in 0..<rows {
                let sy = min(sh - 1, (y0 + ry) * sh / imgH)
                let row = off + ry * imgW
                for x in 0..<imgW {
                    let sx = min(sw - 1, x * sw / imgW)
                    let c = px[row + x]; let si = sy * sw + sx
                    sum[si * 3] += Float((c >> 16) & 255)
                    sum[si * 3 + 1] += Float((c >> 8) & 255)
                    sum[si * 3 + 2] += Float(c & 255)
                    cnt[si] += 1
                }
            }
        }
        func toInts() -> [UInt32] {
            (0..<(sw * sh)).map { i in
                let n = Float(max(1, cnt[i]))
                let r = UInt32((sum[i * 3] / n).rounded()), g = UInt32((sum[i * 3 + 1] / n).rounded()), b = UInt32((sum[i * 3 + 2] / n).rounded())
                return (0xFF << 24) | (r << 16) | (g << 8) | b
            }
        }
    }

    private func blurF(_ src: [Float], _ w: Int, _ h: Int, _ r: Int, _ passes: Int) -> [Float] {
        var a = src
        for _ in 0..<passes {
            var t = [Float](repeating: 0, count: a.count), o = [Float](repeating: 0, count: a.count)
            let k = Float(2 * r + 1)
            for y in 0..<h { for c in 0...2 {
                var s: Float = 0
                for d in -r...r { s += a[(y * w + clampI(d, 0, w - 1)) * 3 + c] }
                for x in 0..<w {
                    t[(y * w + x) * 3 + c] = s / k
                    s += a[(y * w + min(x + r + 1, w - 1)) * 3 + c] - a[(y * w + max(x - r, 0)) * 3 + c]
                }
            } }
            for x in 0..<w { for c in 0...2 {
                var s: Float = 0
                for d in -r...r { s += t[(clampI(d, 0, h - 1) * w + x) * 3 + c] }
                for y in 0..<h {
                    o[(y * w + x) * 3 + c] = s / k
                    s += t[(min(y + r + 1, h - 1) * w + x) * 3 + c] - t[(max(y - r, 0) * w + x) * 3 + c]
                }
            } }
            a = o
        }
        return a
    }

    func buildGlow(_ acc: SmallAccum) -> GlowMap? {
        if !needGlow { return nil }
        let small = acc.toInts()
        let sw = acc.sw, sh = acc.sh
        var filtered = [UInt32](repeating: 0, count: small.count)
        small.withUnsafeBufferPointer { sp in filtered.withUnsafeMutableBufferPointer { fp in
            applyLut(sp.baseAddress!, 0, fp.baseAddress!, 0, small.count)
        } }
        let long = max(sw, sh)
        var rgb = [Float](repeating: 0, count: sw * sh * 3)
        var hi = [Float](repeating: 0, count: sw * sh * 3)
        for i in 0..<(sw * sh) {
            let c = filtered[i]
            let r = Float((c >> 16) & 255) / 255, g = Float((c >> 8) & 255) / 255, b = Float(c & 255) / 255
            rgb[i * 3] = r; rgb[i * 3 + 1] = g; rgb[i * 3 + 2] = b
            let l = 0.2126 * r + 0.7152 * g + 0.0722 * b
            let m = clampF((l - 0.62) / 0.38, 0, 1)
            let mm = m * m
            hi[i * 3] = r * mm; hi[i * 3 + 1] = g * mm; hi[i * 3 + 2] = b * mm
        }
        let aura = params.aura > 0 ? blurF(rgb, sw, sh, max(2, Int((Float(long) * 0.035).rounded())), 2) : rgb
        let halo = params.halo > 0 ? blurF(hi, sw, sh, max(2, Int((Float(long) * 0.05).rounded())), 2) : hi
        return GlowMap(w: sw, h: sh, aura: aura, halo: halo)
    }

    // ------------------------------------------------------------------ Dải ảnh

    private func boxBlurLum(_ lum: UnsafePointer<Int32>, _ w: Int, _ h: Int, _ r: Int, _ tmp: UnsafeMutablePointer<Int32>, _ out: UnsafeMutablePointer<Int32>) {
        let k = Int32(2 * r + 1)
        parallelFor(h) { y in
            let row = y * w
            var s: Int32 = 0
            for d in -r...r { s += lum[row + clampI(d, 0, w - 1)] }
            for x in 0..<w {
                tmp[row + x] = s / k
                s += lum[row + min(x + r + 1, w - 1)] - lum[row + max(x - r, 0)]
            }
        }
        let chunks = max(1, min(ProcessInfo.processInfo.activeProcessorCount, w / 64))
        parallelFor(chunks) { ci in
            let x0 = w * ci / chunks, x1 = w * (ci + 1) / chunks
            var sums = [Int32](repeating: 0, count: x1 - x0)
            for x in x0..<x1 { var s: Int32 = 0; for d in -r...r { s += tmp[clampI(d, 0, h - 1) * w + x] }; sums[x - x0] = s }
            for y in 0..<h {
                let yAdd = min(y + r + 1, h - 1) * w, ySub = max(y - r, 0) * w
                for x in x0..<x1 {
                    out[y * w + x] = sums[x - x0] / k
                    sums[x - x0] += tmp[yAdd + x] - tmp[ySub + x]
                }
            }
        }
    }

    /// Xử lý một dải ảnh. [src] gồm [inRows] hàng, trong đó [topMargin] hàng đầu (và phần dư cuối) chỉ để làm hàng xóm cho làm nét.
    func processBand(
        _ src: UnsafePointer<UInt32>, _ w: Int, _ inRows: Int, _ topMargin: Int, _ outRows: Int, _ y0: Int,
        _ imgW: Int, _ imgH: Int, _ glow: GlowMap?, _ intensity: Float
    ) -> Buf<UInt32> {
        let p = params
        let arena = Arena()
        defer { withExtendedLifetime(arena) {} }
        let cp = arena.make(inRows * w, zero: UInt32(0))
        let lutChunks = min(max(1, inRows), 64)
        parallelFor(lutChunks) { ci in
            let a = inRows * ci / lutChunks, b = inRows * (ci + 1) / lutChunks
            applyLut(src, a * w, cp, a * w, (b - a) * w)
        }

        // giảm nhiễu MÀU: làm mịn hai kênh màu (R-L, B-L), giữ nguyên độ sáng => không mất chi tiết
        if p.denoise > 0 {
            let nPx = inRows * w
            let drP = arena.make(nPx, zero: Int32(0)), dbP = arena.make(nPx, zero: Int32(0)), lmP = arena.make(nPx, zero: Int32(0))
            let ch = min(inRows, 64)
            parallelFor(ch) { ci in
                let a = inRows * ci / ch * w, b = inRows * (ci + 1) / ch * w
                for i in a..<b {
                    let c = cp[i]; let r = Int32((c >> 16) & 255), g = Int32((c >> 8) & 255), bl = Int32(c & 255)
                    let l = (r * 54 + g * 183 + bl * 19) >> 8
                    lmP[i] = l; drP[i] = r - l; dbP[i] = bl - l
                }
            }
            let tmpDP = arena.make(nPx, zero: Int32(0)), bdrP = arena.make(nPx, zero: Int32(0)), bdbP = arena.make(nPx, zero: Int32(0))
            let rad = Self.chromaRadius(imgW, imgH)
            boxBlurLum(drP, w, inRows, rad, tmpDP, bdrP); boxBlurLum(dbP, w, inRows, rad, tmpDP, bdbP)
            let amt = Float(p.denoise) / 100 * 0.85
            parallelFor(ch) { ci in
                let a = inRows * ci / ch * w, b = inRows * (ci + 1) / ch * w
                for i in a..<b {
                    let l = lmP[i]
                    let r = clampI(Int((Float(l) + Float(drP[i]) + Float(bdrP[i] - drP[i]) * amt).rounded()), 0, 255)
                    let bl = clampI(Int((Float(l) + Float(dbP[i]) + Float(bdbP[i] - dbP[i]) * amt).rounded()), 0, 255)
                    let g = clampI((Int(l) * 256 - r * 54 - bl * 19) / 183, 0, 255)
                    cp[i] = (cp[i] & 0xFF00_0000) | (UInt32(r) << 16) | (UInt32(g) << 8) | UInt32(bl)
                }
            }
        }

        let ops = detailOps(imgW, imgH)
        var lumP: UnsafeMutablePointer<Int32>? = nil
        var blurPs: [UnsafeMutablePointer<Int32>] = []
        if !ops.isEmpty {
            let l = arena.make(inRows * w, zero: Int32(0))
            let ch = min(inRows, 64)
            parallelFor(ch) { ci in
                let a = inRows * ci / ch * w, b = inRows * (ci + 1) / ch * w
                for i in a..<b {
                    let c = cp[i]
                    let r8 = Int32((c >> 16) & 255), g8 = Int32((c >> 8) & 255), b8 = Int32(c & 255)
                    l[i] = (r8 * 54 + g8 * 183 + b8 * 19) >> 8
                }
            }
            let tmp = arena.make(inRows * w, zero: Int32(0))
            for op in ops { let bl = arena.make(inRows * w, zero: Int32(0)); boxBlurLum(l, w, inRows, op.radius, tmp, bl); blurPs.append(bl) }
            lumP = l
        }

        let out = Buf<UInt32>(outRows * w, zero: 0)
        let op = out.p
        defer { withExtendedLifetime(out) {} }
        let auraW: Float = [0, 0.35, 0.70][clampI(p.aura, 0, 2)]
        let haloW: Float = [0, 0.55, 1.0][clampI(p.halo, 0, 2)]
        let grainAmp: Float = [0, 0.025, 0.045, 0.075][clampI(p.grain, 0, 3)] * 255
        let cell = Float(Self.grainCell(imgW, imgH))
        let vig = Float(p.vignette) / 100
        let cx = Float(imgW - 1) / 2, cy = Float(imgH - 1) / 2
        let noise = noiseTable
        let doGlow = glow != nil && (auraW > 0 || haloW > 0)
        let chunks = min(max(outRows, 1), 64)

        parallelFor(chunks) { ci in
            let ra = outRows * ci / chunks, rb = outRows * (ci + 1) / chunks
            if ra >= rb { return }
            for ry in ra..<rb {
                let gy = y0 + ry
                let inRow = (ry + topMargin) * w
                var gy0 = 0, gy1 = 0, gfy: Float = 0
                if doGlow, let gm = glow {
                    let fy = clampF((Float(gy) + 0.5) * Float(gm.h) / Float(imgH) - 0.5, 0, Float(gm.h) - 1)
                    gy0 = Int(fy); gy1 = min(gy0 + 1, gm.h - 1); gfy = fy - Float(gy0)
                }
                let nv = Float(gy) / cell
                let niy = Int(nv); let nfy = nv - Float(niy)
                let ny0 = (niy % NOISE) * NOISE, ny1 = ((niy + 1) % NOISE) * NOISE
                let dy = (Float(gy) - cy) / max(cy, 1)
                for x in 0..<w {
                    let c = cp[inRow + x]
                    var r = Float((c >> 16) & 255), g = Float((c >> 8) & 255), b = Float(c & 255)

                    if doGlow, let gm = glow {
                        let fx = clampF((Float(x) + 0.5) * Float(gm.w) / Float(imgW) - 0.5, 0, Float(gm.w) - 1)
                        let gx0 = Int(fx), gx1 = min(gx0 + 1, gm.w - 1); let gfx = fx - Float(gx0)
                        for ch in 0...2 {
                            let cv = (ch == 0 ? r : (ch == 1 ? g : b)) / 255
                            var res = cv
                            if auraW > 0 {
                                let a = Self.bil(gm.aura, gm.w, gx0, gx1, gy0, gy1, gfx, gfy, ch)
                                let screen = 1 - (1 - cv) * (1 - a)
                                res += (screen - cv) * auraW
                            }
                            if haloW > 0 { res += Self.bil(gm.halo, gm.w, gx0, gx1, gy0, gy1, gfx, gfy, ch) * haloW }
                            let v = res * 255
                            if ch == 0 { r = v } else if ch == 1 { g = v } else { b = v }
                        }
                    }

                    if !ops.isEmpty, let lp = lumP {
                        let lv = lp[inRow + x]
                        var add: Float = 0
                        for j in 0..<ops.count {
                            let o = ops[j]
                            var d = Float(lv - blurPs[j][inRow + x])
                            if o.kind == 0 && o.amount > 0 { d = d > 1.5 ? d - 1.5 : (d < -1.5 ? d + 1.5 : 0) }
                            else if o.kind == 2 { let m = Float(lv) / 127.5 - 1; d *= (1 - m * m) }   // clarity tác động vùng giữa
                            add += d * o.amount
                        }
                        r += add; g += add; b += add
                    }

                    if grainAmp > 0 {
                        let nu = Float(x) / cell
                        let nix = Int(nu); let nfx = nu - Float(nix)
                        let x0 = nix % NOISE, x1 = (nix + 1) % NOISE
                        let n0 = noise[ny0 + x0] + (noise[ny0 + x1] - noise[ny0 + x0]) * nfx
                        let n1 = noise[ny1 + x0] + (noise[ny1 + x1] - noise[ny1 + x0]) * nfx
                        let n = (n0 + (n1 - n0) * nfy) * 1.5
                        let l = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255
                        let mask = 1 - 0.7 * abs(2 * l - 1)
                        let add = n * grainAmp * mask
                        r += add; g += add * 0.95; b += add * 1.05
                    }

                    if vig != 0 {
                        let dx = (Float(x) - cx) / max(cx, 1)
                        let d2 = clampF((dx * dx + dy * dy) * 0.5, 0, 1)
                        let t = clampF((d2 - 0.25) / 0.75, 0, 1)
                        let f = t * t * (3 - 2 * t)
                        if vig > 0 { let m = 1 - vig * 0.7 * f; r *= m; g *= m; b *= m }
                        else { let m = -vig * 0.6 * f; r += (255 - r) * m; g += (255 - g) * m; b += (255 - b) * m }
                    }

                    if intensity < 0.999 {
                        let o = src[inRow + x]
                        let orr = Float((o >> 16) & 255), og = Float((o >> 8) & 255), ob = Float(o & 255)
                        r = orr + (r - orr) * intensity; g = og + (g - og) * intensity; b = ob + (b - ob) * intensity
                    }

                    let ri = clampI(Int(r + 0.5), 0, 255), gi = clampI(Int(g + 0.5), 0, 255), bi = clampI(Int(b + 0.5), 0, 255)
                    op[ry * w + x] = (c & 0xFF00_0000) | (UInt32(ri) << 16) | (UInt32(gi) << 8) | UInt32(bi)
                }
            }
        }
        return out
    }

    @inline(__always) private static func bil(_ a: [Float], _ gw: Int, _ x0: Int, _ x1: Int, _ y0: Int, _ y1: Int, _ fx: Float, _ fy: Float, _ ch: Int) -> Float {
        let p00 = a[(y0 * gw + x0) * 3 + ch], p10 = a[(y0 * gw + x1) * 3 + ch]
        let p01 = a[(y1 * gw + x0) * 3 + ch], p11 = a[(y1 * gw + x1) * 3 + ch]
        let t = p00 + (p10 - p00) * fx, bt = p01 + (p11 - p01) * fx
        return t + (bt - t) * fy
    }

    // ------------------------------------------------------------------ API

    /// Dùng cho preview/thumbnail: xử lý nguyên ảnh nhỏ trong một dải.
    func renderSmall(_ pixels: [UInt32], _ w: Int, _ h: Int, _ intensity: Float) -> [UInt32] {
        pixels.withUnsafeBufferPointer { sp in
            let base = sp.baseAddress!
            var glow: GlowMap? = nil
            if needGlow { let acc = SmallAccum(w, h); acc.addRows(base, 0, h, 0); glow = buildGlow(acc) }
            let out = processBand(base, w, h, 0, h, 0, w, h, glow, intensity)
            return withExtendedLifetime(out) { Array(UnsafeBufferPointer(start: out.p, count: w * h)) }
        }
    }

    /// Áp filter trực tiếp lên bộ đệm điểm ảnh gốc (w*h, ARGB) theo từng dải hàng —
    /// không resize, không nén trung gian => giữ nguyên độ phân giải & chi tiết.
    func applyInPlace(_ data: UnsafeMutablePointer<UInt32>, _ w: Int, _ h: Int, _ intensity: Float, _ onProgress: (Float) -> Void = { _ in }) {
        let margin = detailMargin(w, h)
        let bandH = max(Self.bandRows(w), margin * 2 + 8)

        var glow: GlowMap? = nil
        if needGlow {
            let acc = SmallAccum(w, h)
            var y = 0
            while y < h {
                let rows = min(bandH, h - y)
                acc.addRows(UnsafePointer(data + y * w), 0, rows, y)
                y += rows
            }
            glow = buildGlow(acc)
        }

        var prevTail: Buf<UInt32>? = nil     // `margin` hàng GỐC cuối của dải trước
        var y0 = 0
        while y0 < h {
            let rows = min(bandH, h - y0)
            let inRows = rows + 2 * margin
            let buf = Buf<UInt32>(inRows * w, zero: 0)
            withExtendedLifetime(buf) {
                buf.p.advanced(by: margin * w).update(from: data + y0 * w, count: rows * w)
                if margin > 0 {
                    if y0 > 0, let pt = prevTail { withExtendedLifetime(pt) { buf.p.update(from: pt.p, count: margin * w) } }
                    else { for m in 0..<margin { (buf.p + m * w).update(from: buf.p + margin * w, count: w) } }
                    let yb = y0 + rows
                    for m in 0..<margin {
                        let dst = (margin + rows + m) * w
                        if yb + m < h { (buf.p + dst).update(from: data + (yb + m) * w, count: w) }
                        else { (buf.p + dst).update(from: buf.p + (margin + rows - 1) * w, count: w) }
                    }
                    let pt = Buf<UInt32>(margin * w, zero: 0)
                    withExtendedLifetime(pt) { pt.p.update(from: buf.p + rows * w, count: margin * w) }
                    prevTail = pt
                }
            }
            let out = withExtendedLifetime(buf) { processBand(UnsafePointer(buf.p), w, inRows, margin, rows, y0, w, h, glow, intensity) }
            withExtendedLifetime(out) { (data + y0 * w).update(from: out.p, count: rows * w) }
            y0 += rows
            onProgress(Float(y0) / Float(h))
        }
    }
}
