import AppIntents
import WidgetKit

/// Nút "+" trên widget (iOS 17+). Chạy trong widget extension, không mở app,
/// không nhập tiền/ảnh — người dùng bổ sung sau trong app.
struct AddEntryIntent: AppIntent {
    static var title: LocalizedStringResource = "Ghi một lần"
    static var isDiscoverable: Bool = false

    @Parameter(title: "Việc")
    var taskId: String

    init() {}

    init(taskId: String) {
        self.taskId = taskId
    }

    func perform() async throws -> some IntentResult {
        WidgetStore.addTap(taskId: taskId)
        return .result()
    }
}
