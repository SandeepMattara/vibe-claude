// Model dữ liệu "Xin xăm" — đọc từ assets/tuvi/xam_*.json do
// crawler/tuvi_xam_build.py sinh ra bằng chính các module JS của web
// (fortune-draw.js, fortune-reading.js, fortune-literary.js, fortune-dossier.js…).

/// Hai bộ xăm web hỗ trợ (`fortuneById(id, system)`).
enum XamSystem {
  guanyin('guanyin', 'QUAN ÂM', 'Quan Âm', 'quan-am'),
  guigu('guigu', 'QUỶ CỐC', 'Quỷ Cốc', 'quy-coc');

  const XamSystem(this.key, this.upper, this.label, this.slug);

  final String key;

  /// Nhãn in hoa trên ống xăm / đầu báo cáo.
  final String upper;
  final String label;

  /// Dùng cho tên file TXT, giống web.
  final String slug;

  static XamSystem fromKey(String? key) =>
      values.firstWhere((s) => s.key == key, orElse: () => XamSystem.guanyin);
}

/// Chủ đề chiêm nghiệm (`FORTUNE_INTENTS` trong fortune-draw.js).
class XamIntent {
  const XamIntent({required this.key, required this.label, required this.guide, required this.reportLabel});

  final String key;
  final String label;
  final String guide;

  /// Dòng chủ đề trong báo cáo TXT ('Ý nghĩa chung của quẻ' với general).
  final String reportLabel;

  static const generalKey = 'general';
}

/// Một chương lời giải (`dossier.sections[i]`).
class XamSection {
  const XamSection({required this.id, required this.title, required this.paragraphs});

  factory XamSection.fromJson(Map<String, dynamic> j) => XamSection(
        id: j['id'] as String,
        title: j['title'] as String,
        paragraphs: (j['paragraphs'] as List).cast<String>(),
      );

  final String id;
  final String title;
  final List<String> paragraphs;
}

/// "Giải rằng" nguyên văn của bản xăm Quan Âm.
class XamTraditional {
  const XamTraditional({
    required this.original,
    required this.translation,
    required this.note,
    required this.retrievedFrom,
  });

  final String original;
  final String translation;
  final String note;
  final String retrievedFrom;
}

/// Phần thay đổi theo chủ đề của một quẻ.
class XamIntentData {
  const XamIntentData({required this.sections, required this.reportHash, required this.reportLength});

  /// Với 'general': đủ 8 chương. Chủ đề khác: chỉ các chương khác bản general.
  final List<XamSection> sections;

  /// FNV-1a của báo cáo TXT do web dựng — để test đối chiếu bản port Dart.
  final String reportHash;
  final int reportLength;
}

/// Dòng tóm tắt trong danh sách tra cứu (xam_meta.json → index).
class XamIndexEntry {
  const XamIndexEntry({
    required this.id,
    required this.title,
    required this.titleHan,
    required this.grade,
    required this.summary,
  });

  final int id;
  final String title;
  final String titleHan;
  final String grade;
  final String summary;
}

/// Một quẻ xăm kèm toàn bộ lời giải web sẽ dựng.
class XamStick {
  XamStick.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int,
        system = XamSystem.fromKey(j['system'] as String),
        signature = j['signature'] as String,
        title = j['title'] as String,
        titleHan = j['titleHan'] as String,
        grade = j['grade'] as String,
        stems = j['stems'] as String,
        hexagram = j['hexagram'] as String,
        poem = j['poem'] as String,
        meaning = j['meaning'] as String,
        action = j['action'] as String,
        source = j['source'] as String,
        sourceScope = j['sourceScope'] as String,
        version = j['version'] as String,
        literaryVersion = (j['literary'] as Map)['version'] as String,
        translation = ((j['literary'] as Map)['translation'] as List).cast<String>(),
        translationLabel = (j['literary'] as Map)['translationLabel'] as String,
        translationVersion = (j['literary'] as Map)['translationVersion'] as String,
        columnOriginal = (j['columns'] as Map)['original'] as String,
        columnTranslation = (j['columns'] as Map)['translation'] as String,
        translationHeading = (j['columns'] as Map)['translationHeading'] as String,
        revealMeaning = (j['reveal'] as Map)['meaning'] as String,
        dossierVersion = j['dossierVersion'] as String,
        traditional = j['traditional'] == null
            ? null
            : XamTraditional(
                original: (j['traditional'] as Map)['original'] as String,
                translation: ((j['traditional'] as Map)['translation'] ?? '') as String,
                note: ((j['traditional'] as Map)['note'] ?? '') as String,
                retrievedFrom: ((j['traditional'] as Map)['retrievedFrom'] ?? '') as String,
              ),
        intents = {
          for (final e in (j['intents'] as Map<String, dynamic>).entries)
            e.key: XamIntentData(
              sections: ((e.value as Map)['sections'] as List)
                  .map((s) => XamSection.fromJson(s as Map<String, dynamic>))
                  .toList(),
              reportHash: (e.value as Map)['reportHash'] as String,
              reportLength: (e.value as Map)['reportLength'] as int,
            ),
        };

  final int id;
  final XamSystem system;

  /// Chữ ký ấn bản (fortune-edition-bindings.js) — khoá nhận diện thơ + nguồn.
  final String signature;
  final String title;
  final String titleHan;

  /// 'Thượng' | 'Trung' | 'Hạ' (Quan Âm) hoặc rỗng (Quỷ Cốc không xếp hạng).
  final String grade;
  final String stems;
  final String hexagram;
  final String poem;
  final String meaning;
  final String action;
  final String source;
  final String sourceScope;
  final String version;
  final String literaryVersion;
  final List<String> translation;
  final String translationLabel;
  final String translationVersion;
  final String columnOriginal;
  final String columnTranslation;
  final String translationHeading;

  /// Câu tóm tắt trong hộp báo quẻ (`fortuneRevealSummary().meaning`).
  final String revealMeaning;
  final String dossierVersion;
  final XamTraditional? traditional;
  final Map<String, XamIntentData> intents;

  String get paddedId => id.toString().padLeft(2, '0');

  /// 8 chương theo đúng thứ tự web; chủ đề khác general ghi đè theo id chương.
  List<XamSection> sectionsFor(String intent) {
    final base = intents[XamIntent.generalKey]!.sections;
    if (intent == XamIntent.generalKey || !intents.containsKey(intent)) return base;
    final override = {for (final s in intents[intent]!.sections) s.id: s};
    return [for (final s in base) override[s.id] ?? s];
  }
}
