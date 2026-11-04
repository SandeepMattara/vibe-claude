import Foundation
import SwiftUI

/// Ngôn ngữ giao diện: người dùng chọn trong Cài đặt; mặc định theo ngôn ngữ của máy (Việt nếu máy dùng tiếng Việt, ngược lại English).
enum AppLang: String, CaseIterable, Identifiable {
    case vi, en
    var id: String { rawValue }
    var label: String { self == .vi ? "Tiếng Việt" : "English" }
}

final class Lang: ObservableObject {
    static let shared = Lang()
    @Published var code: String { didSet { UserDefaults.standard.set(code, forKey: "lang"); rebuild() } }
    private(set) var bundle: Bundle = .main
    private var patterns: [(NSRegularExpression, String)] = []      // khoá có %@ / %lld -> bản dịch

    var locale: Locale { Locale(identifier: code) }

    private init() {
        let saved = UserDefaults.standard.string(forKey: "lang")
        let device = (Locale.preferredLanguages.first ?? "vi").hasPrefix("vi") ? "vi" : "en"
        code = AppLang(rawValue: saved ?? "")?.rawValue ?? device
        rebuild()
    }

    private func rebuild() {
        if let p = Bundle.main.path(forResource: code, ofType: "lproj"), let b = Bundle(path: p) { bundle = b } else { bundle = .main }
        patterns = []
        guard code != "vi",
              let url = bundle.url(forResource: "Localizable", withExtension: "strings"),
              let dict = NSDictionary(contentsOf: url) as? [String: String] else { return }
        for (k, v) in dict where k.contains("%@") || k.contains("%lld") {
            var esc = NSRegularExpression.escapedPattern(for: k)
            esc = esc.replacingOccurrences(of: "%@", with: "(.+?)").replacingOccurrences(of: "%lld", with: "(-?\\d+)")
            if let re = try? NSRegularExpression(pattern: "^" + esc + "$", options: [.dotMatchesLineSeparators]) { patterns.append((re, v)) }
        }
    }

    /// Dịch một chuỗi (khớp chính xác, hoặc theo mẫu có %@ / %lld).
    func tr(_ s: String) -> String {
        if code == "vi" { return s }
        let exact = bundle.localizedString(forKey: s, value: nil, table: nil)
        if exact != s { return exact }
        for (re, tpl) in patterns {
            let ns = s as NSString
            guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { continue }
            var out = tpl
            for i in 1..<m.numberOfRanges {
                let part = ns.substring(with: m.range(at: i))
                if let r = out.range(of: "%@") ?? out.range(of: "%lld") { out.replaceSubrange(r, with: L(part)) }
            }
            return out
        }
        return s
    }
}

/// Dịch theo ngôn ngữ đang chọn.
func L(_ s: String) -> String { Lang.shared.tr(s) }
