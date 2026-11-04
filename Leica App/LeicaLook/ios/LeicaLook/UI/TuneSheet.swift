import SwiftUI

/// Bảng chỉnh lại thông số (xem trước trực tiếp phía trên).
struct TuneSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    var onSaveNew: () -> Void
    @State private var hslIdx = 1
    @State private var cgIdx = 0
    @State private var open: Set<String> = ["basic"]

    /// Mục có thể thu gọn/mở rộng bằng cách bấm vào tiêu đề.
    private func sec<C: View>(_ id: String, _ title: LocalizedStringKey, @ViewBuilder _ content: @escaping () -> C) -> some View {
        Section {
            if open.contains(id) { content() }
        } header: {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { if open.contains(id) { open.remove(id) } else { open.insert(id) } }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).rotationEffect(.degrees(open.contains(id) ? 90 : 0))
                    Text(title).font(.system(size: 15, weight: .semibold))
                    Spacer()
                }.foregroundStyle(.secondary).textCase(nil).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
    }

    private var p: FilterParams { model.effectiveParams ?? FilterParams() }
    private func b(_ kp: WritableKeyPath<FilterParams, Int>) -> Binding<Int> { model.binding(kp) }

    var body: some View {
        NavigationStack {
            Form {
                sec("basic", "Cơ bản") {
                    Picker("Nền (Base)", selection: b(\.base)) { ForEach(Base.all, id: \.id) { Text($0.name).tag($0.id) } }
                    ParamSlider(title: "Tone (tương phản)", value: b(\.tone))
                    if !p.isBw { ParamSlider(title: "Color (độ rực)", value: b(\.color)) }
                    ParamSlider(title: "Exposure", value: b(\.exposure), range: -30...30, display: { String(format: "%+.1f EV", Double($0) / 10) })
                    if !p.isBw {
                        ParamSlider(title: "Warmth (ấm/lạnh)", value: b(\.warmth))
                        ParamSlider(title: "Tint (xanh lá ↔ magenta)", value: b(\.tint))
                        ParamSlider(title: "Hue offset", value: b(\.hue))
                    }
                    ParamSlider(title: "Highlights", value: b(\.highlights))
                    ParamSlider(title: "Shadows", value: b(\.shadows))
                    ParamSlider(title: "Whites", value: b(\.whites))
                    ParamSlider(title: "Blacks", value: b(\.blacks))
                    ParamSlider(title: "Fade (matte)", value: b(\.fade), range: 0...100)
                    if !p.isBw {
                        ParamSlider(title: "Vibrance", value: b(\.vibrance))
                        ParamSlider(title: "Saturation", value: b(\.saturation))
                    }
                }
                sec("detail", "Chi tiết") {
                    ParamSlider(title: "Sharpness", value: b(\.sharpness))
                    ParamSlider(title: "Texture", value: b(\.texture))
                    ParamSlider(title: "Clarity", value: b(\.clarity))
                    ParamSlider(title: "Dehaze", value: b(\.dehaze))
                    ParamSlider(title: "Giảm nhiễu màu", value: b(\.denoise), range: 0...100)
                }
                sec("effects", "Hiệu ứng") {
                    ParamSlider(title: "Vignette", value: b(\.vignette))
                    LevelPicker(title: "Grain (hạt phim)", options: LEVEL4, value: b(\.grain))
                    LevelPicker(title: "Aura light", options: LEVEL3, value: b(\.aura))
                    LevelPicker(title: "Halo", options: LEVEL3, value: b(\.halo))
                    if !p.isBw {
                        LevelPicker(title: "Warm boost", options: LEVEL3, value: b(\.warmBoost))
                        LevelPicker(title: "Cool boost", options: LEVEL3, value: b(\.coolBoost))
                    } else {
                        Picker("Bộ lọc màu (như phim đen trắng)", selection: b(\.bwFilter)) { ForEach(BW_FILTERS.indices, id: \.self) { Text(BW_FILTERS[$0]).tag($0) } }
                    }
                    ParamSlider(title: "Sepia", value: b(\.sepia), range: 0...100)
                    ParamSlider(title: "Split-toning", value: b(\.splitAmount), range: 0...100)
                    if p.splitAmount > 0 {
                        ParamSlider(title: "Màu vùng tối (°)", value: b(\.shadowHue), range: 0...359, display: { "\($0)°" })
                        ParamSlider(title: "Màu vùng sáng (°)", value: b(\.highlightHue), range: 0...359, display: { "\($0)°" })
                    }
                }
                if !p.isBw {
                    sec("hsl", "Bộ pha màu (HSL)") {
                        Picker("Màu", selection: $hslIdx) {
                            ForEach(HSL_COLORS.indices, id: \.self) { i in
                                Text(p.hsl[i * 3] != 0 || p.hsl[i * 3 + 1] != 0 || p.hsl[i * 3 + 2] != 0 ? "\(HSL_COLORS[i]) •" : HSL_COLORS[i]).tag(i)
                            }
                        }
                        ForEach(0..<3, id: \.self) { j in
                            ParamSlider(title: "\(HSL_COLORS[hslIdx]) · \(["Hue", "Saturation", "Luminance"][j])", value: model.binding(\.hsl, hslIdx * 3 + j))
                        }
                    }
                }
                sec("cg", "Color Grading") {
                    Picker("Vùng", selection: $cgIdx) {
                        ForEach(CG_ZONES.indices, id: \.self) { i in Text(p.cg[i * 3 + 1] != 0 || p.cg[i * 3 + 2] != 0 ? "\(CG_ZONES[i]) •" : CG_ZONES[i]).tag(i) }
                    }.pickerStyle(.segmented)
                    ParamSlider(title: "\(CG_ZONES[cgIdx]) · Hue", value: model.binding(\.cg, cgIdx * 3), range: 0...359, display: { "\($0)°" })
                    ParamSlider(title: "\(CG_ZONES[cgIdx]) · Saturation", value: model.binding(\.cg, cgIdx * 3 + 1), range: 0...100)
                    ParamSlider(title: "\(CG_ZONES[cgIdx]) · Luminance", value: model.binding(\.cg, cgIdx * 3 + 2))
                    ParamSlider(title: "Blending", value: b(\.cgBlend), range: 0...100)
                    ParamSlider(title: "Balance", value: b(\.cgBalance))
                }
                sec("curve", "Đường cong điểm") { CurveEditor() }
                sec("cal", "Calibration") {
                    ForEach(Array(["Tint vùng tối", "Đỏ · Hue", "Đỏ · Saturation", "Xanh lá · Hue", "Xanh lá · Saturation", "Xanh dương · Hue", "Xanh dương · Saturation"].enumerated()), id: \.offset) { i, n in
                        ParamSlider(title: n, value: model.binding(\.cal, i))
                    }
                }
                sec("profile", "Profile") {
                    Picker("Profile màu (kiểu Adobe)", selection: b(\.profile)) { ForEach(PROFILES.indices, id: \.self) { Text(PROFILES[$0]).tag($0) } }
                }
            }
            .navigationTitle("Chỉnh lại").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Đặt lại") { model.resetEdit() }.disabled(model.edit == nil) }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack { Button("Lưu mới") { dismiss(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { onSaveNew() } }.foregroundStyle(Color.leicaRed)
                        Button("Xong") { dismiss() }.bold() }
                }
            }
        }
        .presentationDetents([.fraction(0.45)])
        .presentationBackgroundInteraction(.enabled)
        .presentationDragIndicator(.visible)
    }
}

