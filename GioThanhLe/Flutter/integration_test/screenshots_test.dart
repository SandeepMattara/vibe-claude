import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gio_thanh_le/main.dart' as app;
import 'package:integration_test/integration_test.dart';

/// Chụp các màn chính cho App Store:
/// flutter drive --driver=test_driver/integration_test.dart
///   --target=integration_test/screenshots_test.dart --dart-define=SCREENSHOT=true
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> wait(WidgetTester t, int seconds) async {
    for (var i = 0; i < seconds * 4; i++) {
      await t.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await wait(t, 2);
    await binding.takeScreenshot(name);
  }

  testWidgets('store screenshots', (t) async {
    app.main();
    await wait(t, 10); // dữ liệu + ảnh
    await shot(t, '01_home');

    await t.tap(find.byType(ListTile).first);
    await wait(t, 5);
    await shot(t, '02_detail');
    await t.pageBack();
    await wait(t, 2);

    await t.tap(find.byIcon(Icons.menu));
    await wait(t, 2);
    await shot(t, '03_menu');

    await t.tap(find.text('Giờ Lễ Việt Nam'));
    await wait(t, 4);
    await t.enterText(find.byType(TextField), 'chính tòa');
    await wait(t, 2);
    await t.testTextInput.receiveAction(TextInputAction.done);
    FocusManager.instance.primaryFocus?.unfocus();
    await shot(t, '04_search');
    await t.pageBack();
    await wait(t, 2);

    await t.tap(find.byIcon(Icons.menu));
    await wait(t, 2);
    await t.tap(find.text('Lịch Công Giáo'));
    await wait(t, 8);
    await shot(t, '05_lich');
    await t.pageBack();
    await wait(t, 2);

    await t.tap(find.byIcon(Icons.menu));
    await wait(t, 2);
    await t.tap(find.text('Phụng Vụ'));
    await wait(t, 2);
    await t.tap(find.text('Lời Chúa mỗi ngày'));
    await wait(t, 10);
    await shot(t, '06_loichua_list');
    await t.tap(find.text('Đọc toàn bài →'));
    await wait(t, 8);
    await shot(t, '07_loichua_read');
  });
}
