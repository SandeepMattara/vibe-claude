import Foundation
import SwiftUI
import UIKit

/// Bộ đếm thế hệ an toàn đa luồng: dùng để bỏ qua kết quả render cũ ("chỉ lấy lần mới nhất").
final class Gen {
    private var v = 0; private let lock = NSLock()
    @discardableResult func bump() -> Int { lock.lock(); defer { lock.unlock() }; v += 1; return v }
    var value: Int { lock.lock(); defer { lock.unlock() }; return v }
}

@MainActor
final class AppModel: ObservableObject {
    let store: FilterStore
    let prefs = Prefs()

    // ---- tab
    @Published var tab = 0
    @Published var showSettings = false
    @Published var demoTune = false          // chỉ dùng để chụp ảnh giới thiệu: mở bảng chỉnh lại

    // ---- ảnh đang chỉnh
    @Published private(set) var photoData: Data?
    @Published private(set) var photoName = "photo"
    @Published private(set) var original: UIImage?
    @Published private(set) var preview: UIImage?
    @Published private(set) var loading = false
    @Published private(set) var fullPreview: UIImage?      // ảnh áp filter độ phân giải cao cho chế độ toàn màn hình
    @Published private(set) var fullOriginal: UIImage?
    @Published private(set) var fullLoading = false
    private var fullToken = 0
    private var previewImg: PixelImage?

    // ---- lựa chọn filter
    @Published private(set) var selectedId: String?
    @Published private(set) var edit: FilterParams?
    @Published var intensity: Float = 1
    @Published var group = Groups.suggest
    @Published private(set) var suggestions: [FilterItem] = []
    @Published private(set) var suggesting = false
    /// Tăng khi chọn filter khác / đặt lại chỉnh tinh: để trình chỉnh đường cong nạp lại dữ liệu.
    @Published private(set) var editEpoch = 0

    // ---- thumbnail
    @Published private(set) var thumbs: [String: UIImage] = [:]
    @Published private(set) var thumbOriginal: UIImage?
    @Published private(set) var thumbVersion = 0     // tăng khi nguồn thumbnail đổi: các ô thumbnail phải yêu cầu lại
    private var thumbImg: PixelImage
    private var thumbGen = 0
    private var thumbPending = Set<String>()
    private let thumbQueue: OperationQueue = { let q = OperationQueue(); q.maxConcurrentOperationCount = 2; q.qualityOfService = .userInitiated; return q }()
    private var suggestKey = ""
    private var suggestTask: Task<Void, Never>?

    // ---- trạng thái chung
    @Published var message: String?
    @Published var saveProgress: Float?
    @Published var saved: SavedPhoto?
    @Published var saveError: String?

    private let renderQueue = DispatchQueue(label: "leicalook.render", qos: .userInitiated)
    private let renderGen = Gen()
    private var storeObserver: Any?

    init(store: FilterStore) {
        self.store = store
        thumbImg = AppModel.sampleImage()
        thumbOriginal = AppModel.uiImage(thumbImg)
    }

    var effectiveParams: FilterParams? { edit ?? store.find(selectedId)?.params }
    var selected: FilterItem? { store.find(selectedId) }
    var hasPhoto: Bool { preview != nil }

    nonisolated static func uiImage(_ p: PixelImage) -> UIImage? { PhotoIO.cgImage(p.px, p.w, p.h).map { UIImage(cgImage: $0) } }

    // ------------------------------------------------------------ ảnh

    func loadPhoto(data: Data, name: String) {
        loading = true
        Task {
            let res: (PixelImage, PixelImage)? = await Task.detached(priority: .userInitiated) {
                guard let cg = PhotoIO.decode(data, maxSide: 1280), let big = PhotoIO.pixels(cg),
                      let small = PhotoIO.scaled(cg, maxSide: 200) else { return nil }
                return (big, small)
            }.value
            loading = false
            guard let (big, small) = res else { message = L("Không đọc được ảnh này"); return }
            photoData = data; photoName = name
            previewImg = big
            original = AppModel.uiImage(big); preview = original
            setThumbSource(small)
            selectedId = nil; edit = nil; intensity = 1
            group = Groups.suggest
            requestRender()
            refreshSuggestions()
        }
    }