/// Trình chỉnh đường cong: GIỮ YÊN rồi kéo để thêm/chỉnh điểm; chạm đúp vào điểm để xoá; vuốt thường vẫn cuộn bảng.
struct CurveEditor: View {
    @EnvironmentObject var model: AppModel
    @State private var ch = 0
    @State private var dragIdx: Int? = nil
    private let colors: [Color] = [.white, .red, .green, Color(red: 0.3, green: 0.5, blue: 1)]

    private func points() -> [(Int, Int)] {
        let f = model.effectiveParams?.curves[ch] ?? []
        if f.count >= 4 { return (0..<(f.count / 2)).map { (f[$0 * 2], f[$0 * 2 + 1]) } }
        return [(0, 0), (255, 255)]
    }
    private func commit(_ pts: [(Int, Int)]) {
        let flat = pts.flatMap { [$0.0, $0.1] }
        model.mutate { $0.curves[ch] = flat }      // sanitized(): đường thẳng -> rỗng
    }
    private func nearest(_ pts: [(Int, Int)], _ loc: CGPoint, _ size: CGFloat) -> (Int, CGFloat) {
        var best = -1; var bd = CGFloat.greatestFiniteMagnitude
        for (i, p) in pts.enumerated() {
            let d = hypot(CGFloat(p.0) / 255 * size - loc.x, (1 - CGFloat(p.1) / 255) * size - loc.y)
            if d < bd { bd = d; best = i }
        }
        return (best, bd)
    }

