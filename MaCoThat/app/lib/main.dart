import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ads.dart';
import 'audio.dart';
import 'screens/library_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kAdsEnabled) MobileAds.instance.initialize();
  await AudioController.init();
  runApp(const MaCoThatApp());
}

// Cùng tông với app Giờ Thánh Lễ; tiêu đề căn trái cả trên iOS.
const _seed = Color(0xFF8B1E3F);
const _appBar = AppBarTheme(centerTitle: false, titleSpacing: 0);

class MaCoThatApp extends StatelessWidget {
  const MaCoThatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ma Có Thật',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: _seed,
        useMaterial3: true,
        appBarTheme: _appBar,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: _seed,
        brightness: Brightness.dark,
        useMaterial3: true,
        appBarTheme: _appBar,
      ),
      home: const LibraryScreen(),
    );
  }
}
