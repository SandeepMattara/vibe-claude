import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../data/tarot_models.dart';
import '../logic/tarot_logic.dart';
import '../logic/tarot_markdown_parser.dart';
import 'tarot_card_view.dart';

/// Vẽ bài luận giải markdown; dưới mỗi heading có nhắc tới lá bài thì chèn thẻ lá
/// (port hàm `_` trong chunk `1n99zqto35vyj.js`).
class ReadingView extends StatelessWidget {
  const ReadingView({super.key, required this.markdown, required this.cards});

  final String markdown;
  final List<DrawnCard> cards;

  TextSpan _spans(List<MdSpan> spans, TextStyle base) => TextSpan(
        style: base,
        children: [
          for (final s in spans)
            TextSpan(
              text: s.text,
              style: TextStyle(
                fontWeight: s.bold ? FontWeight.w700 : null,
                fontStyle: s.italic ? FontStyle.italic : null,
                color: s.bold ? AppColors.ink : null,
                backgroundColor: s.code ? AppColors.bgAlt : null,
              ),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final body = AppText.sans(size: 15.5, color: AppColors.inkSoft, height: 1.65);
    final children = <Widget>[];
    for (final b in TarotMarkdownParser.parse(markdown)) {
      switch (b.type) {
        case MdBlockType.heading:
          children.add(Padding(
            padding: EdgeInsets.only(top: children.isEmpty ? 4 : 22, bottom: 8),
            child: Text.rich(_spans(b.spans, AppText.serif(size: b.level <= 2 ? 19 : 17, color: AppColors.primaryDark, height: 1.3))),
          ));
          final d = TarotLogic.matchHeading(b.plain, cards);
          if (d != null) children.add(_CardStrip(d));
        case MdBlockType.rule:
          children.add(Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(color: AppColors.line)));
        case MdBlockType.bullet:
        case MdBlockType.ordered:
          children.add(Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 22, child: Text(b.type == MdBlockType.bullet ? '•' : b.marker, style: body)),
              Expanded(child: Text.rich(_spans(b.spans, body))),
            ]),
          ));
        case MdBlockType.quote:
          children.add(Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.only(left: 12),
            decoration: BoxDecoration(border: Border(left: BorderSide(color: AppColors.primary, width: 3))),
            child: Text.rich(_spans(b.spans, body.copyWith(fontStyle: FontStyle.italic))),
          ));
        case MdBlockType.paragraph:
          children.add(Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text.rich(_spans(b.spans, body)),
          ));
      }
    }
    return SelectionArea(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children));
  }
}

class _CardStrip extends StatelessWidget {
  const _CardStrip(this.d);

  final DrawnCard d;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceWarm,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(children: [
        SizedBox(width: 56, child: TarotFace(card: d.card, reversed: d.isReversed)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${d.position} · ${d.orientation}'.toUpperCase(), style: AppText.eyebrow.copyWith(fontSize: 10.5)),
            const SizedBox(height: 3),
            Text(d.card.name, style: AppText.serif(size: 15)),
            const SizedBox(height: 3),
            Text(TarotLogic.displayText(d.meaning),
                maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.caption.copyWith(color: AppColors.inkSoft)),
          ]),
        ),
      ]),
    );
  }
}
