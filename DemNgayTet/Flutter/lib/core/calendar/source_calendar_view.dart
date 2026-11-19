import 'package:flutter/material.dart';

import '../lunar/lunar_core.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/app_widgets.dart';
import '../../features/calendar/data/task_store.dart';
import '../../features/calendar/logic/viet_calendar.dart';
import '../../features/calendar/widgets/month_grid.dart';
import '../../features/family/family_event_detail_screen.dart';
import '../../features/family/models/family_models.dart';
import 'event_source.dart';

/// Lịch tháng dùng chung cho Gia đình, Công Giáo, Phật giáo: sự kiện của [source]
/// cộng các việc cần làm thuộc lịch đó (`CalendarTask.calendar == source.id`).
class SourceCalendarView extends StatefulWidget {
  const SourceCalendarView({
    super.key,
    required this.source,
    this.headerExtension,
    this.accentColor,
    this.onSelectedChanged,
  });

  final CalendarEventSource source;

  /// Widget phía trên lưới tháng (Lời Chúa, Phật lịch...).
  final Widget? headerExtension;

  /// Màu nhấn theo theme; mặc định lấy của [source].
  final Color? accentColor;

  /// Báo ngày đang chọn để nút tạo mới dùng làm ngày mặc định.
  final ValueChanged<DateTime>? onSelectedChanged;

  @override
  State<SourceCalendarView> createState() => _SourceCalendarViewState();
}

class _SourceCalendarViewState extends State<SourceCalendarView> {
  late DateTime _today;
  late DateTime _selected;
  List<CalendarDayEvent> _dayEvents = [];
  List<CalendarTask> _dayTasks = [];
  Set<int> _monthEventKeys = {};
  bool _loadingMonth = false;

  Color get _accent => widget.accentColor ?? widget.source.accentColor;

  @override
  void initState() {
    super.initState();
    final now = LunarCore.nowVn();
    _today = DateTime(now.year, now.month, now.day);
    _selected = _today;
    TaskStore.instance.addListener(_reload);
    CalendarData.changed.addListener(_reload);
    TaskStore.instance.load().then((_) => _reload());
  }

  @override
  void dispose() {
    TaskStore.instance.removeListener(_reload);
    CalendarData.changed.removeListener(_reload);
    super.dispose();
  }

  @override
  void didUpdateWidget(SourceCalendarView old) {
    super.didUpdateWidget(old);
    if (old.source.id != widget.source.id) _reload();
  }

  void _reload() {
    _loadMonth(_selected.year, _selected.month);
    _loadDay(_selected);
  }

  Future<void> _loadMonth(int year, int month) async {
    if (!mounted) return;
    setState(() => _loadingMonth = true);
    final keys = await widget.source.dayKeysForMonth(year, month);
    if (!mounted) return;
    setState(() {
      _monthEventKeys = {...keys, ...TaskStore.instance.taskDayKeys(year, month, calendar: widget.source.id)};
      _loadingMonth = false;
    });
  }

  Future<void> _loadDay(DateTime date) async {
    final events = await widget.source.eventsForDay(date);
    if (!mounted || date != _selected) return;
    setState(() {
      _dayEvents = events;
      _dayTasks = TaskStore.instance.tasksOn(date, calendar: widget.source.id);
    });
  }

  void _select(DateTime d) {
    final day = DateTime(d.year, d.month, d.day);
    final monthChanged = day.year != _selected.year || day.month != _selected.month;
    setState(() {
      _selected = day;
      _dayEvents = [];
      _dayTasks = [];
    });
    widget.onSelectedChanged?.call(day);
    if (monthChanged) _loadMonth(day.year, day.month);
    _loadDay(day);
  }

  void _shiftMonth(int delta) => _select(DateTime(_selected.year, _selected.month + delta, 1));

  @override
  Widget build(BuildContext context) {
    final lunar = VietCalendar.fromDate(_selected);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 16, bottom: 96),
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
                        child: LinearProgressIndicator(color: _accent, backgroundColor: AppColors.line),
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
                        eventDotColor: _accent,
                        onSelect: _select,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _selectedDayCard(lunar),
              if (_dayEvents.isNotEmpty || _dayTasks.isNotEmpty) ...[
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
            color: _accent.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Center(
            child: Text('${_selected.day}', style: AppText.serif(size: 28, color: _accent, height: 1)),
          ),
        ),
        const SizedBox(width: 14),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${_selected.day}/${_selected.month}/${_selected.year}', style: AppText.bodyStrong),
            Text('${lunar.day} tháng ${lunar.month}${lunar.leap ? ' nhuận' : ''} âm lịch', style: AppText.caption),
            Text('Năm ${lunar.canChiYear}', style: AppText.caption),
          ],
        ),
      ],
    ),
  );

  Widget _eventsCard() {
    final rows = <Widget>[
      for (final e in _dayEvents) _eventRow(e),
      for (final t in _dayTasks) _taskRow(t),
    ];
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ngày ${_selected.day}/${_selected.month}', style: AppText.h2.copyWith(fontSize: 16)),
          const SizedBox(height: 10),
          for (var i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i < rows.length - 1) const Divider(height: 16),
          ],
        ],
      ),
    );
  }

  Widget _row({required IconData icon, required Color color, required String title, String? subtitle, Widget? trailing, VoidCallback? onTap}) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: color.withValues(alpha: .15), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.bodyStrong.copyWith(fontSize: 14)),
                  if (subtitle != null && subtitle.isNotEmpty) Text(subtitle, style: AppText.caption),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      );

  Widget _eventRow(CalendarDayEvent e) {
    final family = e.extra['event'];
    return _row(
      icon: e.icon ?? Icons.event,
      color: e.color,
      title: e.title,
      subtitle: e.subtitle,
      trailing: family is FamilyEvent ? Icon(Icons.chevron_right, color: AppColors.inkMuted) : null,
      onTap: family is FamilyEvent
          ? () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => FamilyEventDetailScreen(event: family)));
              CalendarData.notify();
            }
          : null,
    );
  }

  Widget _taskRow(CalendarTask t) => _row(
    icon: t.type == TaskType.event ? Icons.event_note : Icons.check_circle_outline,
    color: Color(t.color ?? _accent.toARGB32()),
    title: t.title,
    subtitle: [if (t.location != null) t.location!, if (t.note != null) t.note!].join(' · '),
    trailing: IconButton(
      tooltip: 'Xoá',
      icon: Icon(Icons.delete_outline, size: 20, color: AppColors.inkMuted),
      onPressed: () => _confirmDelete(t),
    ),
  );

  Future<void> _confirmDelete(CalendarTask t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xoá việc này?'),
        content: Text(t.title),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Huỷ')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Xoá', style: TextStyle(color: AppColors.bad))),
        ],
      ),
    );
    if (ok == true) await TaskStore.instance.remove(t.id);
  }
}
