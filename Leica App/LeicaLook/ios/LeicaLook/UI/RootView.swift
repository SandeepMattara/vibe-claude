import SwiftUI

/// Thanh trên mỏng (cao ~34pt): logo nhỏ bên trái, tiêu đề nhỏ ở giữa, bánh răng nhỏ bên phải.
struct TopBar: View {
    @EnvironmentObject var model: AppModel
    var title: String?
    var body: some View {
        ZStack {
            HStack {
                BrandLogo()
                Spacer()
                Button { model.showSettings = true } label: {
                    Image(systemName: "gearshape").font(.system(size: 15, weight: .regular)).foregroundStyle(.secondary).frame(width: 30, height: 30)
                }.buttonStyle(.plain)
            }
            if let t = title { Text(L(t)).font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary) }
        }
        .padding(.horizontal, 14).frame(height: 34)
        .background(Color(uiColor: .systemBackground))
    }
}

struct LeicaToolbar: ViewModifier {
    var title: String?
    func body(content: Content) -> some View {
        content
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) { TopBar(title: title) }
            .safeAreaInset(edge: .bottom, spacing: 0) { AdBannerBar() }
    }
}
extension View { func leicaToolbar(_ title: String? = nil) -> some View { modifier(LeicaToolbar(title: title)) } }

struct RootView: View {
    @EnvironmentObject var model: AppModel
    @State private var toast: String?

    private var tabs: some View {
        TabView(selection: $model.tab) {
            NavigationStack { StudioView().leicaToolbar() }
                .tabItem { Label("Ảnh", systemImage: "camera.filters") }.tag(0)
            NavigationStack { LibraryView().leicaToolbar("Bộ lọc") }
                .tabItem { Label("Bộ lọc", systemImage: "square.grid.2x2") }.tag(1)
        }
    }

    private var toastOverlay: some View {
        Group {
            if let t = toast { Toast(text: t).padding(.top, 8).transition(.move(edge: .top).combined(with: .opacity)) }
        }
    }

    private func showToast(_ m: String?) {
        guard let m = m else { return }
        withAnimation { toast = m }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
            withAnimation { toast = nil }
            if model.message == m { model.message = nil }
        }
    }

    var body: some View {
        let base = tabs
            .overlay(alignment: .top) { toastOverlay }
            .onChange(of: model.message) { _, m in showToast(m) }
        return base.modifier(RootPresentations())
    }
}

/// Các hộp thoại / sheet dùng chung của màn hình gốc.
struct RootPresentations: ViewModifier {
    @EnvironmentObject var model: AppModel
    @ObservedObject private var ads = Ads.shared

    private var savedBinding: Binding<Bool> { Binding(get: { model.saved != nil }, set: { if !$0 { model.saved = nil } }) }
    private var errorBinding: Binding<Bool> { Binding(get: { model.saveError != nil }, set: { if !$0 { model.saveError = nil } }) }
    private var savedText: String {
        guard let s = model.saved else { return "" }
        let size = ByteCountFormatter.string(fromByteCount: Int64(s.bytes), countStyle: .file)
        return "\(s.name)\n\(s.width) × \(s.height) px · \(size)\n" + L("Ảnh nằm trong ứng dụng Ảnh. Ảnh gốc không bị thay đổi.")
    }

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $model.showSettings) { SettingsView(prefs: model.prefs) }
            .alert("Đã lưu ảnh ✓", isPresented: savedBinding) {
                Button("OK") { model.saved = nil; Ads.shared.showIfDue() }
            } message: { Text(savedText) }
            .alert("Cảm ơn bạn đã dùng Leica Look 💛", isPresented: $ads.showRewardPrompt) {
                Button("Xem video") { ads.presentRewarded() }
                Button("Để sau", role: .cancel) {}      // chưa xem thì vẫn bị khoá: bấm Lưu ảnh sẽ hiện lại lời mời
            } message: { Text("Bạn đã xuất \(ads.exportCount) ảnh. Hãy xem một video ngắn để tiếp tục xuất ảnh.") }
            .alert("Không lưu được ảnh", isPresented: errorBinding) {
                Button("Đóng", role: .cancel) {}
            } message: { Text(model.saveError ?? "") }
    }
}
