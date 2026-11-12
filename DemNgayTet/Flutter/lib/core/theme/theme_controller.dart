import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_colors.dart';

/// Các lựa chọn giao diện trong Cài đặt.
enum AppThemeChoice {
  system('Theo hệ thống'),
  light('Sáng'),
  dark('Tối'),
  pink('Hồng đậm'),
  blush('Hồng nhạt'),
  red('Đỏ'),
  purple('Tím'),
  green('Xanh lá'),
  skyBlue('Xanh dương'),
  teal('Xanh ngọc');

  const AppThemeChoice(this.label);
  final String label;

  /// Các màu tuỳ chọn hiện ở hàng chấm màu.
  static const custom = [blush, pink, red, purple, green, skyBlue, teal];

  /// Bảng màu ứng với lựa chọn; [platformDark] chỉ dùng cho [system].
  AppPalette palette({required bool platformDark}) => switch (this) {
        system => platformDark ? AppPalette.dark : AppPalette.light,
        light => AppPalette.light,
        dark => AppPalette.dark,
        pink => AppPalette.pink,
        blush => AppPalette.blush,
        red => AppPalette.red,
        purple => AppPalette.purple,
        green => AppPalette.green,
        skyBlue => AppPalette.skyBlue,
        teal => AppPalette.teal,
      };
}

/// Lựa chọn giao diện của người dùng, lưu cục bộ.
abstract final class ThemeController {
  static const _key = 'settings.theme';
  static final choice = ValueNotifier<AppThemeChoice>(AppThemeChoice.system);

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final v = prefs.getString(_key);
      choice.value = AppThemeChoice.values.firstWhere((c) => c.name == v, orElse: () => AppThemeChoice.system);
    } catch (_) {}
  }

  static Future<void> set(AppThemeChoice c) async {
    choice.value = c;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, c.name);
    } catch (_) {}
    // Widget màn hình chính đọc cùng key này; báo để vẽ lại theo màu mới.
    try {
      await _widgets.invokeMethod<void>('refresh');
    } catch (_) {}
  }

  static const _widgets = MethodChannel('dem_ngay_tet/widgets');
}
