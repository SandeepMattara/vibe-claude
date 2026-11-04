import Foundation

/// Kết quả import: tên (nếu có) + thông số đã được sanitize.
struct Imported { let name: String?; let params: FilterParams }

enum Sanitize {
    /// Tên an toàn: bỏ ký tự điều khiển, cắt 40 ký tự; rỗng -> nil.
    static func name(_ raw: String?) -> String? {
        guard let raw = raw else { return nil }
        let s = String(raw.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }).trimmingCharacters(in: .whitespacesAndNewlines)
        let t = String(s.prefix(40))
        return t.isEmpty ? nil : t
    }
}

/// Đọc mã/QR của vivo. Chấp nhận: URL chứa bitCode=...&name=..., chuỗi "#xxxx#", hoặc chuỗi base64 trần (13 byte).
enum VivoCodec {
    static func parse(_ textRaw: String) -> Imported? {
        var text = textRaw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty || text.count > 2000 { return nil }
        if !text.contains("bitCode=") && text.contains("%") { text = text.removingPercentEncoding ?? text }
        var code: String?
        var name: String?
        if text.contains("bitCode=") {
            let query = text.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false).dropFirst().first.map(String.init) ?? ""
            var map: [String: String] = [:]
            for part in query.split(separator: "&") {
                guard let i = part.firstIndex(of: "="), i != part.startIndex else { continue }
                let k = String(part[part.startIndex..<i]); let v = String(part[part.index(after: i)...])
                map[k] = v.removingPercentEncoding ?? ""
            }
            code = map["bitCode"]
            if let n = map["name"], let d = b64(n) { name = String(data: d, encoding: .utf8) }
        } else { code = text }
        guard var c = code?.trimmingCharacters(in: .whitespaces) else { return nil }
        c = c.trimmingCharacters(in: CharacterSet(charactersIn: "#")).trimmingCharacters(in: .whitespaces)
        let okChars = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_+/="))
        if c.count < 16 || c.count > 64 || c.unicodeScalars.contains(where: { !okChars.contains($0) }) { return nil }
        guard let b = b64(c), b.count >= 13, b.count <= 32, b[0] == 0x10 else { return nil }
        func s(_ i: Int) -> Int { Int(Int8(bitPattern: b[i])) }
        func u(_ i: Int) -> Int { Int(b[i]) }
        var p = FilterParams()
        p.base = u(1); p.exposure = s(2)
        p.aura = u(3) & 3; p.halo = (u(3) >> 2) & 3; p.grain = (u(3) >> 4) & 3
        p.warmth = s(4); p.hue = s(5); p.highlights = s(6); p.shadows = s(7); p.tone = s(8); p.color = s(9)
        p.warmBoost = u(10) & 3; p.coolBoost = (u(10) >> 2) & 3
        p.sharpness = s(11); p.vignette = s(12)
        return Imported(name: Sanitize.name(name), params: p.sanitized())
    }

    private static func b64(_ s: String) -> Data? {
        var t = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while t.count % 4 != 0 { t += "=" }
        return Data(base64Encoded: t)
    }

    /// Dùng khi cần xuất lại mã vivo (không dùng tham số mở rộng).
    static func encode(_ p: FilterParams) -> String {
        var b = [UInt8](repeating: 0, count: 13)
        func by(_ v: Int) -> UInt8 { UInt8(truncatingIfNeeded: v) }
        b[0] = 0x10; b[1] = by(p.base); b[2] = by(p.exposure)
        b[3] = by(p.aura | (p.halo << 2) | (p.grain << 4))
        b[4] = by(p.warmth); b[5] = by(p.hue); b[6] = by(p.highlights); b[7] = by(p.shadows)
        b[8] = by(p.tone); b[9] = by(p.color)
        b[10] = by(p.warmBoost | (p.coolBoost << 2))
        b[11] = by(p.sharpness); b[12] = by(p.vignette)
        let s = Data(b).base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        return "#" + s + "#"
    }
}

/// Định dạng QR riêng của app (giữ cả thông số mở rộng): LL1;<tên>;<các số cách nhau bởi dấu phẩy>
enum ShareCodec {
    private static let prefix = "LL1;"

    static func encode(_ name: String, _ p: FilterParams) -> String {
        prefix + (Sanitize.name(name) ?? "").replacingOccurrences(of: ";", with: " ") + ";" + p.toArray().map(String.init).joined(separator: ",")
    }

    static func parse(_ textRaw: String) -> Imported? {
        let text = textRaw.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.hasPrefix(prefix) || text.count > 1800 { return nil }
        let parts = String(text.dropFirst(prefix.count)).components(separatedBy: ";")
        if parts.count != 2 { return nil }
        var nums: [Int] = []
        for s in parts[1].split(separator: ",") { guard let v = Int(s.trimmingCharacters(in: .whitespaces)) else { return nil }; nums.append(v) }
        guard let p = FilterParams.fromArray(nums) else { return nil }
        return Imported(name: Sanitize.name(parts[0]), params: p)
    }
}

/// Nhận mọi loại mã mà app hiểu.
enum AnyCodec {
    static func parse(_ text: String) -> Imported? { ShareCodec.parse(text) ?? VivoCodec.parse(text) }
}
