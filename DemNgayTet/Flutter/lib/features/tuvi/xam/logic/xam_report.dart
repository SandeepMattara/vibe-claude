// Port từ fortune-report.js (`fortuneReportText`), fortune-reveal.js
// (`fortuneRevealSummary`, câu chữ hộp báo quẻ) và phần tên file / tiêu đề trong
// utilities-ui.js (`renderFortune`).
import '../data/xam_models.dart';

/// Toàn văn báo cáo TXT của đúng quẻ đang xem — không kèm thông tin cá nhân.
String fortuneReportText(XamStick f, String intent, String intentLabel) {
  final sections = f.sectionsFor(intent);
  if (f.poem.isEmpty || f.translation.isEmpty || sections.isEmpty) {
    throw StateError('Quẻ và lời giải không khớp, chưa thể tải báo cáo.');
  }
  final t = f.traditional;
  return [
    f.system.upper,
    'Quẻ ${f.id} · ${f.title}',
    intentLabel,
    if (f.grade.isNotEmpty) 'Xăm ${f.grade} · theo bản nguồn',
    '',
    'BÀI THƠ NGUYÊN VĂN',
    f.poem,
    '',
    f.translationLabel.toUpperCase(),
    ...f.translation,
    for (final s in sections) ...['', s.title, ...s.paragraphs],
    if (t != null) ...['', 'GIẢI RẰNG — NGUYÊN VĂN', t.original],
    '',
    'NGUỒN VÀ CÁCH BIÊN SOẠN',
    f.source,
    f.sourceScope,
    'Bộ giải: ${f.dossierVersion} · ${f.literaryVersion}${f.translationVersion.isNotEmpty ? ' · ${f.translationVersion}' : ''}',
    'Bản dịch và lời luận tiếng Việt do website biên soạn. Giữ rõ chữ còn nghi vấn; không dùng quẻ ngẫu nhiên để xác nhận tiểu sử hay một biến cố sẽ xảy ra.',
  ].join('\n');
}

/// Tên file tải về, giống web: `quan-am-que-07-luan-giai.txt`.
String fortuneReportFileName(XamStick f) => '${f.system.slug}-que-${f.paddedId}-luan-giai.txt';

/// FNV-1a 32 bit trên code point — cùng thuật toán `fortuneSignature` của web.
String fnv1a(String s) {
  var h = 2166136261;
  for (final c in s.runes) {
    h ^= c;
    h = (h * 16777619) & 0xFFFFFFFF;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

/// Chữ ký ấn bản của một quẻ (fortune-edition-bindings.js).
String fortuneSignature(XamStick f) => fnv1a('${f.poem}\u001f${f.source}');

/// Câu chữ hộp báo quẻ và đầu lời giải.
abstract final class XamRevealTexts {
  static String kicker(XamStick f) => '${f.system.label} · Kết quả lắc quẻ';
  static String title(XamStick f) => 'Chúc mừng bạn đã lắc được quẻ ${f.paddedId}';
  static String gradeLine(XamStick f) => f.grade.isNotEmpty ? 'Xăm ${f.grade} · theo bản nguồn' : f.title;
  static const details = 'Xem chi tiết ý nghĩa và lời khuyên ↓';
  static const note = 'Lời giải bên dưới nói rõ vì sao, nên làm gì và cần tránh gì.';

  /// 'QUAN ÂM · QUẺ SỐ 07 · Ý NGHĨA CHUNG' (web chỉ có bản general).
  static String readingKicker(XamStick f, XamIntent intent) =>
      '${f.system.upper} · QUẺ SỐ ${f.paddedId} · ${intent.key == XamIntent.generalKey ? 'Ý NGHĨA CHUNG' : intent.label.toUpperCase()}';
  static String poemFootnote(XamStick f) =>
      '${f.titleHan}${f.stems.isNotEmpty ? ' · cặp can ${f.stems} · quái ${f.hexagram}' : ''}';
  static String sourceTitle(XamStick f) => 'Nguồn, dị bản và cách biên soạn quẻ ${f.id}';
  static String sourceClosing(XamStick f) =>
      'Bản dịch nghĩa và lời luận tiếng Việt do website biên soạn. Không dùng quẻ ngẫu nhiên để suy tiểu sử, bệnh, tuổi thọ hoặc bảo đảm một biến cố. ${f.version} · ${f.literaryVersion} · ${f.dossierVersion}.';
  static const savedTxt = 'Đã chuẩn bị bản TXT của đúng quẻ đang xem.';
  static const copied = 'Đã sao chép bài thơ, bản dịch và toàn bộ lời giải.';
  static const copyFailed =
      'Không sao chép tự động được. Bạn có thể tải bản TXT để giữ toàn bộ lời giải.';
}
