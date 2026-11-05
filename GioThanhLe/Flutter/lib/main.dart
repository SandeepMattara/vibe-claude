import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ads.dart';
import 'screens/parish_list_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kAdsEnabled) MobileAds.instance.initialize();
  runApp(const GioThanhLeApp());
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
