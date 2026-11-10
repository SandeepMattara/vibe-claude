import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ma_co_that/main.dart' as app;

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

  Future<void> back(WidgetTester t) async {
    await t.pageBack();
    await wait(t, 2);
  }

  testWidgets('store screenshots', (t) async {
    app.main();
    await wait(t, 8);
    await shot(t, '01_home');

    // Truyện chữ: mục lục -> màn đọc.
    await t.tap(find.text('TRUYỆN MA CÓ THẬT'));
    await wait(t, 3);
    await shot(t, '02_toc');
    await t.tap(find.text('Đọc từ đầu'));
    await wait(t, 4);
    await shot(t, '03_reader');
    await back(t);
    await back(t);

    // Truyện ma ngắn: danh sách phân trang.
    await t.tap(find.text('TRUYỆN MA NGẮN'));
    await wait(t, 3);
    await shot(t, '04_short');
    await back(t);

    // Nghe MP3: danh sách -> màn nghe.
    await t.scrollUntilVisible(
      find.text('NGHE TRUYỆN MA MP3'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.text('NGHE TRUYỆN MA MP3'));
    await wait(t, 6);
    await shot(t, '05_audio_list');
    await t.tap(find.byType(ListTile).first);
    await wait(t, 10);
    await shot(t, '06_audio_player');
    await back(t);
    await back(t);

    // Video YouTube: kênh -> danh sách video.
    await t.scrollUntilVisible(
      find.text('MA VIDEO'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.tap(find.text('MA VIDEO'));
    await wait(t, 4);
    await shot(t, '07_channels');
    await t.tap(find.byType(ListTile).first);
    await wait(t, 8);
    await shot(t, '08_videos');
  });
}
