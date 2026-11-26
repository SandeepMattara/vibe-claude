// Máy Thức — giữ Mac luôn thức để chạy task AI.
// BẬT: không tắt màn hình, không screensaver, không sleep, Wi‑Fi giữ kết nối.
// TẮT (hoặc thoát app): trả mọi thứ về mặc định.

import SwiftUI
import AppKit
import IOKit.pwr_mgt
import Network

// MARK: - Controller

@MainActor
final class AwakeController: ObservableObject {
    @Published private(set) var isOn = false
    @Published private(set) var since: Date?
    @Published private(set) var wifiOK = true
    @Published var message = ""
    @Published var lidMode: Bool {
        didSet { UserDefaults.standard.set(lidMode, forKey: Keys.lidMode) }
    }

    private enum Keys {
        static let lidMode = "lidMode"
        static let pmsetChanged = "pmsetDisableSleepActive"
    }

    private var assertionIDs: [IOPMAssertionID] = []
    private var userActivityID = IOPMAssertionID(0)
    private var activityTimer: Timer?
    private var activityToken: NSObjectProtocol?
    private let pathMonitor = NWPathMonitor()

    init() {
        lidMode = UserDefaults.standard.bool(forKey: Keys.lidMode)

        pathMonitor.pathUpdateHandler = { [weak self] path in
            let ok = path.status == .satisfied
            Task { @MainActor in self?.wifiOK = ok }
        }
        pathMonitor.start(queue: DispatchQueue(label: "maythuc.net"))

        // Lần trước app bị tắt đột ngột khi đang giữ "gập nắp vẫn chạy" → trả lại mặc định.
        if UserDefaults.standard.bool(forKey: Keys.pmsetChanged) {
            if runAdmin("pmset -a disablesleep 0", prompt: "Máy Thức cần khôi phục chế độ ngủ mặc định của máy.") {
                UserDefaults.standard.set(false, forKey: Keys.pmsetChanged)
                message = "Đã khôi phục chế độ ngủ mặc định từ lần chạy trước."
            }
        }
    }

    func toggle() { isOn ? turnOff() : turnOn() }

    func turnOn() {
        guard !isOn else { return }
        message = ""
        let reason = "Máy Thức: đang chạy task AI" as CFString
        let types: [String] = [
            kIOPMAssertionTypePreventUserIdleDisplaySleep,  // không tắt / tối màn hình
            kIOPMAssertionTypePreventUserIdleSystemSleep,   // không ngủ khi rảnh
            kIOPMAssertionTypePreventSystemSleep,           // không ngủ (khi cắm sạc)
        ]
        for t in types {
            var id = IOPMAssertionID(0)
            if IOPMAssertionCreateWithName(t as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), reason, &id) == kIOReturnSuccess {
                assertionIDs.append(id)
            }
        }

        activityToken = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .idleDisplaySleepDisabled, .idleSystemSleepDisabled, .latencyCritical],
            reason: "Máy Thức: đang chạy task AI")

        // Báo "người dùng đang hoạt động" định kỳ → screensaver & khoá màn hình không kích hoạt.
        declareUserActivity()
        activityTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.declareUserActivity() }
        }

        if lidMode {
            if runAdmin("pmset -a disablesleep 1", prompt: "Máy Thức cần quyền admin để máy vẫn chạy khi gập nắp.") {
                UserDefaults.standard.set(true, forKey: Keys.pmsetChanged)
            } else {
                message = "Không bật được chế độ gập nắp (chưa nhập mật khẩu). Các chế độ khác vẫn bật."
            }
        }

        isOn = true
        since = Date()
    }

    func turnOff() {
        guard isOn else { return }
        for id in assertionIDs { IOPMAssertionRelease(id) }
        assertionIDs.removeAll()
        if userActivityID != 0 {
            IOPMAssertionRelease(userActivityID)
            userActivityID = 0
        }
        activityTimer?.invalidate()
        activityTimer = nil
        if let token = activityToken {
            ProcessInfo.processInfo.endActivity(token)
            activityToken = nil
        }
        restorePmsetIfNeeded()
        isOn = false
        since = nil
    }

    /// Gọi khi thoát app.
    func shutdown() {
        turnOff()
        restorePmsetIfNeeded()
    }

    private func restorePmsetIfNeeded() {
        guard UserDefaults.standard.bool(forKey: Keys.pmsetChanged) else { return }
        if runAdmin("pmset -a disablesleep 0", prompt: "Máy Thức cần quyền admin để trả chế độ ngủ về mặc định.") {
            UserDefaults.standard.set(false, forKey: Keys.pmsetChanged)
            message = ""
        } else {
            message = "Chưa khôi phục được chế độ ngủ khi gập nắp — mở lại app để thử lại."
        }
    }

    private func declareUserActivity() {
        IOPMAssertionDeclareUserActivity("Máy Thức: giữ màn hình bật" as CFString, kIOPMUserActiveLocal, &userActivityID)
    }

    @discardableResult
    private func runAdmin(_ command: String, prompt: String) -> Bool {
        let source = "do shell script \"\(command)\" with prompt \"\(prompt)\" with administrator privileges"
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        return error == nil
    }
}