    private func setThumbSource(_ p: PixelImage) {
        thumbImg = p; thumbOriginal = AppModel.uiImage(p)
        thumbGen += 1; thumbVersion += 1; thumbs = [:]; thumbPending = []
    }

    /// Ảnh mẫu tổng hợp (dải màu + thang xám + mảng tông da) để xem trước filter khi chưa chọn ảnh.
    static func sampleImage() -> PixelImage {
        let w = 200, h = 140
        var px = [UInt32](repeating: 0xFF000000, count: w * h)
        let skin: [UInt32] = [0x8D5A3C, 0xC68B63, 0xE0AC85, 0xF2CDB0, 0x6F9BD0, 0x4F8A4B, 0xD6C8A4, 0x808080]
        for y in 0..<h { for x in 0..<w {
            let fy = Float(y) / Float(h)
            var r: Float = 0, g: Float = 0, b: Float = 0
            if fy < 0.45 {
                let hh = Float(x) / Float(w) * 6; let f = hh - Float(Int(hh)); let q = 1 - f
                switch Int(hh) % 6 { case 0: (r, g, b) = (1, f, 0); case 1: (r, g, b) = (q, 1, 0); case 2: (r, g, b) = (0, 1, f)
                case 3: (r, g, b) = (0, q, 1); case 4: (r, g, b) = (f, 0, 1); default: (r, g, b) = (1, 0, q) }
            } else if fy < 0.62 { let v = Float(x) / Float(w - 1); (r, g, b) = (v, v, v) }
            else { let c = skin[min(7, x * 8 / w)]; r = Float((c >> 16) & 255) / 255; g = Float((c >> 8) & 255) / 255; b = Float(c & 255) / 255 }
            px[y * w + x] = 0xFF000000 | (UInt32(r * 255) << 16) | (UInt32(g * 255) << 8) | UInt32(b * 255)
        } }
        return PixelImage(w: w, h: h, px: px)
    }

    // ------------------------------------------------------------ xem toàn màn hình (độ phân giải cao)

    /// Dựng bản xem lớn (cạnh dài tới 2560px) của ảnh với filter đang chọn; trong lúc chờ vẫn hiện bản xem thường.
    func prepareFull() {
        guard let data = photoData else { return }
        fullToken += 1; let token = fullToken
        let params = effectiveParams, k = intensity
        fullLoading = true
        Task {
            let res: (UIImage?, UIImage?) = await Task.detached(priority: .userInitiated) {
                guard let cg = PhotoIO.decode(data, maxSide: 2560), let px = PhotoIO.pixels(cg) else { return (nil, nil) }
                let orig = AppModel.uiImage(px)
                guard let params = params else { return (orig, orig) }
                let out = FilterEngine(params).renderSmall(px.px, px.w, px.h, k)
                return (orig, PhotoIO.cgImage(out, px.w, px.h).map { UIImage(cgImage: $0) })
            }.value
            guard token == fullToken else { return }
            fullOriginal = res.0; fullPreview = res.1; fullLoading = false
        }
    }
    func clearFull() { fullToken += 1; fullPreview = nil; fullOriginal = nil; fullLoading = false }

    // ------------------------------------------------------------ render preview (chỉ lấy lần mới nhất)

    func requestRender() {
        guard let img = previewImg else { return }
        let gen = renderGen.bump()
        let params = effectiveParams, k = intensity
        let g = renderGen
        renderQueue.async { [weak self] in
            if g.value != gen { return }
            let out: UIImage?
            if let params = params {
                let px = FilterEngine(params).renderSmall(img.px, img.w, img.h, k)
                out = PhotoIO.cgImage(px, img.w, img.h).map { UIImage(cgImage: $0) }
            } else { out = nil }
            DispatchQueue.main.async {
                guard let self = self, g.value == gen else { return }
                self.preview = out ?? self.original
            }
        }
    }

