// Màn "Hái lộc đầu xuân" — clone trang /hai-loc-dau-xuan của locdaunam.com.
// Chunk gốc: data/raw/locdaunam/js/2co9gnfvizrfb.js (module 61412: component trang,
// 72064: bộ 10 thẻ lộc).
//
// Luồng giống web: bấm "Gieo quẻ" → lắc ống 2s (âm thanh lặp) → thẻ xăm trồi lên trong
// 1.5s → hiện thẻ + tiếng chuông. Khác web: không gọi worker AI (app không có backend,
// chạy offline) — quẻ rút ngẫu nhiên từ `assets/hai_loc/que.json`.
// Thêm cho app: lắc điện thoại để gieo, rung phản hồi, chia sẻ thẻ.

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'data/hai_loc_data.dart';
import 'logic/hai_loc_logic.dart';
import 'widgets/fortune_card.dart';
import 'widgets/que_tube.dart';

class HaiLocScreen extends StatefulWidget {
  const HaiLocScreen({super.key});

  @override
  State<HaiLocScreen> createState() => _HaiLocScreenState();
}

class _HaiLocScreenState extends State<HaiLocScreen> {
  HaiLocData? _data;
  final _random = math.Random();

  LocResult? _result; // `e` trên web
  bool _loading = false; // `f` — đang luận giải (thẻ đã trồi lên)
  bool _shaking = false; // `b` — đang lắc ống
  bool _sharing = false;

  // Mỗi lần gieo một số hiệu: rời màn hình giữa chừng thì các bước sau tự bỏ qua.
  int _run = 0;

  final _shakePlayer = AudioPlayer();
  final _successPlayer = AudioPlayer();
  final _bellPlayer = AudioPlayer();

  StreamSubscription<UserAccelerometerEvent>? _accelSub;
  DateTime _lastShake = DateTime.fromMillisecondsSinceEpoch(0);
  int _shakeHits = 0;

