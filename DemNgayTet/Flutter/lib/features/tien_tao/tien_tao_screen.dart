// Màn "Tiễn Táo về trời" — clone trang https://locdaunam.com/tien-tao.
// Nguồn: chunk `0x10idr00nxnp.js` (module 53494: component; module 72064: cá chép).
// Web không lưu trạng thái nào (không có localStorage) nên app cũng không lưu.
import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import 'data/tien_tao_data.dart';
import 'logic/tien_tao_flow.dart';
import 'widgets/tien_tao_widgets.dart';

class TienTaoScreen extends StatefulWidget {
  const TienTaoScreen({super.key});

  @override
  State<TienTaoScreen> createState() => _TienTaoScreenState();
}

class _TienTaoScreenState extends State<TienTaoScreen> {
  late final Future<TienTaoData> _data = TienTaoData.load();
  final _message = TextEditingController();
  final _random = math.Random();

  // Mỗi âm thanh một player để tiếng "trúng" không cắt ngang tiếng quay.
  final _spinSound = AudioPlayer();
  final _successSound = AudioPlayer();
  final _bellSound = AudioPlayer();

  TienTaoStep _step = TienTaoStep.select;
  String? _carpId;
  bool _spinning = false;
  double _rotation = 0;
  int _countdown = tienTaoIncenseSeconds;
  bool _released = false;

  Timer? _incenseTimer;
  Timer? _spinTimer;
  Timer? _releaseTimer;

  @override
  void dispose() {
    _incenseTimer?.cancel();
    _spinTimer?.cancel();
    _releaseTimer?.cancel();
    _message.dispose();
    _spinSound.dispose();
    _successSound.dispose();
    _bellSound.dispose();
    super.dispose();
  }

  /// Phát âm thanh; lỗi phát (thiết bị im lặng, thiếu codec…) không được làm hỏng nghi lễ.
  Future<void> _play(AudioPlayer player, String file, {double volume = 1}) async {
    try {
      await player.stop();
      await player.play(AssetSource('tien_tao/$file'), volume: volume);
    } catch (_) {}
  }

  void _spin(List<Carp> carps) {
    if (_spinning) return;
    final index = _random.nextInt(carps.length);
    setState(() {
      _spinning = true;
      _rotation = tienTaoNextRotation(_rotation, index, carps.length);
    });
    _play(_spinSound, 'spin.mp3');
    _spinTimer = Timer(tienTaoSpinDuration, () {
      if (!mounted) return;
      setState(() {
        _carpId = carps[index].id;
        _spinning = false;
      });
      _play(_successSound, 'success.mp3');
    });
  }

  /// Nút chính của từng bước (hàm `_` trên web).
  void _advance() {
    switch (_step) {
      case TienTaoStep.select:
        if (_carpId != null) setState(() => _step = TienTaoStep.write);
      case TienTaoStep.write:
        FocusScope.of(context).unfocus();
        setState(() => _step = TienTaoStep.offer);
      case TienTaoStep.offer:
        _startIncense();
      case TienTaoStep.release:
        if (_released) return;
        setState(() => _released = true);
        _releaseTimer = Timer(tienTaoReleaseDuration, () {
          if (mounted) setState(() => _step = TienTaoStep.done);
        });
      case TienTaoStep.incense:
      case TienTaoStep.done:
        break;
    }
  }

