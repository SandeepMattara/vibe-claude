import 'package:dem_ngay_tet/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Chụp các màn chính cho App Store (xem appstore/README.md):
/// flutter drive --driver=test_driver/integration_test.dart
///   --target=integration_test/screenshots_test.dart --dart-define=SCREENSHOT=true -d <simulator>
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Không dùng pumpAndSettle: trang chủ có hiệu ứng chạy liên tục.
  Future<void> wait(WidgetTester t, int seconds) async {
    for (var i = 0; i < seconds * 4; i++) {
      await t.pump(const Duration(milliseconds: 250));
    }
  }

  // Không dùng binding.takeScreenshot: ảnh đó mất emoji (thời tiết) và thanh trạng thái.
  // In mốc để script ngoài chụp bằng `xcrun simctl io screenshot` (xem appstore/shoot.sh).
  Future<void> shot(WidgetTester t, String name) async {
    await wait(t, 2);
    debugPrint('SHOT:$name');
    await wait(t, 3);
  }

  Future<void> tab(WidgetTester t, String label) async {
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)).first);
    await wait(t, 4);
  }

  Future<void> open(WidgetTester t, String route) async {
    t.state<NavigatorState>(find.byType(Navigator).first).pushNamed(route);
    await wait(t, 5);
  }

  void back(WidgetTester t) => t.state<NavigatorState>(find.byType(Navigator).first).pop();

  testWidgets('store screenshots', (t) async {
    app.main();
    await wait(t, 8);
    await shot(t, '01_home');

    await tab(t, 'Lịch âm');
    await wait(t, 4); // thời tiết
    // Cuộn tới lưới tháng (thời tiết + chấm sự kiện), bỏ qua phần đầu trang.
    await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await wait(t, 2);
    await shot(t, '02_calendar');

    await tab(t, 'Tử Vi');
    await shot(t, '03_tuvi');

    await open(t, '/tarot');
    await shot(t, '04_tarot');
    back(t);
    await wait(t, 2);

    await open(t, '/hai-loc-dau-xuan');
    await shot(t, '05_hailoc');
    back(t);
    await wait(t, 2);

    await tab(t, 'Cẩm nang');
    await wait(t, 4); // tải bài viết
    await shot(t, '06_camnang');

    await open(t, '/cai-dat');
    await shot(t, '07_settings');
  });
}
