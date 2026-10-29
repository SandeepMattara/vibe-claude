import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:hros_app_commonwidgets/common/base_services/bypassSSL/config_http.dart';
import 'package:hros_app_commonwidgets/global_data.dart' as common;
import 'package:messaging_package/firebase_options.dart';

import 'dual_login_page.dart';
import 'tenant_session.dart';

/// App cá nhân quản lý 2 tenant BlazeUp cùng lúc.
/// Chạy: flutter run [--dart-define=DUAL_HOST=...]
class DualApp {
  static late final List<TenantSession> sessions;

  static List<TenantSession> get loggedIn =>
      sessions.where((s) => s.isLoggedIn).toList();

  static Future<void> logoutAll() async {
    for (final s in sessions) {
      await s.logout();
    }
  }
}

Future<void> main() async {
  HttpOverrides.global = MyHttpOverrides();
  WidgetsFlutterBinding.ensureInitialized();
  final platform = common.CommonWidgetGlobalSetPlatform();
  // Một số service trong lib cty dùng FirebaseAuth/Messaging → cần init.
  // Dùng options có sẵn trong messaging-lib (không cần google-services.json).
  try {
    await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform);
  } catch (_) {}
  DualApp.sessions = [TenantSession(0, platform), TenantSession(1, platform)];
  await Future.wait(DualApp.sessions.map((s) => s.restore()));
  runApp(MaterialApp(
    title: 'BlazeUp Dual',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: Colors.deepOrange, useMaterial3: true),
    home: const DualLoginPage(),
  ));
}
