import 'package:flutter_test/flutter_test.dart';
import 'package:dem_ngay_tet/core/calendar/sources/catholic_source.dart';
import 'package:dem_ngay_tet/features/catholic/data/catholic_calendar_data.dart';
import 'package:dem_ngay_tet/features/catholic/data/loi_chua.dart';
import 'package:dem_ngay_tet/features/catholic/logic/liturgical_engine.dart';

const _sample = '''
<div class="entry-content">
<p>Màu Đen:<br>Ngày thường, Lễ nhớ tự do</p>
<h3>Tháng 11/2026 – Tháng Cầu cho các Linh hồn</h3>
<p><strong>01/11 – Chúa Nhật:</strong><br>CÁC THÁNH NAM NỮ (Lễ Trọng)</p>
<p><strong>02/11 – Thứ Hai:</strong><br>CẦU CHO CÁC TÍN HỮU ĐÃ QUA ĐỜI<br>(Lễ mọi linh hồn)</p>
<p><strong>03/11 – Thứ Ba:</strong><br>Thánh Martinô Porét, Tu sĩ</p>
<p><strong>05/11 – Thứ Năm đầu tháng:</strong><br>Tuần XXXI Thường Niên</p>
<p><strong>08/11 – Chúa Nhật:</strong><br>Chúa Nhật XXXII Thường Niên</p>
<p><strong>12/11 – Thứ Năm:</strong><br>Thánh Giosaphat, Giám mục, Tử đạo (Lễ Nhớ)</p>
<p><strong>15/11 – Chúa Nhật:</strong><br>KÍNH TRỌNG THỂ CÁC THÁNH TỬ ĐẠO VIỆT NAM (Lễ Trọng)</p>
<p><strong>29/11 – Chúa Nhật:</strong><br>CHÚA NHẬT I MÙA VỌNG</p>
<p><strong>31/12 – Thứ Năm:</strong><br>Ngày thứ bảy trong Tuần Bát Nhật Giáng Sinh. Tạ ơn cuối năm.</p>
<p>Lịch phụng vụ</p><p>công giáo</p><p>Xem thêm:</p><p>Kinh Truyền Tin</p>
</div>
<h3 id="reply-title">Bình luận</h3>
''';

void main() {
  setUp(CatholicCalendarData.debugReset);

  test('parses days, month titles and stops at footer', () {
    final y = parseLich(extractLichText(_sample));
    expect(y.days.length, 9);
    expect(y.monthTitles[11], 'Tháng Cầu cho các Linh hồn');
    final d2 = y.days[DateTime(2026, 11, 2)]!;
    expect(d2.text, 'CẦU CHO CÁC TÍN HỮU ĐÃ QUA ĐỜI\n(Lễ mọi linh hồn)');
    expect(y.days[DateTime(2026, 12, 31)]!.text, contains('Tạ ơn cuối năm'));
    expect(y.days[DateTime(2026, 12, 31)]!.text, isNot(contains('Kinh Truyền Tin')));
  });

  test('rank, notable and title', () {
    final y = parseLich(extractLichText(_sample));
    LichDay d(int m, int day) => y.days[DateTime(2026, m, day)]!;
    expect(d(11, 1).rank, LeRank.trong);
    expect(d(11, 1).title, 'CÁC THÁNH NAM NỮ');
    expect(d(11, 12).rank, LeRank.nho);
    expect(d(11, 3).notable, isTrue);
    expect(d(11, 5).notable, isFalse);
    expect(d(11, 8).notable, isFalse);
    expect(d(11, 29).notable, isTrue);
  });

  test('engine prefers web data and derives colors', () {
    CatholicCalendarData.debugLoad(extractLichText(_sample));
    final e = LiturgicalEngine.instance;
    final vn = e.dayInfo(DateTime(2026, 11, 15))!;
    expect(vn.rank, FeastRank.solemnity);
    expect(vn.color, LiturgicalColor.red);
    expect(e.dayInfo(DateTime(2026, 11, 1))!.color, LiturgicalColor.white);
    expect(e.dayInfo(DateTime(2026, 11, 29))!.color, LiturgicalColor.purple);
    expect(e.dayInfo(DateTime(2026, 11, 5))!.color, LiturgicalColor.green);
    final names = e.feastDaysInMonth(2026, 11).map((f) => f.date.day).toList();
    expect(names, [1, 2, 3, 12, 15, 29]);
    // Năm chưa có dữ liệu web: vẫn tính bằng công thức.
    expect(e.dayInfo(DateTime(2027, 3, 28))!.name, 'Lễ Phục Sinh');
  });

  test('CatholicSource returns web events', () async {
    CatholicCalendarData.debugLoad(extractLichText(_sample));
    final events = await const CatholicSource().eventsForMonth(2026, 11);
    expect(events.first.title, 'CÁC THÁNH NAM NỮ');
    expect(events.first.subtitle, 'Lễ Trọng');
    final ferial = await const CatholicSource().eventsForDay(DateTime(2026, 11, 5));
    expect(ferial.single.title, 'Tuần XXXI Thường Niên');
  });

  test('Lời Chúa list and article parsing', () {
    const list = '''
<div class="article-list-content-inner"> <a href="/bai-viet/abc-1"><img src="/x.jpg"></a>
<div class="news-list-content-heading"> <a href="/bai-viet/abc-1">Thứ Năm tuần 33 - Than kh&#243;c</a></div></div>''';
    final items = parseLoiChuaList(list);
    expect(items.single.url, 'https://tgpsaigon.net/bai-viet/abc-1');
    expect(items.single.title, 'Thứ Năm tuần 33 - Than khóc');

    const article = '''<h1>Than khóc Giêrusalem</h1><span>Ngày 19/11/2026</span>
<div class="article-detail"><p style="text-align: center; color: #b30101">Người khóc thương thành<br>(Lc 19,41)</p>
<p style="font-size:14px; color: rgb(0,0,0)">Nội dung bài.</p><div class="article-detail-keyword pull-right"></div>''';
    final a = parseLoiChuaArticle('u', article);
    expect(a.title, 'Than khóc Giêrusalem');
    expect(a.date, DateTime(2026, 11, 19));
    expect(a.verse, 'Người khóc thương thành\n(Lc 19,41)');
    expect(a.bodyHtml, contains('Nội dung bài.'));
    expect(a.bodyHtml, isNot(contains('font-size')));
  });
}