// MARK: - UI

struct ContentView: View {
    @ObservedObject var ctl: AwakeController

    var body: some View {
        VStack(spacing: 18) {
            Text("Máy Thức")
                .font(.system(size: 22, weight: .bold, design: .rounded))

            Button(action: { ctl.toggle() }) {
                ZStack {
                    Circle()
                        .fill(ctl.isOn
                              ? LinearGradient(colors: [.green, .mint], startPoint: .topLeading, endPoint: .bottomTrailing)
                              : LinearGradient(colors: [Color(white: 0.55), Color(white: 0.35)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .shadow(color: ctl.isOn ? .green.opacity(0.55) : .black.opacity(0.25), radius: ctl.isOn ? 18 : 6)
                    VStack(spacing: 4) {
                        Image(systemName: "power")
                            .font(.system(size: 44, weight: .bold))
                        Text(ctl.isOn ? "ON" : "OFF")
                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                    }
                    .foregroundStyle(.white)
                }
                .frame(width: 150, height: 150)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.space, modifiers: [])
            .animation(.easeInOut(duration: 0.25), value: ctl.isOn)

            statusBlock

            Toggle("Vẫn chạy khi gập nắp (cần mật khẩu admin)", isOn: $ctl.lidMode)
                .toggleStyle(.checkbox)
                .disabled(ctl.isOn)
                .font(.callout)

            if !ctl.message.isEmpty {
                Text(ctl.message)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(26)
        .frame(width: 340)
    }

    @ViewBuilder private var statusBlock: some View {
        VStack(spacing: 6) {
            if ctl.isOn, let since = ctl.since {
                Text("Đang giữ máy thức")
                    .font(.headline).foregroundStyle(.green)
                TimelineView(.periodic(from: since, by: 1)) { ctx in
                    Text(elapsed(from: since, to: ctx.date))
                        .font(.system(.title3, design: .monospaced))
                }
                Text("Màn hình luôn bật · không screensaver · không sleep")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("Đang theo cài đặt mặc định của máy")
                    .font(.headline).foregroundStyle(.secondary)
                Text("Bấm ON khi chạy task AI, xong bấm OFF")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Label(ctl.wifiOK ? "Mạng: đang kết nối" : "Mạng: mất kết nối",
                  systemImage: ctl.wifiOK ? "wifi" : "wifi.slash")
                .font(.caption)
                .foregroundStyle(ctl.wifiOK ? Color.secondary : Color.red)
        }
    }

    private func elapsed(from a: Date, to b: Date) -> String {
        let s = max(0, Int(b.timeIntervalSince(a)))
        return String(format: "%02d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate {
    var controller: AwakeController?
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated { controller?.shutdown() }
    }
}

@main
struct MayThucApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var ctl = AwakeController()

    var body: some Scene {
        WindowGroup {
            ContentView(ctl: ctl)
                .onAppear { delegate.controller = ctl }
        }
        .windowResizability(.contentSize)
    }
}
