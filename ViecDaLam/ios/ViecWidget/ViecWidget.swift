import SwiftUI
import WidgetKit

// MARK: - Timeline

struct ViecEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct ViecProvider: TimelineProvider {
    func placeholder(in context: Context) -> ViecEntry {
        ViecEntry(date: Date(), snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (ViecEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        completion(entry(at: Date()))
    }

    /// Một entry cho bây giờ và một entry đúng lúc sang ngày logic mới
    /// (mở khóa nút "+" của việc 1 lần/ngày, sang tháng mới thì số về 0).
    func getTimeline(in context: Context, completion: @escaping (Timeline<ViecEntry>) -> Void) {
        let now = Date()
        let current = entry(at: now)
        let next = current.snapshot.clock.nextDayStart(after: now)
        completion(Timeline(entries: [current, entry(at: next)], policy: .after(next)))
    }

    private func entry(at date: Date) -> ViecEntry {
        let snapshot = WidgetSnapshot.make(
            payload: WidgetStore.loadPayload(),
            pending: WidgetStore.loadPending(),
            now: date
        )
        return ViecEntry(date: date, snapshot: snapshot)
    }
}

// MARK: - Giao diện

struct ViecWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    let entry: ViecEntry

    private var s: WidgetSnapshot { entry.snapshot }
    private var p: WPalette { WPalette.current(s.theme, scheme) }
    private var isLarge: Bool { family == .systemLarge }
    private var rows: [WidgetRow] { Array(s.rows.prefix(isLarge ? 5 : 3)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if !s.hasData || rows.isEmpty {
                Spacer(minLength: 0)
                Text(s.hasData ? "Chưa có công việc nào, mở app để tạo" : "Mở app để tải dữ liệu")
                    .font(.subheadline)
                    .foregroundStyle(p.inkSoft)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .multilineTextAlignment(.center)
                Spacer(minLength: 0)
            } else {
                // Ít việc thì các dòng giữ chiều cao gọn, phần trống dồn xuống dưới.
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        if index > 0 { Rectangle().fill(p.line).frame(height: 1) }
                        RowView(row: row, palette: p, clock: s.clock, large: isLarge)
                    }
                }
                .padding(.top, isLarge ? 8 : 4)
                Spacer(minLength: 0)
                if isLarge { footer }
            }
        }
        .containerBackground(p.bg, for: .widget)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(s.title)
                .font(isLarge ? .headline : .subheadline.weight(.semibold))
                .foregroundStyle(p.ink)
            Spacer(minLength: 8)
            // Medium không có chỗ cho dòng "Tổng" nên đưa tổng lên tiêu đề.
            if !isLarge, s.total > 0 {
                Text(formatMoney(s.total))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(p.done)
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 6) {
            Rectangle().fill(p.line).frame(height: 1)
            HStack {
                Text("Tổng").font(.subheadline.weight(.semibold))
                Spacer()
                Text(formatMoney(s.total)).font(.subheadline.weight(.bold))
            }
            .foregroundStyle(p.ink)
        }
    }
}

struct RowView: View {
    let row: WidgetRow
    let palette: WPalette
    let clock: VnDayClock
    let large: Bool

    private var detail: String {
        var text = "\(row.count) lần"
        if let total = row.totalPrice { text += " · \(formatMoney(total))" }
        return text
    }

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(row.name)
                    .font(large ? .body.weight(.semibold) : .subheadline.weight(.semibold))
                    .foregroundStyle(palette.ink)
                    .lineLimit(1)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(palette.inkSoft)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            trailing
        }
        .frame(height: large ? 50 : 34)
    }

    @ViewBuilder
    private var trailing: some View {
        let size: CGFloat = large ? 36 : 30
        if row.locked, let at = row.doneAt {
            VStack(spacing: 0) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: large ? 18 : 15))
                Text(clock.timeText(at)).font(.caption2.weight(.semibold))
            }
            .foregroundStyle(palette.done)
            .frame(minWidth: size)
        } else if let taskId = row.taskId {
            Button(intent: AddEntryIntent(taskId: taskId)) {
                Image(systemName: "plus")
                    .font(.system(size: large ? 17 : 15, weight: .bold))
                    .foregroundStyle(palette.onAccent)
                    .frame(width: size, height: size)
                    .background(Circle().fill(palette.accent))
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Widget

@main
struct ViecWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetStore.kind, provider: ViecProvider()) { entry in
            ViecWidgetView(entry: entry)
        }
        .configurationDisplayName("Việc Của Tôi")
        .description("Việc yêu thích (hoặc mới nhất) tháng này, bấm + để ghi nhanh.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}
