import 'package:flutter_test/flutter_test.dart';
import 'package:gio_thanh_le/loi_chua.dart';
import 'package:http/http.dart' as http;

void main() {
  test('đọc bài Lời Chúa thật từ web', () async {
    final url = 'https://tgpsaigon.net/bai-viet/thu-nam-tuan-31-thuong-nien-nam-ii-thien-chua-giau-long-thuong-xot-lc-15-1-10-64406';
    final html = (await http.get(Uri.parse(url))).body;
    final a = parseArticle(url, html);
    expect(a.title, contains('Thứ Năm tuần 31'));
    expect(a.verse, contains('Lc 15,10'));
  });
}
