# Leica Look – iOS (SwiftUI)

Bản iOS của Leica Look, chỉ giữ **filter** và **tạo filter từ thông số Lightroom** (OCR Apple Vision). Không có Gemini / công cụ đối tượng / tạo ảnh AI / hoạt hình / hàng loạt.

```
ios/
  project.yml                 # xcodegen: target, SDK quảng cáo (Swift Package), Info.plist keys
  LeicaLook/
    App/        AppModel, FilterStore wiring, Ads (AdMob), Lang (vi/en), DebugHooks (chỉ Debug)
    Model/      FilterParams (khớp mã vivo / QR), Groups
    Engine/     ColorLUT (3D LUT) + FilterEngine (glow, hạt, vignette, làm nét theo dải) – port từ Kotlin
    Data/       FilterStore, ExtraFilters (82), Codecs (mã vivo + LL1), builtin_vivo.json
    Analyze/    LightroomImport (Vision OCR), CurveExtractor, QRTools
    Imaging/    PhotoIO (giải mã đúng hướng, xử lý nguyên độ phân giải, lưu Ảnh + EXIF)
    UI/         Studio, Library, Create, TuneSheet, Settings, QR scanner, quảng cáo
    Resources/  Info.plist, Assets (icon), en/vi .lproj
  AppStore/     icon, ảnh chụp màn hình, nội dung store, hướng dẫn nộp
```

Build: `xcodegen generate && open LeicaLook.xcodeproj` (cần Xcode 26, iOS 17+).
Kiểm thử trên simulator (Debug): `xcrun simctl launch <id> com.leicalook.app -demoNoAds 1 -demoLang en -demoTab 0 -demoPhoto <đường dẫn ảnh> -demoFilter "Kodak Gold 200"`.
