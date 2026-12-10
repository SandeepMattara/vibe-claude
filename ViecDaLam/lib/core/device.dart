import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:flutter/services.dart';

/// Gọi phần native iOS (AppDelegate.swift). Nền tảng khác trả giá trị an toàn.
class Device {
  static const _channel = MethodChannel('viec_cua_toi/device');
  static bool? _hasCamera;

  /// Simulator không có camera -> false.
  static Future<bool> hasCamera() async {
    if (kIsWeb || !Platform.isIOS) return true;
    try {
      return _hasCamera ??=
          await _channel.invokeMethod<bool>('hasCamera') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> openSettings() async {
    if (kIsWeb || !Platform.isIOS) return;
    try {
      await _channel.invokeMethod<void>('openSettings');
    } on PlatformException {
      // bỏ qua
    } on MissingPluginException {
      // bỏ qua
    }
  }
}
