import SwiftUI

struct LibraryView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var store: FilterStore
    @State private var query = ""
    @State private var expanded: Set<String> = []
    @State private var seeded = false

    private func match(_ f: FilterItem) -> Bool {
        query.isEmpty || f.name.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }

    /// Đang tìm kiếm thì tự mở mọi nhóm có kết quả; ngược lại theo trạng thái mở/đóng của từng nhóm.
    private func isOpen(_ g: String) -> Bool { !query.isEmpty || expanded.contains(g) }

    private var sections: [(String, [FilterItem])] {
        store.groupsWithItems().compactMap { g in
            let items = store.forGroup(g).filter(match)
            return items.isEmpty ? nil : (g, items)
        }
    }

    /// Filter nào được chèn quảng cáo native ngay phía sau (đếm liên tục qua các nhóm đang mở; không chèn khi đang tìm kiếm).
    private var adSlots: [String: Int] {
        guard AdConfig.adsEnabled, query.isEmpty else { return [:] }
        var map: [String: Int] = [:]; var n = 0
        for (g, items) in sections where isOpen(g) {
            for f in items { n += 1; if n % AdConfig.rowsPerNative == 0 { map[f.id] = n / AdConfig.rowsPerNative - 1 } }
        }
        return map
    }

    var body: some View {
        List {
            if sections.isEmpty {
                Text(query.isEmpty ? L("Chưa có filter nào.") : L("Không tìm thấy “\(query)”.")).foregroundStyle(.secondary)
            }
            ForEach(sections, id: \.0) { g, items in
                Section {
                    if isOpen(g) {
                        ForEach(items) { f in
                            row(f)
                            if let slot = adSlots[f.id] {          // cứ 10 filter chèn 1 quảng cáo native
                                NativeAdCard(slot: slot).listRowInsets(EdgeInsets(top: 6, leading: 14, bottom: 6, trailing: 14)).listRowBackground(Color.clear)
                            }
                        }
                    }
                } header: {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { if expanded.contains(g) { expanded.remove(g) } else { expanded.insert(g) } }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).rotationEffect(.degrees(isOpen(g) ? 90 : 0))
                            Text("\(L(g)) · \(items.count)").font(.system(size: 15, weight: .semibold))
                            Spacer()
                        }
                        .foregroundStyle(.secondary).textCase(nil).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }
        .listStyle(.insetGrouped)
        .safeAreaInset(edge: .bottom, spacing: 0) { currentPreview }
        .onAppear { if !seeded { seeded = true; if let first = sections.first?.0 { expanded = [first] } } }
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").font(.system(size: 13)).foregroundStyle(.secondary)
                TextField(L("Tìm filter"), text: $query).font(.system(size: 14)).textInputAutocapitalization(.never).autocorrectionDisabled()
                if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.buttonStyle(.plain) }
                Menu {
                    Button { withAnimation { expanded = Set(sections.map { $0.0 }) } } label: { Label("Mở rộng tất cả", systemImage: "chevron.down.circle") }
                    Button { withAnimation { expanded = [] } } label: { Label("Thu gọn tất cả", systemImage: "chevron.up.circle") }
                } label: { Image(systemName: "chevron.up.chevron.down").font(.system(size: 13)).foregroundStyle(.secondary).frame(width: 28, height: 28) }
            }
            .padding(.horizontal, 10).frame(height: 32).background(Color.card, in: RoundedRectangle(cornerRadius: 9))
            .padding(.horizontal, 14).padding(.vertical, 4).background(Color(uiColor: .systemBackground))
        }
    }

    /// Ảnh đang chọn với filter vừa chọn, cập nhật ngay khi bấm filter.
    @ViewBuilder private var currentPreview: some View {
        if model.hasPhoto, let img = model.preview {
            HStack(spacing: 12) {
                Image(uiImage: img).resizable().scaledToFill()
                    .frame(width: 96, height: 72).clipShape(RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.find(model.selectedId)?.name ?? L("Ảnh gốc")).font(.subheadline.weight(.semibold))
                    Text(L("Đã áp dụng lên ảnh đang chọn")).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { model.tab = 0 } label: { Image(systemName: "arrow.up.left.and.arrow.down.right").padding(8) }
            }
            .padding(.horizontal, 14).padding(.vertical, 8).background(.bar)
        }
    }

    private func row(_ f: FilterItem) -> some View {
        Button {
            model.select(f)
            model.group = f.group
            if !model.hasPhoto { model.message = L("Hãy chọn ảnh ở tab Ảnh để dùng filter “\(f.name)”") }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8).fill(Color.card)
                    if let img = model.thumbs[f.id] { Image(uiImage: img).resizable().scaledToFill() }
                }
                .frame(width: 64, height: 48).clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(model.selectedId == f.id ? Color.leicaRed : .clear, lineWidth: 2))
                VStack(alignment: .leading, spacing: 2) {
                    Text(f.name).font(.body).foregroundStyle(.primary)
                    Text(Base.label(f.params.base) + (f.builtin ? "" : L(" · của bạn")) + (store.usage(f.id) > 0 ? L(" · dùng \(store.usage(f.id)) lần") : ""))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { model.toggleFav(f.id) } label: {
                    Image(systemName: store.isFav(f.id) ? "star.fill" : "star").foregroundStyle(store.isFav(f.id) ? Color.gold : .secondary)
                }.buttonStyle(.borderless)
            }
        }
        .buttonStyle(.plain)
        .task(id: model.thumbVersion) { model.ensureThumb(f) }
        .swipeActions(edge: .trailing) { Button(role: .destructive) { model.delete(f) } label: { Label("Xoá", systemImage: "trash") } }
        .contextMenu {
            Button { model.toggleFav(f.id) } label: { Label(L(store.isFav(f.id) ? "Bỏ yêu thích" : "Yêu thích"), systemImage: "star") }
            Button(role: .destructive) { model.delete(f) } label: { Label("Xoá", systemImage: "trash") }
        }
    }
}
