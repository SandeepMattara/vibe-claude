import 'package:flutter/material.dart';

import '../../../core/theme/app_text.dart';
import '../data/khai_but_data.dart';
import '../data/khai_but_styles.dart';
import '../logic/khai_but_logic.dart';

/// Tấm thiệp khai bút tỉ lệ 2:3 (`#khai-but-card` của web): "KHAI BÚT" + ngày, lời viết,
/// dấu triện ngựa vàng và dòng "Phúc Lộc Thọ Khang • Vạn Sự Như Ý".
///
/// Mọi kích thước tính theo bề rộng thiệp để ảnh xuất ra (phóng 4 lần) giống hệt bản xem trước.
/// Góc vuông — khung bo tròn do widget cha cắt, vì web cũng bỏ bo góc khi xuất ảnh.
class KhaiButCard extends StatelessWidget {
  const KhaiButCard({
    super.key,
    required this.data,
    required this.draft,
    required this.dateLine,
  });

  final KhaiButData data;
  final KhaiButDraft draft;
  final String dateLine;

  @override
  Widget build(BuildContext context) {
    final paper = PaperStyle.byId(draft.paper);
    final font = FontChoice.byId(draft.font);
    final ink = InkStyle.byId(draft.ink).color;
    final text = draft.text.trim();
    final name = draft.name.trim();

    return AspectRatio(
      aspectRatio: 2 / 3,
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        final inner = w * (1 - paper.sidePadding * 2);
        final size = w * KhaiButLogic.textScale(KhaiButLogic.length(text));
        return Stack(
          fit: StackFit.expand,
          children: [
            _background(paper, w),
            Padding(
              padding: EdgeInsets.fromLTRB(w * paper.sidePadding, w * .13, w * paper.sidePadding, w * .09),
              child: Column(
                children: [
                  Text(
                    data.label('cardTitle').toUpperCase(),
                    textAlign: TextAlign.center,
                    style: AppText.serif(size: w * .052, color: paper.title, height: 1.2).copyWith(
                      letterSpacing: w * .052 * .3,
                      shadows: [Shadow(color: Colors.black.withValues(alpha: .25), blurRadius: w * .012, offset: Offset(0, w * .006))],
                    ),
                  ),
                  SizedBox(height: w * .012),
                  Text(
                    dateLine.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: AppText.sans(size: w * .023, weight: FontWeight.w700, color: paper.date, spacing: w * .0023, height: 1.3),
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: w * .04),
                      child: Center(
                        // Lời dài quá khung thì thu nhỏ cả khối thay vì tràn.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: SizedBox(
                            width: inner,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  text.isEmpty ? data.label('placeholder') : text,
                                  textAlign: TextAlign.center,
                                  style: font.style(size: size, color: text.isEmpty ? ink.withValues(alpha: .6) : ink),
                                ),
                                if (name.isNotEmpty) ...[
                                  SizedBox(height: w * .035),
                                  Text(
                                    '— $name —',
                                    textAlign: TextAlign.center,
                                    style: font.style(size: w * .04, color: ink.withValues(alpha: .9), height: 1.3),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  _seal(paper, w * .14),
                  SizedBox(height: w * .045),
                  Opacity(
                    opacity: .8,
                    child: Text(
                      data.label('cardFooter').toUpperCase(),
                      textAlign: TextAlign.center,
                      style: AppText.sans(size: w * .021, weight: FontWeight.w700, color: paper.footer, spacing: w * .021 * .18, height: 1.3),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _background(PaperStyle paper, double w) {
    if (paper.image != null) return Image.asset(paper.image!, fit: BoxFit.fill);
    final frame = paper.frame!;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: paper.gradient!),
      ),
      // Khung kép kiểu liễn treo.
      child: Padding(
        padding: EdgeInsets.all(w * .04),
        child: DecoratedBox(
          decoration: BoxDecoration(border: Border.all(color: frame, width: w * .008)),
          child: Padding(
            padding: EdgeInsets.all(w * .014),
            child: DecoratedBox(
              decoration: BoxDecoration(border: Border.all(color: frame.withValues(alpha: .55), width: w * .003)),
            ),
          ),
        ),
      ),
    );
  }

  /// Dấu triện tròn với ngựa vàng (Bính Ngọ 2026); vòng nền phóng 110% như web.
  Widget _seal(PaperStyle paper, double size) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Transform.scale(
            scale: 1.1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: paper.sealFill,
                border: Border.all(color: paper.sealBorder, width: size * .035),
              ),
              child: SizedBox.square(dimension: size),
            ),
          ),
          Image.asset('assets/khai_but/horse-icon.png',
              width: size, height: size, fit: BoxFit.contain, semanticLabel: data.label('sealAlt')),
        ],
      ),
    );
  }
}