    // ------------------------------------------------------------ gợi ý

    func refreshSuggestions() {
        guard previewImg != nil else { return }
        let items = store.visibleItems()
        let key = "\(photoName)|\(items.count)|\(items.reduce(0) { $0 &+ $1.id.hashValue })|\(thumbGen)"
        if key == suggestKey && !suggestions.isEmpty { return }
        suggestKey = key
        let src = thumbImg
        let st = store
        let usage = Dictionary(uniqueKeysWithValues: items.map { ($0.id, st.usage($0.id)) })
        let favs = st.state.favs
        suggestTask?.cancel()
        suggesting = true
        suggestTask = Task {
            let res = await Task.detached(priority: .utility) {
                Aesthetics.suggest(items: items, src: src.px, w: src.w, h: src.h, usage: { usage[$0] ?? 0 }, isFav: { favs.contains($0) })
            }.value
            if Task.isCancelled { return }
            suggestions = res; suggesting = false
        }
    }

    // ------------------------------------------------------------ thumbnail

    func ensureThumb(_ item: FilterItem) {
        if thumbs[item.id] != nil || !thumbPending.insert(item.id).inserted { return }
        let gen = thumbGen, src = thumbImg, params = item.params
        thumbQueue.addOperation { [weak self] in
            let out = FilterEngine(params).renderSmall(src.px, src.w, src.h, 1)
            let img = PhotoIO.cgImage(out, src.w, src.h).map { UIImage(cgImage: $0) }
            DispatchQueue.main.async {
                guard let self = self, gen == self.thumbGen, let img = img else { return }
                self.thumbs[item.id] = img
            }
        }
    }

    /// Ảnh thumbnail với filter cho một bộ thông số bất kỳ (xem trước khi nhập filter).
    func renderThumb(_ p: FilterParams) async -> UIImage? {
        let src = thumbImg
        return await Task.detached(priority: .userInitiated) {
            let out = FilterEngine(p).renderSmall(src.px, src.w, src.h, 1)
            return PhotoIO.cgImage(out, src.w, src.h).map { UIImage(cgImage: $0) }
        }.value
    }

    // ------------------------------------------------------------ chọn / chỉnh

    func select(_ item: FilterItem?) {
        selectedId = item?.id; edit = nil; editEpoch += 1
        requestRender()
    }

    func changeEdit(_ p: FilterParams?) { edit = p?.sanitized(); requestRender() }
    func resetEdit() { edit = nil; editEpoch += 1; requestRender() }

    func mutate(_ f: (inout FilterParams) -> Void) {
        guard var p = effectiveParams else { return }
        f(&p); changeEdit(p)
    }

    func binding(_ kp: WritableKeyPath<FilterParams, Int>) -> Binding<Int> {
        Binding(get: { [unowned self] in self.effectiveParams?[keyPath: kp] ?? 0 }, set: { [unowned self] v in self.mutate { $0[keyPath: kp] = v } })
    }

    func binding(_ kp: WritableKeyPath<FilterParams, [Int]>, _ i: Int) -> Binding<Int> {
        Binding(get: { [unowned self] in (self.effectiveParams?[keyPath: kp])?[i] ?? 0 }, set: { [unowned self] v in self.mutate { $0[keyPath: kp][i] = v } })
    }

    func saveEditedAsNew(name: String, group grp: String) {
        guard let p = effectiveParams else { return }
        let item = store.addUser(name: name, group: grp, params: p)
        selectedId = item.id; edit = nil; group = item.group
        message = L("Đã lưu filter “\(item.name)”")
        requestRender()
    }

    func toggleFav(_ id: String) { store.toggleFav(id) }

    // ------------------------------------------------------------ lưu ảnh

