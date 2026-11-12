import 'package:device_calendar/device_calendar.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../calendar/data/calendar_filter.dart';
import '../calendar/google/google_calendar.dart';

/// Panel quản lý đồng bộ lịch trên máy (Google Calendar, Samsung, v.v.).
/// Dùng trong Settings — hiện danh sách calendar group theo account,
/// mỗi calendar có toggle bật/tắt.
class CalendarAccountsPanel extends StatefulWidget {
  const CalendarAccountsPanel({super.key});

  @override
  State<CalendarAccountsPanel> createState() => _CalendarAccountsPanelState();
}

String _accountLabel(Calendar cal) {
  final name = cal.accountName;
  if (name != null && name.isNotEmpty) return name;
  final type = cal.accountType;
  if (type != null && type.isNotEmpty && !type.contains('com.android')) return type;
  return cal.id ?? 'Lịch trên máy';
}

String _calendarLabel(Calendar cal) {
  final name = cal.name;
  if (name != null && name.isNotEmpty) return name;
  return cal.id ?? 'Lịch';
}

class _CalendarAccountsPanelState extends State<CalendarAccountsPanel> {
  final _filter = CalendarFilter.instance;

  @override
  void initState() {
    super.initState();
    _filter.addListener(_rebuild);
    if (_filter.calendars.isEmpty && !_filter.loading) {
      _filter.loadCalendars();
    }
  }

  @override
  void dispose() {
    _filter.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() => setState(() {});

  @override
  Widget build(BuildContext context) {
    if (_filter.loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_filter.error != null && _filter.calendars.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.bad),
              const SizedBox(width: 8),
              Expanded(
                child: Text(_filter.error!, style: AppText.caption.copyWith(color: AppColors.bad)),
              ),
            ]),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _filter.loadCalendars(),
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Thử lại'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryDark,
                side: BorderSide(color: AppColors.primaryDark),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: const Size(0, 36),
              ),
            ),
          ],
        ),
      );
    }

    if (_filter.calendars.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Kết nối với lịch trên máy để xem sự kiện Google Calendar.', style: AppText.body),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _filter.loadCalendars(),
              icon: const Icon(Icons.sync, size: 16),
              label: const Text('Kết nối lịch'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                foregroundColor: Colors.white,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: const Size(0, 36),
              ),
            ),
          ],
        ),
      );
    }

    // Group by accountName
    final grouped = <String, List<Calendar>>{};
    for (final cal in _filter.calendars) {
      final account = _accountLabel(cal);
      grouped.putIfAbsent(account, () => []).add(cal);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in grouped.entries) ...[
          _AccountSection(account: entry.key, calendars: entry.value, filter: _filter),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextButton.icon(
            onPressed: () async {
              await _filter.disconnect();
              GoogleCalendarSync.instance.disconnect();
            },
            icon: Icon(Icons.link_off, size: 16, color: AppColors.inkMuted),
            label: Text('Ngắt kết nối tất cả', style: AppText.caption.copyWith(color: AppColors.inkMuted)),
            style: TextButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              alignment: Alignment.centerLeft,
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
            ),
          ),
        ),
      ],
    );
  }
}

class _AccountSection extends StatefulWidget {
  const _AccountSection({
    required this.account,
    required this.calendars,
    required this.filter,
  });

  final String account;
  final List<Calendar> calendars;
  final CalendarFilter filter;

  @override
  State<_AccountSection> createState() => _AccountSectionState();
}

class _AccountSectionState extends State<_AccountSection> {
  /// Đóng sẵn — mỗi account là một danh sách lịch dài, user mở đúng cái cần.
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header: account email
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.account,
                    style: AppText.sans(size: 13, weight: FontWeight.w600, color: AppColors.inkSoft),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  _expanded ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                  color: AppColors.inkMuted,
                ),
              ],
            ),
          ),
        ),
        if (_expanded)
          for (final cal in widget.calendars)
            _CalendarRow(calendar: cal, filter: widget.filter),
        Divider(height: 1, color: AppColors.line),
      ],
    );
  }
}

class _CalendarRow extends StatelessWidget {
  const _CalendarRow({required this.calendar, required this.filter});

  final Calendar calendar;
  final CalendarFilter filter;

  @override
  Widget build(BuildContext context) {
    final id = calendar.id;
    final selected = filter.isSelected(id);
    final raw = calendar.color;
    final color = raw == null ? AppColors.primaryDark : Color(raw).withValues(alpha: 1);

    return InkWell(
      onTap: id == null
          ? null
          : () {
              filter.toggle(id);
              // Bỏ cache sự kiện để lưới tháng tải lại theo lựa chọn mới.
              GoogleCalendarSync.instance.refresh();
            },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: [
            // Colored checkbox
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: selected ? color : Colors.transparent,
                border: Border.all(
                  color: selected ? color : AppColors.lineStrong,
                  width: 2,
                ),
                borderRadius: BorderRadius.circular(4),
              ),
              child: selected
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                _calendarLabel(calendar),
                style: AppText.sans(
                  size: 14.5,
                  weight: FontWeight.w500,
                  color: selected ? AppColors.ink : AppColors.inkMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
