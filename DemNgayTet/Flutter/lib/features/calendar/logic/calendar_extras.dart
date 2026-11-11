// PHẦN MỞ RỘNG CỦA APP — web locdaunam.com (chunk `06jd4bw7lrz9v.js`) chỉ tính
// ngày âm, can chi ngày/năm và tiết khí. Can chi tháng, can chi giờ và giờ hoàng
// đạo dưới đây dùng quy tắc lịch pháp truyền thống (bảng của Hồ Ngọc Đức), tính
// thuần từ số ngày Julius nên không cần dữ liệu ngoài.
import 'viet_calendar.dart';

/// Một giờ âm (canh 2 tiếng) trong ngày.
class LunarHour {
  const LunarHour({required this.chiIndex, required this.canChi, required this.range, required this.auspicious});

  final int chiIndex;
  final String canChi;

  /// Khoảng giờ dương, ví dụ "23–1h".
  final String range;

  /// `true` = giờ hoàng đạo, `false` = giờ hắc đạo.
  final bool auspicious;

  String get chi => VietCalendar.chi[chiIndex];
}

abstract final class CalendarExtras {
  /// Bảng giờ hoàng đạo theo chi của ngày (Tý/Ngọ, Sửu/Mùi, Dần/Thân, Mão/Dậu,
  /// Thìn/Tuất, Tỵ/Hợi); mỗi ký tự ứng một giờ từ Tý đến Hợi.
  static const _hoangDao = [
    '110100101100',
    '001101001011',
    '110011010010',
    '101100110100',
    '001011001101',
    '010010110011',
  ];

  static const weekdays = ['Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy', 'Chủ Nhật'];

  /// Thứ trong tuần theo cách ghi `vi-VN` của web.
  static String weekdayName(DateTime d) => weekdays[d.weekday - 1];

  /// Tên tháng âm: 1 → "Giêng", 12 → "Chạp" (cách gọi web dùng ở trang Tết).
  static String lunarMonthName(int month) => switch (month) { 1 => 'Giêng', 12 => 'Chạp', _ => '$month' };

  /// Can chi tháng âm. Tháng Giêng luôn là tháng Dần; can suy từ can năm
  /// (năm Giáp/Kỷ khởi Bính Dần…). Tháng nhuận gọi theo tháng trước nó.
  static String monthCanChi(int lunarMonth, int lunarYear) {
    final c = (lunarYear * 12 + lunarMonth + 3) % 10;
    final z = (lunarMonth + 1) % 12;
    return '${VietCalendar.can[c]} ${VietCalendar.chi[z]}';
  }

  static String _range(int chiIndex) {
    final start = (chiIndex * 2 + 23) % 24;
    return '$start–${(start + 2) % 24}h';
  }

  /// 12 giờ âm của ngày [jd] kèm can chi và hoàng đạo/hắc đạo.
  static List<LunarHour> hours(int jd) {
    final row = _hoangDao[((jd + 1) % 12) % 6];
    final canTy = ((jd - 1) * 2) % 10; // can của giờ Tý ("ngày Giáp, Kỷ khởi Giáp Tý")
    return List.generate(12, (i) {
      return LunarHour(
        chiIndex: i,
        canChi: '${VietCalendar.can[(canTy + i) % 10]} ${VietCalendar.chi[i]}',
        range: _range(i),
        auspicious: row[i] == '1',
      );
    });
  }

  static List<LunarHour> auspiciousHours(int jd) => hours(jd).where((h) => h.auspicious).toList();
}
