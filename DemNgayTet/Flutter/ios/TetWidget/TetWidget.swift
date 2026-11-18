import SwiftUI
import WidgetKit

extension View {
    func widgetBg(_ c: Color) -> some View { containerBackground(c, for: .widget) }
}

/// "📅 Tên sự kiện +n" của hôm nay.
private func todayEventText(_ e: TetEntry, _ key: Int) -> String? {
    let titles = e.events.filter { $0.days.contains(key) }.map(\.title)
    guard let first = titles.first else { return nil }
    return titles.count > 1 ? "📅 \(first) +\(titles.count - 1)" : "📅 \(first)"
}

// MARK: - Widget nhỏ: lịch âm hôm nay, đếm ngược, thời tiết, sự kiện, việc cần làm

struct SmallView: View {
    let entry: TetEntry
    @Environment(\.colorScheme) var scheme

    var body: some View {
        let p = WPalette.current(scheme, type: entry.calendarType)
        let d = VnDay(entry.date), l = d.lunar, t = d.tet
        let tasks = entry.tasks[d.key] ?? []
        VStack(spacing: 1) {
            Text("\(l.day)").font(.system(size: 34, weight: .bold, design: .serif)).foregroundColor(p.accent)
            Text("tháng \(l.month)\(l.leap ? " nhuận" : "") · \(LunarCalc.yearCanChi(l.year))")
                .font(.system(size: 11)).foregroundColor(p.ink).lineLimit(1).minimumScaleFactor(0.7)
            Text(t.days == 0 ? "Chúc mừng năm mới!" : "Còn \(t.days) ngày tới Tết \(LunarCalc.yearCanChi(t.year))")
                .font(.system(size: 10.5, weight: .bold)).foregroundColor(p.onAccent)
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 8).fill(p.accent))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(p.accentSoft, lineWidth: 1.5))
                .padding(.vertical, 3)
            if let w = entry.weather.current { line(w, p.inkSoft, 10) }
            if let a = entry.weather.aqi { line(a, p.inkSoft, 10) }
            if let ev = todayEventText(entry, d.key) { line(ev, p.inkSoft, 10) }
            if let first = tasks.first {
                Text(tasks.count > 1 ? "\(first) +\(tasks.count - 1)" : first)
                    .font(.system(size: 12, weight: .bold)).foregroundColor(p.accent).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .widgetBg(p.bg)
    }

    private func line(_ s: String, _ c: Color, _ size: CGFloat) -> some View {
        Text(s).font(.system(size: size)).foregroundColor(c).lineLimit(1).minimumScaleFactor(0.7)
    }
}

// MARK: - Widget lớn: lịch tháng, chuyển tháng, chọn ngày xem sự kiện

struct LargeView: View {
    let entry: TetEntry
    @Environment(\.colorScheme) var scheme

