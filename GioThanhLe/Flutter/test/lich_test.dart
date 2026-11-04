import 'package:flutter_test/flutter_test.dart';
import 'package:gio_thanh_le/lich.dart';
import 'package:http/http.dart' as http;

void main() {
  test('đọc đủ lịch năm từ web', () async {
    final res = await http.get(Uri.parse('https://netdepconggiao.com/lich-cong-giao/'));
    final y = parseLich(extractLichText(res.body));
    expect(y.days.length, 365);
    final d = y.days[DateTime(2026, 6, 12)]!;
    expect(d.text, contains('THÁNH TÂM'));
    expect(d.text, contains('Linh mục'));
    expect(d.rank, LeRank.trong);
    expect(y.monthTitles[6], contains('Thánh Tâm'));
    expect(y.days[DateTime(2026, 12, 31)]!.text, contains('Tạ ơn cuối năm'));
  });
}
