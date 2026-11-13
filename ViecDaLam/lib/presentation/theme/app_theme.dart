import 'package:flutter/material.dart';

import 'app_palette.dart';

/// ThemeData dựng từ một bảng màu. Map vào ColorScheme để widget Material
/// (TextField, Switch, SegmentedButton, NavigationBar...) tự lấy đúng màu:
/// - primary = primaryDark: chữ/viền nhấn luôn đọc rõ trên nền.
/// - primaryContainer = primary: màu thương hiệu cho FAB, nút "+".
/// - secondaryContainer = primaryBright: nền mục đang chọn.
ThemeData buildAppTheme(AppPalette p) {
  final brightness = p.brightness;
  final onAccent = p.isDark ? p.bg : Colors.white;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: p.primary,
        brightness: brightness,
      ).copyWith(
        primary: p.primaryDark,
        onPrimary: onAccent,
        primaryContainer: p.primary,
        onPrimaryContainer: p.onPrimary,
        secondary: p.primaryDeep,
        onSecondary: p.onPrimary,
        secondaryContainer: p.primaryBright,
        onSecondaryContainer: p.onPrimary,
        tertiary: p.primaryDeep,
        surface: p.surface,
        onSurface: p.ink,
        onSurfaceVariant: p.inkSoft,
        surfaceContainerLowest: p.surface,
        surfaceContainerLow: p.surfaceWarm,
        surfaceContainer: p.surfaceWarm,
        surfaceContainerHigh: p.bgAlt,
        surfaceContainerHighest: p.bgAlt,
        outline: p.lineStrong,
        outlineVariant: p.line,
        error: p.bad,
        surfaceTint: Colors.transparent,
      );

  final base = ThemeData(brightness: brightness, useMaterial3: true);
  final radius = BorderRadius.circular(12);

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    extensions: [p],
    scaffoldBackgroundColor: p.bg,
    textTheme: base.textTheme.apply(bodyColor: p.ink, displayColor: p.ink),
    iconTheme: IconThemeData(color: p.inkSoft),
    appBarTheme: AppBarTheme(
      backgroundColor: p.bg,
      foregroundColor: p.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      centerTitle: false,
    ),
    dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      indicatorColor: p.primaryBright,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? p.ink : p.inkSoft,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? p.onPrimary : p.inkSoft,
        ),
      ),
    ),
    // Ô nhập: nền bgAlt có ánh màu theme, label inkSoft, viền đậm khi focus.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.bgAlt,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: p.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: p.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: p.primaryDeep, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: p.bad),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: p.bad, width: 1.6),
      ),
      labelStyle: TextStyle(color: p.inkSoft),
      floatingLabelStyle: WidgetStateTextStyle.resolveWith(
        (s) => TextStyle(
          color: s.contains(WidgetState.error)
              ? p.bad
              : s.contains(WidgetState.focused)
              ? p.primaryDark
              : p.inkSoft,
        ),
      ),
      hintStyle: TextStyle(color: p.inkMuted),
      suffixStyle: TextStyle(color: p.ink),
      prefixStyle: TextStyle(color: p.ink),
      helperStyle: TextStyle(color: p.inkSoft),
      errorStyle: TextStyle(color: p.bad),
      counterStyle: TextStyle(color: p.inkSoft),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.primaryDeep,
      selectionColor: p.primaryBright.withValues(alpha: 0.4),
      selectionHandleColor: p.primaryDeep,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        disabledBackgroundColor: p.line,
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.primaryDark,
        side: BorderSide(color: p.lineStrong),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: p.primaryDark),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.primary,
      foregroundColor: p.onPrimary,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.onPrimary : p.inkMuted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.primary : p.bgAlt,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.primary : p.lineStrong,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.surface,
      selectedColor: p.primaryBright,
      checkmarkColor: p.onPrimary,
      labelStyle: TextStyle(color: p.ink),
      side: BorderSide(color: p.line),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.ink,
      contentTextStyle: TextStyle(color: p.bg, fontSize: 15),
      actionTextColor: p.isDark ? p.primaryDeep : p.primaryBright,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primaryDeep),
    listTileTheme: ListTileThemeData(
      minVerticalPadding: 12,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      iconColor: p.primaryDark,
      textColor: p.ink,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
    ),
    timePickerTheme: TimePickerThemeData(backgroundColor: p.surface),
  );
}
