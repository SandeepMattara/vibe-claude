import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Truyện audio từ nghetruyenma.net.
const kAudioName = 'Nghe Truyện Ma MP3';
const _site = 'https://nghetruyenma.net';
const _api = '$_site/wp-json/wp/v2';
const _fields = 'id,date,title,link,categories,yoast_head_json.og_image';
const _ua =
    'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/124 Mobile Safari/537.36';

class AudioStory {
  AudioStory(
    this.id,
    this.date,
    this.title,
    this.link,
    this.image,
    this.cats, {
    this.embedded,
    this.narrator,
  });

  /// Dạng gọn trong file: [id, date, title, link, image, [catIds]] và tuỳ
  /// nguồn thêm [[tên phần, url]...], người đọc.
  factory AudioStory.fromRow(List r) => AudioStory(
    r[0],
    r[1],
    r[2],
    r[3],
    r[4],
    List<int>.from(r[5] ?? const []),
    embedded: r.length > 6 && r[6] != null
        ? [for (final t in r[6] as List) AudioTrack(t[0], t[1])]
        : null,
    narrator: r.length > 7 ? r[7] : null,
  );

  final int id;
  final String date, title, link;
  final String? image;
  final List<int> cats;

  /// File MP3 có sẵn trong dữ liệu (không cần đọc trang truyện).
  final List<AudioTrack>? embedded;
  final String? narrator;

  List toRow() => [
    id,
    date,
    title,
    link,
    image,
    cats,
    if (embedded != null || narrator != null)
      embedded == null
          ? null
          : [
              for (final t in embedded!) [t.title, t.url],
            ],
    ?narrator,
  ];

  /// Tên MC đọc (category bắt đầu bằng "MC "), nếu có.
  String? get mc {
    if (narrator != null) return narrator;
    for (final c in cats) {
      final n = AudioRepo.categories['$c'];
      if (n != null && n.startsWith('MC ')) return n;
    }
    return null;
  }

  String get dateText {
    final d = DateTime.tryParse(date);
    if (d == null) return '';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}

class AudioTrack {
  AudioTrack(this.title, this.url);

  final String title, url;
}

String _decode(String s) => s
    .replaceAll('&#8211;', '–')
    .replaceAll('&#8217;', '’')
    .replaceAll('&#8220;', '“')
    .replaceAll('&#8221;', '”')
    .replaceAll('&#038;', '&')
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&#039;', "'")
    .trim();

/// Danh sách truyện = bản đóng gói sẵn trong app + truyện mới tải thêm
/// (lưu ở file `audio_new.json`), mới nhất trước.
class AudioRepo {
  static Map<String, String> categories = {};
  static List<AudioStory>? _all;

  static Future<File> get _extraFile async =>
      File('${(await getApplicationDocumentsDirectory()).path}/audio_new.json');

  static Future<List<AudioStory>> load() async {
    if (_all != null) return _all!;
    final raw = jsonDecode(
      await rootBundle.loadString('assets/audio/nghetruyenma.json'),
    );
    categories = Map<String, String>.from(raw['categories']);
    final items = [for (final r in raw['items'] as List) AudioStory.fromRow(r)];
    try {
      final f = await _extraFile;
      if (await f.exists()) {
        final extra = jsonDecode(await f.readAsString()) as List;
        items.addAll(extra.map((r) => AudioStory.fromRow(r)));
      }
    } catch (e) {
      debugPrint('audio_new.json lỗi: $e');
    }
    return _all = _dedupe(items);
  }

  static List<AudioStory> _dedupe(List<AudioStory> items) {
    final byId = <int, AudioStory>{for (final s in items) s.id: s};
    return byId.values.toList()..sort((a, b) {
      final c = b.date.compareTo(a.date);
      return c != 0 ? c : b.id.compareTo(a.id);
    });
  }

