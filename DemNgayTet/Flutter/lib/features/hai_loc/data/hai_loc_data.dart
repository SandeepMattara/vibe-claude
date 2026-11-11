import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// Dữ liệu màn hái lộc (đều nằm trong app, không gọi mạng):
/// - `assets/hai_loc/hai_loc.json`: câu chữ, 10 "thẻ lộc", bài viết — trích từ chunk
///   `2co9gnfvizrfb.js` bằng `crawler/hai_loc_extract.py`.
/// - `assets/hai_loc/que.json`: bộ 64 quẻ biên soạn cho app (web lấy lời luận giải từ AI,
///   không có bộ quẻ cục bộ để trích).
class HaiLocData {
  HaiLocData._(this._json, this.que, this.linhVuc);

  final Map<String, dynamic> _json;

  /// Bộ quẻ, theo thứ tự số quẻ.
  final List<Que> que;

  /// Nhãn các lĩnh vực lời khuyên (khoá → tên hiển thị), giữ thứ tự trong JSON.
  final Map<String, String> linhVuc;

  static HaiLocData? _cache;

  static Future<HaiLocData> load() async {
    final cached = _cache;
    if (cached != null) return cached;
    final page = jsonDecode(await rootBundle.loadString('assets/hai_loc/hai_loc.json')) as Map<String, dynamic>;
    final que = jsonDecode(await rootBundle.loadString('assets/hai_loc/que.json')) as Map<String, dynamic>;
    return _cache = HaiLocData._(
      page,
      [for (final q in que['que'] as List) Que.fromJson(q as Map<String, dynamic>)],
      (que['linhVuc'] as Map<String, dynamic>).cast<String, String>(),
    );
  }

  String _s(String group, String key) => (_json[group] as Map<String, dynamic>)[key] as String;

  String heading(String key) => _s('heading', key);
  String label(String key) => _s('labels', key);

  /// Địa chỉ trang gốc (đính kèm khi chia sẻ).
  String get source => _json['source'] as String;

  /// 10 "thẻ lộc" (module 72064, export `O` trên web).
  late final List<LocMessage> messages = [
    for (final m in _json['messages'] as List)
      LocMessage((m as Map<String, dynamic>)['id'] as int, m['content'] as String),
  ];

  String get articleTitle => (_json['article'] as Map<String, dynamic>)['title'] as String;

  List<String> get articleParagraphs =>
      ((_json['article'] as Map<String, dynamic>)['paragraphs'] as List).cast<String>();
}

class LocMessage {
  const LocMessage(this.id, this.content);

  final int id;
  final String content;
}

/// Một quẻ trong `que.json`.
class Que {
  const Que({
    required this.so,
    required this.ten,
    required this.hang,
    required this.tho,
    required this.yNghia,
    required this.loiKhuyen,
    required this.loiNhac,
  });

  factory Que.fromJson(Map<String, dynamic> j) => Que(
        so: j['so'] as int,
        ten: j['ten'] as String,
        hang: j['hang'] as String,
        tho: (j['tho'] as List).cast<String>(),
        yNghia: j['yNghia'] as String,
        loiKhuyen: {
          for (final k in const ['congDanh', 'taiLoc', 'tinhDuyen', 'giaDao', 'sucKhoe']) k: j[k] as String,
        },
        loiNhac: j['loiNhac'] as String,
      );

  final int so;
  final String ten;

  /// Xếp hạng: Thượng thượng / Thượng cát / Trung cát / Trung bình.
  final String hang;

  /// Bốn câu thơ lục bát.
  final List<String> tho;
  final String yNghia;

  /// Lời khuyên theo lĩnh vực (khoá trùng `HaiLocData.linhVuc`).
  final Map<String, String> loiKhuyen;

  /// Lời nhắc đầu năm.
  final String loiNhac;
}
