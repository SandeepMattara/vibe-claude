import 'package:flutter/foundation.dart';
import 'package:html/parser.dart' show parseFragment;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const _base = 'https://tgpsaigon.net';
const _listPath = '/diem-tin/loi-chua-hang-ngay-10';
const _ua = {'User-Agent': 'Mozilla/5.0 (GioThanhLe app)'};

class LoiChuaItem {
  final String title, url;
  final String? image;
  const LoiChuaItem(this.title, this.url, this.image);
}

class LoiChuaArticle {
  final String title, url;
  final DateTime? date;
  final String verse; // câu Lời Chúa nổi bật (chữ thường, có xuống dòng)
  final String bodyHtml; // phần còn lại, đã bỏ style font của web
  const LoiChuaArticle(
    this.title,
    this.url,
    this.date,
    this.verse,
    this.bodyHtml,
  );
}

Future<String> _get(String url) async {
  final res = await http
      .get(Uri.parse(url), headers: _ua)
      .timeout(const Duration(seconds: 20));
  if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
  return res.body;
}

/// Lấy chữ thuần từ HTML, giữ xuống dòng của <br>.
String _text(String html) =>
    parseFragment(html.replaceAll(RegExp(r'<br\s*/?>'), '\n')).text!
        .replaceAll('\u00a0', ' ')
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .join('\n');

/// Trang danh sách (page bắt đầu từ 1), bài mới nhất đứng đầu.
Future<List<LoiChuaItem>> fetchList(int page) async {
  final prefs = await SharedPreferences.getInstance();
  String html;
  try {
    html = await _get('$_base$_listPath?page=$page');
    if (page == 1) await prefs.setString('lc:list1', html);
  } catch (_) {
    final cached = page == 1 ? prefs.getString('lc:list1') : null;
    if (cached == null) rethrow;
    html = cached;
  }
  final items = <LoiChuaItem>[];
  final re = RegExp(
    r'<div class="article-list-content-inner">\s*<a href="([^"]+)"[^>]*>\s*(?:<img src="([^"]+)")?'
    r'.*?<div class="news-list-content-heading">\s*<a[^>]*>(.*?)</a>',
    dotAll: true,
  );
  for (final m in re.allMatches(html)) {
    items.add(
      LoiChuaItem(
        _text(m[3]!),
        _base + m[1]!,
        m[2] == null ? null : _base + m[2]!,
      ),
    );
  }
  return items;
}

Future<LoiChuaArticle> fetchArticle(String url, {bool refresh = false}) async {
  final prefs = await SharedPreferences.getInstance();
  final key = 'lc:$url';
  String? html = refresh ? null : prefs.getString(key);
  if (html == null) {
    try {
      html = await _get(url);
      final start = html.indexOf('<h1>');
      final end = html.indexOf('article-detail-keyword pull-right');
      // Chỉ cache phần bài viết cho nhẹ.
      if (start >= 0 && end > start) html = html.substring(start, end);
      await prefs.setString(key, html);
    } catch (e) {
      html = prefs.getString(key);
      if (html == null) rethrow;
    }
  }
  return parseArticle(url, html);
}

/// Màu đỏ nhấn mạnh duy nhất được giữ lại từ web.
const kRed = '#b30101';

bool _isRed(String c) {
  c = c.trim().toLowerCase();
  if (c == 'red' || c == 'darkred' || c == 'crimson') return true;
  var hex = RegExp(r'#([0-9a-f]{3,6})').firstMatch(c)?[1];
  int r, g, b;
  if (hex != null) {
    if (hex.length == 3) hex = hex.split('').map((x) => '$x$x').join();
    if (hex.length != 6) return false;
    final v = int.parse(hex, radix: 16);
    r = v >> 16;
    g = (v >> 8) & 0xff;
    b = v & 0xff;
  } else {
    final m = RegExp(r'rgb\((\d+),\s*(\d+),\s*(\d+)').firstMatch(c);
    if (m == null) return false;
    r = int.parse(m[1]!);
    g = int.parse(m[2]!);
    b = int.parse(m[3]!);
  }
  return r > 120 && r - g > 70 && r - b > 70;
}

@visibleForTesting
LoiChuaArticle parseArticle(String url, String html) {
  final title = _text(
    RegExp(r'<h1>(.*?)</h1>', dotAll: true).firstMatch(html)?[1] ?? '',
  );
  final d = RegExp(r'Ngày (\d{2})/(\d{2})/(\d{4})').firstMatch(html);
  final date = d == null
      ? null
      : DateTime(int.parse(d[3]!), int.parse(d[2]!), int.parse(d[1]!));

  var body = html;
  final s = body.indexOf('<div class="article-detail">');
  if (s >= 0) body = body.substring(s + '<div class="article-detail">'.length);
  final e = body.indexOf('article-detail-keyword');
  if (e >= 0) body = body.substring(0, body.lastIndexOf('<div', e));

  // Đoạn căn giữa đầu tiên là câu Lời Chúa nổi bật -> tách riêng.
  var verse = '';
  final first = RegExp(
    r'<p[^>]*text-align:\s*center[^>]*>(.*?)</p>',
    dotAll: true,
  ).firstMatch(body);
  if (first != null && first.start < 400) {
    verse = _text(first[1]!);
    body = body.replaceRange(first.start, first.end, '');
  }

  // Bỏ font/size/margin của web để app tự định dạng, giữ màu + đậm/nghiêng.
  body = body
      .replaceAll(RegExp(r'font-family:(&quot;|[^;"])*;?'), '')
      .replaceAll(RegExp(r'font-size:[^;"]*;?'), '')
      .replaceAll(RegExp(r'margin[-\w]*:[^;"]*;?'), '')
      .replaceAll(RegExp(r'text-align:\s*justify;?'), '')
      .replaceAll(RegExp(r'background[-\w]*:[^;"]*;?'), '')
      .replaceAllMapped(
        RegExp(r'(?<![-\w])color:\s*([^;"]+);?'),
        (m) => _isRed(m[1]!) ? 'color:$kRed;' : '',
      )
      .replaceAll(RegExp(r'<p[^>]*>(\s|&nbsp;)*</p>'), '');

  return LoiChuaArticle(title, url, date, verse, body);
}

/// Bài của hôm nay: tìm trong trang đầu bài có ngày == hôm nay; nếu không có
/// thì lấy bài gần nhất trước hôm nay (web đăng sẵn bài ngày mai).
Future<LoiChuaArticle> fetchToday(List<LoiChuaItem> firstPage) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  for (final it in firstPage.take(4)) {
    final a = await fetchArticle(it.url);
    if (a.date != null && !a.date!.isAfter(today)) return a;
  }
  return fetchArticle(firstPage.first.url);
}
