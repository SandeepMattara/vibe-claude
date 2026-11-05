import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Lưu ảnh chụp từ integration_test vào ../appstore/raw/.
Future<void> main() => integrationDriver(
  onScreenshot: (name, bytes, [args]) async {
    final f = File('../appstore/raw${Platform.environment['SHOT_DIR'] ?? ''}/$name.png');
    await f.create(recursive: true);
    await f.writeAsBytes(bytes);
    return true;
  },
);
