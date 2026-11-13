import Foundation
import SwiftUI
import WidgetKit

/// Đọc/ghi dữ liệu dùng chung với app qua App Group (UserDefaults suite).
/// Key khớp lib/data/widget/home_widget_sync_service.dart.
enum WidgetStore {
    static let groupId = "group.com.hdc.vieccuatoi"
    static let kind = "ViecWidget"
    static let payloadKey = "payload"
    static let pendingKey = "pendingTaps"

    static var suite: UserDefaults? { UserDefaults(suiteName: groupId) }

    static func loadPayload() -> Payload? {
        guard let raw = suite?.string(forKey: payloadKey), let data = raw.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(Payload.self, from: data)
    }

    static func loadPending() -> [PendingTap] {
        guard let raw = suite?.string(forKey: pendingKey), let data = raw.data(using: .utf8) else { return [] }
        return (try? JSONDecoder().decode([PendingTap].self, from: data)) ?? []
    }

    static func savePending(_ taps: [PendingTap]) {
        guard let data = try? JSONEncoder().encode(taps), let raw = String(data: data, encoding: .utf8) else { return }
        suite?.set(raw, forKey: pendingKey)
    }

    /// Nút "+" trên widget: xếp hàng một lần bấm (app nạp vào DB khi mở).
    /// Việc 1 lần/ngày đã làm hôm nay thì bỏ qua.
    static func addTap(taskId: String, now: Date = Date()) {
        let snapshot = WidgetSnapshot.make(payload: loadPayload(), pending: loadPending(), now: now)
        guard let row = snapshot.rows.first(where: { $0.taskId == taskId }), !row.locked else { return }
        var pending = loadPending()
        pending.append(PendingTap(id: UUID().uuidString.lowercased(), taskId: taskId, at: Iso.string(now)))
        savePending(pending)
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
    }
}

// MARK: - Dữ liệu

/// Payload do app (Dart) dựng — xem lib/domain/widget_payload.dart.
struct Payload: Decodable {
    let version: Int
    let month: String
    let resetMinutes: Int?
    let theme: String?
    let list: [Row]
    let listTotal: Int?

    struct Row: Decodable {
        let taskId: String?
        let name: String
        let type: String?
        let count: Int
        let totalPrice: Int?
        let lastTodayAt: String?
    }
}

struct PendingTap: Codable {
    let id: String
    let taskId: String
    let at: String
}

enum Iso {
    private static let withFraction: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let plain = ISO8601DateFormatter()

    static func date(_ s: String?) -> Date? {
        guard let s else { return nil }
        return withFraction.date(from: s) ?? plain.date(from: s)
    }

    static func string(_ d: Date) -> String { withFraction.string(from: d) }
}

// MARK: - Ngày logic (khớp lib/core/day_calendar.dart)

/// Luôn theo giờ Việt Nam (GMT+7); ngày mới bắt đầu lúc reset (phút sau 00:00).
struct VnDayClock {
    let resetMinutes: Int

    private static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 7 * 3600)!
        return c
    }()

    private var reset: TimeInterval { TimeInterval(resetMinutes * 60) }

    /// (năm, tháng, ngày) logic của một thời điểm.
    func day(_ d: Date) -> DateComponents {
        Self.calendar.dateComponents([.year, .month, .day], from: d.addingTimeInterval(-reset))
    }

    func sameDay(_ a: Date, _ b: Date) -> Bool { day(a) == day(b) }

    func monthKey(_ d: Date) -> String {
        let c = day(d)
        return String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
    }

    func monthTitle(_ d: Date) -> String {
        let c = day(d)
        return "Tháng \(c.month ?? 0)/\(c.year ?? 0)"
    }

    /// Thời điểm bắt đầu ngày logic kế tiếp (để mở khóa nút "+", sang tháng mới).
    func nextDayStart(after d: Date) -> Date {
        let shifted = d.addingTimeInterval(-reset)
        let start = Self.calendar.startOfDay(for: shifted)
        let next = Self.calendar.date(byAdding: .day, value: 1, to: start) ?? shifted.addingTimeInterval(86_400)
        return next.addingTimeInterval(reset)
    }

    func timeText(_ d: Date) -> String {
        let c = Self.calendar.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
}

// MARK: - Dữ liệu đã tính sẵn để vẽ

struct WidgetRow: Identifiable {
    let id: String
    let taskId: String?
    let name: String
    let count: Int
    let totalPrice: Int?
    let doneAt: Date?
    let oncePerDay: Bool

    var locked: Bool { oncePerDay && doneAt != nil }
}

struct WidgetSnapshot {
    let title: String
    let rows: [WidgetRow]
    let total: Int
    let theme: String
    let hasData: Bool
    let clock: VnDayClock

