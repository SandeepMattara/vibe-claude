import Foundation
import CoreGraphics
import Vision

/// Một dòng thông số đọc được từ ảnh Lightroom, để hiển thị cho người dùng kiểm tra.
struct ParsedRow: Identifiable {
    enum Status { case ok, approx, ignored }
    let id = UUID()
    let label: String, raw: String, mapped: String, status: Status
}

/// Bọc NSRegularExpression cho gọn.
struct Rx {
    let re: NSRegularExpression
    init(_ pattern: String) { re = try! NSRegularExpression(pattern: pattern) }
    func first(_ s: String) -> NSTextCheckingResult? { re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) }
    func test(_ s: String) -> Bool { first(s) != nil }
    func group(_ m: NSTextCheckingResult, _ i: Int, in s: String) -> String {
        guard let r = Range(m.range(at: i), in: s) else { return "" }
        return String(s[r])
    }
    func all(_ s: String) -> [String] {
        re.matches(in: s, range: NSRange(s.startIndex..., in: s)).compactMap { Range($0.range, in: s).map { String(s[$0]) } }
    }
}

/// Đọc ảnh chụp bảng "Chỉnh sửa" của Lightroom (tiếng Việt hoặc tiếng Anh) và tạo filter tương ứng.
/// OCR chạy trên máy bằng Apple Vision. Hỗ trợ: Exposure/Contrast/Highlights/Shadows/Whites/Blacks, Temp (±100 hoặc Kelvin), Tint,
/// Vibrance, Saturation, Texture, Clarity, Dehaze, Vignette, Grain, Sharpening, Color Grading, Calibration và Bộ pha màu
/// (H/S/L theo từng màu, nhận màu từ vòng tròn bên trái từng dòng) + đường cong từ đồ thị.
enum LightroomImport {
    struct Result {
        let params: FilterParams
        let rows: [ParsedRow]
        var usedCount: Int { rows.filter { $0.status != .ignored }.count }
    }

    private struct Box { var left: Int, top: Int, right: Int, bottom: Int
        var width: Int { right - left }; var height: Int { bottom - top }; var centerY: Double { Double(top + bottom) / 2 } }
    private struct El { let text: String; let box: Box }
    private struct Row {
        let els: [El]
        var top: Int { els.map { $0.box.top }.min() ?? 0 }
        var bottom: Int { els.map { $0.box.bottom }.max() ?? 0 }
        var text: String { els.map { $0.text }.joined(separator: " ") }
    }

    private static let NUM = Rx("[+\\-−–—]?\\s?\\d+(?:[.,]\\d+)?")
    private static let HSL_ROW = Rx("[Hh]\\s*([+\\-−–—]?\\s?[\\dOo]+)\\s*[Ss5]\\s*([+\\-−–—]?\\s?[\\dOo]+)\\s*[LlIi1|]\\s*([+\\-−–—]?\\s?[\\dOo]+)")

    /// (khoá, từ khoá đã bỏ dấu & viết thường). Thứ tự quan trọng khi một nhãn có thể khớp nhiều khoá.
    private static let KEYS: [(String, [String])] = [
        ("saturation", ["do bao hoa", "saturation"]),
        ("vibrance", ["do ruc", "vibrance"]),
        ("tint", ["sac do", "sac thai", "tint"]),
        ("temp", ["nhiet do", "temperature", "temp"]),
        ("exposure", ["phoi sang", "exposure"]),
        ("contrast", ["tuong p", "contrast"]),
        ("highlights", ["vung sang", "highlights"]),
        ("shadows", ["vung toi", "shadows"]),
        ("whites", ["mau trang", "whites"]),
        ("blacks", ["mau den", "blacks"]),
        ("texture", ["ket cau", "texture"]),
        ("clarity", ["do net", "do ro", "clarity"]),
        ("dehaze", ["giam mo", "khu mu", "dehaze"]),
        ("vignette", ["lam mo net", "vien", "vignett"]),
        ("sharpening", ["lam sac net", "sharpen"]),
        ("denoise", ["giam nhie", "noise"]),
        ("grain", ["grain"]),
    ]

