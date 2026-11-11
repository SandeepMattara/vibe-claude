import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Kiểu chữ: Playfair Display cho tiêu đề, Quicksand cho nội dung (giống web).
abstract final class AppText {
  static TextStyle serif({
    double size = 24,
    FontWeight weight = FontWeight.w700,
    Color? color,
    double height = 1.2,
    FontStyle? style,
  }) =>
      GoogleFonts.playfairDisplay(
        fontSize: size,
        fontWeight: weight,
        color: color ?? AppColors.ink,
        height: height,
        fontStyle: style,
      );

  static TextStyle sans({
    double size = 15,
    FontWeight weight = FontWeight.w500,
    Color? color,
    double height = 1.5,
    double? spacing,
  }) =>
      GoogleFonts.quicksand(
        fontSize: size,
        fontWeight: weight,
        color: color ?? AppColors.ink,
        height: height,
        letterSpacing: spacing,
      );

  static TextStyle get display => serif(size: 34, height: 1.1);
  static TextStyle get h1 => serif(size: 28);
  static TextStyle get h2 => serif(size: 22);
  static TextStyle get h3 => serif(size: 18);
  static TextStyle get body => sans(color: AppColors.inkSoft);
  static TextStyle get bodyStrong => sans(weight: FontWeight.w700);
  static TextStyle get caption => sans(size: 12.5, color: AppColors.inkMuted);

  /// Nhãn nhỏ viết hoa giãn chữ ("MANG TẾT ĐẾN GẦN HƠN").
  static TextStyle get eyebrow => sans(
        size: 11.5,
        weight: FontWeight.w700,
        color: AppColors.primaryDark,
        spacing: 2.2,
        height: 1.3,
      );
}
