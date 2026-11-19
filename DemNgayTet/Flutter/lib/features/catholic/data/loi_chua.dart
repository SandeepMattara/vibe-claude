import 'package:flutter/foundation.dart';
import 'package:html/parser.dart' show parseFragment;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Lời Chúa hằng ngày từ tgpsaigon.net (cùng nguồn với app Giờ Thánh Lễ).
const _base = 'https://tgpsaigon.net';
const _listPath = '/diem-tin/loi-chua-hang-ngay-10';
const _ua = {'User-Agent': 'Mozilla/5.0 (DemNgayTet app)'};

class LoiChuaItem {
  const LoiChuaItem(this.title, this.url);
  final String title, url;
}

class LoiChuaArticle {
  const LoiChuaArticle(this.title, this.url, this.date, this.verse, this.bodyHtml);
  final String title, url;
  final DateTime? date;

  /// Câu Lời Chúa nổi bật, dòng cuối thường là "(Lc 15,10)".
  final String verse;
  final String bodyHtml;
}

Future<String> _get(String url) async {
  final res = await http.get(Uri.parse(url), headers: _ua).timeout(const Duration(seconds: 20));
  if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
  return res.body;
}

String _text(String html) => (parseFragment(html.replaceAll(RegExp(r'<br\s*/?>'), '\n')).text ?? '')
    .replaceAll(' ', ' ')
    .split('\n')
    .map((l) => l.trim())
    .where((l) => l.isNotEmpty)
    .join('\n');

Future<List<LoiChuaItem>> fetchLoiChuaList() async {
  final prefs = await SharedPreferences.getInstance();
  String html;
  try {
    html = await _get('$_base$_listPath?page=1');
    await prefs.setString('lc:list1', html);
  } catch (_) {
    final cached = prefs.getString('lc:list1');
    if (cached == null) rethrow;
    html = cached;
  }
  return parseLoiChuaList(html);
}

@visibleForTesting
List<LoiChuaItem> parseLoiChuaList(String html) {
  final re = RegExp(
    r'<div class="article-list-content-inner">\s*<a href="([^"]+)"[^>]*>'
    r'.*?<div class="news-list-content-heading">\s*<a[^>]*>(.*?)</a>',
    dotAll: true,
  );
  return [for (final m in re.allMatches(html)) LoiChuaItem(_text(m[2]!), _base + m[1]!)];
}

Future<LoiChuaArticle> fetchLoiChuaArticle(String url, {bool refresh = false}) async {
  final prefs = await SharedPreferences.getInstance();
  final key = 'lc:$url';
  var html = refresh ? null : prefs.getString(key);
  if (html == null) {
    try {
      html = await _get(url);
      final start = html.indexOf('<h1>');
      final end = html.indexOf('article-detail-keyword pull-right');
      if (start >= 0 && end > start) html = html.substring(start, end);
      await prefs.setString(key, html);
    } catch (_) {
      html = prefs.getString(key);
      if (html == null) rethrow;
    }
  }
  return parseLoiChuaArticle(url, html);
}

/// Màu đỏ nhấn mạnh duy nhất được giữ lại từ web.
const kLoiChuaRed = '#b30101';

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
LoiChuaArticle parseLoiChuaArticle(String url, String html) {
  final title = _text(RegExp(r'<h1>(.*?)</h1>', dotAll: true).firstMatch(html)?[1] ?? '');
  final d = RegExp(r'Ngày (\d{2})/(\d{2})/(\d{4})').firstMatch(html);
  final date = d == null ? null : DateTime(int.parse(d[3]!), int.parse(d[2]!), int.parse(d[1]!));

  var body = html;
  const open = '<div class="article-detail">';
  final s = body.indexOf(open);
  if (s >= 0) body = body.substring(s + open.length);
  final e = body.indexOf('article-detail-keyword');
  if (e >= 0) {
    final cut = body.lastIndexOf('<div', e);
    if (cut >= 0) body = body.substring(0, cut);
  }

  // Đoạn căn giữa đầu tiên là câu Lời Chúa nổi bật -> tách riêng.
  var verse = '';
  final first = RegExp(r'<p[^>]*text-align:\s*center[^>]*>(.*?)</p>', dotAll: true).firstMatch(body);
  if (first != null && first.start < 400) {
    verse = _text(first[1]!);
    body = body.replaceRange(first.start, first.end, '');
  }

  // Bỏ font/size/margin của web để app tự định dạng, giữ màu đỏ + đậm/nghiêng.
  body = body
      .replaceAll(RegExp(r'font-family:(&quot;|[^;"])*;?'), '')
      .replaceAll(RegExp(r'font-size:[^;"]*;?'), '')
      .replaceAll(RegExp(r'margin[-\w]*:[^;"]*;?'), '')
      .replaceAll(RegExp(r'text-align:\s*justify;?'), '')
      .replaceAll(RegExp(r'background[-\w]*:[^;"]*;?'), '')
      .replaceAllMapped(
        RegExp(r'(?<![-\w])color:\s*([^;"]+);?'),
        (m) => _isRed(m[1]!) ? 'color:$kLoiChuaRed;' : '',
      )
      .replaceAll(RegExp(r'<p[^>]*>(\s|&nbsp;)*</p>'), '');

  return LoiChuaArticle(title, url, date, verse, body);
}

/// Bài hôm nay: bài có ngày ≤ hôm nay trong vài bài đầu (web đăng trước bài ngày mai).
Future<LoiChuaArticle> fetchLoiChuaToday() async {
  final list = await fetchLoiChuaList();
  if (list.isEmpty) throw Exception('Không có bài Lời Chúa');
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  for (final it in list.take(4)) {
    final a = await fetchLoiChuaArticle(it.url);
    if (a.date != null && !a.date!.isAfter(today)) return a;
  }
  return fetchLoiChuaArticle(list.first.url);
}
