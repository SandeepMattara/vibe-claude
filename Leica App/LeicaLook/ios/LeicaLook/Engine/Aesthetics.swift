import Foundation

/// Chấm điểm "độ đẹp" của một filter TRÊN CHÍNH ẢNH ĐANG CHỌN rồi chọn ra N filter tốt nhất.
/// Không dùng AI/mạng: chỉ đo các tiêu chí thẩm mỹ cơ bản trên bản thu nhỏ của ảnh sau khi áp filter.
enum Aesthetics {
    struct Stats { var meanL, stdL, p02, p98, clip, sat, r, g, b: Float }

    @inline(__always) private static func clamp01(_ x: Float) -> Float { x < 0 ? 0 : (x > 1 ? 1 : x) }

    static func stats(_ px: [UInt32]) -> Stats {
        let n = px.count
        var hist = [Int](repeating: 0, count: 256)
        var sl = 0.0, sl2 = 0.0, sr = 0.0, sg = 0.0, sb = 0.0, ss = 0.0
        var clip = 0
        for c in px {
            let r = Int((c >> 16) & 255), g = Int((c >> 8) & 255), b = Int(c & 255)
            let l = (r * 54 + g * 183 + b * 19) >> 8
            hist[l] += 1
            let lf = Double(l) / 255
            sl += lf; sl2 += lf * lf; sr += Double(r) / 255; sg += Double(g) / 255; sb += Double(b) / 255
            let mx = max(r, g, b), mn = min(r, g, b)
            if mx > 0 { ss += Double(mx - mn) / Double(mx) }
            if l < 3 || l > 252 { clip += 1 }
        }
        let nn = Double(n)
        let mean = sl / nn
        let std = max(0, sl2 / nn - mean * mean).squareRoot()
        func pct(_ q: Float) -> Float {
            var acc = 0; let t = Int(q * Float(n))
            for i in 0...255 { acc += hist[i]; if acc >= t { return Float(i) / 255 } }
            return 1
        }
        return Stats(meanL: Float(mean), stdL: Float(std), p02: pct(0.02), p98: pct(0.98), clip: Float(clip) / Float(n),
                     sat: Float(ss / nn), r: Float(sr / nn), g: Float(sg / nn), b: Float(sb / nn))
    }

    private static func meanAbsDiff(_ a: [UInt32], _ b: [UInt32]) -> Float {
        var s = 0
        for i in 0..<a.count {
            let x = a[i], y = b[i]
            s += abs(Int((x >> 16) & 255) - Int((y >> 16) & 255)) + abs(Int((x >> 8) & 255) - Int((y >> 8) & 255)) + abs(Int(x & 255) - Int(y & 255))
        }
        return Float(s) / (Float(a.count) * 3 * 255)
    }

    /// Điểm 0..~1.2: càng cao càng đẹp.
    static func score(_ orig: Stats, _ res: Stats, _ change: Float) -> Float {
        let target = 0.46 * 0.6 + orig.meanL * 0.4
        let expo = 1 - clamp01(abs(res.meanL - target) / 0.30)
        let contrast = 1 - clamp01(abs(res.stdL - 0.23) / 0.15)
        let range = clamp01((res.p98 - res.p02) / 0.80)
        let satTarget = max(0.28, min(0.45, orig.sat * 1.15))
        let colour = 1 - clamp01(abs(res.sat - satTarget) / 0.25)
        let clipPen = clamp01((res.clip - orig.clip) * 6)
        let cast = abs(res.r - res.b), castOrig = abs(orig.r - orig.b)
        let castPen = clamp01((cast - castOrig - 0.04) / 0.15)
        let m: Float
        if change < 0.04 { m = change / 0.04 * 0.5 }
        else if change <= 0.16 { m = 1 }
        else { m = 1 - clamp01((change - 0.16) / 0.14) }
        return 0.25 * expo + 0.20 * contrast + 0.15 * range + 0.15 * colour + 0.25 * m - 0.35 * clipPen - 0.20 * castPen
    }

    private struct Scored { let item: FilterItem; let score: Float; let st: Stats }

    /// Chấm điểm mọi filter trên ảnh [src] (nên ≤ ~256px) và chọn [count] filter tốt nhất,
    /// giới hạn mỗi nhóm và loại bớt kết quả quá giống nhau để danh sách gợi ý đa dạng.
    static func suggest(items: [FilterItem], src: [UInt32], w: Int, h: Int, usage: (String) -> Int, isFav: (String) -> Bool, count: Int = 10) -> [FilterItem] {
        if items.isEmpty { return [] }
        let orig = stats(src)
        let results = Buf<Float>(items.count, zero: 0)
        var statsArr = [Stats?](repeating: nil, count: items.count)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: items.count) { i in
            let f = items[i]
            let out = FilterEngine(f.params).renderSmall(src, w, h, 1)
            let st = stats(out)
            var sc = score(orig, st, meanAbsDiff(src, out))
            sc += Float(min(usage(f.id), 5)) * 0.01 + (isFav(f.id) ? 0.03 : 0)
            results.p[i] = sc
            lock.lock(); statsArr[i] = st; lock.unlock()
        }
        let scored: [Scored] = items.enumerated().compactMap { i, f in statsArr[i].map { Scored(item: f, score: results.p[i], st: $0) } }
        let sorted = scored.sorted { $0.score > $1.score }
        var chosen: [Scored] = []
        func dist(_ a: Stats, _ b: Stats) -> Float { abs(a.meanL - b.meanL) + abs(a.stdL - b.stdL) + abs(a.sat - b.sat) + abs(a.r - b.r) + abs(a.g - b.g) + abs(a.b - b.b) }
        for pass in 0...2 {
            let maxPerGroup = pass == 0 ? 3 : (pass == 1 ? 4 : 99)
            let minDist: Float = pass == 0 ? 0.06 : (pass == 1 ? 0.02 : 0)
            for s in sorted {
                if chosen.count >= count { break }
                if chosen.contains(where: { $0.item.id == s.item.id }) { continue }
                if chosen.filter({ $0.item.group == s.item.group }).count >= maxPerGroup { continue }
                if chosen.contains(where: { dist($0.st, s.st) < minDist }) { continue }
                chosen.append(s)
            }
        }
        return chosen.sorted { $0.score > $1.score }.map { $0.item }
    }
}