  /// Kéo để làm mới: lấy các truyện đăng sau truyện mới nhất đang có,
  /// gắn thêm vào danh sách. Trả về số truyện mới.
  static Future<int> refresh() async {
    final all = await load();
    final known = {for (final s in all) s.id};
    // Lùi 1 ngày để không sót bài cùng giờ đăng; trùng thì bỏ.
    final newest = DateTime.parse(
      all.first.date,
    ).subtract(const Duration(days: 1)).toIso8601String().split('.').first;
    final fresh = <AudioStory>[];
    for (var page = 1; page < 50; page++) {
      final res = await http.get(
        Uri.parse(
          '$_api/posts?after=$newest&per_page=100&page=$page&_fields=$_fields',
        ),
        headers: {'User-Agent': _ua},
      );
      if (res.statusCode == 400) break; // quá trang cuối
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      final batch = jsonDecode(utf8.decode(res.bodyBytes)) as List;
      for (final p in batch) {
        if (known.contains(p['id'])) continue;
        final img = (p['yoast_head_json']?['og_image'] as List?)?.firstOrNull;
        fresh.add(
          AudioStory(
            p['id'],
            p['date'],
            _decode(p['title']['rendered']),
            p['link'],
            img?['url'],
            List<int>.from(p['categories'] ?? const []),
          ),
        );
      }
      if (batch.length < 100) break;
    }
    if (fresh.isEmpty) return 0;
    _all = _dedupe([...all, ...fresh]);
    // Chỉ lưu phần tải thêm; phần đóng gói sẵn đã có trong app.
    final f = await _extraFile;
    List old = [];
    try {
      if (await f.exists()) old = jsonDecode(await f.readAsString());
    } catch (_) {}
    await f.writeAsString(jsonEncode([...old, ...fresh.map((s) => s.toRow())]));
    return fresh.length;
  }

  /// Các file MP3 của truyện: đọc từ trình phát trên trang truyện, lưu cache.
  static Future<List<AudioTrack>> tracks(AudioStory s) async {
    if (s.embedded != null) return s.embedded!;
    final prefs = await SharedPreferences.getInstance();
    final key = 'atracks:${s.id}';
    final cached = prefs.getString(key);
    if (cached != null) {
      return [
        for (final t in jsonDecode(cached) as List) AudioTrack(t[0], t[1]),
      ];
    }
    final res = await http.get(Uri.parse(s.link), headers: {'User-Agent': _ua});
    if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
    final page = utf8.decode(res.bodyBytes, allowMalformed: true);
    final out = <AudioTrack>[];
    for (final m in RegExp(
      r'title:\s*"((?:[^"\\]|\\.)*)"\s*,\s*mp3:\s*"([^"]+)"',
    ).allMatches(page)) {
      final url = m[2]!.replaceAll(r'\/', '/');
      if (out.any((t) => t.url == url)) continue;
      out.add(AudioTrack(_decode(m[1]!), url));
    }
    if (out.isEmpty) throw const FormatException('Không tìm thấy file MP3');
    await prefs.setString(
      key,
      jsonEncode([
        for (final t in out) [t.title, t.url],
      ]),
    );
    return out;
  }
}

/// Truyện đọc bởi nhà văn Nguyễn Ngọc Ngạn (archive.org), MP3 có sẵn trong dữ
/// liệu (crawl_nguyenngocngan.py).
const kNgnName = 'Nguyễn Ngọc Ngạn';

class NgnRepo {
  static List<AudioStory>? _all;

  static Future<List<AudioStory>> load() async {
    if (_all != null) return _all!;
    final raw = jsonDecode(
      await rootBundle.loadString('assets/audio/nguyen-ngoc-ngan.json'),
    );
    final narrator = 'Nhà văn $kNgnName';
    return _all = [
      for (final r in raw['items'] as List)
        AudioStory.fromRow([...(r as List).take(7), narrator]),
    ];
  }
}

/// Tiến độ nghe: vị trí theo truyện (phần + giây) và danh sách "đã nghe".
class AudioProgress {
  static Future<SharedPreferences> get _p => SharedPreferences.getInstance();

