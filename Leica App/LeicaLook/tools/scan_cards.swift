// Quét thư mục thẻ filter vivo (jpg): OCR tiêu đề + đọc QR + dòng "Code:".
// Chạy lúc TẠO APP trên máy tính (macOS). Xuất JSON lines ra stdout.
// Dùng: swiftc -O scan_cards.swift -o scan_cards && ./scan_cards "<thư mục>" > cards.jsonl
import Vision
import AppKit

let dir = CommandLine.arguments[1]
let files = try! FileManager.default.contentsOfDirectory(atPath: dir).filter { $0.lowercased().hasSuffix(".jpg") }.sorted()
for f in files {
    guard let img = NSImage(contentsOf: URL(fileURLWithPath: dir + "/" + f)),
          let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { continue }
    let text = VNRecognizeTextRequest()
    text.recognitionLevel = .accurate
    text.usesLanguageCorrection = false
    let bc = VNDetectBarcodesRequest()
    try? VNImageRequestHandler(cgImage: cg).perform([text, bc])
    var title = "", code = ""
    for o in text.results ?? [] {
        guard let t = o.topCandidates(1).first?.string else { continue }
        if o.boundingBox.midY > 0.8 && o.boundingBox.midY < 0.9 && title.isEmpty { title = t }
        if t.hasPrefix("Code:") { code = t }
    }
    let qr = (bc.results ?? []).compactMap { $0.payloadStringValue }.first ?? ""
    let obj: [String: String] = ["file": f, "title": title, "code": code, "qr": qr]
    let data = try! JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys])
    print(String(data: data, encoding: .utf8)!)
}
