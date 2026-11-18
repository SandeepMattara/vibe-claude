import Flutter
import UIKit
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Rời app (về màn hình chính) → vẽ lại widget theo dữ liệu vừa đổi (giống onPause bên Android).
    NotificationCenter.default.addObserver(
      forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
    ) { _ in WidgetBridge.sync() }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Cùng kênh với Android: app gọi "refresh" khi đổi theme / lịch / việc cần làm / vị trí.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SapTetWidgets") {
      FlutterMethodChannel(name: "dem_ngay_tet/widgets", binaryMessenger: registrar.messenger())
        .setMethodCallHandler { call, result in
          if call.method == "refresh" {
            WidgetBridge.sync()
            result(nil)
          } else {
            result(FlutterMethodNotImplemented)
          }
        }
    }
  }
}

/// Chép các key shared_preferences mà widget cần sang App Group (widget không đọc được
/// UserDefaults của app), rồi yêu cầu WidgetKit vẽ lại.
enum WidgetBridge {
  static let keys = ["settings.theme", "calendar.widget_ids", "calendar.tasks", "weather.lat", "weather.lon",
                     "calendar.family_events", "calendar.catholic_events", "calendar.buddhist_events"]

  static func sync() {
    if let group = UserDefaults(suiteName: "group.com.hdc.saptet") {
      for k in keys {
        let key = "flutter.\(k)"
        if let v = UserDefaults.standard.object(forKey: key) {
          group.set(v, forKey: key)
        } else {
          group.removeObject(forKey: key)
        }
      }
    }
    WidgetCenter.shared.reloadAllTimelines()
  }
}
