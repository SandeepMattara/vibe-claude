import 'package:dem_ngay_tet/features/widget_promo/widget_promo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  bool show(int launches, {bool dismissed = false, bool calendarsOn = false}) =>
      WidgetPromo.shouldShowFor(launches: launches, dismissed: dismissed, calendarsOn: calendarsOn);

  test('lần mở đầu tiên không hiện', () => expect(show(1), isFalse));
  test('từ lần mở thứ 2 thì hiện', () {
    expect(show(2), isTrue);
    expect(show(10), isTrue);
  });
  test('đã bật lịch thì hiện ngay cả lần đầu', () => expect(show(1, calendarsOn: true), isTrue));
  test('đã tắt / đã thêm widget thì không hiện nữa', () {
    expect(show(5, dismissed: true), isFalse);
    expect(show(1, dismissed: true, calendarsOn: true), isFalse);
  });
}
