import AppIntents
import EventKit
import SwiftUI
import WidgetKit

/// App Group dùng chung với app: app (AppDelegate) chép các key `flutter.*` cần cho widget vào đây.
/// Chưa bật App Group trên profile thì `suite` = nil → widget vẫn chạy với giá trị mặc định.
enum Shared {
    static let groupId = "group.com.hdc.saptet"
    static let suite = UserDefaults(suiteName: groupId)
    static func string(_ key: String) -> String? { suite?.string(forKey: "flutter.\(key)") }
    /// Cache thời tiết / trạng thái widget lớn: nằm trong chính extension, không cần App Group.
    static let local = UserDefaults.standard
}

// MARK: - Màu (khớp TetWidgets.kt / AppPalette trong app)

struct WPalette {
    let bg, surface, ink, inkSoft, accent, onAccent: Color
    let isDark: Bool

    private static func make(_ bg: UInt32, _ surface: UInt32, _ ink: UInt32, _ inkSoft: UInt32,
                             _ accent: UInt32, _ onAccent: UInt32, dark: Bool = false) -> WPalette {
        WPalette(bg: .init(hex: bg), surface: .init(hex: surface), ink: .init(hex: ink), inkSoft: .init(hex: inkSoft),
                 accent: .init(hex: accent), onAccent: .init(hex: onAccent), isDark: dark)
    }

    static let all: [String: WPalette] = [
        "light": make(0xFFFBEA, 0xFFF4CC, 0x2B1D0A, 0x6B5A3C, 0xD98E04, 0x3A2500),
        "dark": make(0x0B1424, 0x14233D, 0xF4F7FC, 0xC3CEE0, 0x4F8DF7, 0xFFFFFF, dark: true),
        "pink": make(0xFFF5F8, 0xFFE4EE, 0x2A0F1A, 0x6B3A4E, 0xE91E63, 0x1A0610),
        "blush": make(0xFFF8FA, 0xFFEEF3, 0x2E1A22, 0x7A5463, 0xF48FB1, 0x3B1424),
        "red": make(0x1E0708, 0x3A1013, 0xFFF5F5, 0xEBC6C6, 0xEF5350, 0xFFFFFF, dark: true),
        "purple": make(0x140B24, 0x26173F, 0xF7F3FF, 0xD3C8EC, 0x8E5CF7, 0xFFFFFF, dark: true),
        "green": make(0xF3FBF4, 0xDFF3E3, 0x13261A, 0x3F5B47, 0x43A047, 0x0B1F0D),
        "skyBlue": make(0xEFF8FF, 0xD6EFFF, 0x012B45, 0x2E5F7A, 0x039BE5, 0x001B30),
        "teal": make(0xEDFFFE, 0xCCFAF7, 0x001B18, 0x1D5B56, 0x00C4B4, 0x001B18),
    ]

    /// Theme chọn trong app; "system" (hoặc chưa có) thì theo sáng/tối của máy.
    static func current(_ scheme: ColorScheme) -> WPalette {
        let key = Shared.string("settings.theme") ?? "system"
        if key == "system" || all[key] == nil { return scheme == .dark ? all["dark"]! : all["light"]! }
        return all[key]!
    }

    /// Viền ô đếm ngược: màu nhấn pha trắng (như Android).
    var accentSoft: Color { accent.opacity(0.55) }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: - Loại lịch

enum CalendarType: Int, CaseIterable {
    case work, family, catholic, buddhist

    var nameVi: String {
        switch self {
        case .work:     return "Công việc"
        case .family:   return "Gia đình"
        case .catholic: return "Công Giáo"
        case .buddhist: return "Phật giáo"
        }
    }

