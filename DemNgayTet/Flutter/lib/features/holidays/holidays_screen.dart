import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/lunar/lunar_core.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/app_widgets.dart';
import '../calendar/logic/daily_reading.dart';
import 'logic/vn_holidays.dart';

/// "Các ngày lễ": ngày lễ, kỷ niệm tại Việt Nam từ năm nay tới 4 năm sau, chia nhóm
/// dương lịch – âm lịch, mỗi mục có số ngày còn lại (hoặc đã qua).
class HolidaysScreen extends StatefulWidget {
  const HolidaysScreen({super.key});

  @override
  State<HolidaysScreen> createState() => _HolidaysScreenState();
}

class _Data {
  const _Data(this.holidays, this.notes, this.rules);
  final List<VnHoliday> holidays;
  final List<String> notes;

  /// Bộ luật "Luận giải ngày" (Trực + thần Hoàng đạo/Hắc đạo) dùng chung với tab Lịch âm.
  final DailyRules rules;
}

class _HolidaysScreenState extends State<HolidaysScreen> {
  static Future<_Data>? _load;

  /// Số năm hiển thị trên dãy tab: năm nay + 4 năm sau.
  static const _yearCount = 5;

  late final DateTime _today = _vnToday();
  late int _year = _today.year;

  /// Nhóm đang thu gọn: 'solar' / 'lunar' (cả nhóm), 'solar:m11' / 'lunar:m8' (một tháng).
  /// Tính lại mặc định mỗi khi đổi năm (xem [_pastMonths]).
  Set<String> _collapsed = {};
  int? _collapsedForYear;

  /// Tiêu đề tháng có ngày lễ sắp tới gần nhất — tự cuộn tới khi mở màn hình / đổi năm.
  final _focusKey = GlobalKey();
  bool _needFocus = true;

  static DateTime _vnToday() {
    final n = LunarCore.nowVn();
    return DateTime(n.year, n.month, n.day);
  }

