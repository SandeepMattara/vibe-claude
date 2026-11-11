// Bộ ghép lời luận giải Tử vi Bính Ngọ 2026 chạy trên máy (KHÔNG gọi máy chủ).
//
// Thay cho lời gọi `/ai/tuvi/prediction` của web (chunk `2cuyolz085aov.js`, module 30802),
// trả về đúng "hình dạng" web hiển thị: general / career / love / health + stars 1..5.
// Toàn bộ câu chữ nằm trong `assets/tuvi_2026/predictions.json`; file này chỉ chứa luật:
//   1. Con giáp năm sinh ↔ Ngọ (tam hợp, lục hợp, xung, hại, phá, tự hình…) → đoạn chính + sao gốc.
//   2. Ngũ hành nạp âm năm sinh ↔ Thiên Hà Thủy của 2026 → đoạn ngũ hành, cộng/trừ 1 sao.
//   3. Giới tính → biến thể nam/nữ; sao chiếu mệnh Cửu Diệu theo tuổi âm.
//   4. Tuổi âm → nhóm tuổi, Kim Lâu, mốc hạn tuổi, Tam Tai.
// Thuần Dart, không import Flutter.
import 'tuvi_2026_logic.dart';

/// Kết quả luận giải — cùng các trường với JSON mà web nhận từ máy chủ.
class TuViReading {
  const TuViReading({
    required this.general,
    required this.career,
    required this.love,
    required this.health,
    required this.stars,
    required this.zodiac,
    this.relation,
    this.napAm,
    this.star,
  });

  /// Các đoạn cách nhau bằng dòng trống; đoạn đầu của [general] là câu tóm lược.
  final String general;
  final String career;
  final String love;
  final String health;
  final int stars;

  /// Can chi năm sinh, ví dụ "Ất Hợi".
  final String zodiac;

  /// Thông tin phụ (app thêm): quan hệ với Thái Tuế, nạp âm, sao chiếu mệnh.
  final String? relation;
  final String? napAm;
  final String? star;

  Map<String, dynamic> toJson() => {
        'general': general,
        'career': career,
        'love': love,
        'health': health,
        'stars': stars,
        'zodiac': zodiac,
        'relation': ?relation,
        'napAm': ?napAm,
        'star': ?star,
      };

  /// Kiểm tra như web: 4 chuỗi + stars nguyên 1..5, sai thì báo "Luận giải chưa hợp lệ".
  factory TuViReading.fromJson(Map<String, dynamic> j) {
    final stars = j['stars'];
    final texts = [j['general'], j['career'], j['love'], j['health']];
    if (texts.any((t) => t is! String) ||
        stars is! num ||
        stars != stars.roundToDouble() ||
        stars < 1 ||
        stars > 5) {
      throw const FormatException(tuViInvalidResultMessage);
    }
    return TuViReading(
      general: j['general'] as String,
      career: j['career'] as String,
      love: j['love'] as String,
      health: j['health'] as String,
      stars: stars.toInt(),
      zodiac: j['zodiac'] as String? ?? '',
      relation: j['relation'] as String?,
      napAm: j['napAm'] as String?,
      star: j['star'] as String?,
    );
  }
}

// Vòng tương sinh: Mộc → Hỏa → Thổ → Kim → Thủy → Mộc. Tương khắc: cách một hành.
const _cycle = ['Mộc', 'Hỏa', 'Thổ', 'Kim', 'Thủy'];

/// Quan hệ giữa hành của người xem và hành của năm — khoá trong `elementRelations`.
String tuViElementRelation(String mine, String year) {
  final a = _cycle.indexOf(mine);
  final b = _cycle.indexOf(year);
  if (a < 0 || b < 0 || a == b) return 'tyHoa';
  if ((b + 1) % 5 == a) return 'duocSinh'; // năm sinh mình
  if ((a + 1) % 5 == b) return 'sinhXuat'; // mình sinh năm
  if ((b + 2) % 5 == a) return 'biKhac'; // năm khắc mình
  return 'khacXuat'; // mình khắc năm
}

/// Chỉ số nạp âm (0..29) trong vòng 60 hoa giáp, Giáp Tý = 0.
int tuViNapAmIndex(int year) => ((year - 4) % 60) ~/ 2;