    var body: some View {
        let p = WPalette.current(scheme, type: entry.calendarType)
        let today = VnDay(entry.date), l = today.lunar, t = today.tet
        let offset = LargeState.offset
        let m0 = today.year * 12 + (today.month - 1) + offset
        let vy = m0 / 12, vm = m0 % 12 + 1
        let first = LunarCalc.jd(1, vm, vy)
        let start = first - (first + 1) % 7 // bắt đầu từ thứ Hai
        let next = vm == 12 ? LunarCalc.jd(1, 1, vy + 1) : LunarCalc.jd(1, vm + 1, vy)
        let rows = start + 35 < next ? 6 : 5
        let saved = LargeState.selected
        let selected = saved != 0 ? saved : (offset == 0 ? today.key : 0)
        let marked = Set(entry.tasks.keys).union(entry.events.flatMap(\.days))

        VStack(alignment: .leading, spacing: 4) {
            // Đầu widget: tháng + âm lịch + không khí (trái) · đếm ngược + thời tiết (phải)
            HStack(alignment: .top) {
                VStack(spacing: 1) {
                    HStack(spacing: 0) {
                        ShiftButton(delta: -1) { arrow("‹", p) }
                        ShiftButton(delta: 0) {
                            VStack(spacing: 1) {
                                Text("Tháng \(vm), \(String(vy))").font(.system(size: 16, weight: .bold, design: .serif)).foregroundColor(p.ink)
                                    .lineLimit(1).minimumScaleFactor(0.8)
                                if entry.calendarType != .work {
                                    Text(entry.calendarType.nameVi)
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundColor(p.accent)
                                }
                            }
                        }
                        ShiftButton(delta: 1) { arrow("›", p) }
                    }
                    Text("\(l.day)/\(l.month)\(l.leap ? " nhuận" : "") · năm \(LunarCalc.yearCanChi(l.year))")
                        .font(.system(size: 11)).foregroundColor(p.inkSoft).lineLimit(1).minimumScaleFactor(0.8)
                    if let a = entry.weather.aqi {
                        Text(a).font(.system(size: 9.5)).foregroundColor(p.inkSoft).lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 6)
                VStack(alignment: .trailing, spacing: 3) {
                    Text(t.days == 0 ? "Chúc mừng\nnăm mới!" : "Còn \(t.days) ngày\ntới Tết")
                        .font(.system(size: 11, weight: .bold)).multilineTextAlignment(.center).foregroundColor(p.onAccent)
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 10).fill(p.accent))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(p.accentSoft, lineWidth: 1.5))
                    if let w = entry.weather.current {
                        Text(w).font(.system(size: 9.5)).foregroundColor(p.inkSoft).lineLimit(1).minimumScaleFactor(0.8)
                    }
                }
            }
            HStack(spacing: 0) {
                ForEach(Array(["T2", "T3", "T4", "T5", "T6", "T7", "CN"].enumerated()), id: \.offset) { i, s in
                    Text(s).font(.system(size: 9.5, weight: .bold)).foregroundColor(i == 6 ? p.accent : p.inkSoft).frame(maxWidth: .infinity)
                }
            }
            VStack(spacing: 1) {
                ForEach(0..<rows, id: \.self) { r in
                    HStack(spacing: 1) {
                        ForEach(0..<7, id: \.self) { c in
                            let jd = start + r * 7 + c
                            cell(jd: jd, col: c, inMonth: (first..<next).contains(jd), today: today.jd,
                                 selected: selected, marked: marked, p: p)
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)
            if selected != 0 { selectedEvents(selected, p) }
        }
        .widgetBg(p.bg)
    }

    private func arrow(_ s: String, _ p: WPalette) -> some View {
        Text(s).font(.system(size: 20, weight: .bold)).foregroundColor(p.accent)
            .padding(.horizontal, 7).contentShape(Rectangle())
    }

    private func cell(jd: Int, col: Int, inMonth: Bool, today: Int, selected: Int, marked: Set<Int>, p: WPalette) -> some View {
        let s = LunarCalc.fromJd(jd), l = LunarCalc.fromSolar(s.day, s.month, s.year)
        let key = dayKey(s.year, s.month, s.day)
        let isToday = jd == today, isSel = key == selected
        // Ô đang chọn tô nền; hôm nay (khi không được chọn) nổi bằng màu nhấn.
        let main: Color = isSel ? p.onAccent : isToday ? p.accent : !inMonth ? p.inkSoft.opacity(0.4) : col == 6 ? p.accent : p.ink
        let sub: Color = isSel ? p.onAccent : (l.day == 1 || isToday) ? p.accent : p.inkSoft.opacity(inMonth ? 1 : 0.4)
        let mark = (entry.weather.forecast[key] ?? "") + (marked.contains(key) ? "●" : "")
        return SelectButton(day: key) {
            VStack(spacing: 0) {
                Text("\(s.day)").font(.system(size: 13, weight: isToday || isSel ? .bold : .medium)).foregroundColor(main)
                Text(l.day == 1 ? "\(l.day)/\(l.month)" : "\(l.day)").font(.system(size: 8.5)).foregroundColor(sub)
                // Luôn giữ chỗ để các ô cao bằng nhau.
                Text(mark.isEmpty ? " " : mark).font(.system(size: 7)).foregroundColor(isSel ? p.onAccent : p.accent).lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 8).fill(isSel ? p.accent : Color.clear))
            .contentShape(Rectangle())
        }
    }

    /// Sự kiện ngày đang chọn: chỉ tiêu đề, mỗi sự kiện một dòng, tối đa 2 dòng.
    private func selectedEvents(_ key: Int, _ p: WPalette) -> some View {
        var titles: [String] = []
        for t in entry.events.filter({ $0.days.contains(key) }).map(\.title) + (entry.tasks[key] ?? []) where !titles.contains(t) {
            titles.append(t)
        }
        let date = "\(key % 100)/\(key / 100 % 100)"
        let text: String
        switch titles.count {
        case 0: text = "\(date) · Không có sự kiện"
        case 1: text = "\(date) · \(titles[0])"
        case 2: text = "\(date) · \(titles[0])\n\(titles[1])"
        default: text = "\(date) · \(titles[0])\n\(titles[1]) +\(titles.count - 2)"
        }
        return Text(text).font(.system(size: 12, weight: .bold)).foregroundColor(titles.isEmpty ? p.inkSoft : p.accent)
            .lineLimit(2).padding(.horizontal, 4)
    }
}

// MARK: - Khai báo widget

struct TetSmallWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "TetSmallWidget", intent: CalendarTypeIntent.self, provider: TetProvider()) { SmallView(entry: $0) }
            .configurationDisplayName("Lịch âm · Đếm ngày Tết")
            .description("Lịch âm hôm nay, số ngày tới Tết, thời tiết và sự kiện.")
            .supportedFamilies([.systemSmall])
    }
}

struct TetLargeWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "TetLargeWidget", intent: CalendarTypeIntent.self, provider: TetProvider()) { LargeView(entry: $0) }
            .configurationDisplayName("Lịch tháng · Đếm ngày Tết")
            .description("Lịch tháng âm dương, chạm ngày để xem sự kiện.")
            .supportedFamilies([.systemLarge])
    }
}

@main
struct TetWidgetBundle: WidgetBundle {
    var body: some Widget {
        TetSmallWidget()
        TetLargeWidget()
    }
}
