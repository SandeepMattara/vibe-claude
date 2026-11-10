import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Video truyện ma từ các kênh YouTube.
const kVideoName = 'Ma Video';

/// YouTube Data API key, đưa vào lúc build:
/// `flutter build apk --dart-define=YT_KEY=$(cat ../.youtube_key)`
/// (không nằm trong code / git). Trống = không có nút "Tải tiếp".
const _ytKey = String.fromEnvironment('YT_KEY');

/// Key giới hạn cho app Android này: Google kiểm tra 2 header dưới.
const _androidHeaders = {
  'X-Android-Package': 'com.hdc.chuyenmane',
  'X-Android-Cert': '9181E748FF9CF0F8AF131FD0F3CEB1584072AEBD',
};

class Channel {
  const Channel(this.id, this.name, this.avatar, this.videoCount);

  final String id, name, avatar;

  /// Số video lúc thêm kênh (chỉ để hiển thị).
  final int videoCount;

  /// Playlist "uploads" của kênh: UC… -> UU…
  String get uploads => 'UU${id.substring(2)}';
}

const kChannels = [
  Channel(
    'UC9cTTLH7G6YVpjvDdb0O6Sg',
    'Chuyện Ma Vũ Mập',
    'https://yt3.ggpht.com/ytc/AIdro_kMQARNpp3B9TK9ezkn0dq57DTfvMMhsNWVWe_6CfZyTgs=s240-c-k-c0x00ffffff-no-rj',
    3955,
  ),
  Channel(
    'UCpnZwzQZ2TLyHBoE8CmLliA',
    'HẺM Truyện Ma',
    'https://yt3.ggpht.com/ytc/AIdro_kAoGmbOjWM6xVtkblb1QXKCmd1IdkUDxUhH9ayFpKNbCM=s240-c-k-c0x00ffffff-no-rj',
    3755,
  ),
  Channel(
    'UCjgWYrF6I1g3Ij60d3302dA',
    'NHÀ MA',
    'https://yt3.ggpht.com/8OPnAu5ksXI69CvZ6xXEO5RVDxEbkLfMqdEWzEKtvuUk8hHFpIWp0xbt0BW9VIeHXx6sNa3c=s240-c-k-c0x00ffffff-no-rj',
    601,
  ),
  Channel(
    'UCyW8QaHDKl7sTjOBG1NTSAg',
    'Chuyện Ma Cảnh Quê',
    'https://yt3.ggpht.com/mFmzAM85Y3R68lA6UkfinECTb9wTwEKdA4Gg6rk_4_XtSdi5-sSWDKfvOZb1k4UycsHQ4vij=s240-c-k-c0x00ffffff-no-rj',
    450,
  ),
];

class VideoItem {
  VideoItem(this.id, this.title, this.published);

  factory VideoItem.fromJson(Map j) =>
      VideoItem(j['id'], j['title'], j['published']);

  final String id, title, published;

  String get thumb => 'https://i.ytimg.com/vi/$id/hqdefault.jpg';
  String get url => 'https://www.youtube.com/watch?v=$id';

  String get dateText {
    final d = DateTime.tryParse(published)?.toLocal();
    if (d == null) return '';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Map toJson() => {'id': id, 'title': title, 'published': published};
}

String _unescape(String s) => s
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .trim();

/// Video của một kênh, lưu trên máy (`videos_<kênh>.json`):
/// - Mở ra / kéo làm mới: RSS chính thức (15 video mới nhất, không tốn API).
/// - "Tải tiếp": YouTube Data API, mỗi lần 15 video cũ hơn (1 lượt API),
///   nhớ vị trí trang để lần sau tải tiếp đúng chỗ.
class VideoRepo {
  VideoRepo._(this.channel);

  static final _repos = <String, VideoRepo>{};
  factory VideoRepo(Channel c) => _repos[c.id] ??= VideoRepo._(c);

  static bool get canLoadMore => _ytKey.isNotEmpty;

  final Channel channel;
  List<VideoItem> items = [];

