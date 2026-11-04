import SwiftUI
import PhotosUI
import UIKit

private let LR_LINK = "https://lightroom.adobe.com/learn/discover"

/// Tạo filter từ thông số Lightroom: nút chọn/chụp ảnh bảng thông số + hướng dẫn đầy đủ có hình.
struct CreateView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.openURL) private var openURL
    @State private var lrPicks: [PhotosPickerItem] = []
    @State private var camera = false
    @State private var linkCopied = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                pickCard
                Text("Lightroom có sẵn hàng nghìn preset miễn phí trong cộng đồng. Chỉ cần chụp phần thông số của preset, app sẽ đọc chữ ngay trên máy và tạo filter tương ứng.")
                    .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)

                StepCard(1, "Vào cộng đồng Lightroom") {
                    Text("Mở trang cộng đồng (Discover) của Lightroom bằng trình duyệt trên điện thoại hoặc máy tính:").font(.subheadline)
                    Text(LR_LINK).font(.subheadline.weight(.medium)).foregroundStyle(Color.leicaRed)
                    HStack(spacing: 8) {
                        Button { if let u = URL(string: LR_LINK) { openURL(u) } } label: { Label("Mở trang", systemImage: "safari") }.buttonStyle(.bordered)
                        Button { UIPasteboard.general.string = LR_LINK; linkCopied = true } label: { Label(linkCopied ? "Đã sao chép" : "Sao chép link", systemImage: "doc.on.doc") }.buttonStyle(.bordered)
                    }
                    Text("Link được mở trong trình duyệt của máy bạn.").font(.caption).foregroundStyle(.secondary)
                }
                StepCard(2, "Chọn preset ưa thích") {
                    Text("Duyệt các preset và bấm vào preset bạn thích. Khoanh đỏ là dải preset/biến thể bên dưới ảnh.").font(.subheadline)
                    GuideImage("guide_lr_step2")
                }
                StepCard(3, "Chỉ chụp phần thông số") {
                    Text("Cột bên phải (tab “Chỉnh sửa”) liệt kê toàn bộ thông số của preset (khoanh đỏ). Hãy chụp màn hình rồi cắt, chỉ giữ phần thông số:").font(.subheadline)
                    GuideImage("guide_lr_step3")
                    Text("Ảnh sau khi cắt (ví dụ):").font(.subheadline).padding(.top, 2)
                    Image("guide_lr_crop").resizable().scaledToFit().frame(width: 170).clipShape(RoundedRectangle(cornerRadius: 8)).frame(maxWidth: .infinity)
                    Tip("Chữ càng rõ càng tốt: phóng to trình duyệt nếu chữ nhỏ.")
                    Tip("Bảng quá dài thì thu nhỏ trang (Ctrl/Cmd và dấu −) để vừa trong một ảnh.")
                    Tip("Mục “Bộ pha màu” và “Chỉnh màu”: để thấy đủ vòng tròn màu cùng các số H/S/L trên từng dòng.")
                    Tip("Mục “Đường cong điểm” chỉ hiện biểu tượng nên không có số; muốn lấy đường cong hãy chụp riêng đồ thị đường cong.")
                }
                StepCard(4, "Xem thông số và tạo filter") {
                    Text("Quay lại đầu trang, bấm “Chọn ảnh” (hoặc “Chụp ảnh”) rồi chọn ảnh bảng thông số. Có thể chọn nhiều ảnh để gộp kết quả.").font(.subheadline)
                    Text("App hiện từng dòng đọc được để bạn kiểm tra:").font(.subheadline)
                    Legend(.green, "Xanh: áp dụng đúng giá trị")
                    Legend(Color.gold, "Vàng: quy đổi gần đúng (nhiệt độ Kelvin, hạt, vignette…)")
                    Legend(.gray, "Xám: nhận ra nhưng bỏ qua (mặt nạ, ống kính, hình học…)")
                    Text("Kiểm tra xong, đặt tên, chọn nhóm (mặc định “Lightroom”, hoặc “＋ Nhóm mới”) rồi bấm Thêm. Filter mới nằm trong nhóm đó, dùng như mọi filter khác.").font(.subheadline)
                    Text("Lightroom và app tính màu hơi khác nhau nên kết quả là gần giống. Dùng “Chỉnh lại” để tinh chỉnh nếu cần.").font(.caption).foregroundStyle(.secondary)
                }
                if AdConfig.adsEnabled { NativeAdCard() }
            }.padding(16)
        }
        .onChange(of: lrPicks) { _, items in
            guard !items.isEmpty else { return }
            Task {
                var datas: [Data] = []
                for it in items { if let d = try? await it.loadTransferable(type: Data.self) { datas.append(d) } }
                lrPicks = []
                if datas.isEmpty { model.message = L("Không đọc được ảnh") } else { model.importLightroom(datas) }
            }
        }
        .fullScreenCover(isPresented: $camera) {
            CameraPicker { data in camera = false; if let d = data { model.importLightroom([d]) } }.ignoresSafeArea()
        }
    }

    private var pickCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Từ thông số Lightroom", systemImage: "wand.and.stars").font(.headline).foregroundStyle(Color.leicaRed)
            Text("Chụp màn hình bảng “Chỉnh sửa” của Lightroom (Vùng sáng, Vùng tối, Độ rực màu, Bộ pha màu, Đường cong…). App đọc chữ ngay trên máy và tạo filter gần giống. Có thể chọn nhiều ảnh chụp (mỗi ảnh một phần bảng) — kết quả được gộp lại.")
                .font(.footnote).foregroundStyle(.secondary)
            HStack(spacing: 10) {
                PhotosPicker(selection: $lrPicks, maxSelectionCount: 6, matching: .images) {
                    Label("Chọn ảnh", systemImage: "photo.on.rectangle").frame(maxWidth: .infinity)
                }.buttonStyle(.borderedProminent)
                Button { camera = true } label: { Label("Chụp ảnh", systemImage: "camera").frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered).disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.leicaRed.opacity(0.6), lineWidth: 1))
    }
}

