import 'package:dem_ngay_tet/features/onthisday/logic/on_this_day.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final otd = OnThisDay.fromJson({
    '11-16': {
      'events': [
        {'y': 1945, 't': 'UNESCO được thành lập.', 's': 'world', 'p': 'UNESCO'},
        {'y': -44, 't': 'Sự kiện cổ đại.', 's': 'world'},
        {'y': 1946, 't': 'Quân Pháp tấn công Hải Phòng.', 's': 'vn', 'p': 'Hải Phòng'},
        {'y': null, 't': 'Không rõ năm.', 's': 'world'},
      ],
      'births': [
        {'y': 1957, 't': 'Một người nổi tiếng.', 's': 'vn'},
      ],
      'deaths': <Map<String, dynamic>>[],
    },
  });
  final day = DateTime(2026, 11, 16);

  test('xếp theo năm tăng dần, TCN trước, không rõ năm cuối', () {
    final years = [for (final i in otd.items(day, OtdCategory.events, OtdScope.all)) i.year];
    expect(years, [-44, 1945, 1946, null]);
  });

  test('lọc Việt Nam / Thế giới', () {
    expect(otd.items(day, OtdCategory.events, OtdScope.vn).map((i) => i.year), [1946]);
    expect(otd.items(day, OtdCategory.events, OtdScope.world).length, 3);
    expect(otd.count(day, OtdScope.vn), 2);
    expect(otd.count(day, OtdScope.all), 5);
  });

  test('bỏ qua năm khi tra ngày, ngày không có dữ liệu thì rỗng', () {
    expect(otd.items(DateTime(1999, 11, 16), OtdCategory.births, OtdScope.all).length, 1);
    expect(otd.items(DateTime(2026, 11, 17), OtdCategory.events, OtdScope.all), isEmpty);
  });

  test('nhãn năm và link Wikipedia', () {
    final all = otd.items(day, OtdCategory.events, OtdScope.all);
    expect(all.first.yearLabel, '44 TCN');
    expect(all[1].yearLabel, '1945');
    expect(all[2].url, 'https://vi.wikipedia.org/wiki/H%E1%BA%A3i_Ph%C3%B2ng');
    expect(all.first.url, isNull);
  });
}
