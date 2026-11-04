import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:html/parser.dart' show parseFragment;

const _url = 'https://netdepconggiao.com/lich-cong-giao/';

enum LeRank { trong, kinh, nho, thuong }

class LichDay {
  final DateTime date;
  final String weekday; // "Thứ Năm đầu tháng"...
  final String text;

  LichDay(this.date, this.weekday, this.text);

  LeRank get rank {
    final t = text.toLowerCase();
    if (t.contains('lễ trọng')) return LeRank.trong;
    if (t.contains('lễ kính')) return LeRank.kinh;
    if (t.contains('lễ nhớ')) return LeRank.nho;
    return LeRank.thuong;
  }

  /// Chúa Nhật / lễ trọng ghi CHỮ HOA trên web.
  bool get highlight => rank == LeRank.trong || weekday.startsWith('Chúa Nhật');
}

class LichYear {
  final Map<DateTime, LichDay> days;
  final Map<int, String> monthTitles; // tháng -> "Tháng Kính Thánh Tâm…"
  LichYear(this.days, this.monthTitles);
}

/// Tải lịch mới nhất từ web; lỗi mạng thì dùng bản đã lưu.
Future<LichYear> fetchLich() async {
  final prefs = await SharedPreferences.getInstance();
  String? text;
  try {
    final res = await http
        .get(Uri.parse(_url), headers: {'User-Agent': 'GioThanhLe/1.0'})
        .timeout(const Duration(seconds: 20));
    if (res.statusCode == 200) {
      text = extractLichText(res.body);
      if (parseLich(text).days.length > 300) {
        await prefs.setString('lich:text', text);
      }
    }
  } catch (_) {}
  text ??= prefs.getString('lich:text');
  if (text == null) throw Exception('Không tải được lịch');
  return parseLich(text);
}

String extractLichText(String html) {
  var s = html;
  final i = s.indexOf('<div class="entry-content');
  if (i >= 0) s = s.substring(i);
  final j = s.indexOf('reply-title');
  if (j >= 0) s = s.substring(0, j);
  s = s
      .replaceAll(RegExp(r'<(script|style)[^>]*>.*?</\1>', dotAll: true), '')
      .replaceAll(RegExp(r'<br\s*/?>'), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '\n');
  // Chỉ còn chữ + entity -> để parser giải mã entity.
  return parseFragment(s).text ?? '';
}

LichYear parseLich(String text) {
  final lines = text
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  final monthRe = RegExp(r'^Tháng (\d{1,2})/(\d{4})\s*[–-]?\s*(.*)$');
  final dayRe = RegExp(r'^(\d{2})/(\d{2})\s*[–-]\s*([^:]+):\s*(.*)$');
  final days = <DateTime, LichDay>{};
  final titles = <int, String>{};
  var year = DateTime.now().year;
  DateTime? cur;
  String wd = '';
  final buf = StringBuffer();

  void flush() {
    if (cur != null && buf.isNotEmpty) {
      days[cur!] = LichDay(cur!, wd, buf.toString().trim());
    }
    cur = null;
    buf.clear();
  }

  for (final l in lines) {
    final m = monthRe.firstMatch(l);
    if (m != null) {
      flush();
      year = int.parse(m[2]!);
      if (m[3]!.isNotEmpty) titles[int.parse(m[1]!)] = m[3]!;
      continue;
    }
    final d = dayRe.firstMatch(l);
    if (d != null) {
      flush();
      cur = DateTime(year, int.parse(d[2]!), int.parse(d[1]!));
      wd = d[3]!.trim();
      buf.write(d[4]);
      continue;
    }
    // Dòng nối tiếp của ngày hiện tại (vd "Xin ơn thánh hoá các Linh mục").
    if (cur != null) {
      if (l.length > 160) {
        flush(); // gặp đoạn văn khác của bài -> dừng
      } else {
        buf.write(buf.isEmpty ? l : '\n$l');
      }
    }
  }
  flush();
  return LichYear(days, titles);
}
