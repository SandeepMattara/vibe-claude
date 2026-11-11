// Logic thuần của trang /khai-but-dau-nam (chunk gốc: 06wopigofsgd_.js, module 14702).

abstract final class KhaiButLogic {
  static const _weekdays = ['Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy', 'Chủ Nhật'];

  /// Giống `toLocaleDateString("vi-VN", {weekday:"long", year:"numeric", month:"long", day:"numeric"})`,
  /// ví dụ "Thứ Tư, 11 tháng 11, 2026".
  static String dateLine(DateTime d) => '${_weekdays[d.weekday - 1]}, ${d.day} tháng ${d.month}, ${d.year}';

  /// Web cắt nội dung bằng `value.slice(0, 300)`. Cắt theo ký tự (rune) để không làm
  /// vỡ chữ có dấu tổ hợp hay emoji.
  static String clamp(String text, int max) {
    final runes = text.runes;
    return runes.length <= max ? text : String.fromCharCodes(runes.take(max));
  }

  static int length(String text) => text.runes.length;

  /// Tên tệp ảnh xuất ra: `khai-but-xuan-<timestamp>.png`.
  static String fileName(DateTime now) => 'khai-but-xuan-${now.millisecondsSinceEpoch}.png';

  /// Cỡ chữ lời khai bút theo bề rộng thiệp. Web dùng text-xl → text-4xl theo màn hình;
  /// ở đây co theo độ dài để 300 ký tự vẫn nằm gọn trong thiệp.
  static double textScale(int length) {
    if (length <= 40) return .072;
    if (length <= 110) return .060;
    if (length <= 200) return .051;
    return .044;
  }
}