  /// Trang API tiếp theo; null + [apiDone] = đã tải hết.
  String? _nextPage;
  bool apiDone = false;
  bool _loaded = false;

  Future<File> get _file async => File(
    '${(await getApplicationDocumentsDirectory()).path}/videos_${channel.id}.json',
  );

  Future<void> _save() async => (await _file).writeAsString(
    jsonEncode({
      'items': [for (final v in items) v.toJson()],
      'nextPage': _nextPage,
      'apiDone': apiDone,
    }),
  );

  void _merge(Iterable<VideoItem> more) {
    final byId = {for (final v in items) v.id: v};
    for (final v in more) {
      byId[v.id] = v;
    }
    items = byId.values.toList()
      ..sort((a, b) => b.published.compareTo(a.published));
  }

  /// Danh sách đã lưu; lần đầu thì lấy RSS.
  Future<List<VideoItem>> load() async {
    if (_loaded) return items;
    try {
      final f = await _file;
      if (await f.exists()) {
        final j = jsonDecode(await f.readAsString());
        items = [for (final v in j['items'] as List) VideoItem.fromJson(v)];
        _nextPage = j['nextPage'];
        apiDone = j['apiDone'] == true;
      }
    } catch (_) {}
    _loaded = true;
    // Mỗi lần vào kênh: RSS 15 video mới nhất, gộp với cache. Mất mạng mà
    // đã có cache thì vẫn hiện danh sách cũ.
    try {
      await refresh();
    } catch (_) {
      if (items.isEmpty) rethrow;
    }
    return items;
  }

  /// RSS: 15 video mới nhất, gộp vào danh sách. Trả về số video mới.
  Future<int> refresh() async {
    final res = await http.get(
      Uri.parse(
        'https://www.youtube.com/feeds/videos.xml?channel_id=${channel.id}',
      ),
    );
    if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
    final xml = utf8.decode(res.bodyBytes);
    final before = items.length;
    _merge([
      for (final m in RegExp(
        r'<entry>(.*?)</entry>',
        dotAll: true,
      ).allMatches(xml))
        if (RegExp(r'<yt:videoId>([^<]+)</yt:videoId>').firstMatch(m[1]!)
            case final id?)
          VideoItem(
            id[1]!,
            _unescape(
              RegExp(r'<title>([^<]*)</title>').firstMatch(m[1]!)?[1] ?? '',
            ),
            RegExp(r'<published>([^<]+)</published>').firstMatch(m[1]!)?[1] ??
                '',
          ),
    ]);
    await _save();
    return items.length - before;
  }

  /// API: 15 video tiếp theo (cũ hơn), lọc trùng, lưu cache.
  /// Trả về số video mới thêm.
  Future<int> loadMore() async {
    if (!canLoadMore || apiDone) return 0;
    final before = items.length;
    // Trang đầu của API trùng với 15 video RSS; gộp theo id nên không lặp,
    // tải tiếp cho tới khi có video mới (tối đa 3 trang mỗi lần bấm).
    for (var i = 0; i < 3 && items.length == before && !apiDone; i++) {
      final uri = Uri.https('www.googleapis.com', '/youtube/v3/playlistItems', {
        'part': 'snippet,contentDetails',
        'playlistId': channel.uploads,
        'maxResults': '15',
        'key': _ytKey,
        'pageToken': ?_nextPage,
      });
      final res = await http.get(uri, headers: _androidHeaders);
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      if (res.statusCode != 200) {
        throw HttpException(j['error']?['message'] ?? 'HTTP ${res.statusCode}');
      }
      _merge([
        for (final it in j['items'] as List)
          if (it['snippet']['title'] != 'Private video' &&
              it['snippet']['title'] != 'Deleted video')
            VideoItem(
              it['contentDetails']['videoId'],
              it['snippet']['title'],
              it['contentDetails']['videoPublishedAt'] ??
                  it['snippet']['publishedAt'],
            ),
      ]);
      _nextPage = j['nextPageToken'];
      apiDone = _nextPage == null;
    }
    await _save();
    return items.length - before;
  }
}
