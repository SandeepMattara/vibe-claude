// Port phần form của trang /tu-vi-2026 — chunk `2cuyolz085aov.js` (module 87994, hàm `E`).
// Thuần Dart, không import Flutter.

const tuVi2026Year = 2026;
const tuViMinBirthYear = 1900;
const tuViMaxBirthYear = 2026;
const tuViMaxNameLength = 100;

/// Thông báo lỗi nguyên văn của web.
const tuViInvalidInputMessage = 'Nhập tên và năm sinh từ 1900 đến 2026.';
const tuViInvalidResultMessage = 'Luận giải chưa hợp lệ. Vui lòng thử lại.';
const tuViLoadFailedMessage = 'Chưa tải được luận giải. Vui lòng thử lại.';

const tuViCan = ['Giáp', 'Ất', 'Bính', 'Đinh', 'Mậu', 'Kỷ', 'Canh', 'Tân', 'Nhâm', 'Quý'];
const tuViChi = ['Tý', 'Sửu', 'Dần', 'Mão', 'Thìn', 'Tỵ', 'Ngọ', 'Mùi', 'Thân', 'Dậu', 'Tuất', 'Hợi'];

/// Kiểm tra form như web: tên không rỗng, tối đa 100 ký tự; năm là số nguyên 1900..2026.
/// Trả về năm sinh nếu hợp lệ, null nếu không.
int? tuViValidate(String name, String yearText) {
  final trimmed = name.trim();
  // JS: Number("") = 0, Number("19x5") = NaN → đều không qua được Number.isInteger/khoảng năm.
  final year = int.tryParse(yearText.trim());
  if (trimmed.isEmpty || trimmed.length > tuViMaxNameLength) return null;
  if (year == null || year < tuViMinBirthYear || year > tuViMaxBirthYear) return null;
  return year;
}

/// Can chi năm sinh, ví dụ 1995 → "Ất Hợi". Web: `can[(y-4)%10] + " " + chi[(y-4)%12]`.
String tuViCanChi(int year) => '${tuViCan[(year - 4) % 10]} ${tuViChi[(year - 4) % 12]}';

/// Con giáp (địa chi) của năm sinh — khoá tra `predictions.json`.
String tuViChiOf(int year) => tuViChi[(year - 4) % 12];

/// Tuổi âm trong năm 2026. Web: `2026 - year + 1`.
int tuViLunarAge(int year) => tuVi2026Year - year + 1;