    /// Màu riêng của từng lịch, khớp CAL_ACCENT_* trong TetWidgets.kt.
    func accent(dark: Bool) -> Color {
        switch self {
        case .work:     return Color(hex: dark ? 0x42A5F5 : 0x1565C0)
        case .family:   return Color(hex: dark ? 0xFF8A65 : 0xE65100)
        case .catholic: return Color(hex: dark ? 0xFF6D00 : 0x7B1FA2)
        case .buddhist: return Color(hex: dark ? 0xFFCA28 : 0xF57F17)
        }
    }

    var eventsKey: String? {
        switch self {
        case .work:     return nil
        case .family:   return "calendar.family_events"
        case .catholic: return "calendar.catholic_events"
        case .buddhist: return "calendar.buddhist_events"
        }
    }

    /// Loại lịch đang xem trên widget (chung cho widget nhỏ và lớn, như Android).
    static var current: CalendarType {
        get { CalendarType(rawValue: Shared.local.integer(forKey: "widget.cal_type")) ?? .work }
        set { Shared.local.set(newValue.rawValue, forKey: "widget.cal_type") }
    }

    static func shift(_ delta: Int) {
        let n = allCases.count
        current = CalendarType(rawValue: ((current.rawValue + delta) % n + n) % n) ?? .work
    }
}

struct SwitchCalendarIntent: AppIntent {
    static var title: LocalizedStringResource = "Đổi loại lịch"
    @Parameter(title: "Bước") var delta: Int
    init() {}
    init(delta: Int) { self.delta = delta }
    func perform() async throws -> some IntentResult {
        CalendarType.shift(delta)
        return .result()
    }
}

struct CalendarButton<Content: View>: View {
    let delta: Int
    @ViewBuilder let content: () -> Content
    var body: some View { Button(intent: SwitchCalendarIntent(delta: delta), label: content).buttonStyle(.plain) }
}

// MARK: - Ngày

/// Ngày theo giờ Việt Nam.
struct VnDay {
    static var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        return c
    }()

    let day: Int, month: Int, year: Int, weekday: Int
    init(_ date: Date) {
        let c = VnDay.calendar.dateComponents([.day, .month, .year, .weekday], from: date)
        day = c.day!; month = c.month!; year = c.year!; weekday = c.weekday!
    }
    var jd: Int { LunarCalc.jd(day, month, year) }
    var lunar: LunarCalc.Lunar { LunarCalc.fromSolar(day, month, year) }
    var key: Int { dayKey(year, month, day) }

    /// (số ngày tới Tết, năm âm của Tết đó); 0 trong ba ngày Tết.
    var tet: (days: Int, year: Int) {
        var y = year, t = LunarCalc.tetJd(y)
        if jd >= t + 3 { y += 1; t = LunarCalc.tetJd(y) }
        return (max(0, t - jd), y)
    }
}

/// Khoá ngày dạng yyyymmdd.
func dayKey(_ y: Int, _ m: Int, _ d: Int) -> Int { y * 10000 + m * 100 + d }

// MARK: - Sự kiện, việc cần làm

struct DevEvent {
    let title: String
    let allDay: Bool
    let begin: Date
    let days: Set<Int>
}

enum WidgetEvents {
    /// Sự kiện trong [from, to) thuộc các lịch đã bật trong app (`calendar.widget_ids`).
    /// Extension dùng chung quyền Lịch với app.
    static func load(from: Date, to: Date) -> [DevEvent] {
        guard let raw = Shared.string("calendar.widget_ids") else { return [] }
        let ids = Set(raw.split(separator: ",").map(String.init).filter { !$0.isEmpty })
        if ids.isEmpty { return [] }
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return [] }
        let store = EKEventStore()
        let cals = store.calendars(for: .event).filter { ids.contains($0.calendarIdentifier) }
        if cals.isEmpty { return [] }
        let pred = store.predicateForEvents(withStart: from.addingTimeInterval(-86400), end: to.addingTimeInterval(86400), calendars: cals)
        return store.events(matching: pred).compactMap { e in
            let title = (e.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty, let start = e.startDate else { return nil }
            var end = e.endDate ?? start
            let cal = e.isAllDay ? Calendar.current : VnDay.calendar
            if end <= start { end = start.addingTimeInterval(e.isAllDay ? 86400 : 1) }
            if e.isAllDay { end = end.addingTimeInterval(-1) }
            var d = cal.startOfDay(for: start)
            var days = Set<Int>()
            while d <= end && days.count < 62 {
                let c = cal.dateComponents([.year, .month, .day], from: d)
                days.insert(dayKey(c.year!, c.month!, c.day!))
                d = cal.date(byAdding: .day, value: 1, to: d)!
            }
            return DevEvent(title: title, allDay: e.isAllDay, begin: start, days: days)
        }
        .sorted { $0.allDay != $1.allDay ? $0.allDay : $0.begin < $1.begin }
    }

