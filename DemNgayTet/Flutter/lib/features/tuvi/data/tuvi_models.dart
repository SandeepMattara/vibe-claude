/// Kiểu dữ liệu nhập ngày sinh + vài hàm thuần đọc lá số (`/api/chart`).
/// Gốc: `getBirth`, `minimalPayload`, `normalize`, `MOBILE_PALACE_ORDER` trong app.js;
/// `birthDayLimit` trong birth-form.js.
library;

typedef Json = Map<String, dynamic>;

/// Thông tin sinh như biểu mẫu của web. Tên và nơi sinh chỉ để hiển thị, không gửi đi.
class BirthInput {
  const BirthInput({
    this.name = '',
    required this.day,
    required this.month,
    required this.year,
    required this.hour,
    required this.minute,
    this.gender = 'female',
    this.birthplace = '',
    this.calendar = 'solar',
    this.leapMonth = false,
    this.forecastDate,
  });

  final String name;
  final int day, month, year, hour, minute;

  /// `female` | `male`
  final String gender;
  final String birthplace;

  /// `solar` | `lunar`
  final String calendar;
  final bool leapMonth;

  /// `yyyy-MM-dd` — chỉ có khi tra vận hạn.
  final String? forecastDate;

  static const timezone = 'Asia/Ho_Chi_Minh';

  /// Đúng `minimalPayload` của web: chỉ các trường cần cho phép tính.
  Json toPayload() => {
        'calendar': calendar,
        'gender': gender,
        'year': year,
        'month': month,
        'day': day,
        'hour': hour,
        'minute': minute,
        'leapMonth': leapMonth,
        'timezone': timezone,
        if (forecastDate != null && forecastDate!.isNotEmpty) 'forecastDate': forecastDate,
      };

  Json toJson() => {...toPayload(), 'name': name, 'birthplace': birthplace}..remove('forecastDate');

  static BirthInput? fromJson(Object? raw) {
    if (raw is! Map) return null;
    int? n(String k) => raw[k] is num ? (raw[k] as num).toInt() : null;
    final d = n('day'), m = n('month'), y = n('year'), h = n('hour'), mi = n('minute');
    if (d == null || m == null || y == null || h == null || mi == null) return null;
    return BirthInput(
      name: '${raw['name'] ?? ''}',
      day: d,
      month: m,
      year: y,
      hour: h,
      minute: mi,
      gender: raw['gender'] == 'male' ? 'male' : 'female',
      birthplace: '${raw['birthplace'] ?? ''}',
      calendar: raw['calendar'] == 'lunar' ? 'lunar' : 'solar',
      leapMonth: raw['leapMonth'] == true,
      forecastDate: raw['forecastDate'] is String ? raw['forecastDate'] as String : null,
    );
  }

  BirthInput withForecast(String date) => BirthInput(
        name: name,
        day: day,
        month: month,
        year: year,
        hour: hour,
        minute: minute,
        gender: gender,
        birthplace: birthplace,
        calendar: calendar,
        leapMonth: leapMonth,
        forecastDate: date,
      );

  String get genderLabel => gender == 'male' ? 'Nam' : 'Nữ';

  /// Nhãn ngắn cho danh sách hồ sơ đã lưu.
  String get label {
    final who = name.trim().isEmpty ? 'Người xem' : name.trim();
    final cal = calendar == 'lunar' ? 'âm${leapMonth ? ' nhuận' : ''}' : 'dương';
    return '$who · $genderLabel · $day/$month/$year ($cal) · ${pad2(hour)}:${pad2(minute)}';
  }

  /// Hai hồ sơ trùng nhau khi cùng tên và cùng dữ liệu tính.
  String get identity => '${name.trim()}|$calendar|$leapMonth|$gender|$year-$month-$day|$hour:$minute';
}

String pad2(int n) => n.toString().padLeft(2, '0');

