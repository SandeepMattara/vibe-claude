import SwiftUI
import UIKit
import GoogleMobileAds

// ---------------------------------------------------------------------- Banner

/// Banner thích ứng (anchored adaptive) theo bề rộng màn hình.
struct BannerAdView: UIViewRepresentable {
    let width: CGFloat
    func makeUIView(context: Context) -> BannerView {
        let v = BannerView(adSize: currentOrientationAnchoredAdaptiveBanner(width: width))
        v.adUnitID = AdConfig.bannerID
        v.rootViewController = UIApplication.shared.topViewController
        v.delegate = context.coordinator
        v.load(Request())
        return v
    }
    func updateUIView(_ uiView: BannerView, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator: NSObject, BannerViewDelegate {
        func bannerViewDidReceiveAd(_ bannerView: BannerView) { print("[Ads] banner loaded") }
        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) { print("[Ads] banner failed:", error) }
    }
}

/// Thanh banner cố định phía dưới (ẩn khi chưa sẵn sàng hoặc đang trong thời gian thưởng "không quảng cáo").
struct AdBannerBar: View {
    @ObservedObject private var ads = Ads.shared
    var body: some View {
        // Giữ sẵn chỗ ngay từ đầu để màn hình không bị giật khi banner xuất hiện sau lúc SDK khởi tạo xong.
        if ads.bannerReserved {
            ZStack {
                Color(uiColor: .systemBackground)
                if ads.canShowAds {
                    GeometryReader { geo in
                        BannerAdView(width: geo.size.width).frame(width: geo.size.width, height: geo.size.height)
                    }
                }
            }
            .frame(height: currentOrientationAnchoredAdaptiveBanner(width: UIScreen.main.bounds.width).size.height)
        }
    }
}

// ---------------------------------------------------------------------- Native

@MainActor
final class NativeAdModel: NSObject, ObservableObject, NativeAdLoaderDelegate {
    @Published var ad: NativeAd?
    private var loader: AdLoader?
    func load() {
        guard AdConfig.adsEnabled, ad == nil, loader == nil, Ads.shared.canShowAds else { return }
        let l = AdLoader(adUnitID: AdConfig.nativeID, rootViewController: UIApplication.shared.topViewController, adTypes: [.native], options: nil)
        l.delegate = self; loader = l; l.load(Request())
    }
    nonisolated func adLoader(_ adLoader: AdLoader, didReceive nativeAd: NativeAd) { Task { @MainActor in self.ad = nativeAd; self.loader = nil } }
    nonisolated func adLoader(_ adLoader: AdLoader, didFailToReceiveAdWithError error: Error) { print("[Ads] native failed:", error); Task { @MainActor in self.loader = nil } }
}