struct StepCard<C: View>: View {
    let number: Int
    let title: LocalizedStringKey
    let content: C
    init(_ number: Int, _ title: LocalizedStringKey, @ViewBuilder _ content: () -> C) { self.number = number; self.title = title; self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("\(number)").font(.system(size: 14, weight: .bold)).foregroundStyle(.white).frame(width: 26, height: 26).background(Color.leicaRed, in: Circle())
                Text(title).font(.headline)
            }
            content
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct GuideImage: View {
    let name: String
    init(_ name: String) { self.name = name }
    var body: some View { Image(name).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 8)).frame(maxWidth: .infinity) }
}

struct Tip: View {
    let text: LocalizedStringKey
    init(_ text: LocalizedStringKey) { self.text = text }
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•").foregroundStyle(Color.leicaRed).bold()
            Text(text).font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct Legend: View {
    let color: Color
    let text: LocalizedStringKey
    init(_ color: Color, _ text: LocalizedStringKey) { self.color = color; self.text = text }
    var body: some View {
        HStack(spacing: 8) { Circle().fill(color).frame(width: 10, height: 10); Text(text).font(.caption) }
    }
}

struct CameraPicker: UIViewControllerRepresentable {
    let onDone: (Data?) -> Void
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController(); p.sourceType = .camera; p.delegate = context.coordinator; return p
    }
    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coord { Coord(onDone) }
    final class Coord: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onDone: (Data?) -> Void
        init(_ d: @escaping (Data?) -> Void) { onDone = d }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onDone((info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.95))
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onDone(nil) }
    }
}

/// Chọn nhóm: nhóm có sẵn hoặc tạo nhóm mới.
struct GroupChooser: View {
    @EnvironmentObject var store: FilterStore
    @Binding var group: String
    @State private var choice = ""
    @State private var newName = ""
    private let newTag = "__new__"
    var body: some View {
        Picker("Nhóm", selection: $choice) {
            ForEach(store.allGroups() + (store.allGroups().contains(Groups.lightroom) ? [] : [Groups.lightroom]), id: \.self) { Text(L($0)).tag($0) }
            Text("＋ Nhóm mới…").tag(newTag)
        }
        .onAppear { choice = group; if choice.isEmpty { choice = Groups.mine } }
        .onChange(of: choice) { _, c in if c != newTag { group = c } else { group = newName } }
        if choice == newTag {
            TextField("Tên nhóm mới", text: $newName).onChange(of: newName) { _, n in group = n }
        }
    }
}

/// Hộp đặt tên + chọn nhóm khi lưu filter.
struct NameGroupSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @State var name: String
    let note: String?
    @State var group: String
    let onConfirm: (String, String) -> Void
    init(title: String, initialName: String, note: String?, initialGroup: String, onConfirm: @escaping (String, String) -> Void) {
        self.title = title; _name = State(initialValue: initialName); self.note = note; _group = State(initialValue: initialGroup); self.onConfirm = onConfirm
    }
    var body: some View {
        NavigationStack {
            Form {
                if let n = note { Section { Text(n).font(.footnote).foregroundStyle(.secondary) } }
                Section("Tên filter") { TextField("Tên", text: $name) }
                Section { GroupChooser(group: $group) }
            }
            .navigationTitle(L(title)).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Huỷ") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) { Button("Lưu") { onConfirm(name, group); dismiss() }.bold().disabled(name.trimmingCharacters(in: .whitespaces).isEmpty) }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Kết quả nhập filter từ Lightroom: xem trước, danh sách dòng đọc được, đặt tên + nhóm.
struct ImportSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let pending: PendingImport
    @State private var name = ""
    @State private var group = ""
    @State private var thumb: UIImage?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        ZStack { RoundedRectangle(cornerRadius: 10).fill(Color.card)
                            if let t = thumb { Image(uiImage: t).resizable().scaledToFill() } else { ProgressView() } }
                            .frame(width: 120, height: 84).clipShape(RoundedRectangle(cornerRadius: 10))
                        Text("Xem trước trên ảnh mẫu").font(.footnote).foregroundStyle(.secondary)
                    }
                    if let n = pending.note { Text(n).font(.footnote).foregroundStyle(.secondary) }
                }
                if let rows = pending.rows, !rows.isEmpty {
                    Section("Các dòng đã đọc") {
                        ForEach(rows) { r in
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: r.status == .ok ? "checkmark.circle.fill" : (r.status == .approx ? "circle.lefthalf.filled" : "minus.circle"))
                                    .foregroundStyle(r.status == .ok ? Color.green : (r.status == .approx ? Color.orange : Color.secondary))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(r.label).font(.subheadline)
                                    Text(r.mapped).font(.caption).foregroundStyle(r.status == .ignored ? Color.secondary : Color.primary.opacity(0.8))
                                }
                                Spacer(); Text(r.raw).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("Tên filter") { TextField("Tên", text: $name) }
                Section { GroupChooser(group: $group) }
            }
            .navigationTitle("Thêm filter").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Huỷ") { model.pending = nil } }
                ToolbarItem(placement: .topBarTrailing) { Button("Thêm") { model.confirmImport(name: name, group: group) }.bold().disabled(name.trimmingCharacters(in: .whitespaces).isEmpty) }
            }
            .onAppear { name = pending.name; group = pending.defaultGroup }
            .task { thumb = await model.renderThumb(pending.params) }
        }
        .presentationDetents([.large])
    }
}
