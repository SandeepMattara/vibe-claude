// Widget con của màn Tiễn Táo. Port giao diện từ chunk `0x10idr00nxnp.js`
// (module 53494). Màu trong file này phần lớn thuộc về hình minh hoạ
// (vòng quay, nén hương, khói, hào quang) nên giữ nguyên bảng màu của web.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../data/tien_tao_data.dart';
import '../logic/tien_tao_flow.dart';

// Màu minh hoạ (giữ theo web).
const _amber = Color(0xFFFBBF24);
const _gold = Color(0xFFFFD700);
const _ember = Color(0xFFFF8C00);
const _incenseTop = Color(0xFF6B4423);
const _incenseMid = Color(0xFF8B4513);
const _incenseBottom = Color(0xFFA0522D);
const _incenseFoot = Color(0xFF991B1B);
const _pointerTop = Color(0xFFB91C1C);
const _pointerBottom = Color(0xFF450A0A);

/// Nhấp nhô nhẹ ±10px chu kỳ 3s (`float-gentle` trên web).
class Floating extends StatefulWidget {
  const Floating({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<Floating> createState() => _FloatingState();
}

class _FloatingState extends State<Floating> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat(reverse: true);
  late final Animation<double> _dy = CurvedAnimation(parent: _c, curve: Curves.easeInOut);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return AnimatedBuilder(
      animation: _dy,
      child: widget.child,
      builder: (_, child) => Transform.translate(offset: Offset(0, -10 * _dy.value), child: child),
    );
  }
}

/// Nhấp nháy độ mờ (`animate-pulse`).
class Pulse extends StatefulWidget {
  const Pulse({super.key, required this.child, this.min = .5, this.period = const Duration(seconds: 2)});

  final Widget child;
  final double min;
  final Duration period;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.period ~/ 2)
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 1.0, end: widget.min).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: widget.child,
    );
  }
}

/// Thanh tiến trình 4 mốc: Chọn cá · Sớ Táo · Lễ dâng · Hóa rồng.
class TienTaoStepper extends StatelessWidget {
  const TienTaoStepper({super.key, required this.step});

  final TienTaoStep step;

  @override
  Widget build(BuildContext context) {
    final n = tienTaoProgress(step);
    final last = tienTaoStepperItems.length - 1;
    const dot = 30.0;
    return SizedBox(
      height: 74,
      child: LayoutBuilder(builder: (context, c) {
        final track = c.maxWidth - dot;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // Đường ray + phần đã đi.
            Positioned(
              left: dot / 2,
              top: 22 + dot / 2 - 2,
              width: track,
              height: 4,
              child: DecoratedBox(
                decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(2)),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeInOut,
                    width: track * (n / last).clamp(0, 1),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [AppColors.primaryDeep, AppColors.primaryBright]),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ),
            for (var i = 0; i <= last; i++)
              Positioned(
                left: track * i / last - 30 + dot / 2,
                top: 0,
                width: 60,
                child: _StepDot(
                  index: i,
                  label: tienTaoStepperItems[i].$2,
                  reached: n >= i,
                  current: n == i,
                  size: dot,
                ),
              ),
          ],
        );
      }),
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({
    required this.index,
    required this.label,
    required this.reached,
    required this.current,
    required this.size,
  });

  final int index;
  final String label;
  final bool reached;
  final bool current;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 22,
          child: current
              ? Floating(child: Icon(Icons.local_fire_department, size: 14, color: AppColors.primaryDeep))
              : null,
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: reached ? AppColors.primary : AppColors.surface,
            border: Border.all(color: reached ? AppColors.primaryDeep : AppColors.line, width: 2),
            boxShadow: reached
                ? [BoxShadow(color: AppColors.primaryDeep.withValues(alpha: .35), blurRadius: 8, offset: const Offset(0, 2))]
                : null,
          ),
          child: reached && !current
              ? Icon(Icons.check_circle_outline, size: 16, color: AppColors.onPrimary)
              : Text(
                  '0${index + 1}',
                  style: AppText.sans(
                    size: 10,
                    weight: FontWeight.w700,
                    color: reached ? AppColors.onPrimary : AppColors.inkMuted,
                    height: 1,
                  ),
                ),
        ),
        const SizedBox(height: 6),
        Text(
          label.toUpperCase(),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          style: AppText.sans(
            size: 9.5,
            weight: FontWeight.w700,
            spacing: .8,
            height: 1.2,
            color: reached ? AppColors.primaryDark : AppColors.inkMuted,
          ),
        ),
      ],
    );
  }
}

