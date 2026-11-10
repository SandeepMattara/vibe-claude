import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ads.dart';
import 'my_churches.dart';
import 'notifications.dart';
import 'screens/loi_chua_screen.dart';
import 'screens/parish_detail_screen.dart';
import 'screens/parish_list_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kAdsEnabled) MobileAds.instance.initialize();
  Notifications.onOpen = _openFromNotification;
  await MyChurches.instance.load();
  await Notifications.init();
  runApp(const GioThanhLeApp());
}

/// Bấm thông báo: Lời Chúa hôm nay, hoặc trang nhà thờ đang được nhắc lễ.
Future<void> _openFromNotification(String payload) async {
  final nav = Notifications.navigatorKey.currentState;
  if (nav == null) return;
  if (payload == 'loichua') {
    nav.push(MaterialPageRoute(builder: (_) => const LoiChuaScreen()));
    return;
  }
  if (payload.startsWith('parish:')) {
    final url = payload.substring('parish:'.length);
    for (final (p, all) in await MyChurches.instance.resolve()) {
      if (p.url == url) {
        nav.push(
          MaterialPageRoute(
            builder: (_) => ParishDetailScreen(parish: p, all: all),
          ),
        );
        return;
      }
    }
  }
}

// Tiêu đề trang con nằm sát nút back, căn trái trên cả iOS.
const _appBar = AppBarTheme(centerTitle: false, titleSpacing: 0);

class GioThanhLeApp extends StatelessWidget {
  const GioThanhLeApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF8B1E3F);
    return MaterialApp(
      title: 'Giờ Thánh Lễ',
      navigatorKey: Notifications.navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: seed,
        useMaterial3: true,
        appBarTheme: _appBar,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: seed,
        brightness: Brightness.dark,
        useMaterial3: true,
        appBarTheme: _appBar,
      ),
      home: const ParishListScreen(),
    );
  }
}