/// Khung quảng cáo native (tự vẽ bằng UIKit theo yêu cầu của AdMob): nhãn "Quảng cáo", biểu tượng, tiêu đề, nội dung, media, nút kêu gọi.
final class NativeCardView: NativeAdView {
    private let badge = UILabel(), icon = UIImageView(), headline = UILabel(), body = UILabel(), advertiser = UILabel(), cta = UIButton(type: .system)
    private let media = MediaView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .secondarySystemBackground; layer.cornerRadius = 14; clipsToBounds = true
        badge.text = " Quảng cáo "; badge.font = .systemFont(ofSize: 10, weight: .bold); badge.textColor = .black; badge.backgroundColor = UIColor(red: 1, green: 0.76, blue: 0.18, alpha: 1)
        badge.layer.cornerRadius = 4; badge.clipsToBounds = true
        icon.layer.cornerRadius = 8; icon.clipsToBounds = true; icon.contentMode = .scaleAspectFill
        headline.font = .systemFont(ofSize: 15, weight: .semibold); headline.numberOfLines = 1
        advertiser.font = .systemFont(ofSize: 11); advertiser.textColor = .secondaryLabel
        body.font = .systemFont(ofSize: 12); body.textColor = .secondaryLabel; body.numberOfLines = 2
        cta.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold); cta.backgroundColor = UIColor(red: 0.886, green: 0, blue: 0.102, alpha: 1)
        cta.setTitleColor(.white, for: .normal); cta.layer.cornerRadius = 8; cta.contentEdgeInsets = UIEdgeInsets(top: 8, left: 14, bottom: 8, right: 14)
        cta.isUserInteractionEnabled = false           // SDK tự xử lý chạm
        media.contentMode = .scaleAspectFit

        let titles = UIStackView(arrangedSubviews: [headline, advertiser]); titles.axis = .vertical; titles.spacing = 1
        let top = UIStackView(arrangedSubviews: [icon, titles, cta]); top.axis = .horizontal; top.spacing = 10; top.alignment = .center
        let badgeRow = UIStackView(arrangedSubviews: [badge, UIView()]); badgeRow.axis = .horizontal
        let v = UIStackView(arrangedSubviews: [badgeRow, top, body, media]); v.axis = .vertical; v.spacing = 8; v.alignment = .fill
        v.translatesAutoresizingMaskIntoConstraints = false
        addSubview(v)
        NSLayoutConstraint.activate([
            v.topAnchor.constraint(equalTo: topAnchor, constant: 10), v.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            v.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12), v.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            icon.widthAnchor.constraint(equalToConstant: 40), icon.heightAnchor.constraint(equalToConstant: 40),
            media.heightAnchor.constraint(equalToConstant: 150),
        ])
        badge.setContentHuggingPriority(.required, for: .horizontal)
        // Gắn các view tài sản cho SDK
        headlineView = headline; bodyView = body; iconView = icon; callToActionView = cta; advertiserView = advertiser; mediaView = media
    }
    required init?(coder: NSCoder) { fatalError() }

    func bind(_ ad: NativeAd) {
        headline.text = ad.headline
        body.text = ad.body; body.isHidden = ad.body == nil
        icon.image = ad.icon?.image; icon.isHidden = ad.icon == nil
        advertiser.text = ad.advertiser; advertiser.isHidden = ad.advertiser == nil
        cta.setTitle(ad.callToAction, for: .normal); cta.isHidden = ad.callToAction == nil
        media.mediaContent = ad.mediaContent
        nativeAd = ad
    }
}

struct NativeAdCardRep: UIViewRepresentable {
    let ad: NativeAd
    func makeUIView(context: Context) -> NativeCardView { NativeCardView() }
    func updateUIView(_ v: NativeCardView, context: Context) { v.bind(ad) }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: NativeCardView, context: Context) -> CGSize? {
        let w = proposal.width ?? UIScreen.main.bounds.width
        let h = uiView.systemLayoutSizeFitting(CGSize(width: w, height: UIView.layoutFittingCompressedSize.height), withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        return CGSize(width: w, height: h)
    }
}

/// Kho quảng cáo native theo vị trí (slot): mỗi vị trí tải một lần, cuộn lên xuống không phải tải lại.
@MainActor
final class NativeAdPool {
    static let shared = NativeAdPool()
    private var models: [Int: NativeAdModel] = [:]
    func model(_ slot: Int) -> NativeAdModel {
        if let m = models[slot] { return m }
        let m = NativeAdModel(); models[slot] = m; return m
    }
}

/// Thẻ quảng cáo native ở vị trí [slot]: tự tải khi SDK sẵn sàng; không có quảng cáo thì không chiếm chỗ.
@MainActor
struct NativeAdCard: View {
    @ObservedObject private var model: NativeAdModel
    @ObservedObject private var ads = Ads.shared
    init(slot: Int) { _model = ObservedObject(wrappedValue: NativeAdPool.shared.model(slot)) }
    var body: some View {
        Group { if let ad = model.ad { NativeAdCardRep(ad: ad) } }
            .onAppear { model.load() }
            .onChange(of: ads.canShowAds) { _, _ in model.load() }
    }
}
