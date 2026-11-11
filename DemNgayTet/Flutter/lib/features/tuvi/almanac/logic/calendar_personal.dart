// Port từ calendar-personal.js (personalDay, PURPOSES, purposeVerdict) cùng hai hàm
// bảng quan hệ nó dùng trong bazi-interpretation.js (tenGodOfStem, branchInteractions).
// Thuần Dart, cùng hằng số và câu chữ.

const _stems = {
  '甲': ['Mộc', 'dương'], '乙': ['Mộc', 'âm'], '丙': ['Hỏa', 'dương'], '丁': ['Hỏa', 'âm'], '戊': ['Thổ', 'dương'],
  '己': ['Thổ', 'âm'], '庚': ['Kim', 'dương'], '辛': ['Kim', 'âm'], '壬': ['Thủy', 'dương'], '癸': ['Thủy', 'âm'],
};
const _generates = {'Mộc': 'Hỏa', 'Hỏa': 'Thổ', 'Thổ': 'Kim', 'Kim': 'Thủy', 'Thủy': 'Mộc'};
const _controls = {'Mộc': 'Thổ', 'Thổ': 'Thủy', 'Thủy': 'Hỏa', 'Hỏa': 'Kim', 'Kim': 'Mộc'};
const _tenGods = {
  '比肩': ['Tỷ Kiên', 'đồng hành, sức tự chủ, quan hệ ngang hàng', 'Tỷ/Kiếp'],
  '劫财': ['Kiếp Tài', 'cạnh tranh nguồn lực, cộng tác và chia sẻ trách nhiệm', 'Tỷ/Kiếp'],
  '食神': ['Thực Thần', 'sáng tạo, kỹ năng và cách nuôi dưỡng thành quả', 'Thực/Thương'],
  '伤官': ['Thương Quan', 'diễn đạt, phản biện và cải tiến quy trình', 'Thực/Thương'],
  '偏财': ['Thiên Tài', 'nguồn lực linh hoạt và sự đa dạng của cơ hội', 'Tài'],
  '正财': ['Chính Tài', 'quản lý tiền bạc, ngân sách và nguồn lực đều đặn', 'Tài'],
  '七杀': ['Thất Sát', 'áp lực, kỷ luật và trách nhiệm trước thử thách', 'Quan/Sát'],
  '正官': ['Chính Quan', 'quy tắc, uy tín, bổn phận và hệ thống', 'Quan/Sát'],
  '偏印': ['Thiên Ấn', 'nghiên cứu độc lập, trực giác học hỏi, cách tiếp cận khác chuẩn', 'Ấn'],
  '正印': ['Chính Ấn', 'tri thức, nền tảng, học hành và sự hỗ trợ', 'Ấn'],
};

class TenGod {
  const TenGod(this.han, this.vi, this.meaning, this.category);
  final String han, vi, meaning, category;
}

TenGod? tenGodOfStem(String dayStem, String otherStem) {
  final d = _stems[dayStem], o = _stems[otherStem];
  if (d == null || o == null) return null;
  String? c;
  if (dayStem == otherStem) {
    c = '比肩';
  } else {
    final same = d[1] == o[1];
    if (d[0] == o[0]) {
      c = same ? '比肩' : '劫财';
    } else if (_generates[d[0]] == o[0]) {
      c = same ? '食神' : '伤官';
    } else if (_controls[d[0]] == o[0]) {
      c = same ? '偏财' : '正财';
    } else if (_controls[o[0]] == d[0]) {
      c = same ? '七杀' : '正官';
    } else if (_generates[o[0]] == d[0]) {
      c = same ? '偏印' : '正印';
    }
  }
  if (c == null) return null;
  final g = _tenGods[c]!;
  return TenGod(c, g[0], g[1], g[2]);
}

const _branchPairs = {
  'Lục hợp': [['子', '丑'], ['寅', '亥'], ['卯', '戌'], ['辰', '酉'], ['巳', '申'], ['午', '未']],
  'Lục xung': [['子', '午'], ['丑', '未'], ['寅', '申'], ['卯', '酉'], ['辰', '戌'], ['巳', '亥']],
  'Lục hại': [['子', '未'], ['丑', '午'], ['寅', '巳'], ['卯', '辰'], ['申', '亥'], ['酉', '戌']],
  'Lục phá': [['子', '酉'], ['丑', '辰'], ['寅', '亥'], ['卯', '午'], ['巳', '申'], ['未', '戌']],
};

/// branchInteractions cho đúng HAI chi (chi ngày ↔ một trụ sinh), như personalDay gọi.
/// Tam hợp/tam hội/tam hình cần 3 chi nên không thể xuất hiện ở đây.
List<String> branchPairKinds(String a, String b) {
  final out = <String>[];
  if (a == b && const ['辰', '午', '酉', '亥'].contains(a)) out.add('Tự hình');
  for (final e in _branchPairs.entries) {
    if (e.value.any((p) => (p[0] == a && p[1] == b) || (p[1] == a && p[0] == b))) out.add(e.key);
  }
  final pool = {a, b};
  if (pool.contains('子') && pool.contains('卯')) out.add('Hình Tý–Mão');
  return out;
}

