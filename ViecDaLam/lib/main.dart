import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'app_config.dart';
import 'data/db/database.dart';
import 'presentation/app.dart';
import 'presentation/providers.dart';
import 'presentation/settings/settings_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'vi_VN';
  await initializeDateFormatting('vi_VN');
  // Widget chỉ có ở iOS (Android tạm hoãn); lỗi ở đây không được chặn app.
  if (!kIsWeb && Platform.isIOS) {
    try {
      await HomeWidget.setAppGroupId(kAppGroupId);
    } catch (_) {}
  }
  // Mở DB và đọc cài đặt trước để màn đầu tiên đúng theme, đúng giờ reset.
  final db = AppDatabase();
  final settings = await AppSettings.load(db);
  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWith((ref) {
          ref.onDispose(db.close);
          return db;
        }),
        initialSettingsProvider.overrideWithValue(settings),
      ],
      child: const ViecApp(),
    ),
  );
}
