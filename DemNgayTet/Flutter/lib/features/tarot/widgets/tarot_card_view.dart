import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../data/tarot_models.dart';

/// Tỉ lệ khung lá bài của web: `aspect-[2/3.3]`.
const tarotCardAspect = 2 / 3.3;

/// Mặt lá bài (xoay 180° khi đảo ngược, giống class `rotate-180` của web).
class TarotFace extends StatelessWidget {
  const TarotFace({super.key, required this.card, this.reversed = false});

  final TarotCard card;
  final bool reversed;

  @override
  Widget build(BuildContext context) {
    final path = card.assetPath;
    final img = path == null
        ? Image.asset('assets/tarot/card_back.webp', fit: BoxFit.cover)
        : Image.asset(path, fit: BoxFit.cover);
    return _Frame(child: reversed ? RotatedBox(quarterTurns: 2, child: img) : img);
  }
}

class TarotBack extends StatelessWidget {
  const TarotBack({super.key});

  @override
  Widget build(BuildContext context) =>
      _Frame(child: Image.asset('assets/tarot/card_back.webp', fit: BoxFit.cover));
}

class _Frame extends StatelessWidget {
  const _Frame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: tarotCardAspect,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.lineStrong),
          boxShadow: [BoxShadow(color: AppColors.ink.withValues(alpha: .18), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: ClipRect(child: SizedBox.expand(child: child)),
      ),
    );
  }
}

/// Lá bài lật từ mặt sau sang mặt trước khi [revealed] = true.
class FlipTarotCard extends StatelessWidget {
  const FlipTarotCard({super.key, required this.drawn, required this.revealed, this.delay = Duration.zero});

  final DrawnCard drawn;
  final bool revealed;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: revealed ? 1 : 0),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeInOutCubic,
      builder: (context, t, _) {
        final showFront = t >= .5;
        final angle = t * pi;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, .0012)
            ..rotateY(showFront ? angle - pi : angle),
          child: showFront ? TarotFace(card: drawn.card, reversed: drawn.isReversed) : const TarotBack(),
        );
      },
    );
  }
}
