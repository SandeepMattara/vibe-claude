import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Phim ma làm bằng AI, đăng trên archive.org.
const kAiFilmName = 'Phim Ma AI Có Thật';

/// Danh sách lấy từ các video đã upload của tài khoản archive.org
/// [_account] — upload phim mới với identifier bắt đầu bằng `macothat-`
/// là app tự hiện, không cần build lại. Dự phòng: tìm theo creator.
const _account = '@vicky_htconex';
const _creator = 'ma có thật';
const _idPrefix = 'macothat-';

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
    List<Map> docs;
    try {
      docs = await _accountUploads();
    } catch (_) {
      docs = await _searchByCreator();
    }
    final list = [
      for (final d in docs)
        if ('${d['identifier']}'.startsWith(_idPrefix)) AiFilm.fromJson(d),
    ]..sort((a, b) => b.published.compareTo(a.published));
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

  /// Dự phòng: tìm theo creator (index tìm kiếm cũ, có thể trễ vài giờ).
  static Future<List<Map>> _searchByCreator() async {
    final uri = Uri.https('archive.org', '/advancedsearch.php', {
      'q': 'creator:"$_creator"',
      'fl[]': ['identifier', 'title', 'publicdate'],
      'sort[]': 'publicdate desc',
      'rows': '500',
      'output': 'json',
    });
    final r = await http.get(uri).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) throw 'HTTP ${r.statusCode}';
    return (jsonDecode(r.body)['response']['docs'] as List).cast<Map>();
  }
}
