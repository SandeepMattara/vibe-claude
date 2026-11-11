import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../data/xam_models.dart';
import '../logic/xam_report.dart';

/// Hộp báo quẻ sau khi que rơi (fortune-reveal.js). Trả về `true` khi người dùng
/// bấm "Xem chi tiết…", để màn hình cuộn tới lời giải.
Future<bool> showXamReveal(BuildContext context, XamStick stick, {required bool reduced}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: AppColors.onPrimary.withValues(alpha: .55),
    builder: (_) => _RevealDialog(stick: stick, reduced: reduced),
  );
  return result ?? false;
}

class _RevealDialog extends StatefulWidget {
  const _RevealDialog({required this.stick, required this.reduced});

  final XamStick stick;
  final bool reduced;

  @override
  State<_RevealDialog> createState() => _RevealDialogState();
}

class _RevealDialogState extends State<_RevealDialog> with SingleTickerProviderStateMixin {
  late final AnimationController _fireworks =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void initState() {
    super.initState();
    if (!widget.reduced) _fireworks.forward();
  }

  @override
  void dispose() {
    _fireworks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.stick;
    return Dialog(
      backgroundColor: AppColors.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: AppColors.lineStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Stack(
          children: [
            if (!widget.reduced)
              Positioned.fill(
                child: IgnorePointer(child: CustomPaint(painter: _FireworksPainter(_fireworks))),
              ),
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      tooltip: 'Đóng thông báo quẻ',
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                  Text(XamRevealTexts.kicker(f).toUpperCase(), textAlign: TextAlign.center, style: AppText.eyebrow),
                  const SizedBox(height: 14),
                  Container(
                    width: 72,
                    height: 72,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.tetRed, shape: BoxShape.circle),
                    child: Text('籤', style: AppText.serif(size: 34, color: AppColors.primaryBright)),
                  ),
                  const SizedBox(height: 16),
                  Text(XamRevealTexts.title(f), textAlign: TextAlign.center, style: AppText.h2),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWarm,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.lineStrong),
                    ),
                    child: Text(
                      XamRevealTexts.gradeLine(f),
                      textAlign: TextAlign.center,
                      style: AppText.sans(size: 13.5, weight: FontWeight.w700, color: AppColors.primaryDark),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(f.revealMeaning, textAlign: TextAlign.center, style: AppText.sans(size: 16, height: 1.55)),
                  const SizedBox(height: 18),
                  PrimaryButton(
                    label: XamRevealTexts.details,
                    expand: true,
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                  const SizedBox(height: 10),
                  Text(XamRevealTexts.note, textAlign: TextAlign.center, style: AppText.caption),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 4 chùm × 18 tia, toả bán kính như web (145px), mỗi chùm trễ một nhịp.
class _FireworksPainter extends CustomPainter {
  _FireworksPainter(this.t) : super(repaint: t);

  final Animation<double> t;

  static const _centers = [Offset(.2, .18), Offset(.8, .14), Offset(.14, .62), Offset(.86, .58)];

  @override
  void paint(Canvas canvas, Size size) {
    for (var b = 0; b < 4; b++) {
      final local = ((t.value - b * .16) / .52).clamp(0.0, 1.0);
      if (local <= 0 || local >= 1) continue;
      final center = Offset(_centers[b].dx * size.width, _centers[b].dy * size.height);
      final reach = Curves.easeOut.transform(local) * 145 * (size.width / 460).clamp(.6, 1.0);
      final fade = 1 - Curves.easeIn.transform(local);
      for (var i = 0; i < 18; i++) {
        final a = i * math.pi * 2 / 18;
        // Dải màu ấm (vàng → cam → đỏ) thay cho cầu vồng của web, hợp theme vàng.
        final color = HSVColor.fromAHSV(fade, (18 + i * 2.4) % 360, .85, 1).toColor();
        canvas.drawCircle(center + Offset(math.cos(a), math.sin(a)) * reach, 3.2, Paint()..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(_FireworksPainter old) => false;
}