  static Future<_Data> _read() async {
    final j = jsonDecode(await rootBundle.loadString('assets/holidays/vn_holidays.json')) as Map<String, dynamic>;
    final rules = jsonDecode(await rootBundle.loadString('assets/calendar/daily_rules.json')) as Map<String, dynamic>;
    return _Data(
      [for (final h in j['items'] as List) VnHoliday.fromJson(h as Map<String, dynamic>)],
      [
        for (final n in j['notes'] as List) n as String,
        'Dòng ngày tốt/xấu tính theo Trực và thần Hoàng đạo/Hắc đạo trong lịch pháp truyền thống, chỉ mang tính tham khảo.',
      ],
      DailyRules(rules),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Data>(
      future: _load ??= _read(),
      builder: (context, snap) {
        final data = snap.data;
        return AppPage(
          title: 'Các ngày lễ',
          reading: true,
          children: [
            _yearTabs(),
            const SizedBox(height: 16),
            if (data == null)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator(color: AppColors.primaryDeep)),
              )
            else
              ..._body(data),
          ],
        );
      },
    );
  }

  /// Dãy năm cuộn ngang (năm nay → +4).
  Widget _yearTabs() {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        itemCount: _yearCount,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final y = _today.year + i;
          final selected = y == _year;
          return ChoiceChip(
            label: Text('Năm $y'),
            selected: selected,
            showCheckmark: false,
            onSelected: (_) => setState(() {
              _year = y;
              _needFocus = true;
            }),
            labelStyle: AppText.sans(
              size: 14,
              weight: FontWeight.w700,
              color: selected ? AppColors.onPrimary : AppColors.ink,
            ),
            selectedColor: AppColors.primary,
            backgroundColor: AppColors.surface,
            side: BorderSide(color: selected ? AppColors.primary : AppColors.lineStrong),
            shape: const StadiumBorder(),
          );
        },
      ),
    );
  }

  static int _solarMonth(HolidayDate d) => d.start.month;
  static int _lunarMonth(HolidayDate d) => d.holiday.month ?? d.lunar.month;

  /// Khoá các tháng (của nhóm [section]) mà mọi ngày lễ đều đã qua → mặc định thu gọn.
  Set<String> _pastMonths(String section, List<HolidayDate> items, int Function(HolidayDate) monthOf) {
    final allPast = <int, bool>{};
    for (final d in items) {
      allPast[monthOf(d)] = (allPast[monthOf(d)] ?? true) && d.daysFrom(_today) < 0;
    }
    return {
      for (final e in allPast.entries)
        if (e.value) '$section:m${e.key}',
    };
  }

  void _toggle(String key) => setState(() => _collapsed.contains(key) ? _collapsed.remove(key) : _collapsed.add(key));

  List<Widget> _body(_Data data) {
    final list = VnHolidays.forYear(data.holidays, _year);
    final solar = list.where((d) => d.holiday.kind == HolidayKind.solar).toList();
    final lunar = list.where((d) => d.holiday.kind == HolidayKind.lunar).toList();
    final offDays = data.holidays.fold<int>(0, (s, h) => s + h.offDays);
    if (_collapsedForYear != _year) {
      _collapsedForYear = _year;
      _collapsed = {..._pastMonths('solar', solar, _solarMonth), ..._pastMonths('lunar', lunar, _lunarMonth)};
    }

    // Tháng dương lịch của ngày lễ sắp tới gần nhất (năm sau: tháng đầu tiên → không cần cuộn).
    final next = solar.where((d) => d.daysFrom(_today) >= 0).firstOrNull;
    final focusMonth = _year == _today.year ? next?.start.month : null;
    if (_needFocus) {
      _needFocus = false;
      if (focusMonth != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final ctx = _focusKey.currentContext;
          if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), alignment: 0.05);
        });
      }
    }

    return [
      Text(
        '${list.length} ngày lễ, kỷ niệm · $offDays ngày nghỉ hưởng nguyên lương',
        textAlign: TextAlign.center,
        style: AppText.caption,
      ),
      const SizedBox(height: 20),
      _section('solar', 'Dương lịch', solar, data.rules, _solarMonth, (m) => 'Tháng $m', focusMonth: focusMonth),
      const SizedBox(height: 24),
      _section('lunar', 'Âm lịch', lunar, data.rules, _lunarMonth, _lunarMonthName),
      const SizedBox(height: 24),
      DisclaimerNote(data.notes.join('\n')),
    ];
  }

  static String _lunarMonthName(int m) => m == 1
      ? 'Tháng Giêng'
      : m == 12
      ? 'Tháng Chạp'
      : 'Tháng $m';

  /// Một nhóm (dương/âm) thu gọn được, chia tiểu mục theo tháng (cũng thu gọn được) theo thứ tự
  /// xuất hiện trong năm. [focusMonth]: tháng được tự cuộn tới.
  Widget _section(
    String key,
    String title,
    List<HolidayDate> items,
    DailyRules rules,
    int Function(HolidayDate) monthOf,
    String Function(int) monthName, {
    int? focusMonth,
  }) {
    final groups = <int, List<HolidayDate>>{};
    for (final d in items) {
      groups.putIfAbsent(monthOf(d), () => []).add(d);
    }
    final open = !_collapsed.contains(key);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => _toggle(key),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
            child: Row(
              children: [
                Expanded(child: Eyebrow(title)),
                Text('${items.length} ngày', style: AppText.caption),
                const SizedBox(width: 4),
                Icon(open ? Icons.expand_less : Icons.expand_more, color: AppColors.inkMuted),
              ],
            ),
          ),
        ),
        if (open)
          for (final e in groups.entries) ...[
            _monthHeader(
              monthName(e.key),
              open: !_collapsed.contains('$key:m${e.key}'),
              count: e.value.length,
              onTap: () => _toggle('$key:m${e.key}'),
              key: e.key == focusMonth ? _focusKey : null,
            ),
            if (!_collapsed.contains('$key:m${e.key}'))
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final (i, d) in e.value.indexed) ...[
                      if (i > 0) Divider(height: 1, indent: 76, color: AppColors.line),
                      _HolidayTile(date: d, today: _today, rules: rules),
                    ],
                  ],
                ),
              ),
          ],
      ],
    );
  }

  Widget _monthHeader(String name, {required bool open, required int count, required VoidCallback onTap, Key? key}) {
    final text = Text(
      name,
      style: AppText.sans(size: 14, weight: FontWeight.w700, color: AppColors.primaryDark),
    );
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
        child: Row(
          children: [
            Expanded(child: text),
            if (!open) Text('$count ngày', style: AppText.caption),
            Icon(open ? Icons.expand_less : Icons.expand_more, size: 20, color: AppColors.inkMuted),
          ],
        ),
      ),
    );
  }
}

class _HolidayTile extends StatefulWidget {
  const _HolidayTile({required this.date, required this.today, required this.rules});

  final HolidayDate date;
  final DateTime today;
  final DailyRules rules;

  @override
  State<_HolidayTile> createState() => _HolidayTileState();
}

class _HolidayTileState extends State<_HolidayTile> {
  bool _open = false;

  HolidayDate get date => widget.date;
  DateTime get today => widget.today;

  static const _weekdays = ['Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy', 'Chủ nhật'];
  static String _two(int n) => n.toString().padLeft(2, '0');
  static String _full(DateTime d) => '${_weekdays[d.weekday - 1]}, ${_two(d.day)}/${_two(d.month)}/${d.year}';
  static String _short(DateTime d) => '${_weekdays[d.weekday - 1]} ${_two(d.day)}/${_two(d.month)}';

