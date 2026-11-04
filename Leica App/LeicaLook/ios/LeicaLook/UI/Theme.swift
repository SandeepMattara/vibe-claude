import SwiftUI

extension Color {
    static let leicaRed = Color(red: 0.886, green: 0.0, blue: 0.102)
    static let gold = Color(red: 1.0, green: 0.76, blue: 0.18)
    static let card = Color(uiColor: .secondarySystemBackground)
}

/// Logo thương hiệu nhỏ ở góc trên trái (biểu tượng app + chữ).
struct BrandLogo: View {
    var body: some View {
        HStack(spacing: 5) {
            ZStack {
                Circle().fill(Color.leicaRed).frame(width: 16, height: 16)
                Circle().stroke(.white, lineWidth: 1.4).frame(width: 9.5, height: 9.5)
                Circle().fill(.white).frame(width: 3.5, height: 3.5)
            }
            Text("hungdaica").font(.system(size: 13, weight: .heavy, design: .rounded)).lineLimit(1).fixedSize()
        }
    }
}

struct ParamSlider: View {
    let title: String
    @Binding var value: Int
    var range: ClosedRange<Int> = -100...100
    var display: ((Int) -> String)? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(L(title)).font(.subheadline)
                Spacer()
                Text(display?(value) ?? (value > 0 && range.lowerBound < 0 ? "+\(value)" : "\(value)"))
                    .font(.subheadline.monospacedDigit()).foregroundStyle(value != 0 ? Color.leicaRed : .secondary)
            }
            Slider(value: Binding(get: { Double(value) }, set: { value = Int($0.rounded()) }), in: Double(range.lowerBound)...Double(range.upperBound), step: 1)
                .tint(.leicaRed)
        }
    }
}

struct LevelPicker: View {
    let title: String
    let options: [String]
    @Binding var value: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L(title)).font(.subheadline)
            Picker(L(title), selection: $value) { ForEach(options.indices, id: \.self) { Text(L(options[$0])).tag($0) } }
                .pickerStyle(.segmented)
        }
    }
}

struct Toast: View {
    let text: String
    var body: some View {
        Text(text).font(.footnote).padding(.horizontal, 14).padding(.vertical, 10)
            .background(.ultraThickMaterial, in: Capsule())
            .shadow(radius: 6)
    }
}