    func saveCurrent() {
        guard saveProgress == nil, let data = photoData, let params = effectiveParams else {
            if photoData != nil { message = L("Hãy chọn một filter trước") }
            return
        }
        guard Ads.shared.gateExport() else {              // đủ 5 ảnh: phải xem video mới xuất tiếp
            if !Ads.shared.showRewardPrompt { message = L("Đang chuẩn bị video, vui lòng thử lại sau vài giây") }
            return
        }
        let label = selected?.name ?? "Edit"
        let k = intensity
        saveProgress = 0
        let name = fileBase(photoName, label)
        let fmt = prefs.format, ex = prefs.exif, dt = prefs.dateMode
        Task {
            do {
                let s = try await PhotoIO.renderAndSave(data: data, params: params, intensity: k, name: name, format: fmt, exif: ex, date: dt) { p in
                    Task { @MainActor in self.saveProgress = p }
                }
                if let id = selectedId { store.recordUse(id, weight: 1) }
                saveProgress = nil
                saved = s
                Ads.shared.recordExport()
            } catch {
                saveProgress = nil
                saveError = error.localizedDescription
            }
        }
    }

    private func fileBase(_ src: String, _ filter: String) -> String {
        let f = String(filter.filter { $0.isLetter || $0.isNumber }.prefix(24))
        let s = String(src.filter { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }.prefix(40))
        return "\(s.isEmpty ? "photo" : s)_LL_\(f)_\(Int(Date().timeIntervalSince1970) % 100000)"
    }

    func delete(_ item: FilterItem) {
        store.delete(item.id)
        if selectedId == item.id { select(nil) }
        message = L(item.builtin ? "Đã ẩn “\(item.name)” (khôi phục trong Cài đặt)" : "Đã xoá “\(item.name)”")
    }
}

extension FilterParams {
    /// Gộp hai bộ thông số đọc từ hai ảnh khác nhau: giá trị khác mặc định của [other] ghi đè.
    func merged(with other: FilterParams) -> FilterParams { mergedScalars(other) }

    fileprivate func mergedScalars(_ other: FilterParams) -> FilterParams {
        let d = FilterParams()
        var r = self
        func take(_ kp: WritableKeyPath<FilterParams, Int>) { if other[keyPath: kp] != d[keyPath: kp] { r[keyPath: kp] = other[keyPath: kp] } }
        let kps: [WritableKeyPath<FilterParams, Int>] = [\.base, \.tone, \.color, \.exposure, \.aura, \.halo, \.grain, \.warmth, \.hue, \.highlights, \.shadows,
            \.warmBoost, \.coolBoost, \.sharpness, \.vignette, \.tint, \.fade, \.splitAmount, \.shadowHue, \.highlightHue, \.bwFilter, \.sepia,
            \.whites, \.blacks, \.vibrance, \.saturation, \.dehaze, \.clarity, \.texture, \.cgBlend, \.cgBalance, \.profile, \.denoise]
        for kp in kps { take(kp) }
        for i in 0..<hsl.count where other.hsl[i] != 0 { r.hsl[i] = other.hsl[i] }
        for i in 0..<cg.count where other.cg[i] != 0 { r.cg[i] = other.cg[i] }
        for i in 0..<cal.count where other.cal[i] != 0 { r.cal[i] = other.cal[i] }
        for i in 0..<4 where other.curves[i].count >= 4 { r.curves[i] = other.curves[i] }
        return r.sanitized()
    }
}

/// Cài đặt người dùng (lưu trong UserDefaults, chỉ nằm trong máy).
final class Prefs: ObservableObject {
    private let d = UserDefaults.standard
    @Published var format: OutFormat { didSet { d.set(format.rawValue, forKey: "format") } }
    @Published var exif: ExifMode { didSet { d.set(exif.rawValue, forKey: "exif") } }
    @Published var dateMode: DateMode { didSet { d.set(dateMode.rawValue, forKey: "dateMode") } }
    init() {
        format = OutFormat(rawValue: UserDefaults.standard.string(forKey: "format") ?? "") ?? .jpeg100
        exif = ExifMode(rawValue: UserDefaults.standard.string(forKey: "exif") ?? "") ?? .keep
        dateMode = DateMode(rawValue: UserDefaults.standard.string(forKey: "dateMode") ?? "") ?? .saveTime
    }
}