    /// Ghép payload của app với các lần bấm chưa được app nạp.
    /// Payload của tháng cũ thì số liệu về 0 — không bao giờ hiện số tháng cũ
    /// dưới tiêu đề tháng mới.
    static func make(payload: Payload?, pending: [PendingTap], now: Date) -> WidgetSnapshot {
        let clock = VnDayClock(resetMinutes: payload?.resetMinutes ?? 0)
        let title = clock.monthTitle(now)
        guard let payload else {
            return WidgetSnapshot(title: title, rows: [], total: 0, theme: "system", hasData: false, clock: clock)
        }
        let fresh = payload.month == clock.monthKey(now)
        let rows: [WidgetRow] = payload.list.prefix(5).enumerated().map { index, r in
            let taps = pending.filter { $0.taskId == r.taskId }.compactMap { Iso.date($0.at) }
            let monthTaps = taps.filter { clock.monthKey($0) == clock.monthKey(now) }.count
            var doneAt = Iso.date(r.lastTodayAt).flatMap { clock.sameDay($0, now) ? $0 : nil }
            if let t = taps.filter({ clock.sameDay($0, now) }).max(), doneAt == nil || t > doneAt! { doneAt = t }
            return WidgetRow(
                id: r.taskId ?? "row\(index)",
                taskId: r.taskId,
                name: r.name,
                count: (fresh ? r.count : 0) + monthTaps,
                totalPrice: r.totalPrice.map { fresh ? $0 : 0 },
                doneAt: doneAt,
                oncePerDay: r.type == "once_per_day"
            )
        }
        return WidgetSnapshot(
            title: title,
            rows: rows,
            total: fresh ? (payload.listTotal ?? 0) : 0,
            theme: payload.theme ?? "system",
            hasData: true,
            clock: clock
        )
    }

    static let sample = WidgetSnapshot(
        title: "Tháng 11/2026",
        rows: [
            WidgetRow(id: "1", taskId: nil, name: "Tập yoga", count: 5, totalPrice: nil,
                      doneAt: Date(), oncePerDay: true),
            WidgetRow(id: "2", taskId: nil, name: "Mua áo", count: 2, totalPrice: 450_000,
                      doneAt: nil, oncePerDay: false),
            WidgetRow(id: "3", taskId: nil, name: "Uống nước", count: 31, totalPrice: nil,
                      doneAt: nil, oncePerDay: false),
        ],
        total: 450_000,
        theme: "system",
        hasData: true,
        clock: VnDayClock(resetMinutes: 0)
    )
}

func formatMoney(_ v: Int) -> String {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.groupingSeparator = "."
    f.groupingSize = 3
    return "\(f.string(from: NSNumber(value: v)) ?? "\(v)") ₫"
}

// MARK: - Màu (khớp AppPalette trong app, lấy từ Sắp Tết)

struct WPalette {
    let bg, surface, ink, inkSoft, line, accent, onAccent, done: Color

    private static func make(_ bg: UInt32, _ surface: UInt32, _ ink: UInt32, _ inkSoft: UInt32,
                             _ line: UInt32, _ accent: UInt32, _ onAccent: UInt32, _ done: UInt32) -> WPalette {
        WPalette(bg: .init(hex: bg), surface: .init(hex: surface), ink: .init(hex: ink),
                 inkSoft: .init(hex: inkSoft), line: .init(hex: line), accent: .init(hex: accent),
                 onAccent: .init(hex: onAccent), done: .init(hex: done))
    }

    // bg, surface(bgAlt), ink, inkSoft, line, accent(primary), onAccent(onPrimary), done(primaryDark)
    static let all: [String: WPalette] = [
        "light": make(0xFFFBEA, 0xFFF4CC, 0x2B1D0A, 0x6B5A3C, 0xEFDDA6, 0xF5B400, 0x3A2500, 0x9A5B00),
        "dark": make(0x0B1424, 0x14233D, 0xF4F7FC, 0xC3CEE0, 0x243655, 0x4F8DF7, 0xFFFFFF, 0x9CC2FF),
        "pink": make(0xFFF5F8, 0xFFE4EE, 0x2A0F1A, 0x6B3A4E, 0xF8D3E1, 0xE91E63, 0x1A0610, 0xAD1457),
        "blush": make(0xFFF8FA, 0xFFEEF3, 0x2E1A22, 0x7A5463, 0xFBDDE7, 0xF8BBD0, 0x3B1424, 0xC2185B),
        "red": make(0x1E0708, 0x3A1013, 0xFFF5F5, 0xEBC6C6, 0x5A1D21, 0xC62828, 0xFFFFFF, 0xFF8A80),
        "purple": make(0x140B24, 0x26173F, 0xF7F3FF, 0xD3C8EC, 0x3A2A5C, 0x8E5CF7, 0xFFFFFF, 0xCDB8FF),
        "green": make(0xF3FBF4, 0xDFF3E3, 0x13261A, 0x3F5B47, 0xCDE8D3, 0x43A047, 0x0B1F0D, 0x1B5E20),
        "skyBlue": make(0xEFF8FF, 0xD6EFFF, 0x012B45, 0x2E5F7A, 0xBCDEEF, 0x29B6F6, 0x001B30, 0x0277BD),
        "teal": make(0xEDFFFE, 0xCCFAF7, 0x001B18, 0x1D5B56, 0xB8F0EB, 0x43E8D8, 0x001B18, 0x007A6E),
    ]

    /// Theme chọn trong app; "system" thì theo sáng/tối của máy.
    static func current(_ theme: String, _ scheme: ColorScheme) -> WPalette {
        if theme == "system" || all[theme] == nil { return scheme == .dark ? all["dark"]! : all["light"]! }
        return all[theme]!
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
