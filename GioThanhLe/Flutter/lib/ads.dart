import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Công tắc quảng cáo: false = không khởi tạo AdMob, không hiện banner.
const kAdsEnabled = false;

/// Bật khi chụp screenshot cho store (--dart-define=SCREENSHOT=true).
const kScreenshotMode = bool.fromEnvironment('SCREENSHOT');

/// Ad unit ID. Bản debug dùng ID test của Google để tránh vi phạm chính sách
/// AdMob khi tự xem/bấm quảng cáo của mình.
class AdIds {
  static const _bannerReal = 'ca-app-pub-7762530541942691/1588169905';
  // Chưa dùng — để sẵn cho bước sau.
  static const rewarded = 'ca-app-pub-7762530541942691/6154100879';
  static const native = 'ca-app-pub-7762530541942691/5918085125';

  static String get banner => kReleaseMode
      ? _bannerReal
      : defaultTargetPlatform == TargetPlatform.iOS
      ? 'ca-app-pub-3940256099942544/2435281174'
      : 'ca-app-pub-3940256099942544/9214589741';
}

/// Banner adaptive, ẩn hoàn toàn khi chưa tải được quảng cáo.
class BannerAdView extends StatefulWidget {
  const BannerAdView({super.key});

  @override
  State<BannerAdView> createState() => _BannerAdViewState();
}

class _BannerAdViewState extends State<BannerAdView> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ad == null && kAdsEnabled && !kScreenshotMode) _load();
  }

  Future<void> _load() async {
    final width = MediaQuery.sizeOf(context).width.truncate();
    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (!mounted || size == null) return;
    _ad = BannerAd(
      adUnitId: AdIds.banner,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) => setState(() => _loaded = true),
        onAdFailedToLoad: (ad, err) {
          debugPrint('Banner lỗi: $err');
          ad.dispose();
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: SizedBox(
        width: ad.size.width.toDouble(),
        height: ad.size.height.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
  }
}
