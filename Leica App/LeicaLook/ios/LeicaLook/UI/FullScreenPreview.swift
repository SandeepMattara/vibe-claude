import SwiftUI

/// Xem ảnh toàn màn hình: chụm để phóng to, kéo để di chuyển, chạm đúp để về vừa khung, giữ để xem ảnh gốc.
struct FullScreenPreview: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var held = false

    private var shown: UIImage? {
        if held { return model.fullOriginal ?? model.original }
        return model.fullPreview ?? model.preview
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let img = shown {
                GeometryReader { geo in
                    Image(uiImage: img).resizable().scaledToFit()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .scaleEffect(scale).offset(offset)
                        .gesture(MagnifyGesture().onChanged { v in scale = min(max(lastScale * v.magnification, 1), 10) }
                            .onEnded { _ in lastScale = scale; if scale <= 1.01 { reset() } })
                        .simultaneousGesture(scale > 1 ? DragGesture().onChanged { v in
                            offset = CGSize(width: lastOffset.width + v.translation.width, height: lastOffset.height + v.translation.height)
                        }.onEnded { _ in lastOffset = offset } : nil)
                        .onTapGesture(count: 2) { withAnimation { reset() } }
                        .onLongPressGesture(minimumDuration: 60, maximumDistance: 40, perform: {}, onPressingChanged: { held = $0 })
                }
                .ignoresSafeArea()
            }
            VStack {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                            .frame(width: 38, height: 38).background(.black.opacity(0.55), in: Circle())
                    }
                    Spacer()
                    Text(held ? "ẢNH GỐC" : (model.selected?.name ?? "Ảnh gốc")).font(.caption).foregroundStyle(.white)
                        .padding(.horizontal, 10).padding(.vertical, 5).background(.black.opacity(0.55), in: Capsule())
                }
                Spacer()
                HStack(spacing: 8) {
                    if model.fullLoading { ProgressView().tint(.white).controlSize(.small) }
                    Text("Giữ ảnh để xem gốc · chụm để phóng to").font(.caption).foregroundStyle(.white.opacity(0.8))
                        .padding(.horizontal, 10).padding(.vertical, 5).background(.black.opacity(0.55), in: Capsule())
                }
            }.padding(14)
        }
        .statusBarHidden()
        .onAppear { model.prepareFull() }
        .onDisappear { model.clearFull() }
    }

    private func reset() { scale = 1; lastScale = 1; offset = .zero; lastOffset = .zero }
}
