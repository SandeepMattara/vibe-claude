import 'package:dem_ngay_tet/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kiểm tra thẻ gợi ý widget + trang hướng dẫn trên máy thật / simulator:
/// flutter drive --driver=test_driver/integration_test.dart --target=integration_test/widget_promo_test.dart -d <máy>
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester t, int seconds) async {
    for (var i = 0; i < seconds * 4; i++) {
      await t.pump(const Duration(milliseconds: 250));
    }
  }

  testWidgets('thẻ gợi ý widget', (t) async {
    // Giả lập đã mở app 1 lần trước đó → lần này là lần thứ 2, thẻ phải hiện.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('widget_promo.launches', 1);
    await prefs.remove('widget_promo.dismissed');

    app.main();
    await wait(t, 6);
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Lịch âm')).first);
    await wait(t, 3);

    final title = find.text('Lịch âm ngay màn hình chính');
    await t.scrollUntilVisible(title, 300, scrollable: find.byType(Scrollable).first);
    await wait(t, 1);
    expect(title, findsOneWidget);

    final button = find.text('Xem cách thêm');
    expect(button, findsOneWidget);
    await t.ensureVisible(button);
    await t.tap(button);
    await wait(t, 2);
    expect(find.text('Widget màn hình chính'), findsOneWidget);
    expect(find.text('Lịch tháng (lớn)'), findsOneWidget);
    expect(find.text('Đếm ngày Tết (nhỏ)'), findsOneWidget);
    // Không có nút tự thêm widget — cả iOS và Android chỉ hướng dẫn thêm thủ công.
    expect(find.text('Thêm'), findsNothing);
    await t.ensureVisible(find.text('Đã hiểu'));
    await t.tap(find.text('Đã hiểu'));
    await wait(t, 2);
    expect(title, findsNothing);
    expect(prefs.getBool('widget_promo.dismissed'), isTrue);
  });
}
