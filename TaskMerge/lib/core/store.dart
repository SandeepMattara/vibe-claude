import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Kho lưu trên máy: Keychain (iOS/macOS), Keystore (Android),
/// Credential Locker (Windows). Mật khẩu và token chỉ nằm ở đây.
class Store {
  Store._();

  static const _storage = FlutterSecureStorage(
    // Không cần entitlement keychain-access-groups khi chạy bản tự ký.
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );

  static Future<Map<String, dynamic>> readJson(String key) async {
    try {
      final raw = await _storage.read(key: key);
      if (raw == null || raw.isEmpty) return {};
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : {};
    } catch (_) {
      return {};
    }
  }

  static Future<void> writeJson(String key, Map<String, dynamic> value) async {
    try {
      await _storage.write(key: key, value: jsonEncode(value));
    } catch (_) {}
  }

  static Future<void> delete(String key) async {
    try {
      await _storage.delete(key: key);
    } catch (_) {}
  }
}