  final _cardKey = GlobalKey();
  final _shareKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    HaiLocData.load().then((d) {
      if (!mounted) return;
      setState(() => _data = d);
    });
    _listenShake();
  }

  @override
  void dispose() {
    _run++;
    _accelSub?.cancel();
    _shakePlayer.dispose();
    _successPlayer.dispose();
    _bellPlayer.dispose();
    super.dispose();
  }

  // ───────── Lắc điện thoại để gieo quẻ ─────────

  void _listenShake() {
    try {
      _accelSub = userAccelerometerEventStream().listen(
        (e) {
          // Gia tốc đã trừ trọng lực; cần 2 cú lắc mạnh liên tiếp để tránh gieo nhầm.
          final g = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
          if (g < 14) return;
          final now = DateTime.now();
          final gap = now.difference(_lastShake).inMilliseconds;
          if (gap < 120) return;
          _shakeHits = gap < 900 ? _shakeHits + 1 : 1;
          _lastShake = now;
          if (_shakeHits >= 2 && _result == null) {
            _shakeHits = 0;
            _cast();
          }
        },
        onError: (_) {}, // thiết bị không có cảm biến: vẫn gieo bằng nút
        cancelOnError: true,
      );
    } catch (_) {}
  }

  // ───────── Gieo quẻ (hàm `j` của web) ─────────

  Future<void> _play(AudioPlayer p, String file, {double volume = 1, bool loop = false}) async {
    try {
      await p.setReleaseMode(loop ? ReleaseMode.loop : ReleaseMode.stop);
      await p.play(AssetSource('hai_loc/$file'), volume: volume);
    } catch (_) {
      // Web cũng chỉ console.warn khi không phát được âm thanh.
    }
  }

  Future<void> _cast() async {
    final data = _data;
    if (data == null || _shaking || _loading) return;
    final run = ++_run;
    bool alive() => mounted && run == _run;

    setState(() {
      _result = null;
      _shaking = true;
    });
    HapticFeedback.mediumImpact();
    unawaited(_play(_shakePlayer, 'spinopel-spinning.mp3', loop: true));

    await Future<void>.delayed(HaiLocLogic.shakeDuration);
    try {
      await _shakePlayer.stop();
    } catch (_) {}
    if (!alive()) return;
    setState(() {
      _shaking = false;
      _loading = true;
    });
    HapticFeedback.lightImpact();

    final pick = HaiLocLogic.draw(_random, queCount: data.que.length, messageCount: data.messages.length);
    await Future<void>.delayed(HaiLocLogic.revealDelay);
    if (!alive()) return;
    setState(() {
      _result = LocResult(que: data.que[pick.que], message: data.messages[pick.message]);
      _loading = false;
    });
    HapticFeedback.heavyImpact();
    unawaited(_play(_successPlayer, 'universfield-interface.mp3'));
    unawaited(_play(_bellPlayer, 'temple-bells.mp3', volume: .5));
  }

  void _reset() => setState(() => _result = null);

  // ───────── Chia sẻ thẻ ─────────

  Future<void> _share() async {
    final data = _data, result = _result;
    if (data == null || result == null || _sharing) return;
    setState(() => _sharing = true);
    final text = FortuneCard.shareText(data, result);

    // iPad bắt buộc có vị trí neo cho bảng chia sẻ.
    final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;

    try {
      final files = <XFile>[];
      try {
        final boundary = _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
        if (boundary != null) {
          final image = await boundary.toImage(pixelRatio: 3);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          if (bytes != null) {
            final dir = await getTemporaryDirectory();
            final file = File('${dir.path}/hai-loc-${DateTime.now().millisecondsSinceEpoch}.png');
            await file.writeAsBytes(bytes.buffer.asUint8List());
            files.add(XFile(file.path, mimeType: 'image/png'));
          }
        }
      } catch (_) {
        // Không chụp được ảnh thì vẫn chia sẻ phần chữ.
      }
      await SharePlus.instance.share(
        ShareParams(text: text, files: files.isEmpty ? null : files, sharePositionOrigin: origin),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Chưa chia sẻ được. Vui lòng thử lại.')));
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  // ───────── Giao diện ─────────

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) {
      return const AppPage(
        title: 'Hái lộc đầu xuân',
        children: [
          Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator())),
        ],
      );
    }

    final wide = Responsive.isWide(context);
    final intro = PageIntro(
      eyebrow: data.heading('eyebrow'),
      title: data.heading('title'),
      description: data.heading('description'),
      trailing: _Seal(data.heading('seal')),
    );

    return AppPage(
      title: 'Hái lộc đầu xuân',
      children: [
        if (wide)
          // iPad ngang: ống xăm bên trái, thẻ lộc bên phải.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(children: [intro, const SizedBox(height: 28), _castPane(data)]),
              ),
              const SizedBox(width: 40),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 500),
                        child: _result == null ? _ResultPlaceholder(data: data) : _resultPane(data, _result!),
                      ),
                      const SizedBox(height: 24),
                      _article(data),
                    ],
                  ),
                ),
              ),
            ],
          )
        else ...[
          ContentFrame.reading(padding: EdgeInsets.zero, child: intro),
          const SizedBox(height: 28),
          // iPhone / iPad dọc: giống web — thẻ lộc thay chỗ ống xăm.
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            switchInCurve: Curves.easeOutBack,
            child: _result == null
                ? _castPane(data)
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 576),
                      child: _resultPane(data, _result!),
                    ),
                  ),
          ),
          const SizedBox(height: 28),
          ContentFrame(maxWidth: 672, padding: EdgeInsets.zero, child: _article(data)),
        ],
      ],
    );
  }

  /// Ống xăm + thông báo lỗi + nút "Gieo quẻ".
  Widget _castPane(HaiLocData data) {
    final busy = _shaking || _loading;
    final tube = Responsive.value(context, phone: 320.0, tablet: 400.0);
    return Column(
      key: const ValueKey('cast'),
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: tube),
          child: QueTube(shaking: _shaking, stickOut: _loading, onTap: busy ? null : _cast),
        ),
        const SizedBox(height: 28),
        PrimaryButton(
          label: _shaking
              ? data.label('shaking')
              : _loading
                  ? data.label('reading')
                  : data.label('cast'),
          icon: Icons.receipt_long_outlined,
          large: true,
          loading: busy,
          onPressed: _cast,
        ),
        const SizedBox(height: 14),
        Text(
          data.label('motto').toUpperCase(),
          textAlign: TextAlign.center,
          style: AppText.sans(size: 10.5, weight: FontWeight.w700, color: AppColors.inkMuted, spacing: 1.6),
        ),
        const SizedBox(height: 6),
        Text('Hoặc lắc điện thoại để gieo quẻ', textAlign: TextAlign.center, style: AppText.caption),
      ],
    );
  }

  Widget _resultPane(HaiLocData data, LocResult result) {
    return Column(
      key: ValueKey('result-$_run'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // RepaintBoundary để chụp thẻ thành ảnh khi chia sẻ.
        RepaintBoundary(
          key: _cardKey,
          child: ColoredBox(
            color: AppColors.bg,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: FortuneCard(data: data, result: result),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            GhostButton(label: data.label('retry'), icon: Icons.refresh, onPressed: _reset),
            KeyedSubtree(
              key: _shareKey,
              child: GhostButton(
                label: 'Chia sẻ',
                icon: Icons.ios_share,
                onPressed: _sharing ? null : _share,
              ),
            ),
            PrimaryButton(
              label: data.label('home'),
              icon: Icons.favorite_border,
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
            ),
          ],
        ),
      ],
    );
  }

  /// Bài viết cuối trang ("Ý nghĩa của việc Gieo Quẻ, Hái Lộc đầu năm").
  Widget _article(HaiLocData data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(data.articleTitle, style: AppText.h3),
        for (final p in data.articleParagraphs) ...[
          const SizedBox(height: 8),
          Text(p, style: AppText.sans(size: 13.5, color: AppColors.inkSoft, height: 1.6)),
        ],
      ],
    );
  }
}

/// Dấu triện đỏ cạnh tiêu đề (`ritual-seal` của web).
class _Seal extends StatelessWidget {
  const _Seal(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -.08,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.tetRed, width: 1.5),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(text, style: AppText.serif(size: 14, color: AppColors.tetRed, height: 1)),
      ),
    );
  }
}

/// Khung chờ ở cột phải trên iPad ngang khi chưa gieo quẻ.
class _ResultPlaceholder extends StatelessWidget {
  const _ResultPlaceholder({required this.data});

  final HaiLocData data;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: const ValueKey('placeholder'),
      color: AppColors.surfaceWarm,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
      radius: 24,
      child: Column(
        children: [
          Text(data.label('resultKicker').toUpperCase(), style: AppText.eyebrow),
          const SizedBox(height: 12),
          Text(
            data.label('motto'),
            textAlign: TextAlign.center,
            style: AppText.serif(size: 20, weight: FontWeight.w500, color: AppColors.inkSoft, style: FontStyle.italic),
          ),
        ],
      ),
    );
  }
}
