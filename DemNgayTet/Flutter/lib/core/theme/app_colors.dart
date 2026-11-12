import 'package:flutter/material.dart';

/// Bảng màu của app, đổi theo theme:
/// - Sáng: tông VÀNG, chữ đen (web gốc dùng đỏ rượu `#8b1d1d`).
/// - Tối: tông XANH ĐEN, chữ trắng.
///
/// Mọi màn hình chỉ lấy màu từ đây — không hardcode mã màu trong feature.
/// Vì giá trị đổi theo theme nên KHÔNG dùng `AppColors.x` trong biểu thức `const`.
/// Khi đổi theme, `DemNgayTetApp` dựng lại toàn bộ cây widget.
class AppPalette {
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
    required this.tetRed,
    required this.good,
    required this.bad,
  });

  final Brightness brightness;
  final Color bg, bgAlt, surface, surfaceWarm;
  final Color primary, primaryBright, primaryDeep, primaryDark, onPrimary;
  final Color ink, inkSoft, inkMuted;
  final Color line, lineStrong;
  final Color tetRed, good, bad;

  static const light = AppPalette(
    brightness: Brightness.light,
    bg: Color(0xFFFFFBEA), // nền trang, kem ngả vàng
    bgAlt: Color(0xFFFFF4CC),
    surface: Color(0xFFFFFFFF),
    surfaceWarm: Color(0xFFFFF8DC),
    primary: Color(0xFFF5B400), // vàng chủ đạo
    primaryBright: Color(0xFFFFD23F),
    primaryDeep: Color(0xFFD98E04),
    primaryDark: Color(0xFF9A5B00), // chữ/biểu tượng nhấn trên nền sáng
    onPrimary: Color(0xFF3A2500),
    ink: Color(0xFF2B1D0A),
    inkSoft: Color(0xFF6B5A3C),
    inkMuted: Color(0xFF9A8A6A),
    line: Color(0xFFEFDDA6),
    lineStrong: Color(0xFFDDBF6A),
    tetRed: Color(0xFFB3261E),
    good: Color(0xFF2E7D32),
    bad: Color(0xFFB3261E),
  );

  static const dark = AppPalette(
    brightness: Brightness.dark,
    bg: Color(0xFF0B1424), // xanh đen
    bgAlt: Color(0xFF0F1B30),
    surface: Color(0xFF14233D),
    surfaceWarm: Color(0xFF1A2C4A),
    primary: Color(0xFF4F8DF7), // xanh nhấn
    primaryBright: Color(0xFF7EAEFF),
    primaryDeep: Color(0xFF2F6BD6),
    primaryDark: Color(0xFF9CC2FF), // chữ/biểu tượng nhấn trên nền tối
    onPrimary: Color(0xFFFFFFFF),
    ink: Color(0xFFF4F7FC), // chữ trắng
    inkSoft: Color(0xFFC3CEE0),
    inkMuted: Color(0xFF8394B0),
    line: Color(0xFF243655),
    lineStrong: Color(0xFF34507C),
    tetRed: Color(0xFFFF6B5E),
    good: Color(0xFF66BB6A),
    bad: Color(0xFFFF6B5E),
  );

  /// Hồng đậm, chữ đen (theo tông sáng).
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
    tetRed: Color(0xFFB3261E),
    good: Color(0xFF2E7D32),
    bad: Color(0xFFB3261E),
  );

  /// Đỏ đậm, chữ trắng (theo tông tối).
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
    tetRed: Color(0xFFFFB4A8),
    good: Color(0xFF81C784),
    bad: Color(0xFFFFB4A8),
  );

  /// Tím, chữ trắng (theo tông tối).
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
    tetRed: Color(0xFFFF6B5E),
    good: Color(0xFF66BB6A),
    bad: Color(0xFFFF6B5E),
  );

  /// Xanh lá, chữ đen (theo tông sáng).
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
    tetRed: Color(0xFFB3261E),
    good: Color(0xFF2E7D32),
    bad: Color(0xFFB3261E),
  );

  /// Xanh dương sáng (sky blue), chữ đen (theo tông sáng).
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
    tetRed: Color(0xFFB3261E),
    good: Color(0xFF2E7D32),
    bad: Color(0xFFB3261E),
  );

  /// Xanh ngọc sáng (#43E8D8), chữ đen (theo tông sáng).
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
    tetRed: Color(0xFFB3261E),
    good: Color(0xFF2E7D32),
    bad: Color(0xFFB3261E),
  );

  /// Hồng nhạt pastel, chữ đen (theo tông sáng).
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
    tetRed: Color(0xFFD81B60),
    good: Color(0xFF2E7D32),
    bad: Color(0xFFC62828),
  );
}

abstract final class AppColors {
  /// Bảng màu đang dùng — chỉ `DemNgayTetApp` gán lại khi đổi theme.
  static AppPalette current = AppPalette.light;

  static bool get isDark => current.brightness == Brightness.dark;

  static Color get bg => current.bg;
  static Color get bgAlt => current.bgAlt;
  static Color get surface => current.surface;
  static Color get surfaceWarm => current.surfaceWarm;
  static Color get primary => current.primary;
  static Color get primaryBright => current.primaryBright;
  static Color get primaryDeep => current.primaryDeep;
  static Color get primaryDark => current.primaryDark;
  static Color get onPrimary => current.onPrimary;
  static Color get ink => current.ink;
  static Color get inkSoft => current.inkSoft;
  static Color get inkMuted => current.inkMuted;
  static Color get line => current.line;
  static Color get lineStrong => current.lineStrong;
  static Color get tetRed => current.tetRed;
  static Color get good => current.good;
  static Color get bad => current.bad;

  /// Gradient hero (thay cho nền đỏ rượu của web): vàng ở theme sáng, xanh đen ở theme tối.
  static LinearGradient get heroGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark ? [surfaceWarm, surface, bg] : [primaryBright, primary, primaryDeep],
        stops: const [0, .55, 1],
      );

  /// Chữ trên nền hero: nâu đậm trên vàng, trắng trên xanh đen.
  static Color get onHero => isDark ? ink : onPrimary;
}