/// Vòng quay may mắn 3 ô (mỗi ô 120°), kim cố định phía trên.
///
/// [rotation] tính bằng độ; mỗi lần đổi giá trị vòng sẽ quay tới đó trong 3s với
/// đường cong `cubic-bezier(0.15, 0, 0.15, 1)` như web.
class LuckyWheel extends StatelessWidget {
  const LuckyWheel({super.key, required this.carps, required this.rotation, required this.size});

  final List<Carp> carps;
  final double rotation;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pad = size * .08;
    final hub = size * .2;
    final pointerW = size * .15;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // Nền mâm đồng, phóng 105% như web.
          Transform.scale(
            scale: 1.05,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Color(0x59000000), blurRadius: 50, offset: Offset(0, 15))],
              ),
              child: ClipOval(
                child: Image.asset(
                  '${TienTaoData.assetDir}/lucky_wheel_bg.png',
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(pad),
            child: TweenAnimationBuilder<double>(
              // begin chỉ dùng lần đầu; các lần sau tween chạy từ góc hiện tại tới góc mới.
              tween: Tween(begin: rotation, end: rotation),
              duration: tienTaoSpinDuration,
              curve: const Cubic(.15, 0, .15, 1),
              builder: (_, deg, child) => Transform.rotate(angle: deg * math.pi / 180, child: child),
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: _amber.withValues(alpha: .5), width: 6),
                  color: Colors.white.withValues(alpha: .1),
                ),
                child: ClipOval(
                  child: Stack(
                    fit: StackFit.expand,
                    alignment: Alignment.center,
                    children: [
                      for (var i = 0; i < carps.length; i++)
                        Transform.rotate(
                          angle: i * 2 * math.pi / carps.length,
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: Padding(
                              padding: EdgeInsets.only(top: size * .04),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: .85),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      carps[i].label,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: AppText.serif(size: size * .038, height: 1.3),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  // Xoay ngược để cá luôn "đứng" khi ô của nó nằm dưới kim.
                                  Transform.rotate(
                                    angle: -i * 2 * math.pi / carps.length,
                                    child: Image.asset(carps[i].image, width: size * .2, height: size * .2),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      // Trục giữa.
                      Center(
                        child: Container(
                          width: hub,
                          height: hub,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              begin: Alignment.bottomLeft,
                              end: Alignment.topRight,
                              colors: [Color(0xFFF59E0B), Color(0xFFFDE68A), Color(0xFFF59E0B)],
                            ),
                            border: Border.all(color: const Color(0x33450A0A), width: hub * .1),
                            boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 16, offset: Offset(0, 6))],
                          ),
                          child: Container(
                            width: hub * .32,
                            height: hub * .32,
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF7F1D1D)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Kim chỉ.
          Positioned(
            top: -16,
            child: CustomPaint(size: Size(pointerW, pointerW * 1.35), painter: _PointerPainter()),
          ),
        ],
      ),
    );
  }
}

class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawShadow(path, Colors.black, 6, true);
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_pointerTop, _pointerBottom],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..color = _amber,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Lư hương với 3 nén hương cháy ngắn dần theo [remaining]/[total] và khói bay.
class IncenseBurner extends StatefulWidget {
  const IncenseBurner({super.key, required this.remaining, required this.total, this.large = false});

  final int remaining;
  final int total;
  final bool large;

  @override
  State<IncenseBurner> createState() => _IncenseBurnerState();
}

class _IncenseBurnerState extends State<IncenseBurner> with SingleTickerProviderStateMixin {
  // 120s = BCNN của các chu kỳ khói 4/5/6/8s → vòng lặp liền mạch.
  static const _loop = 120;
  late final AnimationController _smoke =
      AnimationController(vsync: this, duration: const Duration(seconds: _loop))..repeat();

