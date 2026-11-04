import 'package:flutter_test/flutter_test.dart';
import 'package:gio_thanh_le/loi_chua.dart';
import 'package:http/http.dart' as http;

void main() {
  test('chỉ còn màu đỏ', () async {
    for (final url in [
      'https://tgpsaigon.net/bai-viet/thu-tu-tuan-31-thuong-nien-nam-ii-tu-bo-lc-14-25-33-64405',
      'https://tgpsaigon.net/bai-viet/thu-nam-tuan-31-thuong-nien-nam-ii-thien-chua-giau-long-thuong-xot-lc-15-1-10-64406',
    ]) {
      final a = parseArticle(url, (await http.get(Uri.parse(url))).body);
      final colors = RegExp(r'color[:=][^;">]*').allMatches(a.bodyHtml).map((m) => m[0]).toSet();
      expect(colors.where((c) => !c!.contains(kRed)), isEmpty, reason: '$colors');
      expect(a.bodyHtml.contains('<font'), isFalse);
    }
  });
}
