import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/api_config.dart';

/// Một khối nội dung đã làm sạch (xem `crawler/news_blocks.py` để biết các loại `t`).
typedef ContentBlock = Map<String, dynamic>;

/// Bài liên quan ghi ở cuối bài trên web.
class NewsRelated {
  const NewsRelated({required this.slug, required this.title, this.label = '', this.excerpt = ''});

  final String slug, title, label, excerpt;

  factory NewsRelated.fromJson(Map<String, dynamic> j) => NewsRelated(
        slug: j['slug'] as String? ?? '',
        title: j['title'] as String? ?? '',
        label: j['label'] as String? ?? '',
        excerpt: j['excerpt'] as String? ?? '',
      );
}

/// Một bài trong chuyên mục Cẩm nang (web: `/tin-tuc/<slug>`).
class NewsArticle {
  const NewsArticle({
    required this.slug,
    required this.title,
    required this.category,
    required this.excerpt,
    this.image,
    this.date,
    this.readingMinutes = 1,
    this.headline = '',
    this.section = '',
    this.lead,
    this.byline,
    this.updated,
    this.imageUrl,
    this.imageCaption,
    this.blocks = const [],
    this.related = const [],
    this.html,
  });

  /// `title` là tiêu đề ở trang danh sách; [headline] là tiêu đề đầy đủ trong bài.
  final String slug, title, category, excerpt;

  /// Đường dẫn asset của ảnh bìa (`assets/news/...`), null nếu bài không có ảnh đóng gói.
  final String? image;

  /// Ngày đăng dạng ISO `yyyy-MM-dd`.
  final String? date;
  final int readingMinutes;

  final String headline;

  /// Nhóm trên trang danh sách ("Chuẩn bị đón Tết 2027", "Văn hóa và lịch đời sống").
  final String section;
  final String? lead;
  final String? byline;
  final String? updated;

  /// Ảnh bìa trên mạng — chỉ có ở bài lấy thêm từ web sau khi phát hành app.
  final String? imageUrl;
  final String? imageCaption;
  final List<ContentBlock> blocks;
  final List<NewsRelated> related;

  /// Thân bài dạng HTML đã lọc — chỉ có ở bài lấy thêm từ web (chưa qua crawler).
  final String? html;

  /// Bài lấy từ web lúc chạy, chưa nằm trong bản đóng gói.
  bool get isRemote => html != null;

  /// Địa chỉ bài trên web (dùng khi chia sẻ).
  String get url => '${ApiConfig.siteUrl}/tin-tuc/$slug';

  /// Ngày dạng `dd/MM/yyyy` như trên web.
  String? get dateLabel => _vnDate(date);
  String? get updatedLabel => _vnDate(updated);

  static String? _vnDate(String? iso) {
    if (iso == null || iso.length < 10) return null;
    final p = iso.substring(0, 10).split('-');
    return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : null;
  }

  factory NewsArticle.fromJson(Map<String, dynamic> j) => NewsArticle(
        slug: j['slug'] as String? ?? '',
        title: j['title'] as String? ?? '',
        category: j['category'] as String? ?? '',
        excerpt: j['excerpt'] as String? ?? '',
        image: j['image'] as String?,
        date: j['date'] as String?,
        readingMinutes: (j['readingMinutes'] as num?)?.toInt() ?? 1,
        headline: (j['headline'] as String?)?.isNotEmpty == true ? j['headline'] as String : j['title'] as String? ?? '',
        section: j['section'] as String? ?? '',
        lead: j['lead'] as String?,
        byline: j['byline'] as String?,
        updated: j['updated'] as String?,
        imageUrl: j['imageUrl'] as String?,
        imageCaption: j['imageCaption'] as String?,
        blocks: [for (final b in j['blocks'] as List? ?? const []) Map<String, dynamic>.from(b as Map)],
        related: [
          for (final r in j['related'] as List? ?? const []) NewsRelated.fromJson(Map<String, dynamic>.from(r as Map)),
        ],
        html: j['html'] as String?,
      );

  /// Chỉ dùng để lưu cache bài lấy từ web.
  Map<String, dynamic> toJson() => {
        'slug': slug,
        'title': title,
        'category': category,
        'excerpt': excerpt,
        'date': date,
        'readingMinutes': readingMinutes,
        'headline': headline,
        'section': section,
        'lead': lead,
        'imageUrl': imageUrl,
        'html': html,
      };
}

