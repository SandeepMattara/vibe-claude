import 'package:flutter/material.dart';

/// Bảng màu lấy từ app Sắp Tết. Màn hình lấy màu qua `context.palette`
/// hoặc ColorScheme (đã map sẵn trong app_theme.dart), không hardcode mã màu.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.brightness,
    required this.bg,
    required this.bgAlt,
    required this.surface,
    required this.surfaceWarm,
    required this.primary,
    required this.primaryBright,
    required this.primaryDeep,
    required this.primaryDark,
    required this.onPrimary,
    required this.ink,
    required this.inkSoft,
    required this.inkMuted,
    required this.line,
    required this.lineStrong,
    required this.good,
    required this.bad,
  });

  final Brightness brightness;
  final Color bg, bgAlt, surface, surfaceWarm;

  /// primary: màu thương hiệu (nút, chấm màu); primaryDark: chữ/biểu tượng nhấn
  /// đọc rõ trên nền; onPrimary: chữ trên nền primary.
  final Color primary, primaryBright, primaryDeep, primaryDark, onPrimary;
  final Color ink, inkSoft, inkMuted;
  final Color line, lineStrong;
  final Color good, bad;

  bool get isDark => brightness == Brightness.dark;

  /// Sáng: tông vàng, chữ đen.
  static const light = AppPalette(
    brightness: Brightness.light,
    bg: Color(0xFFFFFBEA),
    bgAlt: Color(0xFFFFF4CC),
    surface: Color(0xFFFFFFFF),
    surfaceWarm: Color(0xFFFFF8DC),
    primary: Color(0xFFF5B400),
    primaryBright: Color(0xFFFFD23F),
    primaryDeep: Color(0xFFD98E04),
    primaryDark: Color(0xFF9A5B00),
    onPrimary: Color(0xFF3A2500),
    ink: Color(0xFF2B1D0A),
    inkSoft: Color(0xFF6B5A3C),
    inkMuted: Color(0xFF9A8A6A),
    line: Color(0xFFEFDDA6),
    lineStrong: Color(0xFFDDBF6A),
    good: Color(0xFF2E7D32),
    bad: Color(0xFFB3261E),
  );

  /// Tối: tông xanh đen, chữ trắng.
  static const dark = AppPalette(
    brightness: Brightness.dark,
    bg: Color(0xFF0B1424),
    bgAlt: Color(0xFF0F1B30),
    surface: Color(0xFF14233D),
    surfaceWarm: Color(0xFF1A2C4A),
    primary: Color(0xFF4F8DF7),
    primaryBright: Color(0xFF7EAEFF),
    primaryDeep: Color(0xFF2F6BD6),
    primaryDark: Color(0xFF9CC2FF),
    onPrimary: Color(0xFFFFFFFF),
    ink: Color(0xFFF4F7FC),
    inkSoft: Color(0xFFC3CEE0),
    inkMuted: Color(0xFF8394B0),
    line: Color(0xFF243655),
    lineStrong: Color(0xFF34507C),
    good: Color(0xFF66BB6A),
    bad: Color(0xFFFF6B5E),
  );

  static const pink = AppPalette(
    brightness: Brightness.light,
    bg: Color(0xFFFFF5F8),
    bgAlt: Color(0xFFFFE4EE),
    surface: Color(0xFFFFFFFF),
    surfaceWarm: Color(0xFFFFF0F5),
    primary: Color(0xFFE91E63),
    primaryBright: Color(0xFFF06292),
    primaryDeep: Color(0xFFC2185B),
    primaryDark: Color(0xFFAD1457),
    onPrimary: Color(0xFF1A0610),
    ink: Color(0xFF2A0F1A),
    inkSoft: Color(0xFF6B3A4E),
    inkMuted: Color(0xFF9E7385),
    line: Color(0xFFF8D3E1),
    lineStrong: Color(0xFFEFA6C2),
    good: Color(0xFF2E7D32),
    bad: Color(0xFFB3261E),
  );

  static const red = AppPalette(
    brightness: Brightness.dark,
    bg: Color(0xFF1E0708),
    bgAlt: Color(0xFF2A0B0D),
    surface: Color(0xFF3A1013),
    surfaceWarm: Color(0xFF4A1519),
    primary: Color(0xFFC62828),
    primaryBright: Color(0xFFEF5350),
    primaryDeep: Color(0xFF8E0000),
    primaryDark: Color(0xFFFF8A80),
    onPrimary: Color(0xFFFFFFFF),
    ink: Color(0xFFFFF5F5),
    inkSoft: Color(0xFFEBC6C6),
    inkMuted: Color(0xFFB98585),
    line: Color(0xFF5A1D21),
    lineStrong: Color(0xFF7E2A30),
    good: Color(0xFF81C784),
    bad: Color(0xFFFFB4A8),
  );

  static const purple = AppPalette(
    brightness: Brightness.dark,
    bg: Color(0xFF140B24),
    bgAlt: Color(0xFF1C1030),
    surface: Color(0xFF26173F),
    surfaceWarm: Color(0xFF30204F),
    primary: Color(0xFF8E5CF7),
    primaryBright: Color(0xFFB39DFF),
    primaryDeep: Color(0xFF6A3BD6),
    primaryDark: Color(0xFFCDB8FF),
    onPrimary: Color(0xFFFFFFFF),
    ink: Color(0xFFF7F3FF),
    inkSoft: Color(0xFFD3C8EC),
    inkMuted: Color(0xFF9A8BBC),
    line: Color(0xFF3A2A5C),
    lineStrong: Color(0xFF54407F),
    good: Color(0xFF66BB6A),
    bad: Color(0xFFFF6B5E),
  );

  static const green = AppPalette(
    brightness: Brightness.light,
    bg: Color(0xFFF3FBF4),
    bgAlt: Color(0xFFDFF3E3),
    surface: Color(0xFFFFFFFF),
    surfaceWarm: Color(0xFFECF8EE),
    primary: Color(0xFF43A047),
    primaryBright: Color(0xFF66BB6A),
    primaryDeep: Color(0xFF2E7D32),
    primaryDark: Color(0xFF1B5E20),
    onPrimary: Color(0xFF0B1F0D),
    ink: Color(0xFF13261A),
    inkSoft: Color(0xFF3F5B47),
    inkMuted: Color(0xFF7A9482),
    line: Color(0xFFCDE8D3),
    lineStrong: Color(0xFF9FD3AA),
    good: Color(0xFF2E7D32),
    bad: Color(0xFFB3261E),
  );

  static const skyBlue = AppPalette(
    brightness: Brightness.light,
    bg: Color(0xFFEFF8FF),
    bgAlt: Color(0xFFD6EFFF),
    surface: Color(0xFFFFFFFF),
    surfaceWarm: Color(0xFFE5F4FF),
    primary: Color(0xFF29B6F6),
    primaryBright: Color(0xFF73D4FA),
    primaryDeep: Color(0xFF039BE5),
    primaryDark: Color(0xFF0277BD),
    onPrimary: Color(0xFF001B30),
    ink: Color(0xFF012B45),
    inkSoft: Color(0xFF2E5F7A),
    inkMuted: Color(0xFF7AAABB),
    line: Color(0xFFBCDEEF),
    lineStrong: Color(0xFF7DC3E8),
    good: Color(0xFF2E7D32),
    bad: Color(0xFFB3261E),
  );

  static const teal = AppPalette(
    brightness: Brightness.light,
    bg: Color(0xFFEDFFFE),
    bgAlt: Color(0xFFCCFAF7),
    surface: Color(0xFFFFFFFF),
    surfaceWarm: Color(0xFFDEFBF8),
    primary: Color(0xFF43E8D8),
    primaryBright: Color(0xFF9FF5EC),
    primaryDeep: Color(0xFF00C4B4),
    primaryDark: Color(0xFF007A6E),
    onPrimary: Color(0xFF001B18),
    ink: Color(0xFF001B18),
    inkSoft: Color(0xFF1D5B56),
    inkMuted: Color(0xFF5AABA5),
    line: Color(0xFFB8F0EB),
    lineStrong: Color(0xFF7CE8DF),
    good: Color(0xFF2E7D32),
    bad: Color(0xFFB3261E),
  );

  static const blush = AppPalette(
    brightness: Brightness.light,
    bg: Color(0xFFFFF8FA),
    bgAlt: Color(0xFFFFEEF3),
    surface: Color(0xFFFFFFFF),
    surfaceWarm: Color(0xFFFFF4F7),
    primary: Color(0xFFF8BBD0),
    primaryBright: Color(0xFFFCD9E5),
    primaryDeep: Color(0xFFF48FB1),
    primaryDark: Color(0xFFC2185B),
    onPrimary: Color(0xFF3B1424),
    ink: Color(0xFF2E1A22),
    inkSoft: Color(0xFF7A5463),
    inkMuted: Color(0xFFA88796),
    line: Color(0xFFFBDDE7),
    lineStrong: Color(0xFFF5B8CC),
    good: Color(0xFF2E7D32),
    bad: Color(0xFFC62828),
  );

  @override
  AppPalette copyWith() => this;

  /// Đổi theme là thay hẳn bảng màu, không cần nội suy từng màu.
  @override
  AppPalette lerp(AppPalette? other, double t) =>
      other == null || t < .5 ? this : other;
}

/// Các lựa chọn giao diện trong Cài đặt (giống Sắp Tết).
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

  static AppThemeChoice fromName(String? name) =>
      values.firstWhere((c) => c.name == name, orElse: () => system);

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

extension PaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}