  void _startIncense() {
    setState(() {
      _step = TienTaoStep.incense;
      _countdown = tienTaoIncenseSeconds;
    });
    _play(_bellSound, 'temple_bells.mp3', volume: .6);
    _incenseTimer?.cancel();
    _incenseTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      if (_countdown > 0) {
        setState(() => _countdown--);
      } else {
        // Web: đếm về 0 rồi nhịp kế tiếp mới chuyển sang bước thả cá.
        t.cancel();
        setState(() => _step = TienTaoStep.release);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tiễn Táo về trời')),
      body: Stack(
        children: [
          // Ảnh nền của trang, mờ 50% như web.
          Positioned.fill(
            child: Opacity(
              opacity: .5,
              child: Image.asset('${TienTaoData.assetDir}/tien_tao_bg.png', fit: BoxFit.cover),
            ),
          ),
          SafeArea(
            top: false,
            child: FutureBuilder<TienTaoData>(
              future: _data,
              builder: (context, snap) {
                if (snap.hasError) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: ErrorRetry(message: 'Chưa tải được dữ liệu Tiễn Táo.'),
                    ),
                  );
                }
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                return _body(context, snap.data!);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, TienTaoData data) {
    final ritual = _RitualCard(child: _stepContent(context, data));
    final article = _ArticleCard(article: data.article);
    // iPad ngang: mô phỏng bên trái, bài viết bên phải. Còn lại: xếp dọc, cột 672 như web.
    final wide = Responsive.isWide(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 16, bottom: 40),
      child: wide
          ? ContentFrame(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: ritual),
                  const SizedBox(width: 28),
                  Expanded(flex: 5, child: article),
                ],
              ),
            )
          : ContentFrame(
              maxWidth: 672 + 2 * Responsive.gutter(context),
              padding: EdgeInsets.symmetric(horizontal: Responsive.value(context, phone: 12.0, tablet: 32.0)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [ritual, const SizedBox(height: 24), article],
              ),
            ),
    );
  }

  Widget _stepContent(BuildContext context, TienTaoData data) {
    final carp = data.carps.firstWhere((c) => c.id == _carpId, orElse: () => data.carps.first);
    final Widget content = switch (_step) {
      TienTaoStep.select => _selectStep(context, data.carps, carp),
      TienTaoStep.write => _writeStep(context),
      TienTaoStep.offer => _offerStep(context),
      TienTaoStep.incense => _incenseStep(context),
      TienTaoStep.release => _releaseStep(context, carp),
      TienTaoStep.done => _doneStep(context),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_step != TienTaoStep.done) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TienTaoStepper(step: _step),
          ),
          const SizedBox(height: 20),
        ],
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          switchInCurve: Curves.easeOut,
          // Chỉ hiện bước mới (fade-in) — tránh hai bước chồng nhau khi chiều cao khác nhau.
          layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
          child: KeyedSubtree(key: ValueKey(_step), child: content),
        ),
      ],
    );
  }

  // ───────────────────────── Bước 1: chọn cá ─────────────────────────

  Widget _selectStep(BuildContext context, List<Carp> carps, Carp carp) {
    final tablet = Responsive.isTablet(context);
    final showWheel = _carpId == null || _spinning;
    return Column(
      children: [
        _StepTitle(
          title: 'Khởi Tâm Chọn Cá',
          description: 'Xoay vòng quay may mắn để tìm linh vật dẫn lối cho Táo Quân',
          big: false,
        ),
        const SizedBox(height: 28),
        if (showWheel)
          LayoutBuilder(builder: (context, c) {
            final size = math.min(c.maxWidth - 32, tablet ? 352.0 : 288.0);
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: LuckyWheel(carps: carps, rotation: _rotation, size: size),
            );
          })
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                Floating(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Pulse(
                        child: Container(
                          width: tablet ? 280 : 200,
                          height: tablet ? 280 : 200,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                AppColors.primaryBright.withValues(alpha: .55),
                                AppColors.primaryBright.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Image.asset(
                        carp.image,
                        width: tablet ? 224 : 150,
                        height: tablet ? 224 : 150,
                        semanticLabel: carp.label,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'LINH VẬT ĐỒNG HÀNH',
                  style: AppText.sans(size: 12.5, weight: FontWeight.w700, color: AppColors.inkSoft, spacing: 1.6),
                ),
                const SizedBox(height: 4),
                Text(
                  carp.label,
                  textAlign: TextAlign.center,
                  style: AppText.serif(size: tablet ? 34 : 26, color: AppColors.primaryDark),
                ),
                const SizedBox(height: 20),
                TextButton.icon(
                  onPressed: () => setState(() => _carpId = null),
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Quay lại chọn cá'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.inkSoft,
                    backgroundColor: AppColors.bgAlt,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: const StadiumBorder(),
                    textStyle: AppText.sans(size: 13.5, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 28),
        if (_carpId == null || _spinning)
          PrimaryButton(
            label: _spinning ? 'Đang tìm linh vật...' : 'Xoay Vòng Tìm Linh Vật',
            icon: Icons.refresh,
            loading: _spinning,
            expand: true,
            large: true,
            onPressed: () => _spin(carps),
          )
        else
          _NextButton(label: 'Tiếp tục soạn sớ', onPressed: _advance),
      ],
    );
  }

  // ───────────────────────── Bước 2: viết sớ ─────────────────────────

  Widget _writeStep(BuildContext context) {
    final tablet = Responsive.isTablet(context);
    return Column(
      children: [
        const _StepTitle(
          title: 'Lời Nhắn Gửi Táo Quân',
          description: 'Gửi gắm tâm tình, tổng kết một năm và cầu chúc bình an lên Thượng Giới',
          big: true,
        ),
        const SizedBox(height: 24),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 512),
          child: AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(builder: (context, c) {
              final s = c.maxWidth;
              return Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    '${TienTaoData.assetDir}/so_tao_bg.png',
                    fit: BoxFit.contain,
                    semanticLabel: 'Sớ Táo Quân',
                  ),
                  // Vùng viết nằm trong lòng tờ sớ, tránh hai trục gỗ.
                  Padding(
                    padding: EdgeInsets.fromLTRB(s * .15, s * .16, s * .15, s * .16),
                    child: TextField(
                      controller: _message,
                      maxLines: null,
                      expands: true,
                      textAlign: TextAlign.center,
                      textAlignVertical: TextAlignVertical.center,
                      keyboardType: TextInputType.multiline,
                      textCapitalization: TextCapitalization.sentences,
                      cursorColor: AppColors.primaryDark,
                      style: AppText.serif(size: tablet ? 20 : 16, weight: FontWeight.w500, height: 1.6),
                      decoration: InputDecoration(
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        hintMaxLines: 8,
                        hintText:
                            'Kính cẩn tấu trình Đông Trù Tư Mệnh Táo Phủ Thần Quân... Con xin cầu chúc năm mới gia đạo bình an, phát tài phát lộc...',
                        hintStyle: AppText.serif(
                          size: tablet ? 20 : 16,
                          weight: FontWeight.w500,
                          height: 1.6,
                          color: AppColors.inkSoft.withValues(alpha: .7),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }),
          ),
        ),
        const SizedBox(height: 24),
        _NextButton(label: 'Bày Biện Mâm Cúng', onPressed: _advance),
      ],
    );
  }

  // ───────────────────────── Bước 3: dâng lễ ─────────────────────────

  Widget _offerStep(BuildContext context) {
    final size = Responsive.isTablet(context) ? 288.0 : 224.0;
    return Column(
      children: [
        const SizedBox(height: 16),
        Floating(
          child: Container(
            width: size,
            height: size,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surface,
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [AppColors.primaryBright.withValues(alpha: .25), AppColors.surface],
              ),
              boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 40, offset: Offset(0, 20))],
            ),
            child: Transform.scale(
              scale: 1.1,
              child: Image.asset(
                '${TienTaoData.assetDir}/mam_cung.png',
                fit: BoxFit.contain,
                semanticLabel: 'Mâm cúng Ông Táo',
              ),
            ),
          ),
        ),
        const SizedBox(height: 28),
        const _StepTitle(
          title: 'Lòng Thành Dâng Kính',
          description: 'Dâng hương hoa quả phẩm, khởi tâm thiện lành để tạ ơn các bậc thần linh',
          big: false,
          maxDescriptionWidth: 320,
        ),
        const SizedBox(height: 28),
        PrimaryButton(label: 'Thắp Hương Khấn Cầu', expand: true, large: true, onPressed: _advance),
        const SizedBox(height: 8),
      ],
    );
  }

  // ───────────────────────── Bước 3.5: thắp hương ─────────────────────────

  Widget _incenseStep(BuildContext context) {
    final tablet = Responsive.isTablet(context);
    return Column(
      children: [
        const SizedBox(height: 16),
        IncenseBurner(remaining: _countdown, total: tienTaoIncenseSeconds, large: tablet),
        const SizedBox(height: 32),
        Pulse(
          child: Text(
            '${_countdown}s',
            style: AppText.serif(size: tablet ? 72 : 48, color: AppColors.primaryDark, height: 1),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Khói hương đang lan tỏa, hãy lắng lòng tĩnh tâm...',
          textAlign: TextAlign.center,
          style: AppText.serif(
            size: tablet ? 16 : 14,
            weight: FontWeight.w500,
            color: AppColors.inkSoft,
            style: FontStyle.italic,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  // ───────────────────────── Bước 4: thả cá hoá rồng ─────────────────────────

  Widget _releaseStep(BuildContext context, Carp carp) {
    final tablet = Responsive.isTablet(context);
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 12))],
          ),
          child: ReleaseScene(carp: carp, released: _released),
        ),
        const SizedBox(height: 20),
        Text(
          _released ? 'Hóa Long Thượng Giới' : 'Thả Cá Hóa Rồng',
          textAlign: TextAlign.center,
          style: AppText.serif(size: tablet ? 34 : 22),
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Text(
            _released
                ? 'Cổng Vũ Môn đã mở, linh vật hóa rồng đưa tiễn Táo Quân về chầu thiên đình.'
                : 'Cá chép ${carp.label} đã sẵn sàng đồng hành cùng Táo Quân trong hành trình vượt Vũ Môn.',
            textAlign: TextAlign.center,
            style: AppText.sans(size: tablet ? 16 : 13.5, color: AppColors.inkSoft, height: 1.6),
          ),
        ),
        if (!_released) ...[
          const SizedBox(height: 24),
          PrimaryButton(
            label: 'Tiễn Táo & Hóa Rồng',
            icon: Icons.local_fire_department,
            expand: true,
            large: true,
            onPressed: _advance,
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  // ───────────────────────── Kết thúc ─────────────────────────

  Widget _doneStep(BuildContext context) {
    final tablet = Responsive.isTablet(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Container(
            width: tablet ? 96 : 80,
            height: tablet ? 96 : 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.good.withValues(alpha: .08),
              border: Border.all(color: AppColors.good.withValues(alpha: .2)),
            ),
            child: Icon(Icons.check_circle_outline, size: tablet ? 56 : 48, color: AppColors.good),
          ),
          const SizedBox(height: 28),
          Text('Lễ Thành Cát Tường', textAlign: TextAlign.center, style: AppText.serif(size: tablet ? 36 : 30)),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Text(
              'Táo Quân đã lên đường chầu Ngọc Hoàng.\nKính chúc gia đình an khang thịnh vượng, bếp lửa quanh năm luôn ấm nồng!',
              textAlign: TextAlign.center,
              style: AppText.serif(
                size: tablet ? 18 : 16,
                weight: FontWeight.w500,
                color: AppColors.inkSoft,
                height: 1.6,
              ),
            ),
          ),
          const SizedBox(height: 28),
          GhostButton(
            label: 'Quay Về Trang Chủ',
            expand: true,
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
          ),
        ],
      ),
    );
  }
}

