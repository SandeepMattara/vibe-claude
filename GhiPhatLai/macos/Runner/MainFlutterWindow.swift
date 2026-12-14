import Cocoa
import FlutterMacOS

/// Tìm cửa sổ scrcpy đang hiện (tọa độ gốc trên-trái của màn hình chính, đơn vị point).
func scrcpyWindowRect() -> [Double]? {
  let opts: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
  guard let list = CGWindowListCopyWindowInfo(opts, kCGNullWindowID) as? [[String: Any]] else {
    return nil
  }
  for w in list {
    guard (w[kCGWindowOwnerName as String] as? String) == "scrcpy",
      (w[kCGWindowLayer as String] as? Int) == 0,
      let b = w[kCGWindowBounds as String] as? NSDictionary,
      let r = CGRect(dictionaryRepresentation: b as CFDictionary),
      r.width > 50, r.height > 50
    else { continue }
    return [Double(r.origin.x), Double(r.origin.y), Double(r.width), Double(r.height)]
  }
  return nil
}

/// Theo dõi chuột trái toàn hệ thống (chỉ đọc, không chặn hay thay đổi sự kiện).
class MouseStream: NSObject, FlutterStreamHandler {
  var monitor: Any?

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    monitor = NSEvent.addGlobalMonitorForEvents(
      matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
    ) { e in
      let p = NSEvent.mouseLocation
      let h = NSScreen.screens.first?.frame.height ?? 0
      let type: String
      switch e.type {
      case .leftMouseDown: type = "down"
      case .leftMouseUp: type = "up"
      default: type = "drag"
      }
      var d: [String: Any] = [
        "type": type, "x": Double(p.x), "y": Double(h - p.y), "t": e.timestamp * 1000,
      ]
      if let w = scrcpyWindowRect() { d["win"] = w }
      events(d)
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    if let m = monitor { NSEvent.removeMonitor(m) }
    monitor = nil
    return nil
  }
}

class MainFlutterWindow: NSWindow {
  let mouseStream = MouseStream()

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    let messenger = flutterViewController.engine.binaryMessenger
    let method = FlutterMethodChannel(name: "ghiphatlai/native", binaryMessenger: messenger)
    method.setMethodCallHandler { call, result in
      switch call.method {
      case "scrcpyWindow":
        result(scrcpyWindowRect())
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    FlutterEventChannel(name: "ghiphatlai/mouse", binaryMessenger: messenger)
      .setStreamHandler(mouseStream)

    super.awakeFromNib()
  }
}
