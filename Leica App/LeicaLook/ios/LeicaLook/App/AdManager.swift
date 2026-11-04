import Foundation
import SwiftUI
import UIKit
import AppTrackingTransparency
import GoogleMobileAds
import UserMessagingPlatform

extension UIApplication {
    var topViewController: UIViewController? {
        let scene = connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive } ?? connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var vc = scene?.windows.first { $0.isKeyWindow }?.rootViewController ?? scene?.windows.first?.rootViewController
        while let p = vc?.presentedViewController { vc = p }
        return vc
    }
}

/// Quản lý quảng cáo: đồng ý quyền riêng tư (UMP) → ATT → khởi tạo SDK → banner / video thưởng / native.
/// Đếm số ảnh đã xuất được lưu ngay trong máy (UserDefaults) nên không mất khi thoát app.
@MainActor
final class Ads: ObservableObject {
    static let shared = Ads()

    private let d = UserDefaults.standard
    private let kCount = "ads.exportCount", kShown = "ads.videosShown", kSince = "ads.sinceVideo", kLocked = "ads.locked"

    @Published private(set) var canShowAds = false
    @Published var showRewardPrompt = false
    @Published private(set) var privacyOptionsRequired = false
    private var started = false
    private var rewardedAd: RewardedAd?
    private var loadingRewarded = false
    private var rewardDue = false
    private var promptWhenReady = false
    private var lastLoadFailed = false
    private var rewardDelegate: RewardDelegate?

    private init() {
    }

    /// Tổng số ảnh đã xuất (lưu trong máy).
    var exportCount: Int { d.integer(forKey: kCount) }
    var videosShown: Int { d.integer(forKey: kShown) }
    var bannerReserved: Bool { AdConfig.adsEnabled }          // banner luôn hiện, không bao giờ tự tắt
    var bannerVisible: Bool { AdConfig.adsEnabled && canShowAds }

    // ------------------------------------------------------------------ khởi động

    func start() async {
        guard AdConfig.adsEnabled, !started else { return }
        started = true
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-demoNoAds") { return }                       // ảnh chụp store: không quảng cáo
        if args.contains("-demoNoATT") { _ = await MobileAds.shared.start(); canShowAds = true; loadRewarded(); return }   // kiểm thử: bỏ qua hộp thoại đồng ý
        #endif
        let vc = UIApplication.shared.topViewController
        // 1) Đồng ý quyền riêng tư (GDPR/EEA...) theo chuẩn Google UMP
        let params = RequestParameters()
        params.isTaggedForUnderAgeOfConsent = false
        do {
            try await ConsentInformation.shared.requestConsentInfoUpdate(with: params)
            if let vc = vc { try await ConsentForm.loadAndPresentIfRequired(from: vc) }
        } catch { print("[Ads] UMP error:", error) }
        print("[Ads] UMP canRequestAds=\(ConsentInformation.shared.canRequestAds) status=\(ConsentInformation.shared.consentStatus.rawValue)")
        privacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        guard ConsentInformation.shared.canRequestAds else { print("[Ads] cannot request ads"); return }
        // 2) Minh bạch theo dõi của Apple (ATT)
        try? await Task.sleep(nanoseconds: 800_000_000)
        var skipATT = false
        #if DEBUG
        skipATT = ProcessInfo.processInfo.arguments.contains("-demoNoATT")
        #endif
        if !skipATT, ATTrackingManager.trackingAuthorizationStatus == .notDetermined { _ = await ATTrackingManager.requestTrackingAuthorization() }
        // 3) Khởi tạo SDK
        print("[Ads] ATT status=\(ATTrackingManager.trackingAuthorizationStatus.rawValue)")
        _ = await MobileAds.shared.start()
        print("[Ads] MobileAds started")
        canShowAds = true
        loadRewarded()
    }

    func showPrivacyOptions() {
        guard let vc = UIApplication.shared.topViewController else { return }
        Task { try? await ConsentForm.presentPrivacyOptionsForm(from: vc) }
    }

    // ------------------------------------------------------------------ video thưởng

    private func loadRewarded() {
        guard canShowAds, rewardedAd == nil, !loadingRewarded else { return }
        loadingRewarded = true
        Task {
            defer { loadingRewarded = false }
            do { rewardedAd = try await RewardedAd.load(with: AdConfig.rewardedID, request: Request()); print("[Ads] rewarded loaded") }
            catch { rewardedAd = nil; print("[Ads] rewarded failed:", error) }
            lastLoadFailed = (rewardedAd == nil)
            if rewardedAd == nil { promptWhenReady = false }
            if rewardedAd != nil, promptWhenReady, locked { promptWhenReady = false; showRewardPrompt = true }
        }
    }

    /// Gọi sau mỗi lần xuất ảnh thành công: tăng bộ đếm (lưu trong máy); đủ mốc thì đánh dấu mời xem video.
    /// Đang bị khoá xuất ảnh cho tới khi xem xong video (lưu trong máy).
    var locked: Bool { d.bool(forKey: kLocked) }
    var sinceVideo: Int { d.integer(forKey: kSince) }

    func recordExport() {
        guard AdConfig.adsEnabled else { return }
        d.set(exportCount + 1, forKey: kCount)
        let since = sinceVideo + 1
        d.set(since, forKey: kSince)
        if since >= AdConfig.exportsPerVideo { d.set(true, forKey: kLocked); rewardDue = true }
        loadRewarded()
    }

    /// Gọi sau khi người dùng đóng thông báo "Đã lưu": nếu đang bị khoá thì buộc xem video (chỉ khi video đã sẵn sàng).
    func showIfDue() {
        guard locked else { return }
        rewardDue = false
        if rewardedAd != nil { showRewardPrompt = true } else { promptWhenReady = true; loadRewarded() }
    }

    /// Có cho xuất ảnh không? Đang khoá: video sẵn sàng → hiện lời mời bắt buộc và chặn; video đang tải → chặn
    /// và tự hiện lời mời khi tải xong. Chỉ cho qua khi quảng cáo không dùng được (chưa bật, hết quảng cáo, mất mạng).
    func gateExport() -> Bool {
        guard AdConfig.adsEnabled, locked, canShowAds else { return true }
        if rewardedAd != nil { showRewardPrompt = true; return false }
        if loadingRewarded { promptWhenReady = true; return false }
        if lastLoadFailed { loadRewarded(); return true }
        promptWhenReady = true
        loadRewarded()
        return false
    }

    func presentRewarded() {
        guard let ad = rewardedAd, let vc = UIApplication.shared.topViewController else { return }
        rewardedAd = nil
        var earned = false
        let del = RewardDelegate()
        del.onDismiss = { [weak self] in
            Task { @MainActor in
                guard let self = self else { return }
                if !earned && self.locked { self.promptWhenReady = true }   // đóng sớm: phải xem lại
                self.loadRewarded()
            }
        }
        rewardDelegate = del
        ad.fullScreenContentDelegate = del
        ad.present(from: vc) { [weak self] in
            earned = true
            guard let self = self else { return }
            self.d.set(self.videosShown + 1, forKey: self.kShown)
            self.d.set(0, forKey: self.kSince)          // xem xong mới reset bộ đếm
            self.d.set(false, forKey: self.kLocked)
        }
    }
}

private final class RewardDelegate: NSObject, FullScreenContentDelegate {
    var onDismiss: (() -> Void)?
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) { onDismiss?() }
    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) { onDismiss?() }
}
