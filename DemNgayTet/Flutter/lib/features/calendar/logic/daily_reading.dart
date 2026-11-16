// Luận giải ngày chạy trên máy — thay cho lời gọi `/ai/tuvi/daily` của web
// (chunk `06jd4bw7lrz9v.js`, module 30802). Giữ nguyên hình dạng kết quả mà web
// kiểm tra: `{status, goodActivities, badActivities, direction, advice}`.
// Luật và câu chữ nằm trong `assets/calendar/daily_rules.json`; file này chỉ tính
// Trực, thần Hoàng đạo/Hắc đạo và hướng Hỷ thần/Tài thần từ số ngày Julius.
import 'viet_calendar.dart';

class DailyReading {
  const DailyReading({
    required this.status,
    required this.goodActivities,
    required this.badActivities,
    required this.direction,
    required this.advice,
    required this.officer,
    required this.spirit,
    required this.auspicious,
    required this.score,
  });

  final String status;
  final List<String> goodActivities;
  final List<String> badActivities;
  final String direction;
  final String advice;

  /// Trực của ngày (Kiến, Trừ, Mãn…).
  final String officer;

  /// Thần ngày (Thanh Long, Minh Đường…).
  final String spirit;

  /// `true` = ngày hoàng đạo.
  final bool auspicious;
  final int score;
}

class DailyRules {
  DailyRules(this.json);

  final Map<String, dynamic> json;

  String get title => json['title'] as String;
  String get description => json['description'] as String;
  String get goodLabel => (json['labels'] as Map)['good'] as String;
  String get badLabel => (json['labels'] as Map)['bad'] as String;
  String get directionLabel => (json['labels'] as Map)['direction'] as String;

  String buttonLabel(int day, int month) =>
      (json['button'] as String).replaceAll('{d}', '$day').replaceAll('{m}', '$month');

  /// Chi của tháng tiết khí chứa ngày [jd]: Lập xuân mở tháng Dần, Kinh trập
  /// mở tháng Mão… Ngày có tiết mới bắt đầu (dù vào giờ nào) đã tính sang tháng mới,
  /// như lịch in — nên xét tiết khí ở cuối ngày (0h hôm sau), không phải 0h đầu ngày.
  /// Vì vậy ngày giao tiết "trùng trực" với hôm trước (VD 4/1 và 5/1/2026 đều Trực Mãn).
  static int monthBranch(int jd) {
    final term = VietCalendar.solarTerms.indexOf(VietCalendar.solarTerm(jd + 1));
    return (((term + 3) ~/ 2) + 2) % 12;
  }

  static int dayBranch(int jd) => (jd + 1) % 12;
  static int dayStem(int jd) => (jd + 9) % 10;

  /// Chỉ số Trực 0..11 (Kiến → Bế): ngày cùng chi với tháng là Trực Kiến.
  static int officerIndex(int jd) => (dayBranch(jd) - monthBranch(jd) + 12) % 12;

  /// Chỉ số thần ngày 0..11 (Thanh Long → Câu Trần).
  int spiritIndex(int jd) {
    final start = (json['spiritStartByMonthBranch'] as List)[monthBranch(jd)] as int;
    return (dayBranch(jd) - start + 12) % 12;
  }

  DailyReading read(VietLunar lunar) {
    final jd = lunar.jd;
    final officer = (json['officers'] as List)[officerIndex(jd)] as Map<String, dynamic>;
    final spirit = (json['spirits'] as List)[spiritIndex(jd)] as Map<String, dynamic>;
    final auspicious = spirit['auspicious'] == true;
    final score = (officer['score'] as int) + (auspicious ? 1 : -1);
    final level = (json['levels'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((l) => score >= (l['min'] as int));
    final kinds = json['kinds'] as Map;
    final stem = dayStem(jd);
    return DailyReading(
      status: (json['statusTemplate'] as String)
          .replaceAll('{level}', level['label'] as String)
          .replaceAll('{officer}', officer['name'] as String)
          .replaceAll('{spirit}', spirit['name'] as String)
          .replaceAll('{kind}', kinds[auspicious ? 'good' : 'bad'] as String),
      goodActivities: (officer['good'] as List).cast<String>(),
      badActivities: (officer['bad'] as List).cast<String>(),
      direction: (json['directionTemplate'] as String)
          .replaceAll('{joy}', (json['joyDirections'] as List)[stem] as String)
          .replaceAll('{wealth}', (json['wealthDirections'] as List)[stem] as String),
      advice: level['advice'] as String,
      officer: officer['name'] as String,
      spirit: spirit['name'] as String,
      auspicious: auspicious,
      score: score,
    );
  }
}
