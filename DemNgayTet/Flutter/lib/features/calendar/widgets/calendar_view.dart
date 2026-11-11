import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/routes.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/lunar/lunar_core.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/calendar_content.dart';
import '../google/google_calendar.dart';
import '../logic/calendar_extras.dart';
import '../logic/daily_reading.dart';
import '../logic/holidays.dart';
import '../logic/viet_calendar.dart';
import 'lunar_converter_sheet.dart';
import 'google_events_card.dart';
import 'month_grid.dart';
import 'rich_segments.dart';

/// Thân trang lịch, dùng chung cho /lich-am ([year] = null, tra 1900–2100) và
/// /lich-van-nien-NĂM ([year] cố định) — đúng như web dùng một component
/// (chunk `06jd4bw7lrz9v.js`, module 44496) cho cả hai.
class CalendarView extends StatefulWidget {
  const CalendarView({super.key, this.year});

  final int? year;

  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends State<CalendarView> {
  late final Future<CalendarContent> _content = CalendarContent.load();
  final _scroll = ScrollController();

  late DateTime _today;
  late DateTime _selected;
  Timer? _clock;
  bool _showReading = false;

  int get _minYear => widget.year ?? VietCalendar.minYear;
  int get _maxYear => widget.year ?? VietCalendar.maxYear;
  bool get _todayInRange => _today.year >= _minYear && _today.year <= _maxYear;

  static DateTime _vnToday() {
    final n = LunarCore.nowVn();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    _today = _vnToday();
    // Web: /lich-am mở ở hôm nay, /lich-van-nien-NĂM mở ở 01/01 của năm đó.
    _selected = widget.year == null ? _today : DateTime(widget.year!, 1, 1);
    // Web cập nhật "hôm nay" mỗi phút để qua nửa đêm vẫn đúng.
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      final t = _vnToday();
      if (t != _today && mounted) setState(() => _today = t);
    });
    _gcal.addListener(_onGcal);
    _gcal.restore();
  }

  final _gcal = GoogleCalendarSync.instance;
  void _onGcal() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _clock?.cancel();
    _gcal.removeListener(_onGcal);
    _scroll.dispose();
    super.dispose();
  }

  void _select(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    if (day.year < _minYear || day.year > _maxYear) return;
    setState(() {
      _selected = day;
      _showReading = false; // đổi ngày thì bỏ luận giải cũ, như web
    });
  }

  void _shiftMonth(int delta) => _select(DateTime(_selected.year, _selected.month + delta, 1));

  void _shiftDay(int delta) => _select(DateTime(_selected.year, _selected.month, _selected.day + delta));

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selected,
      firstDate: DateTime(_minYear, 1, 1),
      lastDate: DateTime(_maxYear, 12, 31),
      helpText: 'Chọn ngày',
    );
    if (picked != null) _select(picked);
  }

  Future<void> _convert(VietLunar lunar) async {
    final picked = await showLunarConverter(context, initial: lunar);
    if (picked == null || !mounted) return;
    if (picked.year < _minYear || picked.year > _maxYear) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Ngày này thuộc năm dương ${picked.year}, ngoài lịch năm ${widget.year}.'),
      ));
      return;
    }
    _select(picked);
  }

  void _jumpFromOverview(DateTime d) {
    _select(d);
    _scroll.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<CalendarContent>(
      future: _content,
      builder: (context, snap) {
        if (snap.hasError) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: ErrorRetry(message: 'Chưa tải được dữ liệu lịch. Vui lòng mở lại trang.'),
            ),
          );
        }
        final content = snap.data;
        if (content == null) return Center(child: CircularProgressIndicator(color: AppColors.primaryDeep));
        return _body(context, content);
      },
    );
  }

  Widget _body(BuildContext context, CalendarContent content) {
    final pages = content.pages;
    final lunar = VietCalendar.fromDate(_selected);
    final year = widget.year;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.only(top: 16, bottom: 40),
        child: ContentFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageIntro(
                eyebrow: pages.eyebrow,
                title: year != null ? 'Lịch vạn niên $year' : pages.title,
                description: pages.description,
                trailing: Image.asset(
                  'assets/calendar/menu-lich-van-nien-art.webp',
                  width: Responsive.isTablet(context) ? 96 : 60,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(height: 16),
              _controls(lunar),
              const SizedBox(height: 16),
              LayoutBuilder(builder: (context, c) {
                final day = _DayCard(
                  date: _selected,
                  lunar: lunar,
                  holidays: content.holidays.on(_selected),
                  onPrev: _selected.isAfter(DateTime(_minYear, 1, 1)) ? () => _shiftDay(-1) : null,
                  onNext: _selected.isBefore(DateTime(_maxYear, 12, 31)) ? () => _shiftDay(1) : null,
                );
                final grid = _monthCard(content);
                // iPad: thẻ ngày bên trái, lưới tháng bên phải (web: lg:grid-cols-[1fr_2fr]).
                if (c.maxWidth >= 680) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: c.maxWidth >= 900 ? 4 : 5, child: day),
                      const SizedBox(width: 16),
                      Expanded(flex: 7, child: grid),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [day, const SizedBox(height: 16), grid],
                );
              }),
              if (_gcal.connected) ...[
                const SizedBox(height: 16),
                GoogleEventsCard(date: _selected, sync: _gcal),
              ],
              const SizedBox(height: 16),
              _readingCard(content.dailyRules, lunar),
              const SizedBox(height: 16),
              _holidayCard(content.holidays),
              if (year != null) ...[
                const SizedBox(height: 24),
                SectionHeader(eyebrow: 'Cả năm', title: 'Mười hai tháng năm $year'),
                const SizedBox(height: 12),
                AdaptiveGrid(
                  minTile: 300,
                  maxColumns: 3,
                  children: [
                    for (var m = 1; m <= 12; m++)
                      AppCard(
                        padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
                        child: Column(
                          children: [
                            Text('Tháng $m', style: AppText.h3),
                            const SizedBox(height: 4),
                            MonthGrid(
                              year: year,
                              month: m,
                              selected: _selected,
                              today: _today,
                              minYear: _minYear,
                              maxYear: _maxYear,
                              holidayKeys: content.holidays.keysForYear,
                              onSelect: _jumpFromOverview,
                              compact: true,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              _guideCard(pages),
            ],
          ),
        ),
      ),
    );
  }

  static String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Widget _controls(VietLunar lunar) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(
          label: 'Chọn ngày',
          child: GhostButton(label: _fmt(_selected), icon: Icons.calendar_month, onPressed: _pickDate),
        ),
        GhostButton(label: 'Hôm nay', onPressed: _todayInRange ? () => _select(_today) : null),
        GhostButton(label: 'Đổi âm → dương', icon: Icons.swap_horiz, onPressed: () => _convert(lunar)),
        if (widget.year != null)
          TextButton(
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.calendar),
            child: const Text('Lịch âm hôm nay'),
          )
        else
          TextButton(
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.vanNien, arguments: _selected.year),
            child: Text('Lịch vạn niên ${_selected.year}'),
          ),
      ],
    );
  }

  /// Nút đồng bộ / bỏ đồng bộ Google Calendar dưới lưới tháng dương.
  Widget _googleSyncBar() {
    final g = _gcal;
    final email = g.account?.email;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.event_note_outlined, size: 20, color: AppColors.primaryDark),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  g.connected ? 'Đã đồng bộ lịch Google\n$email' : 'Xem lịch họp từ Google Calendar',
                  style: AppText.sans(size: 13, color: AppColors.inkSoft, height: 1.35),
                ),
              ),
              const SizedBox(width: 8),
              g.connected
                  ? GhostButton(label: 'Bỏ đồng bộ', onPressed: g.disconnect)
                  : PrimaryButton(label: 'Đồng bộ', icon: Icons.sync, loading: g.busy, onPressed: g.connect),
            ],
          ),
          if (g.error != null) ...[
            const SizedBox(height: 6),
            Text(g.error!, style: AppText.sans(size: 12.5, color: AppColors.bad)),
          ],
        ],
      ),
    );
  }

  Widget _monthCard(CalendarContent content) {
    final y = _selected.year;
    final m = _selected.month;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 16),
      child: GestureDetector(
        // Vuốt ngang để chuyển tháng.
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -250 && !(y == _maxYear && m == 12)) _shiftMonth(1);
          if (v > 250 && !(y == _minYear && m == 1)) _shiftMonth(-1);
        },
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Tháng trước',
                  onPressed: y == _minYear && m == 1 ? null : () => _shiftMonth(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text('Tháng $m, $y', textAlign: TextAlign.center, style: AppText.h2.copyWith(fontSize: 20)),
                ),
                IconButton(
                  tooltip: 'Tháng sau',
                  onPressed: y == _maxYear && m == 12 ? null : () => _shiftMonth(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: 4),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: MonthGrid(
                key: ValueKey(y * 100 + m),
                year: y,
                month: m,
                selected: _selected,
                today: _today,
                minYear: _minYear,
                maxYear: _maxYear,
                holidayKeys: content.holidays.keysForYear,
                eventKeys: _gcal.eventDayKeys(y, m),
                onSelect: _select,
              ),
            ),
            const SizedBox(height: 8),
            _googleSyncBar(),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                '${content.pages.gridNote} Chấm đỏ là ngày lễ${_gcal.connected ? ', chấm màu nhấn là ngày có lịch Google' : ''}.',
                style: AppText.caption,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _readingCard(DailyRules rules, VietLunar lunar) {
    final r = _showReading ? rules.read(lunar) : null;
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rules.title, style: AppText.h2),
          const SizedBox(height: 8),
          Text(rules.description, style: AppText.body),
          const SizedBox(height: 14),
          if (r == null)
            PrimaryButton(
              label: rules.buttonLabel(_selected.day, _selected.month),
              icon: Icons.auto_awesome,
              onPressed: () => setState(() => _showReading = true),
            )
          else ...[
            Divider(color: AppColors.line, height: 1),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Icon(
                    r.score > 0 ? Icons.wb_sunny_outlined : (r.score < 0 ? Icons.report_outlined : Icons.balance_outlined),
                    size: 20,
                    color: r.score > 0 ? AppColors.good : (r.score < 0 ? AppColors.bad : AppColors.primaryDark),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(r.status, style: AppText.sans(size: 17, weight: FontWeight.w700))),
              ],
            ),
            const SizedBox(height: 14),
            AdaptiveGrid(
              minTile: 260,
              maxColumns: 2,
              children: [
                _activities(rules.goodLabel, r.goodActivities),
                _activities(rules.badLabel, r.badActivities),
              ],
            ),
            const SizedBox(height: 14),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: '${rules.directionLabel} ', style: AppText.bodyStrong),
                TextSpan(text: r.direction),
              ]),
              style: AppText.body,
            ),
            const SizedBox(height: 10),
            Text(r.advice, style: AppText.body),
          ],
        ],
      ),
    );
  }

  Widget _activities(String title, List<String> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppText.bodyStrong),
        const SizedBox(height: 4),
        Text(items.join(', '), style: AppText.body),
      ],
    );
  }

  Widget _holidayCard(HolidayCalendar holidays) {
    final y = _selected.year;
    final list = holidays.forYear(y);
    if (list.isEmpty) return const SizedBox.shrink();
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ngày lễ, Tết năm $y', style: AppText.h2),
          const SizedBox(height: 10),
          AdaptiveGrid(
            minTile: 320,
            maxColumns: 2,
            gap: 0,
            children: [
              for (final o in list)
                InkWell(
                  onTap: () => _jumpFromOverview(o.date),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 62,
                            child: Text(
                              '${o.date.day.toString().padLeft(2, '0')}/${o.date.month.toString().padLeft(2, '0')}',
                              style: AppText.sans(size: 16, weight: FontWeight.w700, color: AppColors.tetRed),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(o.rule.name, style: AppText.bodyStrong),
                                Text(
                                  '${CalendarExtras.weekdayName(o.date)} · âm lịch ${o.lunar.day}/${o.lunar.month}',
                                  style: AppText.caption,
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right, size: 18, color: AppColors.inkMuted),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _guideCard(CalendarPages pages) {
    final notes = widget.year == null ? const <List<Seg>>[] : pages.yearNotes(widget.year!);
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(pages.guideTitle, style: AppText.h2),
          for (final p in [...pages.guideParagraphs, ...notes]) ...[
            const SizedBox(height: 12),
            RichSegments(p),
          ],
          const SizedBox(height: 12),
          RichSegments(pages.guideLinks),
        ],
      ),
    );
  }
}

/// Thẻ "Ngày được chọn": ngày dương lớn, âm lịch, can chi, tiết khí (như web),
/// thêm can chi tháng và giờ hoàng đạo (mở rộng của app).
class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.date,
    required this.lunar,
    required this.holidays,
    required this.onPrev,
    required this.onNext,
  });

  final DateTime date;
  final VietLunar lunar;
  final List<HolidayOccurrence> holidays;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final good = CalendarExtras.auspiciousHours(lunar.jd);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 20, 12, 20),
      child: Column(
        children: [
          Text('Ngày được chọn', style: AppText.bodyStrong),
          const SizedBox(height: 4),
          Row(
            children: [
              IconButton(tooltip: 'Ngày trước', onPressed: onPrev, icon: const Icon(Icons.chevron_left)),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('${date.day}', style: AppText.serif(size: 72, color: AppColors.primaryDark, height: 1.1)),
                ),
              ),
              IconButton(tooltip: 'Ngày sau', onPressed: onNext, icon: const Icon(Icons.chevron_right)),
            ],
          ),
          Text(
            '${CalendarExtras.weekdayName(date)} · ${date.month}/${date.year}',
            textAlign: TextAlign.center,
            style: AppText.bodyStrong,
          ),
          if (holidays.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final h in holidays)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.tetRed.withValues(alpha: .5)),
                    ),
                    child: Text(h.rule.name, style: AppText.sans(size: 12.5, weight: FontWeight.w700, color: AppColors.tetRed)),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Divider(color: AppColors.line, height: 1),
          const SizedBox(height: 16),
          Text('Âm lịch', style: AppText.caption),
          const SizedBox(height: 4),
          Text(
            '${lunar.day} tháng ${lunar.month}${lunar.leap ? ' nhuận' : ''}',
            textAlign: TextAlign.center,
            style: AppText.h1.copyWith(fontSize: 24),
          ),
          const SizedBox(height: 6),
          Text('Năm ${lunar.canChiYear}', style: AppText.sans()),
          const SizedBox(height: 4),
          Text('Tháng ${CalendarExtras.monthCanChi(lunar.month, lunar.year)}', style: AppText.sans(size: 13.5)),
          const SizedBox(height: 4),
          Text('Ngày ${lunar.canChiDay}', style: AppText.sans(size: 13.5)),
          const SizedBox(height: 4),
          Text('Tiết khí: ${VietCalendar.solarTerm(lunar.jd)}', style: AppText.sans(size: 13.5, color: AppColors.inkSoft)),
          const SizedBox(height: 16),
          Divider(color: AppColors.line, height: 1),
          const SizedBox(height: 14),
          Text('Giờ hoàng đạo', style: AppText.caption),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final h in good)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: AppColors.surfaceWarm, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.line)),
                  child: Text('${h.chi} (${h.range})', style: AppText.sans(size: 12.5, weight: FontWeight.w600)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
