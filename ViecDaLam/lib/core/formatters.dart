import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'day_calendar.dart';

final NumberFormat _thousands = NumberFormat.decimalPattern('vi_VN');

/// 150000 -> "150.000 ₫"
String formatMoney(int value) => '${_thousands.format(value)} ₫';

/// 150000 -> "150.000" (dùng trong ô nhập).
String formatThousands(int value) => _thousands.format(value);

/// Giờ luôn hiển thị theo GMT+7, không theo múi giờ của máy.
String formatTime(DateTime t) =>
    DateFormat('HH:mm', 'vi_VN').format(vnWallClock(t));

String formatDateTime(DateTime t) =>
    DateFormat('HH:mm, dd/MM/yyyy', 'vi_VN').format(vnWallClock(t));

/// Ngày (civil date từ [DayCalendar.dateOf]) dạng dd/MM/yyyy.
String formatDate(DateTime date) =>
    DateFormat('dd/MM/yyyy', 'vi_VN').format(date);

/// Lấy số nguyên từ chuỗi đã có dấu chấm; rỗng -> null.
int? parseMoney(String text) {
  final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;
  return int.tryParse(digits);
}

/// Ô nhập tiền: chỉ nhận chữ số, tự chèn dấu chấm hàng nghìn.
class ThousandsInputFormatter extends TextInputFormatter {
  static const _maxDigits = 13; // tránh tràn int và số vô lý

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    digits = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (digits.length > _maxDigits) return oldValue;
    if (digits.isEmpty) return const TextEditingValue();
    final text = formatThousands(int.parse(digits));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
