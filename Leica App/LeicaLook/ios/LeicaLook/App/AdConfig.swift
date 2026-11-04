import Foundation

/// Cấu hình quảng cáo AdMob.
/// - Bản Debug LUÔN dùng ID thử nghiệm chính thức của Google (không bao giờ bấm vào quảng cáo thật của chính mình — vi phạm chính sách và có thể bị khoá tài khoản).
/// - Bản Release dùng ID thật của bạn. Muốn tắt hẳn quảng cáo: đặt `adsEnabled = false`.
enum AdConfig {
    static let adsEnabled = true

    #if DEBUG
    static let bannerID   = "ca-app-pub-3940256099942544/2934735716"
    static let rewardedID = "ca-app-pub-3940256099942544/1712485313"
    static let nativeID   = "ca-app-pub-3940256099942544/3986624511"
    #else
    static let bannerID   = "ca-app-pub-7762530541942691/1588169905"
    static let rewardedID = "ca-app-pub-7762530541942691/6154100879"
    static let nativeID   = "ca-app-pub-7762530541942691/5918085125"
    #endif

    /// Cứ mỗi bấy nhiêu ảnh xuất ra thì mời xem video quảng cáo.
    static let rowsPerNative = 10
    static let exportsPerVideo = 5
    /// Phần thưởng khi xem hết video: ẩn banner trong bấy nhiêu phút.
}
