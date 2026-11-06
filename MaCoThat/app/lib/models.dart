import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _root = 'assets/library';

class Story {
  Story(this.dir, this.json);

  final String dir;
  final Map<String, dynamic> json;

  /// Wattpad: bỏ tiền tố "[TỔNG HỢP]" và phụ đề sau " - ", chỉ giữ tên chính.
  String get title {
    final t = (json['title'] ?? '') as String;
    if (source != 'wattpad') return t.trim();
    return t
        .replaceFirst(RegExp(r'^\s*\[[^\]]*\]\s*'), '')
        .split(RegExp(r'\s+-\s+'))
        .first
        .trim();
  }

  /// Nhóm truyện (vd "Truyện Ma Ngắn"); null = truyện đứng riêng.
  String? get collection => json['collection'];
  String? get publishedAt => json['publishedAt'];

  /// Tổng số ký tự cả truyện -> phút đọc ước tính.
  int get minutes => ((json['chars'] ?? 0) / 1000).ceil().clamp(1, 9999);
  String get author => json['author'] ?? '';
  String? get cover => json['cover'];
  String get source => json['source'] ?? '';
  bool? get completed => json['completed'];
  int get chapterCount => json['chapterCount'] ?? 0;
  String get description => (json['description'] ?? '').trim();
  List<String> get tags => List<String>.from(json['tags'] ?? const []);
}

class ChapterRef {
  ChapterRef(this.index, this.title, this.file, this.chars);

  final int index;
  final String title, file;
  final int chars;

  /// Phút đọc ước tính (~1000 ký tự/phút).
  int get minutes => (chars / 1000).ceil().clamp(1, 999);
}

class StoryDetail {
  StoryDetail(this.story, this.chapters);

  final Story story;
  final List<ChapterRef> chapters;
}

class Chapter {
  Chapter(this.ref, this.paragraphs);

  final ChapterRef ref;
  final List<String> paragraphs;
}

Future<List<Story>> loadLibrary() async {
  final raw = await rootBundle.loadString('$_root/index.json');
  return [
    for (final e in jsonDecode(raw) as List)
      Story(e['dir'], Map<String, dynamic>.from(e)),
  ];
}

final _details = <String, StoryDetail>{};

Future<StoryDetail> loadStory(Story s) async {
  final hit = _details[s.dir];
  if (hit != null) return hit;
  final j = jsonDecode(
    await rootBundle.loadString('$_root/${s.dir}/story.json'),
  );
  final full = Story(s.dir, Map<String, dynamic>.from(j)..['dir'] = s.dir);
  return _details[s.dir] = StoryDetail(full, [
    for (final c in j['chapters'] as List)
      ChapterRef(c['index'], c['title'], c['file'], c['chars'] ?? 0),
  ]);
}

Future<Chapter> loadChapter(Story s, ChapterRef ref) async {
  final j = jsonDecode(
    await rootBundle.loadString('$_root/${s.dir}/${ref.file}'),
  );
  final text = (j['text'] as String).trim();
  return Chapter(ref, [
    for (final p in text.split(RegExp(r'\n\s*\n')))
      if (p.trim().isNotEmpty) p.trim(),
  ]);
}

/// Bỏ dấu tiếng Việt để tìm kiếm.
String normalize(String s) {
  const from =
      'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ';
  const to =
      'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().runes) {
    final c = String.fromCharCode(ch);
    final i = from.indexOf(c);
    b.write(i < 0 ? c : to[i]);
  }
  return b.toString();
}

/// Tiến độ đọc + cài đặt, lưu trong SharedPreferences.
class Progress {
  static SharedPreferences? _p;
  static Future<SharedPreferences> get _prefs async =>
      _p ??= await SharedPreferences.getInstance();

  /// Chương mở gần nhất (index) và vị trí cuộn 0..1 trong chương đó.
  static Future<(int, double)?> last(String dir) async {
    final p = await _prefs;
    final c = p.getInt('last:$dir');
    if (c == null) return null;
    return (c, p.getDouble('pos:$dir:$c') ?? 0);
  }

  /// Vị trí đã lưu của một chương (mỗi chương nhớ riêng).
  static Future<double?> position(String dir, int chapter) async =>
      (await _prefs).getDouble('pos:$dir:$chapter');

  /// Tất cả chương có vị trí đã lưu: index -> 0..1.
  static Future<Map<int, double>> positions(String dir) async {
    final p = await _prefs;
    final prefix = 'pos:$dir:';
    return {
      for (final k in p.getKeys())
        if (k.startsWith(prefix))
          int.parse(k.substring(prefix.length)): p.getDouble(k) ?? 0,
    };
  }

  static Future<void> save(String dir, int chapter, double pos) async {
    final p = await _prefs;
    await p.setInt('last:$dir', chapter);
    await p.setDouble('pos:$dir:$chapter', pos);
    await p.setString('lastStory', dir);
    await p.setString('lastKind', 'read');
  }

  /// Đánh dấu / bỏ đánh dấu "đã đọc" — chỉ do người dùng bấm nút check.
  static Future<void> setRead(String dir, int chapter, bool read) async {
    final p = await _prefs;
    final list = {...p.getStringList('read:$dir') ?? <String>[]};
    read ? list.add('$chapter') : list.remove('$chapter');
    await p.setStringList('read:$dir', list.toList());
  }

  static Future<Set<int>> readChapters(String dir) async {
    final p = await _prefs;
    return {for (final s in p.getStringList('read:$dir') ?? []) int.parse(s)};
  }

  static Future<String?> lastStory() async =>
      (await _prefs).getString('lastStory');

  static Future<double> fontScale() async =>
      (await _prefs).getDouble('scale') ?? 1.0;

  static Future<void> setFontScale(double v) async =>
      (await _prefs).setDouble('scale', v);
}
