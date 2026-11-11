import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../logic/hai_loc_logic.dart';

/// Ống xăm: lắc khi [shaking], một thẻ trồi lên khi [stickOut].
///
/// Port 2 keyframe CSS của web (`shake-tray` 0.2s lặp, `stick-rise` 1.2s) trong
/// chunk 2co9gnfvizrfb.js. Mọi kích thước tính theo cạnh ống để co giãn iPhone/iPad.
class QueTube extends StatefulWidget {
  const QueTube({super.key, required this.shaking, required this.stickOut, this.onTap});

  final bool shaking;
  final bool stickOut;
  final VoidCallback? onTap;

  @override
  State<QueTube> createState() => _QueTubeState();
}

class _QueTubeState extends State<QueTube> with TickerProviderStateMixin {
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 200));
  late final _rise = AnimationController(vsync: this, duration: HaiLocLogic.stickRise);

  // cubic-bezier(0.34, 1.56, 0.64, 1): nảy quá đà rồi lùi lại.
  static const _riseCurve = Cubic(0.34, 1.56, 0.64, 1);

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(QueTube old) {
    super.didUpdateWidget(old);
    if (old.shaking != widget.shaking || old.stickOut != widget.stickOut) _sync();
  }

  void _sync() {
    if (widget.shaking) {
      if (!_shake.isAnimating) _shake.repeat();
    } else {
      _shake
        ..stop()
        ..value = 0;
    }
    if (widget.stickOut) {
      if (_rise.status == AnimationStatus.dismissed) _rise.forward();
    } else {
      _rise.value = 0;
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    _rise.dispose();
    super.dispose();
  }

  /// Keyframe `shake-tray`: 0% (0°, 0) → 25% (2°, -5px) → 50% (-2°, 0) → 75% (2°, -5px) → 100% (0°, 0).
  static (double deg, double dy) _shakeAt(double t) {
    const deg = [0.0, 2.0, -2.0, 2.0, 0.0];
    const dy = [0.0, -5.0, 0.0, -5.0, 0.0];
    final seg = (t * 4).floor().clamp(0, 3);
    final local = Curves.easeInOut.transform((t * 4 - seg).clamp(0.0, 1.0));
    return (
      deg[seg] + (deg[seg + 1] - deg[seg]) * local,
      dy[seg] + (dy[seg + 1] - dy[seg]) * local,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = c.maxWidth;
      return SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Quầng sáng vàng mờ sau ống (bg-tet-gold/5 blur của web).
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  AppColors.primaryBright.withValues(alpha: .35),
                  AppColors.primaryBright.withValues(alpha: 0),
                ]),
              ),
              child: SizedBox.square(dimension: size),
            ),
            AnimatedBuilder(
              animation: Listenable.merge([_shake, _rise]),
              builder: (context, _) {
                final (deg, dy) = _shakeAt(_shake.value);
                return Transform.translate(
                  offset: Offset(0, dy),
                  child: Transform.rotate(
                    angle: deg * math.pi / 180,
                    child: Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        Semantics(
                          label: 'Ống xăm',
                          button: widget.onTap != null,
                          child: GestureDetector(
                            onTap: widget.onTap,
                            child: Image.asset('assets/hai_loc/que_container.png',
                                width: size, height: size, fit: BoxFit.contain),
                          ),
                        ),
                        if (widget.stickOut) _stick(size),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      );
    });
  }

  /// Thẻ xăm trồi lên: translateY 0 → -160px (trên ống 320px), xoay 0 → 10°,
  /// scale 0.8 → 1.1, hiện dần trong 20% đầu.
  Widget _stick(double size) {
    final t = _riseCurve.transform(_rise.value);
    final stick = size * .22;
    return Positioned(
      bottom: size / 2,
      child: IgnorePointer(
        child: Opacity(
          opacity: (_rise.value / .2).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, -size * .5 * t),
            child: Transform.rotate(
              angle: 10 * math.pi / 180 * t,
              child: Transform.scale(
                scale: .8 + .3 * t,
                child: Image.asset('assets/hai_loc/que_stick_new.png',
                    width: stick, height: stick, fit: BoxFit.contain, semanticLabel: 'Thẻ xăm'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