/// Số ngày tối đa của tháng (birth-form.js `birthDayLimit`). Âm lịch luôn cho chọn tới 30,
/// bộ máy thật mới là nơi kiểm tra chính xác.
int birthDayLimit(String calendar, int? year, int? month) {
  if (calendar == 'lunar') return 30;
  final m = month;
  if (m == null || m < 1 || m > 12) return 31;
  if (m == 2) {
    if (year == null) return 29;
    final y = year;
    return y % 4 == 0 && (y % 100 != 0 || y % 400 == 0) ? 29 : 28;
  }
  return const [4, 6, 9, 11].contains(m) ? 30 : 31;
}

const _accents = {
  'a': 'àáạảãâầấậẩẫăằắặẳẵ',
  'e': 'èéẹẻẽêềếệểễ',
  'i': 'ìíịỉĩ',
  'o': 'òóọỏõôồốộổỗơờớợởỡ',
  'u': 'ùúụủũưừứựửữ',
  'y': 'ỳýỵỷỹ',
  'd': 'đ',
};
final Map<int, int> _fold = {
  for (final e in _accents.entries)
    for (final r in e.value.runes) r: e.key.codeUnitAt(0),
};

/// `normalize` của app.js: chữ thường, bỏ dấu, chỉ giữ a–z ("Phu Thê" -> "phuthe").
String normalizeKey(Object? s) {
  final out = StringBuffer();
  for (final r in '${s ?? ''}'.toLowerCase().runes) {
    final c = _fold[r] ?? r;
    if (c >= 0x61 && c <= 0x7a) out.writeCharCode(c);
  }
  return out.toString();
}

/// Thứ tự cung khi đọc từng cung trên điện thoại (`MOBILE_PALACE_ORDER`).
const mobilePalaceOrder = [
  'menh', 'huynhde', 'phuthe', 'tunu', 'taibach', 'tatach',
  'thiendi', 'noboc', 'quanloc', 'dientrach', 'phucduc', 'phumau',
];

List<Json> palacesOf(Json? result) =>
    ((result?['ziwei'] as Map?)?['palaces'] as List? ?? const []).whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();

List<Json> orderedMobilePalaces(Json? result) => palacesOf(result)
  ..sort((a, b) => mobilePalaceOrder.indexOf(normalizeKey(a['name'])).compareTo(mobilePalaceOrder.indexOf(normalizeKey(b['name']))));

String positionKey(Json palace) => (palace['position'] as List? ?? const []).join(',');

List<Json> starsOf(Json palace) =>
    (palace['stars'] as List? ?? const []).whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();

bool isMajor(Json star) => star['group'] == 'majorStars';

/// `findPalace('menh')` của app.js.
Json? findPalaceByKey(Json? result, String key) {
  final all = palacesOf(result);
  for (final p in all) {
    if (normalizeKey(p['name']) == key) return p;
  }
  for (final p in all) {
    if (normalizeKey(p['name']).startsWith(key)) return p;
  }
  return null;
}

/// Dòng mô tả người xem ở đầu trang Lá số (`renderChart` trong app.js).
String chartPersonLine(Json result) {
  final b = (result['birth'] as Map?) ?? const {};
  final name = '${b['name'] ?? ''}'.isEmpty ? 'Người xem' : '${b['name']}';
  final gender = b['gender'] == 'female' ? 'Nữ' : b['gender'] == 'male' ? 'Nam' : 'Chưa xác nhận giới tính';
  final time = b['hour'] is int ? ' · ${pad2(b['hour'] as int)}:${pad2((b['minute'] as int?) ?? 0)} (UTC+7)' : '';
  final place = '${b['birthplace'] ?? ''}'.isEmpty ? '' : ' · ${b['birthplace']}';
  return '$name · $gender · ${b['solarDate'] ?? 'Chưa bổ sung ngày sinh'}$time$place';
}

List<String> strings(Object? v) => v is List ? v.map((e) => '$e').toList() : const [];

List<Json> maps(Object? v) => v is List ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList() : const [];