    private static let CG_NOTE = "Color Grading (đang thu gọn — mở rộng để đọc số)"
    /// Mục nhận ra nhưng app không hỗ trợ.
    private static let IGNORE: [(String, String)] = [
        ("duong cong", "Đường cong"), ("tone curve", "Đường cong"), ("point curve", "Đường cong"),
        ("quang sai", "Khử quang sai màu"), ("chromatic", "Khử quang sai màu"),
        ("ong kinh", "Chỉnh ống kính"), ("lens", "Chỉnh ống kính"),
        ("mascara", "Mặt nạ"), ("maske", "Mặt nạ"), ("mask", "Mặt nạ"),
        ("hinh hoc", "Hình học"), ("geometry", "Hình học"), ("upright", "Hình học"),
        ("chinh mau", CG_NOTE), ("color grading", CG_NOTE), ("phan cap", CG_NOTE),
        ("nhu khi chup", "Như khi chụp"), ("as shot", "Như khi chụp"),
    ]

    private static func norm(_ s: String) -> String {
        let d = s.lowercased().decomposedStringWithCanonicalMapping
        var out = String.UnicodeScalarView()
        for u in d.unicodeScalars where u.properties.generalCategory != .nonspacingMark && u.properties.generalCategory != .spacingMark && u.properties.generalCategory != .enclosingMark { out.append(u) }
        return String(out).replacingOccurrences(of: "đ", with: "d")
    }

