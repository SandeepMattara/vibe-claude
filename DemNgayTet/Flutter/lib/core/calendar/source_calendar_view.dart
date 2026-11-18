import 'package:flutter/material.dart';

import '../lunar/lunar_core.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/app_widgets.dart';
import '../../features/calendar/logic/viet_calendar.dart';
import '../../features/calendar/widgets/month_grid.dart';
import 'event_source.dart';

/// Shared calendar body for Family, Catholic, and Buddhist sources.
/// Shows a month grid with events from [source], selected day event list below.
class SourceCalendarView extends StatefulWidget {
  const SourceCalendarView({
    super.key,
    required this.source,
    this.headerExtension,
  });

  final CalendarEventSource source;

  /// Optional widget shown above the month grid (e.g. Lời Chúa, Phật lịch).
  final Widget? headerExtension;

  @override
  State<SourceCalendarView> createState() => _SourceCalendarViewState();
}

class _SourceCalendarViewState extends State<SourceCalendarView> {
  late DateTime _today;
  late DateTime _selected;
  List<CalendarDayEvent> _dayEvents = [];
  Set<int> _monthEventKeys = {};
  bool _loadingMonth = false;

  @override
  void initState() {
    super.initState();
    final now = LunarCore.nowVn();
    _today = DateTime(now.year, now.month, now.day);
    _selected = _today;
    _loadMonth(_selected.year, _selected.month);
    _loadDay(_selected);
  }

  @override
  void didUpdateWidget(SourceCalendarView old) {
    super.didUpdateWidget(old);
    if (old.source.id != widget.source.id) {
      _loadMonth(_selected.year, _selected.month);
      _loadDay(_selected);
    }
  }

  Future<void> _loadMonth(int year, int month) async {
    if (!mounted) return;
    setState(() => _loadingMonth = true);
    final keys = await widget.source.dayKeysForMonth(year, month);
    if (!mounted) return;
    setState(() {
      _monthEventKeys = keys;
      _loadingMonth = false;
    });
  }

  Future<void> _loadDay(DateTime date) async {
    final events = await widget.source.eventsForDay(date);
    if (!mounted) return;
    setState(() => _dayEvents = events);
  }

  void _select(DateTime d) {
    setState(() {
      _selected = DateTime(d.year, d.month, d.day);
      _dayEvents = [];
    });
    _loadDay(_selected);
  }

  void _shiftMonth(int delta) {
    final d = DateTime(_selected.year, _selected.month + delta, 1);
    _select(d);
    _loadMonth(d.year, d.month);
  }

  @override
  Widget build(BuildContext context) {
    final lunar = VietCalendar.fromDate(_selected);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 16, bottom: 40),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.headerExtension != null) ...[
                widget.headerExtension!,
                const SizedBox(height: 12),
              ],
              AppCard(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Tháng trước',
                          onPressed: () => _shiftMonth(-1),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Expanded(
                          child: Text(
                            'Tháng ${_selected.month}, ${_selected.year}',
                            textAlign: TextAlign.center,
                            style: AppText.h2.copyWith(fontSize: 20),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tháng sau',
                          onPressed: () => _shiftMonth(1),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (_loadingMonth)
                      SizedBox(
                        height: 4,
                        child: LinearProgressIndicator(
                          color: widget.source.accentColor,
                          backgroundColor: AppColors.line,
                        ),
                      ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      child: MonthGrid(
                        key: ValueKey('${widget.source.id}_${_selected.year}_${_selected.month}'),
                        year: _selected.year,
                        month: _selected.month,
                        selected: _selected,
                        today: _today,
                        minYear: 1900,
                        maxYear: 2100,
                        eventKeys: _monthEventKeys,
                        eventDotColor: widget.source.accentColor,
                        onSelect: _select,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _selectedDayCard(lunar),
              if (_dayEvents.isNotEmpty) ...[
                const SizedBox(height: 12),
                _eventsCard(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _selectedDayCard(VietLunar lunar) => AppCard(
    padding: const EdgeInsets.all(16),
    child: Row(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: widget.source.accentColor.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Center(
            child: Text(
              '${_selected.day}',
              style: AppText.serif(size: 28, color: widget.source.accentColor, height: 1),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_selected.day}/${_selected.month}/${_selected.year}',
              style: AppText.bodyStrong,
            ),
            Text(
              '${lunar.day} tháng ${lunar.month}${lunar.leap ? ' nhuận' : ''} âm lịch',
              style: AppText.caption,
            ),
            Text(
              'Năm ${lunar.canChiYear}',
              style: AppText.caption,
            ),
          ],
        ),
      ],
    ),
  );

  Widget _eventsCard() => AppCard(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Sự kiện ngày ${_selected.day}/${_selected.month}', style: AppText.h2.copyWith(fontSize: 16)),
        const SizedBox(height: 10),
        for (final e in _dayEvents) ...[
          _eventRow(e),
          if (e != _dayEvents.last) const Divider(height: 16),
        ],
      ],
    ),
  );

  Widget _eventRow(CalendarDayEvent e) => Row(
    children: [
      Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: e.color.withValues(alpha: .15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(e.icon ?? Icons.event, size: 20, color: e.color),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(e.title, style: AppText.bodyStrong.copyWith(fontSize: 14)),
            if (e.subtitle != null)
              Text(e.subtitle!, style: AppText.caption),
          ],
        ),
      ),
    ],
  );
}