const _slots = {'year': 'trụ năm', 'month': 'trụ tháng', 'day': 'trụ ngày', 'hour': 'trụ giờ'};
const _branchVi = {
  '子': 'Tý', '丑': 'Sửu', '寅': 'Dần', '卯': 'Mão', '辰': 'Thìn', '巳': 'Tỵ',
  '午': 'Ngọ', '未': 'Mùi', '申': 'Thân', '酉': 'Dậu', '戌': 'Tuất', '亥': 'Hợi',
};
const _advice = {
  'Ấn': 'Thuận cho việc dành thời gian đọc hồ sơ, học hỏi và hỏi người có chuyên môn. Hãy đối chiếu thông tin trước khi chốt.',
  'Thực/Thương': 'Có thể lấy việc trình bày, làm mẫu hoặc hoàn thiện sản phẩm làm trọng tâm. Giữ lời hứa trong phạm vi thực hiện được.',
  'Tài': 'Dùng ngày này để rà phần thu chi và trách nhiệm nguồn lực. Thập Thần Tài không phải tín hiệu thắng một khoản đầu tư.',
  'Quan/Sát': 'Nên làm rõ quy định, thời hạn và người chịu trách nhiệm. Đừng nhận thêm việc chỉ vì áp lực phải đáp ứng.',
  'Tỷ/Kiếp': 'Nên phân định phần việc và quyền quyết định giữa những người cùng tham gia. Giữ tiêu chí chung khi bàn bạc.',
};

class DayRelation {
  const DayRelation(this.kind, this.slot, this.text);
  final String kind, slot, text;
}

class PersonalDay {
  const PersonalDay({
    required this.checksum,
    required this.god,
    required this.relations,
    required this.clash,
    required this.summary,
    required this.advice,
    required this.notice,
  });
  final String checksum;
  final TenGod? god;
  final List<DayRelation> relations, clash;
  final String summary, advice, notice;
}

/// Tứ trụ sinh: `{year|month|day|hour: {stem, branch}}` + mã đối chiếu.
class NatalPillars {
  const NatalPillars({required this.pillars, required this.checksum});
  final Map<String, Map<String, dynamic>> pillars;
  final String checksum;
}

PersonalDay? personalDay(Map<String, dynamic> day, NatalPillars? result) {
  final p = result?.pillars;
  final dayStem = p?['day']?['stem'] as String?;
  final gz = day['dayGanZhi'] as String?;
  if (p == null || dayStem == null || dayStem.isEmpty || gz == null || gz.length < 2) return null;
  final stem = gz[0], branch = gz[1], god = tenGodOfStem(dayStem, stem);
  final relations = <DayRelation>[];
  for (final e in _slots.entries) {
    final natal = p[e.key]?['branch'] as String?;
    if (natal == null || natal.isEmpty) continue;
    for (final kind in branchPairKinds(branch, natal)) {
      relations.add(DayRelation(kind, e.key,
          '${_branchVi[branch]} của ngày ${kind.toLowerCase()} ${_branchVi[natal]} ở ${e.value}.'));
    }
  }
  final clash = relations.where((x) => x.kind == 'Lục xung').toList();
  return PersonalDay(
    checksum: result!.checksum,
    god: god,
    relations: relations,
    clash: clash,
    summary: clash.isNotEmpty ? 'Có xung cần đối chiếu' : 'Chưa thấy lục xung với bốn trụ',
    advice: _advice[god?.category] ?? 'Chưa đủ chú giải quan hệ thiên can.',
    notice:
        'Đây là đối chiếu thiên can ngày với Nhật Chủ và quan hệ địa chi với từng trụ sinh. Chưa xét đầy đủ dụng thần, cách cục hay trạch nhật chuyên môn; hợp không tự động hóa cát, xung không tự động thành tai họa.',
  );
}

class Purpose {
  const Purpose(this.key, this.label, this.keys);
  final String key, label;
  final List<String> keys;
}

const purposes = [
  Purpose('general', 'Sinh hoạt chung', []),
  Purpose('business', 'Khai trương', ['开市']),
  Purpose('signing', 'Lập khế ước', ['立券']),
  Purpose('meeting', 'Gặp gỡ, bàn việc', ['会亲友']),
  Purpose('travel', 'Xuất hành', ['出行']),
  Purpose('wedding', 'Cưới hỏi', ['嫁娶']),
  Purpose('moving', 'Vào nhà mới', ['入宅']),
  Purpose('repair', 'Sửa nhà', ['修造']),
];

Purpose purposeOf(String key) => purposes.firstWhere((p) => p.key == key, orElse: () => purposes.first);

/// 'caution' | 'mixed' | 'favorable' | 'neutral'
class Verdict {
  const Verdict(this.status, this.label, this.yes, this.no, this.personal);
  final String status, label;
  final bool yes, no;
  final PersonalDay? personal;
}

Verdict purposeVerdict(Map<String, dynamic> day, String purpose, NatalPillars? result) {
  final keys = purposeOf(purpose).keys;
  final yi = (day['yi'] as List).cast<String>(), ji = (day['ji'] as List).cast<String>();
  final yes = keys.any(yi.contains);
  final no = keys.any(ji.contains) || ji.contains('诸事不宜');
  final personal = personalDay(day, result);
  if (no) return Verdict('caution', yes ? 'Bảng có cả nghi và kỵ' : 'Bảng ghi việc cần tránh', yes, no, personal);
  if (personal != null && personal.clash.isNotEmpty) {
    return Verdict('mixed', yes ? 'Bảng ghi nghi, có xung với trụ sinh' : 'Có xung với trụ sinh', yes, no, personal);
  }
  if (yes) return Verdict('favorable', 'Bảng ghi việc phù hợp', yes, no, personal);
  final auspicious = (day['celestial'] as Map)['auspicious'] == true;
  return Verdict(
    'neutral',
    keys.isNotEmpty
        ? 'Chưa có chỉ dẫn cho việc này'
        : auspicious
            ? 'Hoàng đạo theo thần ngày'
            : 'Hắc đạo theo thần ngày',
    yes,
    no,
    personal,
  );
}
