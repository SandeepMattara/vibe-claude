import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Câu chữ của trang + câu gợi ý, trích bằng `crawler/khai_but_extract.py`
/// từ chunk `06wopigofsgd_.js` và hai bài cẩm nang của web.
class KhaiButData {
  KhaiButData._(this._json, this.wishGroups);

  final Map<String, dynamic> _json;
  final List<WishGroup> wishGroups;

  static KhaiButData? _cache;

  static Future<KhaiButData> load() async {
    final cached = _cache;
    if (cached != null) return cached;
    final page = jsonDecode(await rootBundle.loadString('assets/khai_but/khai_but.json')) as Map<String, dynamic>;
    final wishes = jsonDecode(await rootBundle.loadString('assets/khai_but/wishes.json')) as Map<String, dynamic>;
    await KhaiButFonts.ensureLoaded();
    return _cache = KhaiButData._(page, [
      for (final g in wishes['groups'] as List)
        WishGroup((g as Map<String, dynamic>)['title'] as String, (g['items'] as List).cast<String>()),
    ]);
  }

  String _s(String group, String key) => (_json[group] as Map<String, dynamic>)[key] as String;

  String heading(String key) => _s('heading', key);
  String label(String key) => _s('labels', key);
  int get maxLength => _json['maxLength'] as int;
  String get source => _json['source'] as String;
  String get articleTitle => (_json['article'] as Map<String, dynamic>)['title'] as String;
  List<String> get articleParagraphs =>
      ((_json['article'] as Map<String, dynamic>)['paragraphs'] as List).cast<String>();
}

class WishGroup {
  const WishGroup(this.title, this.items);

  final String title;
  final List<String> items;
}

/// Nạp phông thư pháp từ asset lúc chạy (không cần khai báo trong pubspec, dùng được offline).
abstract final class KhaiButFonts {
  static const dancing = 'KhaiButDancingScript';
  static const charm = 'KhaiButCharm';
  static const pattaya = 'KhaiButPattaya';

  static const _files = {
    dancing: 'assets/khai_but/DancingScript.ttf',
    charm: 'assets/khai_but/Charm-Regular.ttf',
    pattaya: 'assets/khai_but/Pattaya-Regular.ttf',
  };

  static Future<void>? _loading;

  static Future<void> ensureLoaded() => _loading ??= Future.wait([
        for (final e in _files.entries)
          // Thiếu một phông thì chữ rơi về phông mặc định, không chặn màn hình.
          (FontLoader(e.key)..addFont(rootBundle.load(e.value))).load().catchError((_) {}),
      ]);
}

/// Bản nháp đang soạn — lưu lại để mở app lần sau viết tiếp.
class KhaiButDraft {
  const KhaiButDraft({
    this.text = '',
    this.name = '',
    this.paper = 'lien_do',
    this.font = 'playfair',
    this.ink = 'kem',
  });

  factory KhaiButDraft.fromJson(Map<String, dynamic> j) => KhaiButDraft(
        text: j['text'] as String? ?? '',
        name: j['name'] as String? ?? '',
        paper: j['paper'] as String? ?? 'lien_do',
        font: j['font'] as String? ?? 'playfair',
        ink: j['ink'] as String? ?? 'kem',
      );

  final String text;
  final String name;
  final String paper;
  final String font;
  final String ink;

  KhaiButDraft copyWith({String? text, String? name, String? paper, String? font, String? ink}) => KhaiButDraft(
        text: text ?? this.text,
        name: name ?? this.name,
        paper: paper ?? this.paper,
        font: font ?? this.font,
        ink: ink ?? this.ink,
      );

  Map<String, dynamic> toJson() => {'text': text, 'name': name, 'paper': paper, 'font': font, 'ink': ink};
}

abstract final class KhaiButDraftStore {
  static const _key = 'khai_but.draft';

  static Future<KhaiButDraft> load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      if (raw == null) return const KhaiButDraft();
      return KhaiButDraft.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const KhaiButDraft();
    }
  }

  static Future<void> save(KhaiButDraft draft) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(draft.toJson()));
    } catch (_) {}
  }
}