  /// (phần, vị trí ms, độ dài ms) đã lưu.
  static Future<(int, int, int)?> position(int id) async {
    final v = (await _p).getString('apos:$id');
    if (v == null) return null;
    final p = v.split('|').map(int.parse).toList();
    return (p[0], p[1], p.length > 2 ? p[2] : 0);
  }

  static Future<void> savePosition(int id, int track, int ms, int dur) async =>
      (await _p).setString('apos:$id', '$track|$ms|$dur');

  static Future<void> clearPosition(int id) async =>
      (await _p).remove('apos:$id');

  static Future<Set<int>> heard() async => {
    for (final s in (await _p).getStringList('aheard') ?? <String>[])
      int.parse(s),
  };

  static Future<void> setHeard(int id, bool v) async {
    final p = await _p;
    final s = {...p.getStringList('aheard') ?? <String>[]};
    v ? s.add('$id') : s.remove('$id');
    await p.setStringList('aheard', s.toList());
  }

  /// Các truyện có vị trí đang nghe dở: id -> (phần, ms, độ dài ms).
  static Future<Map<int, (int, int, int)>> allPositions() async {
    final p = await _p;
    final out = <int, (int, int, int)>{};
    for (final k in p.getKeys()) {
      if (!k.startsWith('apos:')) continue;
      final v = p.getString(k)!.split('|').map(int.parse).toList();
      out[int.parse(k.substring(5))] = (v[0], v[1], v.length > 2 ? v[2] : 0);
    }
    return out;
  }
}

/// Trình phát dùng chung cả app (nghe tiếp khi chuyển màn, chạy nền).
class AudioController extends ChangeNotifier {
  AudioController._() {
    // Máy chủ chính lỗi -> thử máy dự phòng, giữ đúng phần + vị trí.
    player.errorStream.listen((e) async {
      final s = story;
      if (s == null || _onAlt) return;
      final idx = player.currentIndex ?? 0;
      final pos = player.position;
      await AudioProgress.savePosition(s.id, idx, pos.inMilliseconds, 0);
      story = null;
      await open(s, tracks, alt: true);
    });
    player.playerStateStream.listen((s) {
      if (!s.playing) _save();
      notifyListeners();
    });
    player.currentIndexStream.listen((_) {
      _save();
      notifyListeners();
    });
    // Lưu vị trí mỗi 5 giây khi đang phát.
    Timer.periodic(const Duration(seconds: 5), (_) {
      if (player.playing) _save();
    });
  }

  static final instance = AudioController._();