  @override
  void dispose() {
    _smoke.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final large = widget.large;
    final stickArea = large ? 200.0 : 150.0; // chiều cao cột nén hương
    final foot = large ? 76.0 : 64.0; // chân hương đỏ
    final burner = large ? 256.0 : 192.0;
    final overlap = large ? 62.0 : 44.0; // chân hương cắm vào lư
    // Web: phần đang cháy cao `j/15*120` px.
    final burn = widget.remaining / widget.total * 120;
    const smokeSpace = 170.0;

    return SizedBox(
      width: burner + 40,
      height: smokeSpace + stickArea + burner - overlap - 20,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            bottom: 0,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 40, spreadRadius: -30, offset: Offset(0, 30))],
              ),
              child: Image.asset('${TienTaoData.assetDir}/lu_huong.png', width: burner, height: burner),
            ),
          ),
          Positioned(
            bottom: burner - overlap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var e = 1; e <= 3; e++) ...[
                  if (e > 1) SizedBox(width: large ? 24 : 16),
                  SizedBox(
                    width: 12,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(seconds: 1),
                          height: burn,
                          child: Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.topCenter,
                            children: [
                              Positioned.fill(
                                child: Center(
                                  child: Container(
                                    width: 6,
                                    decoration: const BoxDecoration(
                                      borderRadius: BorderRadius.vertical(top: Radius.circular(3)),
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [_incenseTop, _incenseMid, _incenseBottom],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              // Khói.
                              Positioned(
                                top: -smokeSpace - 4,
                                child: SizedBox(
                                  width: 80,
                                  height: smokeSpace,
                                  child: CustomPaint(painter: _SmokePainter(_smoke, e, _loop)),
                                ),
                              ),
                              // Đốm lửa đầu nén hương.
                              Positioned(
                                top: -4,
                                child: Pulse(
                                  period: const Duration(seconds: 2),
                                  child: Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: const Color(0xFFFB923C),
                                      border: Border.all(color: const Color(0xFFFED7AA)),
                                      boxShadow: const [BoxShadow(color: _ember, blurRadius: 15)],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 6,
                          height: foot,
                          decoration: const BoxDecoration(
                            color: _incenseFoot,
                            borderRadius: BorderRadius.vertical(bottom: Radius.circular(3)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 4 hạt khói mỗi nén hương — port hai keyframes `smoke-rise` và `smoke-bloom`.
class _SmokePainter extends CustomPainter {
  _SmokePainter(this.anim, this.stick, this.loopSeconds) : super(repaint: anim);

  final Animation<double> anim;
  final int stick;
  final int loopSeconds;

  // (đường kính, hệ số trễ × số thứ tự nén, chu kỳ giây, vị trí ngang 0..1, kiểu bloom)
  static const _particles = <(double, double, double, double, bool)>[
    (32, .4, 4, .40, false),
    (48, .7, 6, .70, true),
    (24, 1.2, 5, .65, false),
    (40, .2, 8, .35, true),
  ];

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value * loopSeconds;
    for (final (d, delay, period, x, bloom) in _particles) {
      var p = ((t - delay * stick) % period) / period;
      if (p < 0) p += 1;
      double dy, dx, scale, opacity;
      if (!bloom) {
        // smoke-rise: 0% → 50% (−70px, ×2, +20px) → 100% (−150px, ×4, −40px)
        if (p < .5) {
          final k = p / .5;
          dy = _lerp(0, -70, k);
          scale = _lerp(1, 2, k);
          dx = _lerp(0, 20, k);
        } else {
          final k = (p - .5) / .5;
          dy = _lerp(-70, -150, k);
          scale = _lerp(2, 4, k);
          dx = _lerp(20, -40, k);
        }
        opacity = p < .2
            ? _lerp(0, .8, p / .2)
            : p < .5
                ? _lerp(.8, .4, (p - .2) / .3)
                : _lerp(.4, 0, (p - .5) / .5);
      } else {
        // smoke-bloom: 0% → 60% (−100px, ×3) → 100% (−200px, ×6)
        dx = 0;
        if (p < .6) {
          final k = p / .6;
          dy = _lerp(0, -100, k);
          scale = _lerp(1, 3, k);
        } else {
          final k = (p - .6) / .4;
          dy = _lerp(-100, -200, k);
          scale = _lerp(3, 6, k);
        }
        opacity = p < .2
            ? _lerp(0, .6, p / .2)
            : p < .6
                ? _lerp(.6, .2, (p - .2) / .4)
                : _lerp(.2, 0, (p - .6) / .4);
      }
      // Thu nhỏ quãng bay cho vừa khung vẽ (web cho khói tràn tự do).
      final center = Offset(size.width * x + dx * .6, size.height + dy * .8);
      final r = d / 2 * scale * .7;
      final base = bloom ? .5 : .85;
      // Khói trắng của web gần như vô hình trên thẻ sáng → pha xám ấm cho thấy rõ.
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFBFB6A6).withValues(alpha: base * opacity),
            const Color(0x00BFB6A6),
          ],
          stops: const [0, .7],
        ).createShader(Rect.fromCircle(center: center, radius: r));
      canvas.drawCircle(center, r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SmokePainter old) => old.stick != stick;
}

/// Cảnh cổng Vũ Môn: cá chép bơi lững lờ; khi [released] thì hoá rồng đưa Táo về trời.
class ReleaseScene extends StatelessWidget {
  const ReleaseScene({super.key, required this.carp, required this.released});

  final Carp carp;
  final bool released;

  @override
  Widget build(BuildContext context) {
    const d = Duration(seconds: 1);
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: LayoutBuilder(builder: (context, c) {
          final h = c.maxHeight;
          return Stack(
            fit: StackFit.expand,
            alignment: Alignment.center,
            children: [
              AnimatedScale(
                scale: released ? 1.1 : 1,
                duration: d,
                child: Image.asset('${TienTaoData.assetDir}/release_bg.png', fit: BoxFit.cover),
              ),
              // Ánh nước xanh phía dưới → ánh vàng từ trên khi hoá rồng.
              AnimatedOpacity(
                opacity: released ? 0 : 1,
                duration: d,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0x661E3A8A), Color(0x001E3A8A), Color(0x001E3A8A)],
                    ),
                  ),
                ),
              ),
              AnimatedOpacity(
                opacity: released ? 1 : 0,
                duration: d,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x55F59E0B), Color(0x18FFFFFF), Color(0x18FFFFFF)],
                    ),
                  ),
                ),
              ),
              Center(
                child: AnimatedSlide(
                  offset: released ? const Offset(0, -.06) : Offset.zero,
                  duration: d,
                  curve: Curves.easeInOut,
                  child: AnimatedScale(
                    scale: released ? 1.15 : 1,
                    duration: d,
                    curve: Curves.easeInOut,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 600),
                      child: released
                          ? _DragonAscend(key: const ValueKey('tao'), size: h * .78)
                          : Floating(
                              key: const ValueKey('carp'),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Pulse(
                                    child: Container(
                                      width: h * .75,
                                      height: h * .75,
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: RadialGradient(colors: [Color(0x6660A5FA), Color(0x0060A5FA)]),
                                      ),
                                    ),
                                  ),
                                  Image.asset(carp.image, width: h * .62, height: h * .62, semanticLabel: 'Cá chép'),
                                ],
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

/// Ông Táo cưỡi cá hoá rồng: hào quang vàng nhấp nháy 1s (`dragon-glow`) + mặt trời xoay.
class _DragonAscend extends StatefulWidget {
  const _DragonAscend({super.key, required this.size});

  final double size;

  @override
  State<_DragonAscend> createState() => _DragonAscendState();
}

class _DragonAscendState extends State<_DragonAscend> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        // 0→1→0 trong 1 giây.
        final glow = .5 - .5 * math.cos(_c.value * 2 * math.pi);
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: s * 1.5,
              height: s * 1.5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [_gold.withValues(alpha: .35 + .4 * glow), _gold.withValues(alpha: 0)],
                ),
              ),
            ),
            Transform.rotate(
              angle: _c.value * 2 * math.pi,
              child: Icon(Icons.wb_sunny_outlined, size: s * .55, color: const Color(0x99FCD34D)),
            ),
            child!,
          ],
        );
      },
      child: Image.asset(
        '${TienTaoData.assetDir}/ong_tao.png',
        width: s * 1.3,
        height: s,
        fit: BoxFit.contain,
        semanticLabel: 'Ông Táo cưỡi cá hóa rồng',
      ),
    );
  }
}

/// Đoạn văn có chữ đậm đánh dấu `**…**` (từ thẻ <strong> của web).
class BoldMarkedText extends StatelessWidget {
  const BoldMarkedText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final parts = text.split('**');
    return Text.rich(
      TextSpan(
        children: [
          for (var i = 0; i < parts.length; i++)
            TextSpan(
              text: parts[i],
              style: i.isOdd ? TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink) : null,
            ),
        ],
      ),
      style: style,
    );
  }
}
