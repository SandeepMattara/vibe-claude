import SwiftUI
import UniformTypeIdentifiers

struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct SettingsView: View {
    @ObservedObject var prefs: Prefs
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var store: FilterStore
    @Environment(\.dismiss) private var dismiss
    @State private var exporting = false
    @State private var importing = false

    @ObservedObject private var lang = Lang.shared

    var body: some View {
        NavigationStack {
            Form {
                Section("Ngôn ngữ") {
                    Picker("Ngôn ngữ", selection: $lang.code) { ForEach(AppLang.allCases) { Text($0.label).tag($0.rawValue) } }.pickerStyle(.segmented)
                }
                if AdConfig.adsEnabled {
                    Section { NativeAdCard(slot: 100).listRowInsets(EdgeInsets(top: 6, leading: 14, bottom: 6, trailing: 14)).listRowBackground(Color.clear) }
                }
                Section("Định dạng ảnh lưu ra") {
                    Picker("Định dạng", selection: $prefs.format) { ForEach(OutFormat.allCases) { Text($0.label).tag($0) } }.pickerStyle(.inline).labelsHidden()
                    Text("Ảnh luôn được xử lý ở độ phân giải gốc, không resize, không làm mờ.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("Siêu dữ liệu (EXIF / GPS)") {
                    Picker("EXIF", selection: $prefs.exif) { ForEach(ExifMode.allCases) { Text($0.label).tag($0) } }.pickerStyle(.inline).labelsHidden()
                    Text("Áp dụng cho ảnh JPEG/HEIC lưu ra. Nên chọn xoá GPS nếu bạn định đăng ảnh lên mạng.").font(.footnote).foregroundStyle(.secondary)
                }
                Section("Ngày của ảnh sau khi lưu") {
                    Picker("Ngày", selection: $prefs.dateMode) { ForEach(DateMode.allCases) { Text($0.label).tag($0) } }.pickerStyle(.inline).labelsHidden()
                }
                Section("Filter có sẵn") {
                    Text("Đã ẩn \(store.state.hidden.count) filter có sẵn.").font(.footnote).foregroundStyle(.secondary)
                    Button("Khôi phục filter đã xoá") { store.restoreBuiltin(); model.message = L("Đã khôi phục filter có sẵn") }.disabled(store.state.hidden.isEmpty)
                }
                Section("Sao lưu & khôi phục") {
                    Button { exporting = true } label: { Label("Sao lưu filter (JSON)", systemImage: "square.and.arrow.up") }
                    Button { importing = true } label: { Label("Khôi phục từ file", systemImage: "square.and.arrow.down") }
                }
                Section("Quyền riêng tư") {
                    Text("• Chỉnh ảnh và áp filter đều xử lý ngay trên máy.\n• Filter và cài đặt chỉ nằm trong bộ nhớ riêng của app; dùng Sao lưu để chuyển sang máy khác.\n• Ảnh của bạn không bao giờ được tải lên.")
                        .font(.footnote)
                    AdPrivacyRow()
                }
                Section { Text("Leica Look 1.0 · \(store.builtin.count) filter có sẵn · \(Groups.builtin.count) nhóm").font(.footnote).foregroundStyle(.secondary) }
            }
            .navigationTitle("Cài đặt").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Xong") { dismiss() }.bold() } }
            .fileExporter(isPresented: $exporting, document: BackupDocument(data: store.exportBackup()), contentType: .json, defaultFilename: "leicalook_filters") { res in
                if case .success = res { model.message = L("Đã sao lưu filter") }
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .plainText]) { res in
                guard case .success(let url) = res else { return }
                let ok = url.startAccessingSecurityScopedResource(); defer { if ok { url.stopAccessingSecurityScopedResource() } }
                guard let d = try? Data(contentsOf: url) else { model.message = L("Không đọc được file"); return }
                let n = store.importBackup(d)
                model.message = n < 0 ? L("File sao lưu không hợp lệ") : L("Đã khôi phục \(n) filter")
            }
        }
    }
}

/// Dòng thông tin quảng cáo trong mục Quyền riêng tư (hiện khi bật quảng cáo).
struct AdPrivacyRow: View {
    var body: some View {
        if AdConfig.adsEnabled {
            Text("• Ứng dụng hiển thị quảng cáo của Google AdMob (banner và video xen kẽ). AdMob có thể dùng mã định danh quảng cáo của thiết bị, theo lựa chọn bạn đã đồng ý. Ảnh và filter của bạn không được gửi cho quảng cáo.").font(.footnote)
            Button("Quản lý quyền riêng tư quảng cáo") { Ads.shared.showPrivacyOptions() }.font(.footnote)
        }
    }
}
