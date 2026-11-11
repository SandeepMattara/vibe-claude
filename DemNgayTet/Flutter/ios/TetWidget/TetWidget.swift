import SwiftUI
import WidgetKit

// MARK: - Dữ liệu

struct TetEntry: TimelineEntry {
    let date: Date
}

/// Làm mới lúc 00:00 giờ Việt Nam mỗi ngày.
struct TetProvider: TimelineProvider {
    func placeholder(in context: Context) -> TetEntry { TetEntry(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (TetEntry) -> Void) { completion(TetEntry(date: Date())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<TetEntry>) -> Void) {
        let next = VnDay.calendar.startOfDay(for: Date().addingTimeInterval(86400)).addingTimeInterval(5)
        completion(Timeline(entries: [TetEntry(date: Date())], policy: .after(next)))
    }
}

/// Ngày hôm nay theo giờ Việt Nam.
struct VnDay {
    static var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        return c
    }()
    static let weekdays = ["CHỦ NHẬT", "THỨ HAI", "THỨ BA", "THỨ TƯ", "THỨ NĂM", "THỨ SÁU", "THỨ BẢY"]

    let day: Int, month: Int, year: Int, weekday: Int
    init(_ date: Date) {
        let c = VnDay.calendar.dateComponents([.day, .month, .year, .weekday], from: date)
        day = c.day!; month = c.month!; year = c.year!; weekday = c.weekday!
    }
    var jd: Int { LunarCalc.jd(day, month, year) }
    var lunar: LunarCalc.Lunar { LunarCalc.fromSolar(day, month, year) }

    /// (số ngày tới Tết, năm âm của Tết đó); 0 trong ba ngày Tết.
    var tet: (days: Int, year: Int) {
        var y = year, t = LunarCalc.tetJd(y)
        if jd >= t + 3 { y += 1; t = LunarCalc.tetJd(y) }
        return (max(0, t - jd), y)
    }
}

// MARK: - Màu (khớp AppPalette.light / .dark trong app)

struct WPalette {
    let bg, surface, ink, inkSoft, accent, onAccent: Color
    static let light = WPalette(bg: .init(hex: 0xFFFBEA), surface: .init(hex: 0xFFF4CC), ink: .init(hex: 0x2B1D0A),
                                inkSoft: .init(hex: 0x6B5A3C), accent: .init(hex: 0xD98E04), onAccent: .init(hex: 0x3A2500))
    static let dark = WPalette(bg: .init(hex: 0x0B1424), surface: .init(hex: 0x14233D), ink: .init(hex: 0xF4F7FC),
                               inkSoft: .init(hex: 0xC3CEE0), accent: .init(hex: 0x4F8DF7), onAccent: .white)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

extension View {
    @ViewBuilder func widgetBg(_ c: Color) -> some View {
        if #available(iOS 17.0, *) { containerBackground(c, for: .widget) } else { background(c) }
    }
}

// MARK: - Widget nhỏ: lịch âm + số ngày tới Tết

struct SmallView: View {
    let entry: TetEntry
    @Environment(\.colorScheme) var scheme

    var body: some View {
        let p = scheme == .dark ? WPalette.dark : WPalette.light
        let d = VnDay(entry.date), l = d.lunar, t = d.tet
        VStack(spacing: 2) {
            Text("\(VnDay.weekdays[d.weekday - 1]) · \(d.day)/\(d.month)")
                .font(.system(size: 11, weight: .bold)).tracking(0.8).foregroundColor(p.inkSoft)
            Text("\(l.day)").font(.system(size: 46, weight: .bold, design: .serif)).foregroundColor(p.accent)
            Text("tháng \(l.month)\(l.leap ? " nhuận" : "") · \(LunarCalc.yearCanChi(l.year))")
                .font(.system(size: 11)).foregroundColor(p.ink).lineLimit(1).minimumScaleFactor(0.8)
            Text(t.days == 0 ? "Chúc mừng năm mới!" : "Còn \(t.days) ngày tới Tết")
                .font(.system(size: 11, weight: .bold)).foregroundColor(p.onAccent)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(p.accent)).padding(.top, 6)
                .lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .widgetBg(p.bg)
    }
}

// MARK: - Widget lớn: lịch tháng âm dương + số ngày tới Tết

struct LargeView: View {
    let entry: TetEntry
    @Environment(\.colorScheme) var scheme

