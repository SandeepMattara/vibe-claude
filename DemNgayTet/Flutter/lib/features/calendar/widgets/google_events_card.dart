import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/app_widgets.dart';
import '../google/google_calendar.dart';

/// Danh sách sự kiện lịch máy của ngày đang chọn.
/// Mỗi row nhấn vào mở bottom-sheet chi tiết.
class GoogleEventsCard extends StatelessWidget {
  const GoogleEventsCard({super.key, required this.date, required this.sync});

  final DateTime date;
  final GoogleCalendarSync sync;

  static String _hm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  static String _weekday(DateTime d) {
    const days = ['Thứ 2', 'Thứ 3', 'Thứ 4', 'Thứ 5', 'Thứ 6', 'Thứ 7', 'CN'];
    return days[d.weekday - 1];
  }

  void _openDetail(BuildContext ctx, GEvent e) {
    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _EventDetail(event: e),
    );
  }

  @override
  Widget build(BuildContext context) {
    final events = sync.eventsOn(date);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Eyebrow('Lịch · ${date.day}/${date.month}/${date.year}'),
          const SizedBox(height: 10),
          if (events.isEmpty)
            Text('Không có sự kiện nào trong ngày này.', style: AppText.body)
          else
            for (final (i, e) in events.indexed) ...[
              if (i > 0) Divider(height: 1, color: AppColors.line),
              _EventRow(
                event: e,
                onTap: () => _openDetail(context, e),
              ),
            ],
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.onTap});

  final GEvent event;
  final VoidCallback onTap;

  static String _hm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final e = event;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 60,
              child: Text(
                e.allDay ? 'Cả ngày' : '${_hm(e.start)}\n${_hm(e.end)}',
                style: AppText.sans(
                    size: 13,
                    weight: FontWeight.w700,
                    color: AppColors.primaryDark,
                    height: 1.3),
              ),
            ),
            Container(
              width: 3,
              height: 40,
              color: AppColors.primary,
              margin: const EdgeInsets.only(right: 12),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.title,
                      style: AppText.sans(size: 15, weight: FontWeight.w600),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                  if (e.location != null && e.location!.isNotEmpty)
                    Text(e.location!,
                        style: AppText.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  if (e.meetLink != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.videocam_outlined,
                            size: 14, color: AppColors.primaryDark),
                        const SizedBox(width: 4),
                        Text('Google Meet',
                            style: AppText.sans(
                                size: 12,
                                color: AppColors.primaryDark,
                                weight: FontWeight.w600)),
                      ],
                    ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}

/// Bottom-sheet chi tiết sự kiện.
class _EventDetail extends StatelessWidget {
  const _EventDetail({required this.event});

  final GEvent event;

  static String _hm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  static String _weekday(DateTime d) {
    const days = ['Thứ 2', 'Thứ 3', 'Thứ 4', 'Thứ 5', 'Thứ 6', 'Thứ 7', 'CN'];
    return days[d.weekday - 1];
  }

  static String _dateLabel(DateTime d) =>
      '${_weekday(d)}, ${d.day} tháng ${d.month}, ${d.year}';

  String get _timeLabel {
    final e = event;
    if (e.allDay) return 'Cả ngày · ${_dateLabel(e.start)}';
    final sameDay = e.start.year == e.end.year &&
        e.start.month == e.end.month &&
        e.start.day == e.end.day;
    if (sameDay) {
      return 'Bắt đầu: ${_hm(e.start)} · ${_dateLabel(e.start)}\n'
          'Kết thúc: ${_hm(e.end)}';
    }
    return 'Bắt đầu: ${_hm(e.start)} · ${_dateLabel(e.start)}\n'
        'Kết thúc: ${_hm(e.end)} · ${_dateLabel(e.end)}';
  }

  @override
  Widget build(BuildContext context) {
    final e = event;
    final bg = AppColors.surface;
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      maxChildSize: 0.92,
      minChildSize: 0.35,
      expand: false,
      builder: (_, ctrl) => Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 4),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.line,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Header
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(e.title,
                        style: AppText.h2.copyWith(fontSize: 20)),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close, color: AppColors.inkSoft),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: AppColors.line),
            // Body
            Expanded(
              child: ListView(
                controller: ctrl,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                children: [
                  // Thời gian
                  _DetailRow(
                    icon: Icons.access_time_outlined,
                    child: Text(_timeLabel,
                        style: AppText.body.copyWith(height: 1.5)),
                  ),
                  // Vị trí
                  if (e.location != null && e.location!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _DetailRow(
                      icon: Icons.location_on_outlined,
                      child: Text(e.location!, style: AppText.body),
                    ),
                  ],
                  // Google Meet
                  if (e.meetLink != null) ...[
                    const SizedBox(height: 16),
                    _DetailRow(
                      icon: Icons.videocam_outlined,
                      child: GestureDetector(
                        onTap: () => launchUrl(
                          Uri.parse(e.meetLink!),
                          mode: LaunchMode.externalApplication,
                        ),
                        child: Text(
                          'Tham gia Google Meet',
                          style: AppText.sans(
                            size: 15,
                            weight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ),
                  ],
                  // Ghi chú / mô tả
                  if (e.description != null && e.description!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _DetailRow(
                      icon: Icons.notes_outlined,
                      child: Text(
                        e.description!,
                        style: AppText.body.copyWith(height: 1.55),
                      ),
                    ),
                  ],
                  // Lịch nguồn
                  if (e.calendarName != null) ...[
                    const SizedBox(height: 16),
                    _DetailRow(
                      icon: Icons.calendar_today_outlined,
                      child: Text(e.calendarName!, style: AppText.body),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.icon, required this.child});

  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.inkSoft),
        const SizedBox(width: 14),
        Expanded(child: child),
      ],
    );
  }
}