/// Liên kết có nhãn (đích là đường dẫn của web, vd `/lich-am`).
class NewsLink {
  const NewsLink(this.text, this.href);

  final String text, href;

  static List<NewsLink> listFrom(Object? raw) => [
        for (final i in raw as List? ?? const [])
          NewsLink((i as Map)['text'] as String? ?? '', i['href'] as String? ?? ''),
      ];
}

class NewsSection {
  const NewsSection({required this.title, required this.slugs, this.featureTitle, this.featureText, this.featureHref});

  final String title;
  final List<String> slugs;

  /// Thẻ nổi bật đầu nhóm, dẫn sang một trang khác của web (vd `/tet-2027`).
  final String? featureTitle, featureText, featureHref;
}

/// Phần chữ của trang danh sách `/tin-tuc`.
class NewsPageInfo {
  const NewsPageInfo({
    this.eyebrow = 'CẨM NANG LỘC ĐẦU NĂM',
    this.title = 'Cẩm nang Tết Việt',
    this.description = '',
    this.coverKicker = '',
    this.coverTitle = '',
    this.coverText = '',
    this.coverImage,
    this.sections = const [],
    this.linksTitle = '',
    this.links = const [],
  });

  final String eyebrow, title, description;
  final String coverKicker, coverTitle, coverText;
  final String? coverImage;
  final List<NewsSection> sections;
  final String linksTitle;
  final List<NewsLink> links;

  factory NewsPageInfo.fromJson(Map<String, dynamic> j) {
    final cover = (j['cover'] as Map?) ?? const {};
    final links = (j['links'] as Map?) ?? const {};
    return NewsPageInfo(
      eyebrow: j['eyebrow'] as String? ?? '',
      title: j['title'] as String? ?? '',
      description: j['description'] as String? ?? '',
      coverKicker: cover['kicker'] as String? ?? '',
      coverTitle: cover['title'] as String? ?? '',
      coverText: cover['text'] as String? ?? '',
      coverImage: cover['image'] as String?,
      sections: [
        for (final s in j['sections'] as List? ?? const [])
          NewsSection(
            title: (s as Map)['title'] as String? ?? '',
            slugs: [for (final x in s['slugs'] as List? ?? const []) x as String],
            featureTitle: (s['feature'] as Map?)?['title'] as String?,
            featureText: (s['feature'] as Map?)?['text'] as String?,
            featureHref: (s['feature'] as Map?)?['href'] as String?,
          ),
      ],
      linksTitle: links['title'] as String? ?? '',
      links: NewsLink.listFrom(links['items']),
    );
  }
}

/// Nguồn dữ liệu Cẩm nang.
///
/// 1. Luôn đọc bản đóng gói `assets/news/articles.json` trước (chạy offline).
/// 2. Nếu có mạng, đọc trang `/tin-tuc` của web để lấy thêm bài MỚI chưa có trong
///    bản đóng gói; kết quả lưu ở shared_preferences. Mọi lỗi mạng đều bị nuốt.
abstract final class NewsRepository {
  static const _asset = 'assets/news/articles.json';
  static const _cacheKey = 'news.remote.v1';
  static const _cacheAtKey = 'news.remote.at';
  static const _minRefreshGap = Duration(hours: 6);
  static const _timeout = Duration(seconds: 12);

  static List<NewsArticle>? _bundled;
  static NewsPageInfo _page = const NewsPageInfo();
  static List<NewsArticle> _remote = const [];
  static Future<void>? _loading;
  static Future<bool>? _refreshing;

  /// Tăng mỗi khi web trả về bài mới — màn hình nghe để vẽ lại.
  static final ValueNotifier<int> revision = ValueNotifier(0);

  /// Toàn bộ bài, mới nhất ở đầu theo thứ tự của web. Không bao giờ ném lỗi.
  static Future<List<NewsArticle>> all() async {
    await _ensureLoaded();
    unawaited(refresh());
    return _merged();
  }

  static Future<NewsArticle?> bySlug(String slug) async {
    await _ensureLoaded();
    for (final a in _merged()) {
      if (a.slug == slug) return a;
    }
    return null;
  }

  /// Chữ của trang danh sách (tiêu đề, bìa, các nhóm bài).
  static Future<NewsPageInfo> page() async {
    await _ensureLoaded();
    return _page;
  }

