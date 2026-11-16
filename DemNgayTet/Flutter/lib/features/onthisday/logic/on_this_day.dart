// "Ngày xửa ngày xưa": sự kiện, người sinh, người mất trong ngày này các năm trước.
// Dữ liệu: assets/onthisday/vi.json, rút từ Wikipedia tiếng Việt (CC BY-SA) bằng
// crawler/onthisday_vi_vn_world.py + onthisday_pack.py. Dart thuần — test được.

enum OtdScope { all, vn, world }

enum OtdCategory {
  events('Sự kiện'),
  births('Sinh'),
  deaths('Mất');

  const OtdCategory(this.label);
  final String label;
}

class OtdItem {
  const OtdItem({required this.year, required this.text, required this.vn, this.page});

  factory OtdItem.fromJson(Map<String, dynamic> j) => OtdItem(
    year: j['y'] as int?,
    text: j['t'] as String,
    vn: j['s'] == 'vn',
    page: j['p'] as String?,
  );

  /// Năm âm = trước Công nguyên; null = không rõ năm.
  final int? year;
  final String text;

  /// Liên quan Việt Nam (gắn nhãn tự động theo từ khoá — chỉ đúng tương đối).
  final bool vn;

  /// Bài Wikipedia tiếng Việt để dẫn nguồn.
  final String? page;

  String get yearLabel => year == null ? '' : year! < 0 ? '${-year!} TCN' : '$year';

  String? get url => page == null ? null : 'https://vi.wikipedia.org/wiki/${Uri.encodeComponent(page!.replaceAll(' ', '_'))}';

  bool matches(OtdScope s) => s == OtdScope.all || (s == OtdScope.vn) == vn;
}

class OnThisDay {
  OnThisDay(this._days);

  /// [json]: nội dung assets/onthisday/vi.json.
  factory OnThisDay.fromJson(Map<String, dynamic> json) => OnThisDay({
    for (final e in json.entries)
      e.key: {
        for (final c in OtdCategory.values)
          c: [
            for (final i in ((e.value as Map<String, dynamic>)[c.name] as List? ?? const []))
              OtdItem.fromJson(i as Map<String, dynamic>),
          ],
      },
  });

  final Map<String, Map<OtdCategory, List<OtdItem>>> _days;

  static String keyOf(DateTime d) => '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Các mục của ngày [d] (bỏ qua năm) thuộc [category] và [scope], xếp theo năm tăng dần
  /// (mục không rõ năm để cuối).
  List<OtdItem> items(DateTime d, OtdCategory category, OtdScope scope) {
    final list = [...?_days[keyOf(d)]?[category]]..retainWhere((i) => i.matches(scope));
    list.sort((a, b) {
      if (a.year == null || b.year == null) return a.year == null ? (b.year == null ? 0 : 1) : -1;
      return a.year!.compareTo(b.year!);
    });
    return list;
  }

  int count(DateTime d, OtdScope scope) =>
      OtdCategory.values.fold(0, (s, c) => s + items(d, c, scope).length);
}
