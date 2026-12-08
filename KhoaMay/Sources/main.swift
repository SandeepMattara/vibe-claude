// Khoá Máy — bấm 1 cái: khoá máy + tắt màn hình ngay.
// Sau đó chạy ngầm canh chừng: chừng nào máy còn khoá mà không ai chạm phím/chuột,
// hễ màn hình bị app nào đó (SideScreen, Máy Thức, caffeinate…) làm sáng lại thì tắt tiếp.
// Mở khoá xong app tự thoát. Không đụng tới việc máy thức (task AI vẫn chạy).

import AppKit
import IOKit
import CoreGraphics

let checkEvery: TimeInterval = 3      // giây giữa 2 lần kiểm tra
let idleBeforeBlank: Double = 20      // không chạm phím/chuột bao lâu thì tắt màn hình lại (giây)

func log(_ s: String) {
    FileHandle.standardError.write("[KhoaMay] \(s)\n".data(using: .utf8)!)
}

@discardableResult
func run(_ path: String, _ args: [String]) -> Int32 {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = args
    p.standardOutput = FileHandle.nullDevice
    p.standardError = FileHandle.nullDevice
    do { try p.run(); p.waitUntilExit(); return p.terminationStatus } catch { return -1 }
}

/// Giây kể từ lần cuối có thao tác phím/chuột thật (không tính "user activity" giả của app).
func hidIdleSeconds() -> Double {
    var iter: io_iterator_t = 0
    guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOHIDSystem"), &iter) == KERN_SUCCESS else { return 0 }
    defer { IOObjectRelease(iter) }
    let entry = IOIteratorNext(iter)
    guard entry != 0 else { return 0 }
    defer { IOObjectRelease(entry) }
    guard let v = IORegistryEntryCreateCFProperty(entry, "HIDIdleTime" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? NSNumber else { return 0 }
    return v.doubleValue / 1_000_000_000
}

func screenIsLocked() -> Bool {
    guard let d = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
    return (d["CGSSessionScreenIsLocked"] as? Bool) ?? ((d["CGSSessionScreenIsLocked"] as? Int) == 1)
}

func anyDisplayAwake() -> Bool {
    var ids = [CGDirectDisplayID](repeating: 0, count: 16)
    var n: UInt32 = 0
    guard CGGetOnlineDisplayList(16, &ids, &n) == .success, n > 0 else { return false }
    return ids[0..<Int(n)].contains { CGDisplayIsAsleep($0) == 0 }
}

func blankDisplays() { run("/usr/bin/pmset", ["displaysleepnow"]) }

/// Khoá màn hình ngay (hàm của macOS, không cần cấp quyền).
func lockNow() -> Bool {
    if let h = dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_NOW),
       let sym = dlsym(h, "SACLockScreenImmediate") {
        typealias Fn = @convention(c) () -> Int32
        _ = unsafeBitCast(sym, to: Fn.self)()
        return true
    }
    return false
}

// Chỉ giữ 1 bản đang canh chừng: bấm lại thì bản cũ nhường cho bản mới.
let me = ProcessInfo.processInfo.processIdentifier
for app in NSWorkspace.shared.runningApplications
where app.bundleIdentifier == Bundle.main.bundleIdentifier && app.processIdentifier != me {
    app.forceTerminate()
}

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)

if !lockNow() { log("Không gọi được SACLockScreenImmediate — chỉ tắt màn hình") }

var lockedSeen = false
let started = Date()

DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
    blankDisplays()
    Timer.scheduledTimer(withTimeInterval: checkEvery, repeats: true) { _ in
        let locked = screenIsLocked()
        if locked { lockedSeen = true }
        // Đã mở khoá (hoặc không khoá được sau 15s) → xong việc.
        if !locked && (lockedSeen || Date().timeIntervalSince(started) > 15) {
            log("Đã mở khoá — thoát")
            exit(0)
        }
        if anyDisplayAwake() && hidIdleSeconds() >= idleBeforeBlank {
            log("Màn hình bị bật lại khi không ai dùng — tắt tiếp")
            blankDisplays()
        }
    }
}

app.run()
