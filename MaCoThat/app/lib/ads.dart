import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Công tắc quảng cáo: false = không khởi tạo AdMob, không hiện banner.
/// Bản phát hành chỉ bật khi đã có ID thật ([AdIds._bannerReal]); bản debug
/// dùng ID test của Google.
const kAdsEnabled =
    (!kReleaseMode || AdIds._bannerReal != null) && !kScreenshotMode;

/// Bật khi chụp ảnh cho store (--dart-define=SCREENSHOT=true): ẩn quảng cáo.
const kScreenshotMode = bool.fromEnvironment('SCREENSHOT');

/// Ad unit ID. Hiện đang dùng ID test của Google; khi có ID thật thì thay
/// [_bannerReal] (và App ID trong AndroidManifest.xml / Info.plist).
class AdIds {
  static const String? _bannerReal = null;

  static String get banner => kReleaseMode && _bannerReal != null
      ? _bannerReal!
      : defaultTargetPlatform == TargetPlatform.iOS
      ? 'ca-app-pub-3940256099942544/2435281174'
      : 'ca-app-pub-3940256099942544/9214589741';
}

/// Banner adaptive, ẩn khi chưa tải được quảng cáo.
class BannerAdView extends StatefulWidget {
  const BannerAdView({super.key, this.safeArea = true});

  /// false khi banner nằm trong một vùng đã có SafeArea.
  final bool safeArea;

  @override
  State<BannerAdView> createState() => _BannerAdViewState();
}

class _BannerAdViewState extends State<BannerAdView> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ad == null && kAdsEnabled) _load();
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
    final child = !_loaded || ad == null
        ? const SizedBox(width: double.infinity)
        : SizedBox(
            width: ad.size.width.toDouble(),
            height: ad.size.height.toDouble(),
            child: AdWidget(ad: ad),
          );
    // Vẫn giữ SafeArea khi chưa có quảng cáo để nội dung không nằm dưới
    // thanh điều hướng của hệ thống.
    return widget.safeArea ? SafeArea(top: false, child: child) : child;
  }
}
