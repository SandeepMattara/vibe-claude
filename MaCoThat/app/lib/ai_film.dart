import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Phim ma làm bằng AI, đăng trên archive.org.
const kAiFilmName = 'Phim Ma AI Có Thật';

/// Danh sách lấy từ các video đã upload của tài khoản archive.org
/// [_account] — upload phim mới với identifier bắt đầu bằng `macothat-`
/// là app tự hiện, không cần build lại. Gộp thêm kết quả tìm theo
/// identifier vì hai nguồn của archive.org cập nhật lệch nhau.
const _account = '@vicky_htconex';
const _idPrefix = 'macothat-';

/// Gắn subject (tag) này cho item trên archive.org là app ẩn phim đó.
const _hideTag = 'an';

/// subject có thể là chuỗi (nhiều tag cách bằng `;`) hoặc danh sách.
bool _isHidden(Object? subject) {
  final tags = switch (subject) {
    final List l => l.map((e) => '$e'),
    final String s => s.split(';'),
    _ => const <String>[],
  };
  return tags.any((t) => t.trim().toLowerCase() == _hideTag);
}

class AiFilm {
  AiFilm(this.id, this.title, this.published);

  factory AiFilm.fromJson(Map j) => AiFilm(
    j['identifier'],
    _clean(j['title'] ?? j['identifier']),
    j['publicdate'] ?? '',
  );

  final String id, title, published;

  String get page => 'https://archive.org/details/$id';

  String get dateText {
    final d = DateTime.tryParse(published)?.toLocal();
    if (d == null) return '';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Map toJson() => {'identifier': id, 'title': title, 'publicdate': published};

  String? _video;

  /// Link MP4 của phim (tên file lấy từ metadata của item).
  Future<String> videoUrl() async {
    if (_video != null) return _video!;
    final r = await http
        .get(Uri.parse('https://archive.org/metadata/$id/files'))
        .timeout(const Duration(seconds: 15));
    final files = (jsonDecode(r.body)['result'] as List).cast<Map>();
    final mp4 = files.firstWhere(
      (f) => '${f['name']}'.toLowerCase().endsWith('.mp4'),
      orElse: () => throw 'Không tìm thấy file video',
    );
    return _video =
        'https://archive.org/download/$id/${Uri.encodeComponent(mp4['name'])}';
  }
}

String _clean(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

/// Phim có sẵn trong app, dùng khi chưa tải được danh sách lần nào.
final _seed = [
  AiFilm('macothat-doncomcuoihem', 'ĐƠN CƠM CUỐI HẺM', '2026-11-17T10:47:53Z'),
];

/// Danh sách phim: lưu trên máy (`ai_films.json`), mở ra thì tải mới.
class AiFilmRepo {
  static List<AiFilm> items = [];

  static Future<File> get _file async =>
      File('${(await getApplicationDocumentsDirectory()).path}/ai_films.json');

  /// Danh sách đã lưu (hoặc phim có sẵn).
  static Future<List<AiFilm>> cached() async {
    try {
      final f = await _file;
      if (await f.exists()) {
        items = [
          for (final j in jsonDecode(await f.readAsString()) as List)
            AiFilm.fromJson(j),
        ];
      }
    } catch (_) {}
    if (items.isEmpty) items = List.of(_seed);
    return items;
  }

  /// Tải danh sách mới nhất từ archive.org, mới nhất trước.
  static Future<List<AiFilm>> refresh() async {
    // Hai nguồn cập nhật lệch nhau (có khi vài giờ): lấy cả hai rồi gộp.
    final got = await Future.wait([
      _accountUploads().then<List<Map>?>((v) => v, onError: (_) => null),
      _searchById().then<List<Map>?>((v) => v, onError: (_) => null),
    ]);
    if (got.every((v) => v == null)) throw 'Không tải được danh sách';
    final byId = <String, AiFilm>{};
    final hidden = <String>{};
    for (final d in got.expand((v) => v ?? const <Map>[])) {
      final id = '${d['identifier']}';
      if (!id.startsWith(_idPrefix)) continue;
      // Một nguồn đã thấy tag ẩn là ẩn, khỏi chờ nguồn kia cập nhật.
      if (_isHidden(d['subject'])) hidden.add(id);
      byId.putIfAbsent(id, () => AiFilm.fromJson(d));
    }
    byId.removeWhere((id, _) => hidden.contains(id));
    final list = byId.values.toList()
      ..sort((a, b) => b.published.compareTo(a.published));
    if (list.isNotEmpty) {
      items = list;
      await (await _file).writeAsString(
        jsonEncode([for (final f in list) f.toJson()]),
      );
    }
    return items;
  }

  /// Video đã upload của tài khoản (nguồn của trang archive.org/details/@…):
  /// có ngay khi upload xong.
  static Future<List<Map>> _accountUploads() async {
    final uri =
        Uri.https('archive.org', '/services/search/beta/page_production/', {
          'user_query': '',
          'page_type': 'account_details',
          'page_target': _account,
          'hits_per_page': '500',
          'page': '1',
        });
    final r = await http.get(uri).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) throw 'HTTP ${r.statusCode}';
    final hits =
        jsonDecode(
              r.body,
            )['response']['body']['page_elements']['uploads']['hits']['hits']
            as List;
    return [
      for (final h in hits)
        if (h['fields']?['mediatype'] == 'movies') h['fields'] as Map,
    ];
  }

  /// Tìm theo identifier `macothat-*` (index tìm kiếm cũ).
  static Future<List<Map>> _searchById() async {
    final uri = Uri.https('archive.org', '/advancedsearch.php', {
      'q': 'identifier:$_idPrefix* AND mediatype:movies',
      'fl[]': ['identifier', 'title', 'publicdate', 'subject'],
      'sort[]': 'publicdate desc',
      'rows': '500',
      'output': 'json',
    });
    final r = await http.get(uri).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) throw 'HTTP ${r.statusCode}';
    return (jsonDecode(r.body)['response']['docs'] as List).cast<Map>();
  }
}
