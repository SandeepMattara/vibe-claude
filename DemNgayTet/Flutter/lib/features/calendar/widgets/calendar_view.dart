import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../app/routes.dart';
import '../../widget_promo/widget_promo.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/location/device_location.dart';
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
import '../logic/weather_codes.dart';
import 'event_detail_screen.dart';
import 'hourly_forecast_screen.dart';
import 'lunar_converter_sheet.dart';
import 'month_grid.dart';
import 'rich_segments.dart';
import 'task_sheet.dart';
import '../data/task_store.dart';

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
  _WeatherInfo? _weather;
  List<GEvent> _dayEvents = [];
  final _forecastByDay = <String, String>{}; // 'YYYY-MM-DD' -> emoji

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
    WidgetPromo.instance.addListener(_onGcal);
    _gcal.restore();
    TaskStore.instance.load();
    TaskStore.instance.addListener(_onGcal);
    _weather = _WeatherInfo.loading;
    _fetchWeather(_selected);
    _loadEvents(_selected);
  }

  final _gcal = GoogleCalendarSync.instance;
  void _onGcal() {
    if (!mounted) return;
    _dayEvents = _gcal.eventsOn(_selected);
    setState(() {});
  }

  @override
  void dispose() {
    _clock?.cancel();
    _gcal.removeListener(_onGcal);
    WidgetPromo.instance.removeListener(_onGcal);
    TaskStore.instance.removeListener(_onGcal);
    _scroll.dispose();
    super.dispose();
  }

  void _select(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    if (day.year < _minYear || day.year > _maxYear) return;
    setState(() {
      _selected = day;
      _showReading = false;
      _weather = _WeatherInfo.loading;
      _dayEvents = [];
    });
    _fetchWeather(day);
    _loadEvents(day);
  }

  // Fetch once; cache covers the full 16-day window.
  bool _forecastFetched = false;

  Future<void> _fetchWeather(DateTime date) async {
    // Ảnh App Store: emoji thời tiết không vẽ được trên simulator iOS 26 → bỏ thời tiết.
    if (const bool.fromEnvironment('SCREENSHOT')) {
      if (mounted) setState(() => _weather = null);
      return;
    }
    // Lần đầu: xin quyền vị trí để lấy thời tiết đúng nơi đang ở.
    await DeviceLocation.resolve();
    if (!mounted) return;
    // Fetch grid forecast only once per session.
    if (!_forecastFetched) {
      _forecastFetched = true;
      _fetchForecastGrid();
    }
    _loadDayWeather(date);
  }

  Future<void> _fetchForecastGrid() async {
    try {
      final url = Uri.parse(
        'https://api.open-meteo.com/v1/forecast?latitude=$weatherLat&longitude=$weatherLon'
        '&daily=weathercode&timezone=Asia%2FHo_Chi_Minh&forecast_days=16',
      );
      final res = await http.get(url).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200 || !mounted) return;
      final daily = (jsonDecode(res.body) as Map)['daily'] as Map<String, dynamic>;
      final dates = (daily['time'] as List).cast<String>();
      final codes = daily['weathercode'] as List;
      final map = <String, String>{};
      for (var i = 0; i < dates.length; i++) {
        map[dates[i]] = weatherEmoji(codes[i] as int);
      }
      setState(() { _forecastByDay..clear()..addAll(map); });
    } catch (_) {}
  }

  Future<void> _loadDayWeather(DateTime date) async {
    try {
      final dateStr = '${date.year}-${date.month.toString().padLeft(2,'0')}-${date.day.toString().padLeft(2,'0')}';
      final url = Uri.parse(
        'https://api.open-meteo.com/v1/forecast?latitude=$weatherLat&longitude=$weatherLon'
        '&daily=temperature_2m_max,temperature_2m_min,weathercode,precipitation_sum,windspeed_10m_max,uv_index_max'
        '&timezone=Asia%2FHo_Chi_Minh&forecast_days=16',
      );
      final res = await http.get(url).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200 || !mounted) return;
      final daily = (jsonDecode(res.body) as Map)['daily'] as Map<String, dynamic>;
      final dates = (daily['time'] as List).cast<String>();
      final idx = dates.indexOf(dateStr);
      if (idx < 0 || !mounted) {
        setState(() => _weather = null);
        return;
      }
      final code = (daily['weathercode'] as List)[idx] as int;
      final tMax = (daily['temperature_2m_max'] as List)[idx];
      final tMin = (daily['temperature_2m_min'] as List)[idx];
      final rain = (daily['precipitation_sum'] as List)[idx];
      final wind = (daily['windspeed_10m_max'] as List)[idx];
      final uv = (daily['uv_index_max'] as List)[idx];
      setState(() => _weather = _WeatherInfo(
        emoji: weatherEmoji(code),
        label: weatherLabel(code),
        tMin: (tMin as num?)?.round() ?? 0,
        tMax: (tMax as num?)?.round() ?? 0,
        rain: (rain as num?)?.toDouble(),
        wind: (wind as num?)?.toDouble(),
        uv: (uv as num?)?.round(),
      ));
    } catch (_) {
      if (mounted) setState(() => _weather = null);
    }
  }



  Future<void> _loadEvents(DateTime day) async {
    final events = _gcal.eventsOn(day);
    if (mounted) setState(() => _dayEvents = events);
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
                  events: _dayEvents,
                  onPrev: _selected.isAfter(DateTime(_minYear, 1, 1)) ? () => _shiftDay(-1) : null,
                  onNext: _selected.isBefore(DateTime(_maxYear, 12, 31)) ? () => _shiftDay(1) : null,
                  onAddTask: () async {
                    final task = await showTaskSheet(context, initialDate: _selected);
                    if (task != null) TaskStore.instance.add(task);
                  },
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
              const SizedBox(height: 12),
              // Mỗi node trên ô ngày có đúng một dòng thông tin ở đây — ô vừa
              // có thời tiết vừa có sự kiện thì hiện đủ 2 dòng (xem [_nodeRows]).
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: _nodeRows(content),
                ),
              ),
              if (WidgetPromo.instance.shouldShow) ...[
                const SizedBox(height: 16),
                const WidgetPromoCard(),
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

  /// Một dòng thông tin cho mỗi node của ngày đang chọn, theo đúng thứ tự node
  /// vẽ trên ô lưới ([MonthGrid._cell]): thời tiết (emoji) hoặc ngày lễ (chấm
  /// đỏ) trước, rồi sự kiện (chấm đậm). Ô có 2 node → ở đây có 2 dòng.
  ///
  /// Ngày không có node nào thì danh sách rỗng, [AnimatedSize] co lại hết.
  List<Widget> _nodeRows(CalendarContent content) {
    final rows = <Widget>[];

    if (_weather != null) {
      rows.add(
        _weather!.isLoading
            ? SizedBox(
                height: 4,
                child: LinearProgressIndicator(
                  color: AppColors.primaryDark,
                  backgroundColor: AppColors.line,
                ),
              )
            : _weatherRow(_weather!),
      );
    }

    final holidays = content.holidays.on(_selected);
    if (holidays.isNotEmpty) rows.add(_holidayRow(holidays));

    if (_dayEvents.isNotEmpty) rows.add(_eventRow(_dayEvents));

    // Việc cần làm cũng tạo chấm trên lưới → liệt kê ngay dưới lưới (xoá / xem ghi chú tại đây).
    final tasks = TaskStore.instance.tasksOn(_selected);
    if (tasks.isNotEmpty) rows.add(_tasksCard(tasks));

    // Chèn khoảng hở giữa các dòng, không thêm ở đầu/cuối.
    return [
      for (final (i, r) in rows.indexed) ...[
        if (i > 0) const SizedBox(height: 8),
        r,
      ],
    ];
  }

  /// Khung chung cho mọi dòng node — giữ đúng dáng thẻ thời tiết vốn có.
  ///
  /// [onTap] khác null thì cả thẻ bấm được và có mũi tên ">" ở cuối, để nhìn là
  /// biết dòng nào mở được trang chi tiết (thời tiết, sự kiện) và dòng nào
  /// chỉ để đọc (ngày lễ).
  Widget _nodeCard({
    required Widget leading,
    String? header,
    required String title,
    Color? titleColor,
    List<String> lines = const [],
    VoidCallback? onTap,
    String? semanticHint,
  }) {
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        leading,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (header != null)
                Text(
                  header,
                  style: AppText.sans(size: 14, weight: FontWeight.w700),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              Text(
                title,
                style: AppText.sans(size: 14, weight: FontWeight.w700, color: titleColor),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              for (final l in lines)
                Text(l, style: AppText.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        if (onTap != null) ...[
          const SizedBox(width: 8),
          Icon(Icons.chevron_right, size: 20, color: AppColors.inkMuted),
        ],
      ],
    );

    // AppCard đã có sẵn onTap (Material + InkWell + clip bo góc) — dùng luôn
    // thay vì tự lồng thêm một InkWell nữa.
    final card = AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      onTap: onTap,
      child: row,
    );
    if (onTap == null) return card;
    return Semantics(button: true, label: semanticHint ?? title, child: card);
  }

  /// Chấm tròn cùng màu/dáng với node trên ô lưới, để nhìn là biết dòng này
  /// ứng với chấm nào.
  static Widget _nodeDot(Color c) => Container(
        width: 12,
        height: 12,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(shape: BoxShape.circle, color: c),
      );

  void _openHourly() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => HourlyForecastScreen(date: _selected),
    ));
  }

  void _openEvents() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => EventDetailScreen(date: _selected, events: _dayEvents),
    ));
  }

  Widget _weatherRow(_WeatherInfo w) => _nodeCard(
        onTap: _openHourly,
        semanticHint: 'Xem thời tiết theo giờ',
        leading: Text(w.emoji, style: const TextStyle(fontSize: 28)),
        header: '📍 ${DeviceLocation.place}',
        title: w.label,
        titleColor: AppColors.primaryDark,
        lines: [
          '${w.tMin}° – ${w.tMax}°C',
          if ((w.rain != null && w.rain! > 0) || w.wind != null || w.uv != null)
            [
              if (w.rain != null && w.rain! > 0) '🌧 ${w.rain!.toStringAsFixed(1)} mm',
              if (w.wind != null) '💨 ${w.wind!.round()} km/h',
              if (w.uv != null) '☀ UV ${w.uv}',
            ].join('  '),
        ],
      );

  Widget _holidayRow(List<HolidayOccurrence> holidays) => _nodeCard(
        leading: _nodeDot(AppColors.tetRed),
        title: holidays.first.rule.name,
        lines: [for (final h in holidays.skip(1)) h.rule.name],
      );

  Widget _tasksCard(List<CalendarTask> tasks) => AppCard(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final t in tasks)
              GestureDetector(
                onTap: () {
                  final note = t.note;
                  if (note == null || note.trim().isEmpty) return;
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(t.title, style: AppText.sans(size: 16, weight: FontWeight.w700)),
                      content: Text(note.trim(), style: AppText.body),
                      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đóng'))],
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: Color(t.color ?? 0xFFFFC107),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      t.title,
                      style: AppText.sans(size: 13, weight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (t.priority != TaskPriority.none)
                    Text(
                      ['', '!', '!!', '!!!'][t.priority.index],
                      style: AppText.sans(size: 12, color: AppColors.primaryDark, weight: FontWeight.w700),
                    ),
                  GestureDetector(
                    onTap: () => TaskStore.instance.remove(t.id),
                    child: Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: Icon(Icons.close, size: 14, color: AppColors.inkMuted),
                    ),
                  ),
                ]),
              ),
            ),
          ],
        ),
      );

  Widget _eventRow(List<GEvent> events) {
    final one = events.length == 1;
    String line(GEvent e) {
      final when = e.allDay ? 'Cả ngày' : '${_DayCard._fmtTime(e.start)} – ${_DayCard._fmtTime(e.end)}';
      return one ? when : '$when · ${e.title}';
    }

    return _nodeCard(
      onTap: _openEvents,
      semanticHint: one ? 'Xem chi tiết sự kiện' : 'Xem ${events.length} sự kiện',
      leading: _nodeDot(AppColors.primaryDeep),
      title: one ? events.first.title : '${events.length} sự kiện',
      lines: [
        for (final e in events) line(e),
        if (one && events.first.calendarName != null) events.first.calendarName!,
      ],
    );
  }

  Widget _controls(VietLunar lunar) {
    const btnStyle = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(0, 40)),
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    return Row(
      children: [
        Flexible(
          child: Semantics(
            label: 'Chọn ngày',
            child: OutlinedButton(
              onPressed: _pickDate,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.ink,
                side: BorderSide(color: AppColors.lineStrong),
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: const StadiumBorder(),
                textStyle: AppText.sans(size: 13.5, weight: FontWeight.w700),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(_fmt(_selected), overflow: TextOverflow.ellipsis),
            ),
          ),
        ),
        const SizedBox(width: 6),
        OutlinedButton(
          onPressed: _todayInRange ? () => _select(_today) : null,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.ink,
            side: BorderSide(color: AppColors.lineStrong),
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape: const StadiumBorder(),
            textStyle: AppText.sans(size: 13.5, weight: FontWeight.w700),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text('Hôm nay'),
        ),
        const SizedBox(width: 6),
        OutlinedButton(
          onPressed: () => _convert(lunar),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.ink,
            side: BorderSide(color: AppColors.lineStrong),
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape: const StadiumBorder(),
            textStyle: AppText.sans(size: 13.5, weight: FontWeight.w700),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text('Âm ⇄ Dương'),
        ),
      ],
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
                eventKeys: {
                  ..._gcal.eventDayKeys(y, m),
                  ...TaskStore.instance.taskDayKeys(y, m),
                },
                forecastByDay: _forecastByDay,
                onSelect: _select,
              ),
            ),
            const SizedBox(height: 10),
            _calendarSyncRow(),
          ],
        ),
      ),
    );
  }

  Widget _calendarSyncRow() {
    final gcal = _gcal;
    if (gcal.connected) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
        child: Row(children: [
          Icon(Icons.check_circle_outline, size: 14, color: AppColors.good),
          const SizedBox(width: 6),
          Expanded(child: Text('Đã kết nối lịch trên máy', style: AppText.caption.copyWith(color: AppColors.good))),
          GestureDetector(
            onTap: () => Navigator.pushNamed(context, '/cai-dat'),
            child: Text('Quản lý', style: AppText.caption.copyWith(color: AppColors.primaryDark, fontWeight: FontWeight.w700)),
          ),
        ]),
      );
    }
    // Chưa kết nối — mời vào Settings
    return GestureDetector(
      onTap: () => Navigator.pushNamed(context, '/cai-dat'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
        child: Row(children: [
          Icon(Icons.sync, size: 14, color: AppColors.primaryDark),
          const SizedBox(width: 6),
          Text('Kết nối lịch Google / lịch trên máy', style: AppText.caption.copyWith(color: AppColors.primaryDark, fontWeight: FontWeight.w600)),
        ]),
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
    required this.events,
    required this.onPrev,
    required this.onNext,
    required this.onAddTask,
  });

  final DateTime date;
  final VietLunar lunar;
  final List<HolidayOccurrence> holidays;
  final List<GEvent> events;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback onAddTask;

  static String _fmtTime(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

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
          if (events.isNotEmpty) ...[
            const SizedBox(height: 10),
            Divider(color: AppColors.line, height: 1),
            const SizedBox(height: 8),
            for (final e in events)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Text(e.meetLink != null ? '📹' : '📅', style: const TextStyle(fontSize: 14)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(e.title, style: AppText.sans(size: 13, weight: FontWeight.w600), maxLines: 2, overflow: TextOverflow.ellipsis),
                          if (!e.allDay)
                            Text(
                              '${_fmtTime(e.start)} – ${_fmtTime(e.end)}',
                              style: AppText.caption,
                            ),
                          if (e.calendarName != null)
                            Text(e.calendarName!, style: AppText.caption),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 10),
          GestureDetector(
            onTap: onAddTask,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(Icons.add_circle_outline, size: 18, color: AppColors.primaryDark),
                  const SizedBox(width: 6),
                  Text(
                    'Thêm công việc',
                    style: AppText.sans(size: 13, weight: FontWeight.w600, color: AppColors.primaryDark),
                  ),
                ],
              ),
            ),
          ),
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

class _WeatherInfo {
  _WeatherInfo({
    required this.emoji,
    required this.label,
    required this.tMin,
    required this.tMax,
    this.rain,
    this.wind,
    this.uv,
  }) : isLoading = false;

  _WeatherInfo._loading()
      : isLoading = true,
        emoji = '',
        label = '',
        tMin = 0,
        tMax = 0,
        rain = null,
        wind = null,
        uv = null;

  static final loading = _WeatherInfo._loading();

  final bool isLoading;
  final String emoji;
  final String label;
  final int tMin;
  final int tMax;
  final double? rain;
  final double? wind;
  final int? uv;
}