  @override
  Widget build(BuildContext context) {
    final h = date.holiday;
    final lunarKind = h.kind == HolidayKind.lunar;
    final left = date.daysFrom(today);
    final past = left < 0;
    final when = h.days > 1 ? '${_short(date.start)} – ${_full(date.end)}' : _full(date.start);
    // Lễ nhiều ngày (Tết mùng 1–4): xét ngày đầu.
    final reading = widget.rules.read(date.lunar);

    return Opacity(
      opacity: past ? 0.6 : 1,
      child: InkWell(
        onTap: () => setState(() => _open = !_open),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _dateBox(lunarKind),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(h.name, style: AppText.sans(size: 15, weight: FontWeight.w700, height: 1.3)),
                    const SizedBox(height: 3),
                    // Lễ âm lịch: thêm dòng ngày dương tương ứng của năm đang chọn.
                    Text(
                      lunarKind ? '$when (dương lịch)' : when,
                      style: AppText.sans(size: 12.5, color: AppColors.inkSoft, height: 1.35),
                    ),
                    if (h.note != null) ...[const SizedBox(height: 2), Text(h.note!, style: AppText.caption)],
                    const SizedBox(height: 4),
                    _readingRow(reading),
                    if (_open) _readingDetail(reading),
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, runSpacing: 4, children: [_status(left), if (h.isOff) _offBadge(h.offDays)]),
                  ],
                ),
              ),
              Icon(_open ? Icons.expand_less : Icons.expand_more, size: 20, color: AppColors.inkMuted),
            ],
          ),
        ),
      ),
    );
  }

  /// Màu theo mức ngày: tốt/khá xanh, bình thường xám, thận trọng cam, nên tránh đỏ.
  static Color _scoreColor(int score) => switch (score) {
    >= 1 => AppColors.good,
    0 => AppColors.inkMuted,
    -1 => AppColors.primaryDeep,
    _ => AppColors.bad,
  };

  /// "Ngày tốt · Trực Thành · Kim Quỹ (Hoàng đạo)".
  Widget _readingRow(DailyReading r) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 9,
        height: 9,
        margin: const EdgeInsets.only(top: 4, right: 6),
        decoration: BoxDecoration(shape: BoxShape.circle, color: _scoreColor(r.score)),
      ),
      Expanded(
        child: Text(
          r.status,
          style: AppText.sans(size: 12.5, weight: FontWeight.w600, color: AppColors.ink, height: 1.35),
        ),
      ),
    ],
  );

  Widget _readingDetail(DailyReading r) {
    Widget line(String label, List<String> items) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: AppText.sans(size: 12.5, weight: FontWeight.w700, color: AppColors.inkSoft),
            ),
            TextSpan(
              text: items.join(', '),
              style: AppText.sans(size: 12.5, color: AppColors.inkSoft, height: 1.4),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        line(widget.rules.goodLabel, r.goodActivities),
        line(widget.rules.badLabel, r.badActivities),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(r.direction, style: AppText.caption),
        ),
      ],
    );
  }

  /// Ô ngày bên trái: ngày dương (lễ dương lịch) hoặc ngày âm (lễ âm lịch).
  Widget _dateBox(bool lunarKind) {
    final h = date.holiday;
    final String big, small;
    if (lunarKind && h.solarTerm == null) {
      big = '${date.lunar.day}/${date.lunar.month}';
      small = 'âm lịch';
    } else {
      big = _two(date.start.day);
      small = 'tháng ${date.start.month}';
    }
    return Container(
      width: 52,
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        color: lunarKind ? AppColors.bgAlt : AppColors.surfaceWarm,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Text(
            big,
            style: AppText.sans(size: 16, weight: FontWeight.w800, color: AppColors.primaryDark, height: 1.1),
          ),
          Text(small, style: AppText.sans(size: 9.5, color: AppColors.inkMuted)),
        ],
      ),
    );
  }

  Widget _status(int left) {
    final (text, bg, fg) = switch (left) {
      < 0 => ('Đã qua', AppColors.line, AppColors.inkSoft),
      0 => (
        date.holiday.days > 1 && today != date.start ? 'Đang diễn ra' : 'Hôm nay',
        AppColors.primaryDeep,
        AppColors.onPrimary,
      ),
      _ => ('Còn $left ngày', AppColors.primary, AppColors.onPrimary),
    };
    return _chip(text, bg, fg);
  }

  // Đỏ Tết ở theme tối là màu nhạt → chữ tối mới đọc được.
  Widget _offBadge(int days) =>
      _chip(days > 1 ? 'NGHỈ $days NGÀY' : 'NGHỈ', AppColors.tetRed, AppColors.isDark ? AppColors.bg : Colors.white);

  static Widget _chip(String text, Color bg, Color fg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
    child: Text(
      text,
      style: AppText.sans(size: 11.5, weight: FontWeight.w700, color: fg),
    ),
  );
}
