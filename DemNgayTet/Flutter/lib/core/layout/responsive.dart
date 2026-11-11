import 'package:flutter/widgets.dart';

/// Quy ước bố cục iPhone / iPad dùng chung cho toàn app.
///
/// - `< 700`  : iPhone (1 cột, bottom navigation)
/// - `>= 700` : iPad dọc (navigation rail, lưới 2 cột)
/// - `>= 1000`: iPad ngang (lưới 3 cột, màn 2 khung)
abstract final class Responsive {
  static const tablet = 700.0;
  static const wide = 1000.0;

  /// Bề rộng tối đa cho cột đọc (bài viết, form).
  static const readingWidth = 720.0;

  /// Bề rộng tối đa cho trang nội dung dạng lưới.
  static const pageWidth = 1100.0;

  static double width(BuildContext c) => MediaQuery.sizeOf(c).width;
  static bool isTablet(BuildContext c) => width(c) >= tablet;
  static bool isWide(BuildContext c) => width(c) >= wide;

  /// Chọn giá trị theo kích thước màn hình.
  static T value<T>(BuildContext c, {required T phone, T? tablet, T? wide}) {
    final w = width(c);
    if (w >= Responsive.wide) return wide ?? tablet ?? phone;
    if (w >= Responsive.tablet) return tablet ?? phone;
    return phone;
  }

  /// Lề ngang chuẩn của trang.
  static double gutter(BuildContext c) => value(c, phone: 20.0, tablet: 32.0, wide: 40.0);

  /// Số cột lưới thẻ theo bề rộng thực của vùng chứa.
  static int columnsFor(double maxWidth, {double minTile = 300}) =>
      (maxWidth / minTile).floor().clamp(1, 4);
}

/// Canh giữa nội dung và giới hạn bề rộng — để trang không bị kéo giãn trên iPad.
class ContentFrame extends StatelessWidget {
  const ContentFrame({
    super.key,
    required this.child,
    this.maxWidth = Responsive.pageWidth,
    this.padding,
  });

  /// Cột đọc hẹp (bài viết, form, kết quả luận giải).
  const ContentFrame.reading({super.key, required this.child, this.padding})
      : maxWidth = Responsive.readingWidth;

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding ?? EdgeInsets.symmetric(horizontal: Responsive.gutter(context)),
          child: child,
        ),
      ),
    );
  }
}

/// Lưới thẻ tự co số cột theo bề rộng.
class AdaptiveGrid extends StatelessWidget {
  const AdaptiveGrid({
    super.key,
    required this.children,
    this.minTile = 300,
    this.gap = 14,
    this.maxColumns = 4,
  });

  final List<Widget> children;
  final double minTile;
  final double gap;
  final int maxColumns;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = Responsive.columnsFor(c.maxWidth, minTile: minTile).clamp(1, maxColumns);
      final rows = <Widget>[];
      for (var i = 0; i < children.length; i += cols) {
        final cells = <Widget>[];
        for (var j = 0; j < cols; j++) {
          if (j > 0) cells.add(SizedBox(width: gap));
          cells.add(Expanded(
            child: i + j < children.length ? children[i + j] : const SizedBox.shrink(),
          ));
        }
        if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
        // Không dùng IntrinsicHeight: đo chiều cao chữ theo intrinsic bị thiếu vài px
        // (Android, cỡ chữ hệ thống lớn) gây tràn đáy thẻ.
        rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: cells));
      }
      return Column(children: rows);
    });
  }
}
