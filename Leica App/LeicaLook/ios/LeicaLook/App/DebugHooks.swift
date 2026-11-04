#if DEBUG
import Foundation
import UIKit

/// Lối vào kiểm thử (chỉ bản Debug): nạp ảnh/ chọn filter / chạy OCR Lightroom bằng tham số dòng lệnh khi mở app.
extension AppModel {
    func debugHooks() async {
        let a = ProcessInfo.processInfo.arguments
        func arg(_ k: String) -> String? { a.firstIndex(of: k).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil } }
        func path(_ p: String) -> String { p.hasPrefix("/") ? p : (NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true).first ?? "") + "/" + p }
        if let l = arg("-demoLang") { Lang.shared.code = l }
        if let tab = arg("-demoTab"), let t = Int(tab) { self.tab = t }
        if let pth = arg("-demoPhoto"), let d = FileManager.default.contents(atPath: path(pth)) {
            loadPhoto(data: d, name: "demo")
            try? await Task.sleep(nanoseconds: 1_500_000_000)
        }
        if let name = arg("-demoFilter"), let f = store.visibleItems().first(where: { $0.name == name }) {
            select(f); group = f.group
        }
        if let g = arg("-demoGroup") { group = g }
        if arg("-demoSweep") != nil {          // chọn lần lượt từng filter (gợi ý trước) để dò lỗi bộ nhớ
            for _ in 0..<80 where suggestions.isEmpty { try? await Task.sleep(nanoseconds: 500_000_000) }
            group = Groups.suggest
            let all = suggestions + store.visibleItems().filter { f in !suggestions.contains(where: { $0.id == f.id }) }
            for (i, f) in all.enumerated() { select(f); try? await Task.sleep(nanoseconds: 250_000_000); if i % 20 == 0 { print("SWEEP \(i)/\(all.count) \(f.name)"); fflush(stdout) } }
            print("SWEEP DONE"); fflush(stdout)
        }
        if arg("-demoSave") != nil { saveCurrent() }
        if arg("-demoSettings") != nil { showSettings = true }
        if arg("-demoTune") != nil { demoTune = true }
    }
}
#endif
