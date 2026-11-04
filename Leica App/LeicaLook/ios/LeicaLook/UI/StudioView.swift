import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct StudioView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var store: FilterStore
    @State private var picked: PhotosPickerItem?
    @State private var showFiles = false
    @State private var tuning = false
    @State private var fullScreen = false
    @State private var saveDialog = false
    @State private var held = false
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                previewArea
                if tuning {
                    // bảng Chỉnh lại chỉ cao ~45% màn hình: chừa đúng phần bị che để ảnh phía trên luôn nhìn thấy đầy đủ
                    Color.clear.frame(height: max(0, geo.frame(in: .global).maxY - UIScreen.main.bounds.height * 0.55))
                } else if model.hasPhoto { controls }
            }
            .animation(.easeInOut(duration: 0.25), value: tuning)
        }
        .background(Color.black)
        .onChange(of: picked) { _, item in
            guard let item = item else { return }
            Task {
                if let d = try? await item.loadTransferable(type: Data.self) {
                    model.loadPhoto(data: d, name: "photo"); resetZoom()
                } else { model.message = L("Không đọc được ảnh này") }
                picked = nil
            }
        }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.image]) { res in
            guard case .success(let url) = res else { return }
            let ok = url.startAccessingSecurityScopedResource(); defer { if ok { url.stopAccessingSecurityScopedResource() } }
            if let d = try? Data(contentsOf: url) { model.loadPhoto(data: d, name: url.deletingPathExtension().lastPathComponent); resetZoom() }
        }
        .sheet(isPresented: $tuning) { TuneSheet(onSaveNew: { saveDialog = true }) }
        .fullScreenCover(isPresented: $fullScreen) { FullScreenPreview() }
        .sheet(isPresented: $saveDialog) {
            NameGroupSheet(title: "Lưu thành filter mới", initialName: (model.selected?.name ?? "Filter") + L(" (chỉnh)"), note: nil,
                           initialGroup: Groups.mine) { n, g in model.saveEditedAsNew(name: n, group: g); tuning = false }
        }
        .onChange(of: model.demoTune) { _, v in if v { tuning = true; model.demoTune = false } }
        .onChange(of: store.state.user.count) { _, _ in model.refreshSuggestions() }
        .onChange(of: store.state.hidden.count) { _, _ in model.refreshSuggestions() }
    }

    private func resetZoom() { scale = 1; lastScale = 1; offset = .zero; lastOffset = .zero }

    // ------------------------------------------------------------------ xem trước

    private var previewArea: some View {
        ZStack {
            Color.black
            if !model.hasPhoto {
                VStack(spacing: 14) {
                    Text("Leica Look").font(.system(size: 30, weight: .bold))
                    Text("Chọn ảnh để áp filter. Ảnh được xử lý ngay trên máy.").font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    PhotosPicker(selection: $picked, matching: .images) {
                        Label("Chọn ảnh từ thư viện", systemImage: "photo.on.rectangle").frame(maxWidth: 280)
                    }.buttonStyle(.borderedProminent).controlSize(.large)
                    Button { showFiles = true } label: { Label("Chọn từ file (giữ nguyên EXIF/GPS)", systemImage: "folder").frame(maxWidth: 280) }
                        .buttonStyle(.bordered).controlSize(.large)
                }.padding(24)
            } else if let img = held ? model.original : model.preview {
                GeometryReader { geo in
                    Image(uiImage: img).resizable().scaledToFit()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .scaleEffect(scale).offset(offset)
                        .gesture(MagnifyGesture().onChanged { v in scale = min(max(lastScale * v.magnification, 1), 8) }
                            .onEnded { _ in lastScale = scale; if scale <= 1.01 { resetZoom() } })
                        .simultaneousGesture(scale > 1 ? DragGesture().onChanged { v in
                            offset = CGSize(width: lastOffset.width + v.translation.width, height: lastOffset.height + v.translation.height)
                        }.onEnded { _ in lastOffset = offset } : nil)
                        .onTapGesture(count: 2) { withAnimation { resetZoom() } }
                        .onLongPressGesture(minimumDuration: 60, maximumDistance: 40, perform: {}, onPressingChanged: { held = $0 })
                }
                .clipped()
                VStack {
                    HStack {
                        tag(held ? "ẢNH GỐC" : (model.edit != nil ? "\(model.selected?.name ?? "Tuỳ chỉnh") *" : (model.selected?.name ?? "Ảnh gốc")))
                        Spacer()
                        PhotosPicker(selection: $picked, matching: .images) { tag("Đổi ảnh", dim: true) }
                    }
                    Spacer()
                    HStack(alignment: .bottom) {
                        Button { fullScreen = true } label: {
                            Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                                .frame(width: 38, height: 38).background(.black.opacity(0.55), in: Circle())
                        }
                        Spacer()
                        tag("Giữ ảnh để xem gốc · chụm để phóng to", dim: true)
                    }
                }.padding(10)
            }
            if model.loading { ProgressView().controlSize(.large) }
        }
        .frame(maxHeight: .infinity)
    }

    private func tag(_ text: String, dim: Bool = false) -> some View {
        Text(L(text)).font(.caption).foregroundStyle(.white.opacity(dim ? 0.75 : 1))
            .padding(.horizontal, 10).padding(.vertical, 5).background(.black.opacity(0.55), in: Capsule())
    }

    // ------------------------------------------------------------------ điều khiển

    private var controls: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Cường độ").font(.caption).foregroundStyle(.secondary)
                Slider(value: Binding(get: { Double(model.intensity) }, set: { model.intensity = Float($0); model.requestRender() }), in: 0...1)
                    .tint(.leicaRed).disabled(model.effectiveParams == nil)
                Text("\(Int((model.intensity * 100).rounded()))%").font(.caption.monospacedDigit()).frame(width: 40)
            }
            HStack(spacing: 8) {
                Button { tuning = true } label: { Label("Chỉnh lại", systemImage: "slider.horizontal.3").frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered).disabled(model.effectiveParams == nil)
                Button { if let id = model.selectedId { model.toggleFav(id) } } label: {
                    Image(systemName: model.selectedId.map { store.isFav($0) } == true ? "star.fill" : "star")
                        .foregroundStyle(model.selectedId.map { store.isFav($0) } == true ? Color.gold : .secondary)
                }.buttonStyle(.bordered).disabled(model.selectedId == nil)
                Button { model.saveCurrent() } label: {
                    Group {
                        if let p = model.saveProgress { HStack { ProgressView(value: p).frame(width: 60); Text("\(Int(p * 100))%") } }
                        else { Label("Lưu ảnh", systemImage: "square.and.arrow.down") }
                    }.frame(maxWidth: .infinity)
                }.buttonStyle(.borderedProminent).disabled(model.effectiveParams == nil || model.saveProgress != nil)
            }
            groupChips
            filterStrip
        }
        .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 4)
        .background(Color(uiColor: .systemBackground))
    }

    private var groupChips: some View {
        let gs = store.groupsWithItems()
        let groups = [gs.first ?? Groups.favorites, Groups.suggest] + gs.dropFirst()
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(groups, id: \.self) { g in
                    Button { model.group = g } label: {
                        Text(L(g)).font(.subheadline).padding(.horizontal, 12).padding(.vertical, 6)
                            .background(model.group == g ? Color.leicaRed.opacity(0.9) : Color.card, in: Capsule())
                            .foregroundStyle(model.group == g ? .white : .primary)
                    }.buttonStyle(.plain)
                }
            }
        }
    }

    private var filterStrip: some View {
        let isSuggest = model.group == Groups.suggest
        let items = isSuggest ? model.suggestions : store.forGroup(model.group)
        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 10) {
                ThumbTile(name: "Gốc", image: model.thumbOriginal, selected: model.selectedId == nil, fav: false, rank: nil) { model.select(nil) }
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, f in
                    ThumbTile(name: f.name, image: model.thumbs[f.id], selected: model.selectedId == f.id, fav: store.isFav(f.id), rank: isSuggest ? idx + 1 : nil) { model.select(f) }
                        .task(id: model.thumbVersion) { model.ensureThumb(f) }
                        .contextMenu { Button(store.isFav(f.id) ? "Bỏ yêu thích" : "Yêu thích", systemImage: "star") { model.toggleFav(f.id) } }
                }
                if items.isEmpty {
                    Text(L(isSuggest && model.suggesting ? "Đang chấm điểm tất cả filter trên ảnh của bạn…" :
                         (isSuggest ? "Chưa có gợi ý." : (model.group == Groups.favorites ? "Chưa có filter yêu thích.\nNhấn giữ một filter hoặc bấm ★ để thêm." : "Nhóm trống."))))
                        .font(.footnote).foregroundStyle(.secondary).padding(16)
                }
            }
        }.frame(height: 110)
    }
}

struct ThumbTile: View {
    let name: String
    let image: UIImage?
    let selected: Bool
    let fav: Bool
    let rank: Int?
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 10).fill(Color.card)
                    if let image = image { Image(uiImage: image).resizable().scaledToFill() }
                    if let r = rank {
                        Text("\(r)").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                            .padding(.horizontal, 6).padding(.vertical, 1).background(r <= 3 ? Color.leicaRed : Color.black.opacity(0.65), in: Capsule()).padding(4)
                    }
                    if fav { Image(systemName: "star.fill").font(.system(size: 11)).foregroundStyle(Color.gold).frame(maxWidth: .infinity, alignment: .trailing).padding(4) }
                }
                .frame(width: 84, height: 64).clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? Color.leicaRed : .clear, lineWidth: 2))
                Text(L(name)).font(.system(size: 11)).lineLimit(2).multilineTextAlignment(.center)
                    .foregroundStyle(selected ? .white : .secondary).frame(width: 84, height: 28, alignment: .top)
            }
        }.buttonStyle(.plain)
    }
}
