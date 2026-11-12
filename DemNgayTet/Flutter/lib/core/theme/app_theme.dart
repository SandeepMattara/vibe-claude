import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_text.dart';

abstract final class AppTheme {
  /// Theme dựng từ bảng màu đang dùng ([AppColors.current]).
  static ThemeData get current {
    final dark = AppColors.isDark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: dark ? Brightness.dark : Brightness.light,
    ).copyWith(
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      secondary: AppColors.primaryDeep,
      onSecondary: AppColors.onPrimary,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      error: AppColors.bad,
      outline: AppColors.lineStrong,
      outlineVariant: AppColors.line,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: dark ? Brightness.dark : Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.bg,
      textTheme: GoogleFonts.quicksandTextTheme(ThemeData(brightness: dark ? Brightness.dark : Brightness.light).textTheme).apply(
        bodyColor: AppColors.ink,
        displayColor: AppColors.ink,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.bg,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: AppText.serif(size: 20),
      ),
      dividerTheme: DividerThemeData(color: AppColors.line, thickness: 1, space: 1),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primaryBright,
        surfaceTintColor: Colors.transparent,
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => AppText.sans(
            size: 11.5,
            weight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w600,
            color: s.contains(WidgetState.selected) ? AppColors.ink : AppColors.inkSoft,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? AppColors.onPrimary : AppColors.inkSoft,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primaryBright,
        selectedIconTheme: IconThemeData(color: AppColors.onPrimary),
        unselectedIconTheme: IconThemeData(color: AppColors.inkSoft),
        selectedLabelTextStyle: AppText.sans(size: 12, weight: FontWeight.w700),
        unselectedLabelTextStyle: AppText.sans(size: 12, weight: FontWeight.w600, color: AppColors.inkSoft),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        // bgAlt có tint màu theme → chữ ink luôn tương phản tốt, không dùng trắng thuần
        fillColor: AppColors.bgAlt,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.primaryDeep, width: 1.6),
        ),
        labelStyle: AppText.sans(size: 14, color: AppColors.inkSoft),
        hintStyle: AppText.sans(size: 14, color: AppColors.inkMuted),
        // Đảm bảo chữ gõ luôn dùng màu ink, không phụ thuộc M3 tonal derive
        suffixStyle: TextStyle(color: AppColors.ink),
        prefixStyle: TextStyle(color: AppColors.ink),
        counterStyle: TextStyle(color: AppColors.inkSoft),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.primaryDeep,
        selectionColor: AppColors.primaryBright.withValues(alpha: 0.4),
        selectionHandleColor: AppColors.primaryDeep,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: AppText.sans(size: 14, color: AppColors.bg),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: AppColors.primaryDeep),
      splashFactory: InkSparkle.splashFactory,
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: AppColors.surface, surfaceTintColor: Colors.transparent),
      dialogTheme: DialogThemeData(backgroundColor: AppColors.surface, surfaceTintColor: Colors.transparent),
      cardTheme: CardThemeData(color: AppColors.surface, surfaceTintColor: Colors.transparent),
    );
  }
}