    /// Việc cần làm theo ngày (yyyymmdd → tiêu đề), đọc từ `calendar.tasks` của app.
    static func tasks() -> [Int: [String]] {
        guard let raw = Shared.string("calendar.tasks"), let data = raw.data(using: .utf8),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [:] }
        var out: [Int: [String]] = [:]
        // Công việc của lịch khác đã được app gộp vào mảng sự kiện của lịch đó.
        for o in arr where ((o["calendar"] as? String) ?? "work") == "work" {
            let parts = ((o["date"] as? String) ?? "").split(separator: "T").first?.split(separator: "-") ?? []
            guard parts.count == 3, let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else { continue }
            let title = ((o["title"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !title.isEmpty { out[dayKey(y, m, d), default: []].append(title) }
        }
        return out
    }
}

// MARK: - Sự kiện lịch gia đình / công giáo / phật giáo

enum CalendarEvents {
    /// JSON app ghi ra: mảng {day: "yyyymmdd", title, color} → yyyymmdd → tiêu đề (bỏ trùng).
    static func load(for type: CalendarType) -> [Int: [String]] {
        guard let key = type.eventsKey, let raw = Shared.string(key), let data = raw.data(using: .utf8),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [:] }
        var out: [Int: [String]] = [:]
        for o in arr {
            guard let day = Int((o["day"] as? String) ?? ""),
                  let title = (o["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty
            else { continue }
            if !(out[day]?.contains(title) ?? false) { out[day, default: []].append(title) }
        }
        return out
    }
}

// MARK: - Thời tiết (Open-Meteo, cache trong extension)

enum WidgetWeather {
    static let defaultLat = 10.8231, defaultLon = 106.6297

    static var coords: (Double, Double) {
        let lat = Double(Shared.string("weather.lat") ?? "") ?? defaultLat
        let lon = Double(Shared.string("weather.lon") ?? "") ?? defaultLon
        return (lat, lon)
    }

    static func desc(_ code: Int) -> String {
        switch code {
        case 0: return "☀️ Nắng"
        case 1, 2: return "⛅ Nhiều mây"
        case 3: return "☁️ Âm u"
        case 45, 48: return "🌫️ Sương mù"
        case 51, 53, 55: return "🌦️ Mưa phùn"
        case 61, 63, 65: return "🌧️ Mưa"
        case 71, 73, 75: return "❄️ Tuyết"
        case 80, 81, 82: return "🌦️ Mưa rào"
        case 95: return "⛈️ Giông"
        default: return "🌡️ Thời tiết"
        }
    }

    struct Data {
        var current: String?
        var aqi: String?
        var forecast: [Int: String] = [:]
    }

    static func cached() -> Data {
        let d = Shared.local
        var out = Data(current: d.string(forKey: "w.current"), aqi: d.string(forKey: "w.aqi"))
        if let f = d.dictionary(forKey: "w.forecast") as? [String: String] {
            for (k, v) in f { if let i = Int(k) { out.forecast[i] = v } }
        }
        return out
    }

    /// Tải lại khi cache quá 1 giờ hoặc vừa đổi chỗ (~1 km); gọi [done] với dữ liệu mới nhất.
    static func refresh(_ done: @escaping (Data) -> Void) {
        let d = Shared.local
        let (lat, lon) = coords
        let tag = String(format: "%.2f,%.2f", lat, lon)
        let fresh = Date().timeIntervalSince1970 - d.double(forKey: "w.time") < 3600 && d.string(forKey: "w.tag") == tag
        if fresh { return done(cached()) }

        let g = DispatchGroup()
        var current: String?, aqi: String?, forecast: [String: String]?
        func get(_ url: String, _ handle: @escaping ([String: Any]) -> Void) {
            guard let u = URL(string: url) else { return }
            g.enter()
            var req = URLRequest(url: u)
            req.timeoutInterval = 8
            URLSession.shared.dataTask(with: req) { data, _, _ in
                if let data, let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] { handle(json) }
                g.leave()
            }.resume()
        }
        let base = "latitude=\(lat)&longitude=\(lon)&timezone=Asia%2FHo_Chi_Minh"
        get("https://api.open-meteo.com/v1/forecast?\(base)&current=temperature_2m,weathercode&daily=weathercode&forecast_days=16") { j in
            if let c = j["current"] as? [String: Any], let t = c["temperature_2m"] as? Double, let code = c["weathercode"] as? Int {
                current = "\(desc(code)) · \(Int(t.rounded()))°C"
            }
            if let daily = j["daily"] as? [String: Any], let dates = daily["time"] as? [String], let codes = daily["weathercode"] as? [Int] {
                var f: [String: String] = [:]
                for (i, s) in dates.enumerated() where i < codes.count {
                    f[s.replacingOccurrences(of: "-", with: "")] = String(desc(codes[i]).split(separator: " ").first ?? "")
                }
                forecast = f
            }
        }
        get("https://air-quality-api.open-meteo.com/v1/air-quality?\(base)&current=pm2_5,european_aqi") { j in
            guard let c = j["current"] as? [String: Any], let a = c["european_aqi"] as? Double, let pm = c["pm2_5"] as? Double else { return }
            let (icon, label): (String, String) = a <= 20 ? ("🟢", "Rất tốt") : a <= 40 ? ("🟡", "Tốt") : a <= 60 ? ("🟠", "Trung bình")
                : a <= 80 ? ("🔴", "Kém") : a <= 100 ? ("🟣", "Xấu") : ("⚫", "Rất xấu")
            aqi = "\(icon) KK \(label) · PM2.5 \(Int(pm.rounded()))µg"
        }
        g.notify(queue: .main) {
            if current != nil || aqi != nil || forecast != nil {
                if let current { d.set(current, forKey: "w.current") }
                if let aqi { d.set(aqi, forKey: "w.aqi") }
                if let forecast { d.set(forecast, forKey: "w.forecast") }
                d.set(Date().timeIntervalSince1970, forKey: "w.time")
                d.set(tag, forKey: "w.tag")
            }
            done(cached())
        }
    }
}

// MARK: - Trạng thái widget lớn (tháng đang xem, ngày đang chọn)

enum LargeState {
    static var offset: Int { Shared.local.integer(forKey: "large.offset") }
    static var selected: Int { Shared.local.integer(forKey: "large.selected") }

    static func shift(_ delta: Int) {
        let d = Shared.local
        d.set(delta == 0 ? 0 : d.integer(forKey: "large.offset") + delta, forKey: "large.offset")
        d.set(0, forKey: "large.selected")
    }

    /// Chọn một ngày; ngày thuộc tháng kề bên thì chuyển luôn sang tháng đó.
    static func select(_ key: Int) {
        let t = VnDay(Date())
        let months = (key / 10000 - t.year) * 12 + (key / 100 % 100 - t.month)
        Shared.local.set(months, forKey: "large.offset")
        Shared.local.set(key, forKey: "large.selected")
    }
}

struct ShiftMonthIntent: AppIntent {
    static var title: LocalizedStringResource = "Đổi tháng"
    @Parameter(title: "Số tháng") var delta: Int
    init() {}
    init(delta: Int) { self.delta = delta }
    func perform() async throws -> some IntentResult {
        LargeState.shift(delta)
        return .result()
    }
}

struct SelectDayIntent: AppIntent {
    static var title: LocalizedStringResource = "Chọn ngày"
    @Parameter(title: "Ngày") var day: Int
    init() {}
    init(day: Int) { self.day = day }
    func perform() async throws -> some IntentResult {
        LargeState.select(day)
        return .result()
    }
}

/// Nút bấm trên widget (AppIntent, chạy ngay trong widget).
struct ShiftButton<Content: View>: View {
    let delta: Int
    @ViewBuilder let content: () -> Content
    var body: some View { Button(intent: ShiftMonthIntent(delta: delta), label: content).buttonStyle(.plain) }
}

struct SelectButton<Content: View>: View {
    let day: Int
    @ViewBuilder let content: () -> Content
    var body: some View { Button(intent: SelectDayIntent(day: day), label: content).buttonStyle(.plain) }
}

// MARK: - Timeline

struct TetEntry: TimelineEntry {
    let date: Date
    var weather = WidgetWeather.Data()
    var events: [DevEvent] = []
    var tasks: [Int: [String]] = [:]
    var calendarType: CalendarType = .work
    /// Sự kiện của lịch Gia đình / Công Giáo / Phật giáo (rỗng với lịch Công việc).
    var calendarEvents: [Int: [String]] = [:]

    /// Ngày có chấm trên lưới.
    var markedDays: Set<Int> {
        calendarType == .work ? Set(tasks.keys).union(events.flatMap(\.days)) : Set(calendarEvents.keys)
    }

    /// Tiêu đề trong một ngày theo loại lịch đang chọn.
    func titles(on key: Int) -> [String] {
        if calendarType != .work { return calendarEvents[key] ?? [] }
        var out: [String] = []
        for t in events.filter({ $0.days.contains(key) }).map(\.title) + (tasks[key] ?? []) where !out.contains(t) {
            out.append(t)
        }
        return out
    }
}

struct TetProvider: TimelineProvider {
    func placeholder(in context: Context) -> TetEntry { TetEntry(date: Date()) }

    func getSnapshot(in context: Context, completion: @escaping (TetEntry) -> Void) {
        completion(entry(WidgetWeather.cached()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TetEntry>) -> Void) {
        WidgetWeather.refresh { w in
            let midnight = VnDay.calendar.startOfDay(for: Date().addingTimeInterval(86400)).addingTimeInterval(5)
            let next = min(midnight, Date().addingTimeInterval(3600))
            completion(Timeline(entries: [entry(w)], policy: .after(next)))
        }
    }

    private func entry(_ w: WidgetWeather.Data) -> TetEntry {
        let now = Date()
        let t = VnDay(now)
        let type = CalendarType.current
        let m0 = t.year * 12 + (t.month - 1) + LargeState.offset
        let first = LunarCalc.jd(1, m0 % 12 + 1, m0 / 12)
        let gridStart = first - (first + 1) % 7
        let lo = min(gridStart, t.jd), hi = max(gridStart + 42, t.jd + 1)
        let s = LunarCalc.fromJd(lo)
        let from = VnDay.calendar.date(from: DateComponents(year: s.year, month: s.month, day: s.day))!
        let to = from.addingTimeInterval(Double(hi - lo) * 86400)
        return TetEntry(date: now, weather: w,
                        events: type == .work ? WidgetEvents.load(from: from, to: to) : [],
                        tasks: type == .work ? WidgetEvents.tasks() : [:],
                        calendarType: type,
                        calendarEvents: CalendarEvents.load(for: type))
    }
}