/// Ghép lời luận giải từ dữ liệu [data] (đã decode từ predictions.json).
///
/// [gender] là `male` hoặc `female` như payload của web.
TuViReading composeTuVi2026(
  Map<String, dynamic> data, {
  required String name,
  required int year,
  required String gender,
}) {
  final sex = gender == 'female' ? 'female' : 'male';
  final canChi = tuViCanChi(year);
  final chi = tuViChiOf(year);
  final age = tuViLunarAge(year);

  final zodiac = (data['zodiacs'] as Map<String, dynamic>)[chi] as Map<String, dynamic>?;
  if (zodiac == null) throw const FormatException(tuViInvalidResultMessage);

  final meta = data['meta'] as Map<String, dynamic>;
  final napAm = (data['napAm'] as List)[tuViNapAmIndex(year)] as Map<String, dynamic>;
  final relationKey = tuViElementRelation(napAm['element'] as String, meta['yearElement'] as String);
  final relation = (data['elementRelations'] as Map<String, dynamic>)[relationKey] as Map<String, dynamic>;

  // Sao chiếu mệnh theo tuổi âm chia 9 (bảng nam/nữ khác nhau).
  final cuuDieu = data['cuuDieu'] as Map<String, dynamic>;
  String? star;
  if (age >= (cuuDieu['minAge'] as int)) star = (cuuDieu[sex] as List)[age % 9] as String;

  final band = (data['ageBands'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((b) => age <= (b['maxAge'] as int), orElse: () => (data['ageBands'] as List).last);

  String fill(String s) => s
      .replaceAll('{name}', name)
      .replaceAll('{canChi}', canChi)
      .replaceAll('{chi}', chi)
      .replaceAll('{age}', '$age')
      .replaceAll('{napAm}', napAm['name'] as String)
      .replaceAll('{element}', napAm['element'] as String)
      .replaceAll('{star}', star ?? '');
  String join(Iterable<String?> parts) =>
      parts.whereType<String>().where((p) => p.trim().isNotEmpty).map(fill).join('\n\n');
  List<String> list(Object? v) => v is List ? v.cast<String>() : [if (v is String) v];

  // ── Tổng quan ──
  final tamTai = data['tamTai'] as Map<String, dynamic>;
  final general = join([
    zodiac['lead'] as String,
    ...list(zodiac['general']),
    relation['general'] as String?,
    if (star != null) (cuuDieu['stars'] as Map<String, dynamic>)[star] as String?,
    if ((tamTai['zodiacs'] as List).contains(chi)) tamTai['text'] as String?,
  ]);

  // ── Công danh ──
  final zCareer = zodiac['career'] as Map<String, dynamic>;
  final careerOnly = band['careerOnly'] == true;
  final career = join([
    if (!careerOnly) ...list(zCareer['common']),
    if (!careerOnly) zCareer[sex] as String?,
    band['career'] as String?,
    if (!careerOnly) relation['career'] as String?,
  ]);

  // ── Tình duyên ──
  final zLove = zodiac['love'] as Map<String, dynamic>;
  final loveOnly = band['loveOnly'] == true;
  final love = join([
    if (!loveOnly) ...list(zLove['common']),
    if (!loveOnly) zLove[sex] as String?,
    (band['love'] as Map<String, dynamic>)[sex] as String?,
  ]);

  // ── Sức khoẻ ──
  final kimLau = data['kimLau'] as Map<String, dynamic>;
  final health = join([
    ...list(zodiac['health']),
    band['health'] as String?,
    if (age >= (kimLau['minAge'] as int) && (kimLau['remainders'] as List).contains(age % 9))
      kimLau['text'] as String?,
    for (final m in (data['ageMilestones'] as List).cast<Map<String, dynamic>>())
      if ((m['ages'] as List).contains(age)) m['text'] as String?,
  ]);

  final stars = ((zodiac['stars'] as int) + (relation['delta'] as int)).clamp(1, 5);

  return TuViReading(
    general: general,
    career: career,
    love: love,
    health: health,
    stars: stars,
    zodiac: canChi,
    relation: zodiac['relation'] as String?,
    napAm: napAm['name'] as String?,
    star: star,
  );
}