  /// Hỏi web xem có bài mới không. Trả về true nếu danh sách thay đổi.
  /// [force] bỏ qua giới hạn 6 giờ (dùng cho kéo-để-làm-mới).
  static Future<bool> refresh({bool force = false}) {
    return _refreshing ??= _refresh(force).whenComplete(() => _refreshing = null);
  }

  // ------------------------------------------------------------ nội bộ

  static List<NewsArticle> _merged() {
    final bundled = _bundled ?? const <NewsArticle>[];
    final known = {for (final a in bundled) a.slug};
    // Bài mới từ web đứng trước vì web cũng xếp bài mới lên đầu.
    return [..._remote.where((a) => !known.contains(a.slug)), ...bundled];
  }

  static Future<void> _ensureLoaded() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      final data = jsonDecode(await rootBundle.loadString(_asset)) as Map<String, dynamic>;
      _bundled = [
        for (final a in data['articles'] as List? ?? const []) NewsArticle.fromJson(Map<String, dynamic>.from(a as Map)),
      ];
      _page = NewsPageInfo.fromJson(Map<String, dynamic>.from(data['page'] as Map? ?? const {}));
    } catch (_) {
      _bundled = const [];
    }
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_cacheKey);
      if (raw != null) {
        _remote = [
          for (final a in jsonDecode(raw) as List) NewsArticle.fromJson(Map<String, dynamic>.from(a as Map)),
        ];
      }
    } catch (_) {
      _remote = const [];
    }
  }

  static Future<bool> _refresh(bool force) async {
    try {
      await _ensureLoaded();
      final prefs = await SharedPreferences.getInstance();
      final last = prefs.getInt(_cacheAtKey) ?? 0;
      final age = DateTime.now().millisecondsSinceEpoch - last;
      if (!force && age >= 0 && age < _minRefreshGap.inMilliseconds) return false;

      final res = await http.get(Uri.parse('${ApiConfig.siteUrl}/tin-tuc')).timeout(_timeout);
      if (res.statusCode != 200) return false;
      final cards = parseListing(utf8.decode(res.bodyBytes, allowMalformed: true));
      if (cards.isEmpty) return false;

      final known = {for (final a in _bundled ?? const <NewsArticle>[]) a.slug};
      final cached = {for (final a in _remote) a.slug: a};
      final next = <NewsArticle>[];
      for (final c in cards) {
        if (known.contains(c.slug)) continue;
        final old = cached[c.slug];
        if (old != null && old.date == c.date) {
          next.add(old);
          continue;
        }
        // Bài mới: lấy thân bài. Lỗi ở một bài không làm hỏng các bài khác.
        try {
          final page = await http.get(Uri.parse('${ApiConfig.siteUrl}/tin-tuc/${c.slug}')).timeout(_timeout);
          if (page.statusCode != 200) continue;
          final body = sanitizeArticle(utf8.decode(page.bodyBytes, allowMalformed: true));
          if (body == null) continue;
          final words = body.html.replaceAll(RegExp(r'<[^>]+>'), ' ').trim().split(RegExp(r'\s+')).length;
          next.add(NewsArticle(
            slug: c.slug,
            title: c.title,
            category: c.category.isEmpty ? 'Cẩm nang' : c.category,
            excerpt: c.excerpt,
            date: c.date,
            section: c.section,
            imageUrl: c.imageUrl,
            lead: c.excerpt,
            headline: body.headline.isEmpty ? c.title : body.headline,
            readingMinutes: (words / 200).round().clamp(1, 60),
            html: body.html,
          ));
        } catch (_) {
          if (old != null) next.add(old);
        }
      }

      await prefs.setInt(_cacheAtKey, DateTime.now().millisecondsSinceEpoch);
      final before = _remote.map((a) => '${a.slug}@${a.date}').join('|');
      final after = next.map((a) => '${a.slug}@${a.date}').join('|');
      if (before == after) return false;
      _remote = next;
      await prefs.setString(_cacheKey, jsonEncode([for (final a in next) a.toJson()]));
      revision.value++;
      return true;
    } catch (_) {
      return false; // offline / web đổi cấu trúc: dùng tiếp bản đang có
    }
  }

  // ------------------------------------------------------------ đọc HTML của web
  // Bản rút gọn của `crawler/news_crawl.py` (parse_listing): chỉ cần đủ để nhận ra bài mới.

  static final _tag = RegExp(r'<[^>]+>');

  static String _text(String html) => _unescape(html.replaceAll(_tag, ' ')).replaceAll(RegExp(r'\s+'), ' ').trim();

  static String _unescape(String s) => s
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#x27;', "'")
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&nbsp;', ' ');

  /// `/_next/image?url=%2Fa.png&w=..` hoặc `/a.png` -> URL tuyệt đối của file gốc.
  static String? _imageUrl(String? src) {
    if (src == null || src.isEmpty) return null;
    var s = _unescape(src);
    final m = RegExp(r'[?&]url=([^&]+)').firstMatch(s);
    if (s.contains('/_next/image') && m != null) s = Uri.decodeComponent(m.group(1)!);
    if (s.startsWith('http')) return s;
    return s.startsWith('/') ? '${ApiConfig.siteUrl}$s' : null;
  }

  /// Các thẻ bài ở trang `/tin-tuc`.
  @visibleForTesting
  static List<({String slug, String title, String category, String excerpt, String? date, String? imageUrl, String section})>
      parseListing(String html) {
    final out = <({
      String slug,
      String title,
      String category,
      String excerpt,
      String? date,
      String? imageUrl,
      String section
    })>[];
    final main = RegExp(r'<main\b[\s\S]*?</main>').firstMatch(html)?.group(0) ?? html;
    final heads = RegExp(r'<h2\b[^>]*>([\s\S]*?)</h2>').allMatches(main).toList();
    for (final m in RegExp(r'<article\b[\s\S]*?</article>').allMatches(main)) {
      final card = m.group(0)!;
      final slug = RegExp(r'href="/tin-tuc/([^"/?#]+)"').firstMatch(card)?.group(1);
      final h3 = RegExp(r'<h3\b[^>]*>([\s\S]*?)</h3>').firstMatch(card);
      if (slug == null || h3 == null) continue;
      final ps = RegExp(r'<p\b[^>]*>([\s\S]*?)</p>').allMatches(card).toList();
      final before = ps.where((p) => p.start < h3.start).map((p) => _text(p.group(1)!)).toList();
      final after = ps.where((p) => p.start > h3.start).map((p) => _text(p.group(1)!)).toList();
      var section = '';
      for (final h in heads) {
        if (h.start < m.start) section = _text(h.group(1)!);
      }
      out.add((
        slug: slug,
        title: _text(h3.group(1)!),
        category: before.isEmpty ? '' : before.first,
        excerpt: after.isEmpty ? '' : after.first,
        date: RegExp(r'dateTime="(\d{4}-\d{2}-\d{2})').firstMatch(card)?.group(1),
        imageUrl: _imageUrl(RegExp(r'<img\b[^>]*\ssrc="([^"]+)"').firstMatch(card)?.group(1)),
        section: section,
      ));
    }
    return out;
  }

  /// Lấy `<article>` của trang bài viết và lọc còn HTML nội dung (không script/nút/điều hướng).
  @visibleForTesting
  static ({String headline, String html})? sanitizeArticle(String page) {
    final start = page.indexOf('<article');
    final end = page.lastIndexOf('</article>');
    if (start < 0 || end <= start) return null;
    var h = page.substring(page.indexOf('>', start) + 1, end);
    final headline = _text(RegExp(r'<h1\b[^>]*>([\s\S]*?)</h1>').firstMatch(h)?.group(1) ?? '');
    // <header> chỉ chứa tiêu đề/ngày/mô tả — màn chi tiết đã tự vẽ các phần đó.
    for (final t in ['script', 'style', 'svg', 'nav', 'button', 'header', 'noscript']) {
      h = h.replaceAll(RegExp('<$t\\b[\\s\\S]*?</$t>', caseSensitive: false), '');
    }
    h = h.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
    // Bỏ thuộc tính trình bày của web; kiểu chữ do app quyết định.
    h = h.replaceAll(RegExp(r'\s(?:class|style|srcSet|sizes|loading|decoding|data-[\w-]+|aria-[\w-]+|item\w+)="[^"]*"'), '');
    h = h.replaceAllMapped(RegExp(r'(<img\b[^>]*\ssrc=")([^"]+)(")'), (m) {
      final url = _imageUrl(m.group(2));
      return url == null ? m.group(0)! : '${m.group(1)}$url${m.group(3)}';
    });
    if (_text(h).isEmpty) return null;
    return (headline: headline, html: h);
  }
}