    var body: some View {
        VStack(spacing: 8) {
            Picker("Kênh", selection: $ch) { ForEach(CURVE_NAMES.indices, id: \.self) { Text(CURVE_NAMES[$0]).tag($0) } }.pickerStyle(.segmented)
            GeometryReader { geo in
                let size = min(geo.size.width, 300)
                Canvas { ctx, sz in
                    let w = sz.width, h = sz.height
                    for i in 1...3 {
                        var g = Path(); g.move(to: CGPoint(x: w * CGFloat(i) / 4, y: 0)); g.addLine(to: CGPoint(x: w * CGFloat(i) / 4, y: h))
                        g.move(to: CGPoint(x: 0, y: h * CGFloat(i) / 4)); g.addLine(to: CGPoint(x: w, y: h * CGFloat(i) / 4))
                        ctx.stroke(g, with: .color(Color(white: 0.25)), lineWidth: 1)
                    }
                    var diag = Path(); diag.move(to: CGPoint(x: 0, y: h)); diag.addLine(to: CGPoint(x: w, y: 0))
                    ctx.stroke(diag, with: .color(Color(white: 0.35)), lineWidth: 1)
                    let pts = points()
                    let flat = pts.flatMap { [$0.0, $0.1] }
                    var path = Path()
                    for s in 0...96 {
                        let x = Float(s) / 96 * 255
                        let y = min(max(CurveMath.eval(flat, x), 0), 255)
                        let pt = CGPoint(x: CGFloat(x) / 255 * w, y: (1 - CGFloat(y) / 255) * h)
                        if s == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                    }
                    ctx.stroke(path, with: .color(colors[ch]), lineWidth: 2.5)
                    for p in pts {
                        let c = CGPoint(x: CGFloat(p.0) / 255 * w, y: (1 - CGFloat(p.1) / 255) * h)
                        ctx.fill(Path(ellipseIn: CGRect(x: c.x - 7, y: c.y - 7, width: 14, height: 14)), with: .color(.white))
                        ctx.fill(Path(ellipseIn: CGRect(x: c.x - 4.5, y: c.y - 4.5, width: 9, height: 9)), with: .color(colors[ch]))
                    }
                }
                .frame(width: size, height: size)
                .background(Color(white: 0.11), in: RoundedRectangle(cornerRadius: 10))
                .frame(maxWidth: .infinity)
                .gesture(
                    LongPressGesture(minimumDuration: 0.25).sequenced(before: DragGesture(minimumDistance: 0))
                        .onChanged { v in
                            guard case .second(true, let drag?) = v else { return }
                            var pts = points()
                            if dragIdx == nil {
                                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                let (bi, bd) = nearest(pts, drag.startLocation, size)
                                if bd < 28 { dragIdx = bi }
                                else if pts.count < 16 {
                                    let nx = min(max(Int((drag.startLocation.x / size * 255).rounded()), 1), 254)
                                    let ny = min(max(Int(((1 - drag.startLocation.y / size) * 255).rounded()), 0), 255)
                                    pts = (pts.filter { $0.0 != nx } + [(nx, ny)]).sorted { $0.0 < $1.0 }
                                    dragIdx = pts.firstIndex { $0.0 == nx }
                                    commit(pts)
                                }
                            }
                            guard let idx = dragIdx else { return }
                            pts = points()
                            guard idx < pts.count else { return }
                            let lo = idx > 0 ? pts[idx - 1].0 + 1 : 0, hi = idx < pts.count - 1 ? pts[idx + 1].0 - 1 : 255
                            let nx = min(max(Int((drag.location.x / size * 255).rounded()), lo), max(lo, hi))
                            let ny = min(max(Int(((1 - drag.location.y / size) * 255).rounded()), 0), 255)
                            pts[idx] = (nx, ny)
                            commit(pts)
                        }
                        .onEnded { _ in dragIdx = nil }
                )
                .simultaneousGesture(SpatialTapGesture(count: 2).onEnded { e in
                    let pts = points()
                    let (bi, bd) = nearest(pts, e.location, size)
                    if bd < 28 && pts.count > 2 { commit(pts.enumerated().filter { $0.offset != bi }.map { $0.element }) }
                })
            }
            .frame(height: 300)
            HStack {
                Text("Giữ yên rồi kéo: thêm/chỉnh điểm · Chạm đúp vào điểm: xoá · Vuốt thường: cuộn bảng").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Đặt lại kênh") { model.mutate { $0.curves[ch] = [] } }.font(.caption)
                    .disabled((model.effectiveParams?.curves[ch].count ?? 0) < 4)
            }
        }
    }
}