    private static func toNum(_ raw: String) -> Float? {
        Float(raw.replacingOccurrences(of: "−", with: "-").replacingOccurrences(of: "–", with: "-").replacingOccurrences(of: "—", with: "-")
            .replacingOccurrences(of: " ", with: "").replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "O", with: "0").replacingOccurrences(of: "o", with: "0"))
    }

    private static let TARGET_HUES: [Float] = [0, 35, 58, 120, 175, 228, 280, 325]
    private static func hueIndex(_ h: Float) -> Int {
        var best = 0; var bd: Float = 999
        for i in 0..<TARGET_HUES.count {
            var d = abs(h - TARGET_HUES[i]); if d > 180 { d = 360 - d }
            if d < bd { bd = d; best = i }
        }
        return best
    }

    private static func cgZone(_ label: String) -> Int? {
        if Rx("toan cuc|global|\\bchung\\b").test(label) { return 3 }
        if Rx("vung toi|shadow|bong toi").test(label) { return 0 }
        if Rx("vung giua|tong giua|midtone|\\bmid\\b").test(label) { return 1 }
        if Rx("vung sang|highlight").test(label) { return 2 }
        return nil
    }

    /// Chỉ số trong p.cal: 0 tint vùng tối, 1..6 = Đỏ H/S, Lá H/S, Dương H/S.
    private static func calIndex(_ label: String) -> Int? {
        if Rx("shadows? tint|tint (vung toi|shadows)|sac thai vung toi|sac do vung toi").test(label) { return 0 }
        let hasPrimary = Rx("primary|chu dao|co ban|hieu chuan|calibration").test(label) || Rx("^(red|green|blue) (hue|saturation)").test(label)
        if !hasPrimary { return nil }
        let c: Int
        if Rx("red|\\bdo\\b").test(label) { c = 0 }
        else if Rx("green|xanh la|luc").test(label) { c = 1 }
        else if Rx("blue|xanh duong|\\blam\\b").test(label) { c = 2 }
        else { return nil }
        let kind: Int
        if Rx("saturation|bao hoa").test(label) { kind = 1 }
        else if Rx("hue|sac do|sac thai|\\bmau\\b").test(label) { kind = 0 }
        else { return nil }
        return 1 + c * 2 + kind
    }

    private static func profileIndex(_ v: String) -> Int? {
        let n = norm(v)
        if n.contains("vivid") || n.contains("ruc ro") || n.contains("song dong") { return 2 }
        if n.contains("portrait") || n.contains("chan dung") { return 3 }
        if n.contains("landscape") || n.contains("phong canh") { return 4 }
        if n.contains("neutral") || n.contains("trung tinh") { return 5 }
        if n.contains("mau sac") || n.contains("color") || n.contains("adaptive") { return 1 }
        if n.contains("chuan") || n.contains("standard") { return 0 }
        return nil
    }

    private static func sg(_ v: Int) -> String { v > 0 ? "+\(v)" : "\(v)" }
    private static func roundI(_ f: Float) -> Int { Int(f.rounded()) }

    // ------------------------------------------------------------------ OCR

    private static func ocr(_ bmp: Bitmap) -> [El] {
        guard let cg = bmp.cgImage() else { return [] }
        let req = VNRecognizeTextRequest()
        req.recognitionLevel = .accurate
        req.usesLanguageCorrection = false
        if let langs = try? req.supportedRecognitionLanguages() {
            let want = langs.filter { $0.hasPrefix("vi") || $0.hasPrefix("en") }
            if !want.isEmpty { req.recognitionLanguages = want }
        }
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        try? handler.perform([req])
        var els: [El] = []
        for obs in req.results ?? [] {
            guard let cand = obs.topCandidates(1).first else { continue }
            let s = cand.string
            var i = s.startIndex
            while i < s.endIndex {
                while i < s.endIndex, s[i].isWhitespace { i = s.index(after: i) }
                if i >= s.endIndex { break }
                var j = i
                while j < s.endIndex, !s[j].isWhitespace { j = s.index(after: j) }
                func box(_ range: Range<String.Index>) -> Box? {
                    guard let r = try? cand.boundingBox(for: range) else { return nil }
                    let bb = r.boundingBox
                    return Box(left: Int(bb.minX * CGFloat(bmp.w)), top: Int((1 - bb.maxY) * CGFloat(bmp.h)),
                               right: Int(bb.maxX * CGFloat(bmp.w)), bottom: Int((1 - bb.minY) * CGFloat(bmp.h)))
                }
                // Vision hay gộp "H+5" / "S-10" / "L0" thành một từ: tách chữ cái H/S/L khỏi số (chia hộp theo tỉ lệ ký tự,
                // vì hộp của khoảng con không đáng tin) để bộ phân tích thấy từng phần tử
                let word = String(s[i..<j])
                if let wb = box(i..<j) {
                    if word.count >= 2, "HhSsLl".contains(word.first!), Rx("^[HhSsLl][+\\-−–—]?[\\dOo.,]+$").test(word) {
                        let mid = s.index(after: i)
                        let cut = wb.left + max(1, wb.width / word.count)
                        els.append(El(text: String(s[i..<mid]), box: Box(left: wb.left, top: wb.top, right: cut, bottom: wb.bottom)))
                        els.append(El(text: String(s[mid..<j]), box: Box(left: cut, top: wb.top, right: wb.right, bottom: wb.bottom)))
                    } else { els.append(El(text: word, box: wb)) }
                }
                i = j
            }
        }
        return els
    }

    static func recognize(_ src: CGImage) -> Result? {
        guard let bmp = Bitmap(src, minUpscaleTo: 1800) else { return nil }
        let els = ocr(bmp)
        if els.isEmpty { return nil }

        // gom các phần tử cùng một dòng theo toạ độ y
        let medH = max(els.map { $0.box.height }.sorted()[els.count / 2], 1)
        var groups: [[El]] = []
        for e in els.sorted(by: { $0.box.centerY < $1.box.centerY }) {
            if var r = groups.last {
                let avg = r.map { $0.box.centerY }.reduce(0, +) / Double(r.count)
                if abs(e.box.centerY - avg) < Double(medH) * 0.6 { r.append(e); groups[groups.count - 1] = r; continue }
            }
            groups.append([e])
        }
        let lines = groups.map { Row(els: $0.sorted { $0.box.left < $1.box.left }) }

        var p = FilterParams()
        var rows: [ParsedRow] = []
        var hsl = [Int](repeating: 0, count: FilterParams.hslSize); var hslCount = 0
        var cgv = [Int](repeating: 0, count: FilterParams.cgSize); var cgCount = 0
        var calv = [Int](repeating: 0, count: FilterParams.calSize); var calCount = 0
        func ok(_ l: String, _ raw: String, _ m: String) { rows.append(ParsedRow(label: L(l), raw: raw, mapped: L(m), status: .ok)) }
        func approx(_ l: String, _ raw: String, _ m: String) { rows.append(ParsedRow(label: L(l), raw: raw, mapped: L(m), status: .approx)) }
        func ignore(_ l: String, _ raw: String, _ why: String = "bỏ qua (chưa hỗ trợ)") { rows.append(ParsedRow(label: L(l), raw: raw, mapped: L(why), status: .ignored)) }

        for row in lines {
            let t = row.text
            #if DEBUG
            print("ROWDBG \(t)"); fflush(stdout)
            #endif
            let firstNum = NUM.first(t)
            var labelRaw = t.trimmingCharacters(in: .whitespaces)
            if let fn = firstNum, let r = Range(fn.range, in: t) {
                let before = String(t[t.startIndex..<(t.range(of: String(t[r]))?.lowerBound ?? r.lowerBound)]).trimmingCharacters(in: .whitespaces)
                if !before.isEmpty { labelRaw = before }
            }
            let label = norm(labelRaw)

            // ---------- Bộ pha màu (H S L) ----------
            if let m = HSL_ROW.first(t) {
                let g1 = HSL_ROW.group(m, 1, in: t), g2 = HSL_ROW.group(m, 2, in: t), g3 = HSL_ROW.group(m, 3, in: t)
                let zone = Rx("pha mau|mixer").test(label) ? nil : cgZone(label)
                if let zone = zone {
                    let h = min(max(roundI(toNum(g1) ?? 0), 0), 359), sa = min(max(roundI(toNum(g2) ?? 0), 0), 100), lu = min(max(roundI(toNum(g3) ?? 0), -100), 100)
                    cgv[zone * 3] = h; cgv[zone * 3 + 1] = sa; cgv[zone * 3 + 2] = lu; cgCount += 1
                    ok("Color Grading · \(CG_ZONES[zone])", "H \(h)  S \(sa)  L \(sg(lu))", "Grading \(CG_ZONES[zone]): Hue \(h)° · Sat \(sa) · Lum \(sg(lu))")
                    continue
                }
                let vals = [g1, g2, g3].map { min(max(roundI(toNum($0) ?? 0), -100), 100) }
                // OCR hay gộp vòng tròn màu với chữ H thành "OH"/"0H"
                let hEl = row.els.first { Rx("^\\W*[A-Za-z0]?[Hh]$").test($0.text.trimmingCharacters(in: .whitespaces)) }
                let idx = hEl.map { circleColor(bmp, row, $0) } ?? -1
                #if DEBUG
                print("HSLDBG idx=\(idx) hEl=\(hEl?.text ?? "nil") els=" + row.els.map { "\($0.text)@\($0.box.left),\($0.box.top),\($0.box.right),\($0.box.bottom)" }.joined(separator: " | "))
                fflush(stdout)
                #endif
                let raw = "H \(sg(vals[0]))  S \(sg(vals[1]))  L \(sg(vals[2]))"
                if idx >= 0 {
                    for i in 0...2 { hsl[idx * 3 + i] = vals[i] }
                    hslCount += 1
                    ok("Bộ pha màu · \(HSL_COLORS[idx])", raw, "HSL \(HSL_COLORS[idx]): H \(sg(vals[0])) · S \(sg(vals[1])) · L \(sg(vals[2]))")
                } else { ignore("Bộ pha màu", raw, "bỏ qua (không nhận ra màu của vòng tròn)") }
                continue
            }

            // ---------- Cấu hình (profile) ----------
            if Rx("cau hinh|profile").test(label) {
                let li = row.els.lastIndex { ["hinh", "profile"].contains(norm($0.text).trimmingCharacters(in: CharacterSet(charactersIn: ".:"))) }
                var value = li.map { row.els.dropFirst($0 + 1).map { $0.text }.joined(separator: " ") } ?? ""
                value = value.trimmingCharacters(in: .whitespaces); if value.isEmpty { value = "—" }
                if let idx = profileIndex(value) { p.profile = idx; approx("Cấu hình", value, "Profile \(PROFILES[idx]) (xấp xỉ)") }
                else { ignore("Cấu hình (profile)", value, "bỏ qua (profile không nhận ra)") }
                continue
            }

            // ---------- thanh trượt có giá trị số ----------
            let nums = NUM.all(t)
            let valueRaw = nums.last?.trimmingCharacters(in: .whitespaces)
            let v = valueRaw.flatMap { toNum($0) }
            let words = label.split(whereSeparator: { !($0.isLetter || $0.isNumber) }).map(String.init)
            if let v = v, let valueRaw = valueRaw {
                let iv0 = roundI(v)
                let lb = label.trimmingCharacters(in: .whitespaces)
                if lb == "can bang" || lb == "balance" { p.cgBalance = iv0; ok(labelRaw, valueRaw, "Color Grading Balance \(sg(iv0))"); continue }
                if lb == "hoa tron" || lb == "blending" { p.cgBlend = iv0; ok(labelRaw, valueRaw, "Color Grading Blending \(iv0)"); continue }
                if let ci = calIndex(label) {
                    calv[ci] = min(max(iv0, -100), 100); calCount += 1
                    ok(labelRaw, valueRaw, "Calibration \(["Tint vùng tối", "Đỏ Hue", "Đỏ Sat", "Xanh lá Hue", "Xanh lá Sat", "Xanh dương Hue", "Xanh dương Sat"][ci]) \(sg(iv0))")
                    continue
                }
            }
            var key = KEYS.first { $0.0 != "grain" && $0.1.contains { label.contains($0) } }?.0
            if key == nil && (words.first == "hat" || label.contains("grain")) { key = "grain" }

            if let key = key, let v = v, let valueRaw = valueRaw {
                let iv = roundI(v)
                switch key {
                case "exposure": p.exposure = min(max(roundI(v * 10), -30), 30); ok(labelRaw, valueRaw, "Exposure \(String(format: "%+.1f", v)) EV")
                case "contrast": p.tone = iv; ok(labelRaw, valueRaw, "Tone (tương phản) \(sg(iv))")
                case "highlights": p.highlights = iv; ok(labelRaw, valueRaw, "Highlights \(sg(iv))")
                case "shadows": p.shadows = iv; ok(labelRaw, valueRaw, "Shadows \(sg(iv))")
                case "whites": p.whites = iv; ok(labelRaw, valueRaw, "Whites \(sg(iv))")
                case "blacks": p.blacks = iv; ok(labelRaw, valueRaw, "Blacks \(sg(iv))")
                case "vibrance": p.vibrance = iv; ok(labelRaw, valueRaw, "Vibrance \(sg(iv))")
                case "saturation": p.saturation = iv; ok(labelRaw, valueRaw, "Saturation \(sg(iv))")
                case "tint": let t2 = roundI(v * 100 / 150); p.tint = t2; ok(labelRaw, valueRaw, "Tint \(sg(t2))")
                case "temp":
                    if abs(v) <= 150 { p.warmth = iv; ok(labelRaw, valueRaw, "Warmth \(sg(iv))") }
                    else {
                        // Kelvin (ảnh RAW): lấy mốc ánh sáng ban ngày 5500K
                        let w2 = min(max(roundI((v - 5500) / 50), -100), 100)
                        p.warmth = w2; approx(labelRaw, valueRaw + "K", "Warmth \(sg(w2)) (xấp xỉ, mốc 5500K)")
                    }
                case "texture": p.texture = iv; ok(labelRaw, valueRaw, "Texture \(sg(iv))")
                case "clarity": p.clarity = iv; ok(labelRaw, valueRaw, "Clarity \(sg(iv))")
                case "dehaze": p.dehaze = iv; ok(labelRaw, valueRaw, "Dehaze \(sg(iv))")
                case "vignette": p.vignette = min(max(-iv, -100), 100); approx(labelRaw, valueRaw, "Vignette \(sg(-iv)) (đảo dấu theo app)")
                case "sharpening": let s2 = min(max(roundI(v * 0.6), 0), 100); p.sharpness = s2; approx(labelRaw, valueRaw, "Sharpness +\(s2) (quy đổi)")
                case "denoise": p.denoise = min(max(iv, 0), 100); approx(labelRaw, valueRaw, "Giảm nhiễu màu \(iv) (chỉ khử nhiễu màu, giữ chi tiết)")
                case "grain":
                    let lv = iv <= 0 ? 0 : (iv <= 25 ? 1 : (iv <= 60 ? 2 : 3))
                    p.grain = lv; approx(labelRaw, valueRaw, "Grain \(LEVEL4[lv]) (quy đổi)")
                default: break
                }
                continue
            }

            // ---------- các mục nhận ra nhưng không hỗ trợ ----------
            let ig = IGNORE.first { label.contains($0.0) } ?? IGNORE.first { $0.0.count >= 4 && words.contains($0.0) }
            if let ig = ig {
                var shown = t.hasPrefix(labelRaw) ? String(t.dropFirst(labelRaw.count)).trimmingCharacters(in: .whitespaces) : t
                if shown.isEmpty { shown = "—" }
                let why: String
                switch ig.1 {
                case "Chỉnh ống kính", "Khử quang sai màu", "Hình học", "Như khi chụp": why = "bỏ qua (không ảnh hưởng màu)"
                case "Mặt nạ": why = "bỏ qua (chỉnh cục bộ chưa hỗ trợ)"
                case "Đường cong": why = "bỏ qua (chỉ có biểu tượng; chụp đồ thị đường cong để đọc)"
                default: why = "bỏ qua (chưa hỗ trợ)"
                }
                ignore(ig.1, shown, why)
                continue
            }
            if Rx("\\bcat\\b").test(label) {
                var shown = t.hasPrefix(labelRaw) ? String(t.dropFirst(labelRaw.count)).trimmingCharacters(in: .whitespaces) : t
                if shown.isEmpty { shown = "—" }
                ignore("Cắt", shown, "bỏ qua (không ảnh hưởng màu)")
            }
        }
        if hslCount > 0 { p.hsl = hsl }
        if cgCount > 0 { p.cg = cgv }
        if calCount > 0 { p.cal = calv }
        if !rows.contains(where: { $0.status != .ignored }) { return nil }
        return Result(params: p.sanitized(), rows: rows)
    }

    /// Gộp thêm đường cong đọc từ đồ thị (nếu ảnh là đồ thị đường cong và chưa có bảng thông số rõ ràng).
    static func withCurves(_ res: Result?, _ img: CGImage) -> Result? {
        if (res?.usedCount ?? 0) >= 4 { return res }
        let found = CurveExtractor.extract(img)
        if found.isEmpty { return res }
        var curves: [[Int]] = [[], [], [], []]
        var rows = res?.rows ?? []
        for f in found {
            curves[f.channel] = f.flat
            let pts = (0..<(f.flat.count / 2)).map { "(\(f.flat[$0 * 2]),\(f.flat[$0 * 2 + 1]))" }.joined(separator: " ")
            rows.append(ParsedRow(label: L("Đường cong · \(CURVE_NAMES[f.channel])"), raw: L("\(f.flat.count / 2) điểm"),
                                  mapped: L("Curve \(CURVE_NAMES[f.channel]): \(pts) (đọc từ đồ thị, xấp xỉ)"), status: .approx))
        }
        var p = res?.params ?? FilterParams()
        p.curves = curves
        return Result(params: p.sanitized(), rows: rows)
    }

    /// Màu của vòng tròn nằm giữa nhãn và chữ "H" (hoặc nằm ngay đầu phần tử "OH" nếu OCR gộp).
    private static func circleColor(_ bmp: Bitmap, _ row: Row, _ hEl: El) -> Int {
        let merged = hEl.text.trimmingCharacters(in: .whitespaces).count > 1
        let x0: Int, x1: Int
        if merged {
            x0 = hEl.box.left - 3
            x1 = hEl.box.left + Int(Float(hEl.box.height) * 1.1)
        } else {
            let before = row.els.filter { $0.box.right <= hEl.box.left + 2 && $0.text != hEl.text || ($0.box.right <= hEl.box.left + 2 && $0.box.left != hEl.box.left) }
            let glyph = before.last.flatMap { $0.text.trimmingCharacters(in: .whitespaces).count <= 1 && before.count >= 2 ? $0 : nil }
            let wordsEls = before.filter { e in (glyph.map { $0.box.left != e.box.left } ?? true) && e.text.trimmingCharacters(in: .whitespaces).count >= 2 }
            let labelRight = wordsEls.map { $0.box.right }.max() ?? (hEl.box.left - bmp.w / 6)
            x0 = glyph.map { $0.box.left - 3 } ?? (labelRight + 2)
            x1 = glyph.map { $0.box.right + 3 } ?? (hEl.box.left - 2)
        }
        let y0 = max(0, row.top - 6), y1 = min(bmp.h, row.bottom + 6)
        if x1 - x0 < 6 || y1 - y0 < 6 { return -1 }
        var sx = 0.0, sy = 0.0, n = 0
        for y in y0..<y1 { for x in max(0, x0)..<max(max(0, x0), min(bmp.w, x1)) {
            let hsv = colorToHSV(bmp.px[y * bmp.w + x])
            if hsv.s > 0.4 && hsv.v > 0.3 {
                let a = Double(hsv.h) * Double.pi / 180; sx += cos(a); sy += sin(a); n += 1
            }
        } }
        if n < 8 { return -1 }
        var h = Float(atan2(sy, sx) * 180 / Double.pi); if h < 0 { h += 360 }
        return hueIndex(h)
    }
}
