import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../logic/xam_draw.dart';

/// Trạng thái sân khấu, giống `data-state` của `#fortuneStage` trên web.
enum XamStageState { idle, shaking, falling, landed }

/// Ống xăm tự vẽ: quầng sáng, 15 que tre, ống có chữ 籤 và que rơi mang số quẻ.
///
/// [shake] chạy 0→1 trong 3,9 giây (6 nhịp lắc), [fall] chạy 0→1 trong 1,75 giây.
class XamTube extends StatelessWidget {
  const XamTube({
    super.key,
    required this.state,
    required this.shake,
    required this.fall,
    required this.label,
    required this.number,
  });

  final XamStageState state;
  final Animation<double> shake;
  final Animation<double> fall;
  final String label;
  final String number;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: state == XamStageState.landed ? 'Ống xăm, que số $number đã rơi' : 'Ống xăm $label',
      child: AspectRatio(
        aspectRatio: 1.15,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _TubePainter(
              state: state,
              shake: shake,
              fall: fall,
              label: label,
              number: number,
              textDirection: Directionality.of(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _TubePainter extends CustomPainter {
  _TubePainter({
    required this.state,
    required this.shake,
    required this.fall,
    required this.label,
    required this.number,
    required this.textDirection,
  }) : super(repaint: Listenable.merge([shake, fall]));

  final XamStageState state;
  final Animation<double> shake;
  final Animation<double> fall;
  final String label;
  final String number;
  final TextDirection textDirection;

  // Màu của hình minh hoạ (tre, sơn ống) — không thuộc bảng màu giao diện.
  static const _bambooLight = Color(0xFFF3DFA2);
  static const _bambooDark = Color(0xFFC79A3A);
  static const _tubeDark = Color(0xFF7A4A08);
  static const _stickTip = Color(0xFFB3261E);

  /// Nội suy keyframe đều nhau, làm mượt từng đoạn (ease-in-out như web).
  static double _key(List<double> frames, double phase) {
    final x = phase.clamp(0.0, 1.0) * (frames.length - 1);
    final i = x.floor().clamp(0, frames.length - 2);
    final t = Curves.easeInOut.transform(x - i);
    return frames[i] + (frames[i + 1] - frames[i]) * t;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * 1.15) / 300; // web vẽ ống trên khung ~300px
    final cx = w / 2;
    final groundY = h * .86;
    final tubeW = 104 * unit, tubeH = 150 * unit;
    final tubeTop = groundY - tubeH;

    // Quầng sáng + nền đất.
    canvas.drawCircle(
      Offset(cx, h * .48),
      h * .46,
      Paint()
        ..shader = RadialGradient(colors: [
          AppColors.primaryBright.withValues(alpha: .55),
          AppColors.primaryBright.withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: Offset(cx, h * .48), radius: h * .46)),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, groundY), width: w * .78, height: 30 * unit),
      Paint()..color = AppColors.primaryDeep.withValues(alpha: .22),
    );

    final shaking = state == XamStageState.shaking;
    final cycle = shaking ? (shake.value * XamRitual.shakeCycles) % 1.0 : 0.0;
    final bouncePhase = shaking ? (shake.value * XamRitual.shakeCycles * 2) % 1.0 : 0.0;
    final angle = _key(XamRitual.rigAngles, cycle) * math.pi / 180;
    final dx = _key(XamRitual.rigDx, cycle) * unit, dy = _key(XamRitual.rigDy, cycle) * unit;
    final bounce = _key(XamRitual.bounce, bouncePhase) * unit;

    canvas.save();
    // Xoay quanh đáy ống để ống "lắc" như đang cầm.
    canvas.translate(cx + dx, groundY + dy);
    canvas.rotate(angle);
    canvas.translate(-cx, -groundY);

    // 15 que: nghiêng và nhô theo đúng dãy --tilt / --lift trong home.html.
    const tilts = [-8.0, -4.0, 0.0, 4.0, 8.0];
    final stickW = 7 * unit, stickH = 118 * unit;
    for (var i = 0; i < 15; i++) {
      final lift = (i * 13 % 36) * unit;
      final x = cx - tubeW * .36 + (tubeW * .72) * (i / 14);
      canvas.save();
      canvas.translate(x, tubeTop + 34 * unit + bounce * (i.isEven ? 1 : .7));
      canvas.rotate(tilts[i % 5] * math.pi / 180);
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(-stickW / 2, -stickH * .62 - lift, stickW, stickH),
        Radius.circular(stickW / 2),
      );
      canvas.drawRRect(r, Paint()..color = i.isEven ? _bambooLight : _bambooDark);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-stickW / 2, -stickH * .62 - lift, stickW, 12 * unit),
          Radius.circular(stickW / 2),
        ),
        Paint()..color = _stickTip,
      );
      canvas.restore();
    }

    // Thân ống.
    final body = RRect.fromRectAndCorners(
      Rect.fromLTWH(cx - tubeW / 2, tubeTop, tubeW, tubeH),
      bottomLeft: Radius.circular(18 * unit),
      bottomRight: Radius.circular(18 * unit),
      topLeft: Radius.circular(6 * unit),
      topRight: Radius.circular(6 * unit),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = LinearGradient(
          colors: [_tubeDark, AppColors.primaryDeep, AppColors.primaryBright, AppColors.primaryDeep, _tubeDark],
          stops: [0, .22, .5, .78, 1],
        ).createShader(body.outerRect),
    );
    // Miệng ống.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, tubeTop), width: tubeW, height: 20 * unit),
      Paint()..color = _tubeDark,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, tubeTop), width: tubeW, height: 20 * unit),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4 * unit
        ..color = AppColors.primaryBright,
    );
    // Đai ống.
    canvas.drawRect(
      Rect.fromLTWH(cx - tubeW / 2, tubeTop + tubeH * .78, tubeW, 9 * unit),
      Paint()..color = AppColors.tetRed.withValues(alpha: .85),
    );
    // Dấu 籤 và nhãn bộ xăm.
    final sealCenter = Offset(cx, tubeTop + tubeH * .36);
    canvas.drawCircle(sealCenter, 24 * unit, Paint()..color = AppColors.tetRed);
    _text(canvas, '籤', sealCenter, 26 * unit, AppColors.primaryBright, FontWeight.w700);
    _text(canvas, label, Offset(cx, tubeTop + tubeH * .66), 11.5 * unit, AppColors.onPrimary, FontWeight.w800,
        spacing: 1.4 * unit);
    canvas.restore();

    // Que được thả ra.
    if (state == XamStageState.falling || state == XamStageState.landed) {
      final t = state == XamStageState.landed ? 1.0 : fall.value;
      final rise = Curves.easeOut.transform((t / .3).clamp(0.0, 1.0));
      final drop = Curves.bounceOut.transform(((t - .3) / .7).clamp(0.0, 1.0));
      final start = Offset(cx, tubeTop - 20 * unit - 46 * unit * rise);
      final end = Offset(cx + tubeW * .5 + 62 * unit, groundY - 6 * unit);
      final pos = Offset.lerp(start, end, drop)!;
      final rot = 78 * math.pi / 180 * drop;
      final len = 128 * unit, wid = 13 * unit;
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(rot);
      final stick = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: wid, height: len),
        Radius.circular(wid / 2),
      );
      canvas.drawRRect(stick.shift(Offset(1.5 * unit, 2.5 * unit)),
          Paint()..color = AppColors.onPrimary.withValues(alpha: .18));
      canvas.drawRRect(stick, Paint()..color = _bambooLight);
      canvas.drawRRect(
        stick,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 * unit
          ..color = _bambooDark,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-wid / 2, -len / 2, wid, 16 * unit),
          Radius.circular(wid / 2),
        ),
        Paint()..color = _stickTip,
      );
      canvas.restore();
      // Thẻ số hiện khi que đã gần nằm yên.
      final show = ((t - .72) / .28).clamp(0.0, 1.0);
      if (show > 0 && number.isNotEmpty) {
        final c = Offset(end.dx - 4 * unit, groundY - 52 * unit);
        final badge = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: 58 * unit, height: 40 * unit),
          Radius.circular(12 * unit),
        );
        canvas.drawRRect(badge, Paint()..color = AppColors.surface.withValues(alpha: show));
        canvas.drawRRect(
          badge,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6 * unit
            ..color = AppColors.tetRed.withValues(alpha: show),
        );
        _text(canvas, number, c, 22 * unit, AppColors.tetRed.withValues(alpha: show), FontWeight.w800);
      }
    }
  }

  void _text(Canvas canvas, String s, Offset center, double size, Color color, FontWeight weight,
      {double? spacing}) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontSize: size, color: color, fontWeight: weight, letterSpacing: spacing, height: 1.1),
      ),
      textDirection: textDirection,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_TubePainter old) =>
      old.state != state || old.label != label || old.number != number;
}