  /// Tải tới đâu phát tới đó: chỉ cần ~1 giây dữ liệu là bắt đầu phát,
  /// tải trước tối đa 3 phút phía trước.
  final player = AudioPlayer(
    audioLoadConfiguration: const AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        minBufferDuration: Duration(seconds: 30),
        maxBufferDuration: Duration(minutes: 3),
        bufferForPlaybackDuration: Duration(seconds: 1),
        bufferForPlaybackAfterRebufferDuration: Duration(seconds: 2),
      ),
    ),
  );
  AudioStory? story;
  List<AudioTrack> tracks = const [];

  static Future<void> init() => JustAudioBackground.init(
    androidNotificationChannelId: 'com.hdc.chuyenmane.audio',
    androidNotificationChannelName: 'Nghe truyện',
    androidNotificationOngoing: true,
  );

  /// Mở truyện; nếu đang mở sẵn thì giữ nguyên. Tự tiếp tục chỗ đang nghe.
  /// Không chờ play(): future của nó chỉ xong khi dừng/hết bài.
  /// Máy chủ chứa file của từng mục archive.org: (máy 1, máy 2, thư mục).
  final _archiveHosts = <String, (String, String?, String)?>{};

  /// Link `archive.org/download/<mục>/<file>` bị chuyển tới máy chủ mirror,
  /// có lúc mirror lỗi 500 (vd mục Nguyễn Ngọc Ngạn). Hỏi metadata để lấy
  /// thẳng từ máy chủ gốc; [alt] = máy dự phòng. Lỗi thì giữ link cũ.
  Future<String> _direct(String url, {bool alt = false}) async {
    final u = Uri.parse(url);
    if (u.host != 'archive.org' ||
        u.pathSegments.length < 3 ||
        u.pathSegments.first != 'download') {
      return url;
    }
    final item = u.pathSegments[1];
    if (!_archiveHosts.containsKey(item)) {
      try {
        final res = await http
            .get(Uri.parse('https://archive.org/metadata/$item'))
            .timeout(const Duration(seconds: 8));
        final m = jsonDecode(res.body);
        _archiveHosts[item] = m['d1'] == null || m['dir'] == null
            ? null
            : (m['d1'], m['d2'], m['dir']);
      } catch (_) {
        _archiveHosts[item] = null;
      }
    }
    final h = _archiveHosts[item];
    if (h == null) return url;
    final host = alt ? h.$2 : h.$1;
    if (host == null) return url;
    final file = u.pathSegments.skip(2).map(Uri.encodeComponent).join('/');
    return 'https://$host${h.$3}/$file';
  }

  bool _onAlt = false;

  Future<void> open(
    AudioStory s,
    List<AudioTrack> t, {
    bool fromStart = false,
    bool alt = false,
  }) async {
    if (story?.id == s.id && !fromStart) {
      if (!player.playing) unawaited(player.play());
      return;
    }
    await _save();
    story = s;
    tracks = t;
    _onAlt = alt;
    notifyListeners();
    final urls = [for (final tr in t) await _direct(tr.url, alt: alt)];
    // Thẻ "Nghe tiếp" ở màn chính.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lastKind', 'listen');
    await prefs.setString('lastAudio', jsonEncode(s.toRow()));
    final pos = fromStart ? null : await AudioProgress.position(s.id);
    // Gọi play() ngay, không đợi tải xong: phát được là phát.
    final load = player.setAudioSources(
      [
        for (final (i, _) in t.indexed)
          // MP3 trên archive.org nhiều file không có bảng tua (VBR không
          // header): tua theo bitrate để nhảy thẳng tới đoạn cần nghe, khỏi
          // đọc lại từ đầu file.
          ProgressiveAudioSource(
            Uri.parse(urls[i]),
            options: const ProgressiveAudioSourceOptions(
              androidExtractorOptions: AndroidExtractorOptions(
                constantBitrateSeekingAlwaysEnabled: true,
              ),
            ),
            tag: MediaItem(
              id: '${s.id}-$i',
              title: t.length > 1
                  ? '${s.title} (${i + 1}/${t.length})'
                  : s.title,
              album: kAudioName,
              artist: s.mc,
              artUri: s.image == null ? null : Uri.parse(s.image!),
            ),
          ),
      ],
      initialIndex: pos == null ? 0 : pos.$1.clamp(0, t.length - 1),
      initialPosition: pos == null
          ? Duration.zero
          : Duration(milliseconds: pos.$2),
    );
    unawaited(player.play());
    await load;
  }

  Future<void> _save() async {
    final s = story;
    if (s == null) return;
    final ms = player.position.inMilliseconds;
    if (ms <= 0 && player.currentIndex == 0) return;
    await AudioProgress.savePosition(
      s.id,
      player.currentIndex ?? 0,
      ms,
      player.duration?.inMilliseconds ?? 0,
    );
  }

  /// "Nghe lại từ đầu": xoá vị trí đã lưu và phát lại phần 1.
  Future<void> restart() async {
    final s = story;
    if (s == null) return;
    await AudioProgress.clearPosition(s.id);
    await player.seek(Duration.zero, index: 0);
    unawaited(player.play());
  }
}