/// Thẻ mô phỏng: dải tiêu đề (đỏ rượu của web → gradient vàng) + thân.
class _RitualCard extends StatelessWidget {
  const _RitualCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tablet = Responsive.isTablet(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: .94),
        borderRadius: BorderRadius.circular(tablet ? 32 : 18),
        border: Border.all(color: AppColors.line),
        boxShadow: [
          BoxShadow(color: AppColors.primaryDark.withValues(alpha: .14), blurRadius: 28, offset: const Offset(0, 12)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(gradient: AppColors.heroGradient),
            child: Stack(
              children: [
                Positioned(
                  top: 4,
                  right: 8,
                  child: Icon(Icons.waves, size: 110, color: AppColors.onPrimary.withValues(alpha: .1)),
                ),
                Padding(
                  padding: EdgeInsets.all(tablet ? 28 : 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Tiễn Táo Về Trời',
                        textAlign: TextAlign.center,
                        style: AppText.serif(size: tablet ? 34 : 25, color: AppColors.onPrimary),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '23 Tháng Chạp • Phong tục Tết Việt',
                        textAlign: TextAlign.center,
                        style: AppText.sans(
                          size: tablet ? 14 : 12.5,
                          weight: FontWeight.w600,
                          color: AppColors.onPrimary.withValues(alpha: .8),
                          spacing: .4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(padding: EdgeInsets.all(tablet ? 32 : 16), child: child),
        ],
      ),
    );
  }
}

class _StepTitle extends StatelessWidget {
  const _StepTitle({
    required this.title,
    required this.description,
    required this.big,
    this.maxDescriptionWidth = double.infinity,
  });

  final String title;
  final String description;
  final bool big;
  final double maxDescriptionWidth;

  @override
  Widget build(BuildContext context) {
    final tablet = Responsive.isTablet(context);
    final size = big ? (tablet ? 30.0 : 24.0) : (tablet ? 24.0 : 20.0);
    return Column(
      children: [
        Text(title, textAlign: TextAlign.center, style: AppText.serif(size: size)),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxDescriptionWidth),
          child: Text(
            description,
            textAlign: TextAlign.center,
            style: AppText.sans(size: tablet ? 14 : 12.5, color: AppColors.inkSoft),
          ),
        ),
      ],
    );
  }
}

/// Nút chính có mũi tên phía sau chữ ("Tiếp tục soạn sớ →").
class _NextButton extends StatelessWidget {
  const _NextButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        minimumSize: const Size(double.infinity, 58),
        shape: const StadiumBorder(),
        textStyle: AppText.sans(size: 18, weight: FontWeight.w700),
        elevation: 0,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          const Icon(Icons.arrow_forward, size: 20),
        ],
      ),
    );
  }
}

/// Bài viết "Ý nghĩa nghi thức tiễn Táo Quân".
class _ArticleCard extends StatelessWidget {
  const _ArticleCard({required this.article});

  final TienTaoArticle article;

  @override
  Widget build(BuildContext context) {
    final tablet = Responsive.isTablet(context);
    return AppCard(
      padding: EdgeInsets.all(tablet ? 36 : 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(article.title, style: AppText.serif(size: tablet ? 28 : 23)),
          const SizedBox(height: 8),
          Text(article.subtitle, style: AppText.sans(size: 14, color: AppColors.inkMuted)),
          const SizedBox(height: 20),
          for (final (i, p) in article.paragraphs.indexed) ...[
            if (i > 0) const SizedBox(height: 16),
            BoldMarkedText(p, style: AppText.sans(size: tablet ? 16 : 14.5, color: AppColors.inkSoft, height: 1.65)),
          ],
        ],
      ),
    );
  }
}