    var body: some View {
        let p = scheme == .dark ? WPalette.dark : WPalette.light
        let d = VnDay(entry.date), l = d.lunar, t = d.tet
        let first = LunarCalc.jd(1, d.month, d.year)
        let start = first - (first + 1) % 7 // bắt đầu từ thứ Hai
        let next = d.month == 12 ? LunarCalc.jd(1, 1, d.year + 1) : LunarCalc.jd(1, d.month + 1, d.year)
        let rows = start + 35 < next ? 6 : 5

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tháng \(d.month), \(String(d.year))").font(.system(size: 18, weight: .bold, design: .serif)).foregroundColor(p.ink)
                    Text("Hôm nay \(l.day)/\(l.month)\(l.leap ? " nhuận" : "") âm lịch · năm \(LunarCalc.yearCanChi(l.year))")
                        .font(.system(size: 11)).foregroundColor(p.inkSoft).lineLimit(1).minimumScaleFactor(0.8)
                    Text("Ngày \(LunarCalc.dayCanChi(d.jd))").font(.system(size: 11)).foregroundColor(p.inkSoft)
                }
                Spacer(minLength: 8)
                VStack(spacing: 0) {
                    if t.days == 0 {
                        Text("Chúc mừng\nnăm mới!").font(.system(size: 12, weight: .bold)).multilineTextAlignment(.center)
                    } else {
                        Text("\(t.days)").font(.system(size: 26, weight: .bold, design: .serif))
                        Text("ngày tới Tết").font(.system(size: 10, weight: .semibold))
                    }
                }
                .foregroundColor(p.onAccent).padding(.horizontal, 12).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 14).fill(p.accent))
            }
            HStack(spacing: 0) {
                ForEach(Array(["T2", "T3", "T4", "T5", "T6", "T7", "CN"].enumerated()), id: \.offset) { i, s in
                    Text(s).font(.system(size: 10, weight: .bold)).foregroundColor(i == 6 ? p.accent : p.inkSoft).frame(maxWidth: .infinity)
                }
            }
            VStack(spacing: 2) {
                ForEach(0..<rows, id: \.self) { r in
                    HStack(spacing: 2) {
                        ForEach(0..<7, id: \.self) { c in
                            cell(jd: start + r * 7 + c, col: c, inMonth: (first..<next).contains(start + r * 7 + c), today: d.jd, p: p)
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
        .padding(2)
        .widgetBg(p.bg)
    }

    private func cell(jd: Int, col: Int, inMonth: Bool, today: Int, p: WPalette) -> some View {
        let s = LunarCalc.fromJd(jd), l = LunarCalc.fromSolar(s.day, s.month, s.year)
        let isToday = jd == today
        let main: Color = isToday ? p.onAccent : !inMonth ? p.inkSoft.opacity(0.4) : col == 6 ? p.accent : p.ink
        let sub: Color = isToday ? p.onAccent : l.day == 1 ? p.accent : p.inkSoft.opacity(inMonth ? 1 : 0.4)
        return VStack(spacing: 0) {
            Text("\(s.day)").font(.system(size: 13, weight: isToday ? .bold : .medium)).foregroundColor(main)
            Text(l.day == 1 ? "\(l.day)/\(l.month)" : "\(l.day)").font(.system(size: 8.5)).foregroundColor(sub)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 8).fill(isToday ? p.accent : Color.clear))
    }
}

// MARK: - Khai báo widget

struct TetSmallWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TetSmallWidget", provider: TetProvider()) { SmallView(entry: $0) }
            .configurationDisplayName("Lịch âm · Đếm ngày Tết")
            .description("Lịch âm hôm nay và số ngày còn lại tới Tết.")
            .supportedFamilies([.systemSmall])
    }
}

struct TetLargeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TetLargeWidget", provider: TetProvider()) { LargeView(entry: $0) }
            .configurationDisplayName("Lịch tháng · Đếm ngày Tết")
            .description("Lịch tháng âm dương và số ngày còn lại tới Tết.")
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
