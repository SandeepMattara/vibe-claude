import 'package:flutter/material.dart';

import '../../../core/theme/app_text.dart';
import 'khai_but_data.dart';

// Kiểu giấy / kiểu chữ / màu mực của thiệp khai bút.
// Kiểu đầu tiên của mỗi nhóm là bản gốc của web (nền /khai-but-bg.webp, chữ Playfair
// Display nghiêng, màu #FEF9C3); các kiểu còn lại là lựa chọn thêm của app.
// Màu ở đây thuộc về hình minh hoạ (tờ giấy, mực) nên không lấy từ AppColors.

class PaperStyle {
  const PaperStyle({
    required this.id,
    required this.name,
    this.image,
    this.gradient,
    this.frame,
    required this.title,
    required this.date,
    required this.footer,
    required this.sealFill,
    required this.sealBorder,
    required this.defaultInk,
    required this.sidePadding,
  });

  final String id;
  final String name;

  /// Ảnh nền (kéo giãn 100% × 100% như web) hoặc [gradient] tự vẽ.
  final String? image;
  final List<Color>? gradient;

  /// Màu khung viền bên trong (giấy tự vẽ).
  final Color? frame;
  final Color title;
  final Color date;
  final Color footer;
  final Color sealFill;
  final Color sealBorder;
  final String defaultInk;

  /// Lề trái/phải theo tỉ lệ bề rộng thiệp (nền gốc có hai dải gấm vàng hai bên).
  final double sidePadding;

  static const all = [
    PaperStyle(
      id: 'lien_do',
      name: 'Liễn đỏ hoa mai',
      image: 'assets/khai_but/khai-but-bg.webp',
      title: Color(0xFFEAB308),
      date: Color(0x99FEF08A),
      footer: Color(0xFFFACC15),
      sealFill: Color(0x66450A0A),
      sealBorder: Color(0x80EAB308),
      defaultInk: 'kem',
      sidePadding: .15,
    ),
    PaperStyle(
      id: 'giay_do',
      name: 'Giấy dó',
      gradient: [Color(0xFFF8EFD7), Color(0xFFEAD9B0)],
      frame: Color(0xFF9A6B2F),
      title: Color(0xFF8B1D1D),
      date: Color(0xFF8A6A3A),
      footer: Color(0xFF8B1D1D),
      sealFill: Color(0x33B8860B),
      sealBorder: Color(0x998B1D1D),
      defaultInk: 'muc',
      sidePadding: .11,
    ),
    PaperStyle(
      id: 'giay_dieu',
      name: 'Giấy điều',
      gradient: [Color(0xFFC62828), Color(0xFF8E1414)],
      frame: Color(0xFFEAB308),
      title: Color(0xFFEAB308),
      date: Color(0x99FEF08A),
      footer: Color(0xFFFACC15),
      sealFill: Color(0x66450A0A),
      sealBorder: Color(0x80EAB308),
      defaultInk: 'kim',
      sidePadding: .11,
    ),
    PaperStyle(
      id: 'lua_vang',
      name: 'Lụa vàng',
      gradient: [Color(0xFFFFE9A6), Color(0xFFF5B400)],
      frame: Color(0xFF9B1C1C),
      title: Color(0xFF8B1D1D),
      date: Color(0xFF7A4A00),
      footer: Color(0xFF8B1D1D),
      sealFill: Color(0x33FFFFFF),
      sealBorder: Color(0x999B1C1C),
      defaultInk: 'son',
      sidePadding: .11,
    ),
  ];

  static PaperStyle byId(String id) => all.firstWhere((p) => p.id == id, orElse: () => all.first);
}

class InkStyle {
  const InkStyle(this.id, this.name, this.color);

  final String id;
  final String name;
  final Color color;

  static const all = [
    InkStyle('kem', 'Vàng kem', Color(0xFFFEF9C3)),
    InkStyle('kim', 'Kim nhũ', Color(0xFFFACC15)),
    InkStyle('trang', 'Trắng', Color(0xFFFFFFFF)),
    InkStyle('muc', 'Mực tàu', Color(0xFF2B1D0A)),
    InkStyle('son', 'Đỏ son', Color(0xFF9B1C1C)),
  ];

  static InkStyle byId(String id) => all.firstWhere((p) => p.id == id, orElse: () => all.first);
}

class FontChoice {
  const FontChoice(this.id, this.name, this.scale, [this.family]);

  final String id;
  final String name;

  /// Hệ số cỡ chữ để các phông trông cân nhau.
  final double scale;

  /// Phông nạp từ asset; `null` = Playfair Display nghiêng của web.
  final String? family;

  TextStyle style({required double size, required Color color, double height = 1.55}) {
    final shadows = [Shadow(color: Colors.black.withValues(alpha: .18), blurRadius: size * .12, offset: Offset(0, size * .05))];
    if (family == null) {
      return AppText.serif(size: size, weight: FontWeight.w400, color: color, height: height, style: FontStyle.italic)
          .copyWith(letterSpacing: size * .05, shadows: shadows);
    }
    return TextStyle(fontFamily: family, fontSize: size * scale, color: color, height: height, shadows: shadows);
  }

  static const all = [
    FontChoice('playfair', 'Playfair nghiêng', 1),
    FontChoice('dancing', 'Dancing Script', 1.22, KhaiButFonts.dancing),
    FontChoice('charm', 'Charm', 1.12, KhaiButFonts.charm),
    FontChoice('pattaya', 'Pattaya', 1.02, KhaiButFonts.pattaya),
  ];

  static FontChoice byId(String id) => all.firstWhere((p) => p.id == id, orElse: () => all.first);
}
