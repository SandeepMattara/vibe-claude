import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/app_widgets.dart';
import '../google/google_calendar.dart';
import 'meet_launcher.dart';
import '../logic/calendar_extras.dart';

/// Chi tiết đầy đủ các sự kiện của một ngày — mở khi bấm vào dòng sự kiện dưới
/// lịch. Dòng đó gộp mọi sự kiện trong ngày nên trang này cũng liệt kê hết,
/// mỗi sự kiện một thẻ kèm mô tả đầy đủ (thẻ dưới lịch chỉ hiện tối đa 2 dòng).
class EventDetailScreen extends StatelessWidget {
  const EventDetailScreen({super.key, required this.date, required this.events});

  final DateTime date;
  final List<GEvent> events;

  static String _time(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: events.length == 1 ? 'Chi tiết sự kiện' : 'Sự kiện trong ngày',
      reading: true,
      children: [
        Text(
          '${CalendarExtras.weekdayName(date)}, ${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}',
          style: AppText.h2,
        ),
        const SizedBox(height: 12),
        for (final (i, e) in events.indexed) ...[
          if (i > 0) const SizedBox(height: 12),
          _EventCard(event: e),
        ],
      ],
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event});

  final GEvent event;

  /// Mô tả từ Google Calendar có thể là HTML (<br>, <a>, <ul>…) hoặc chữ thuần.
  /// Đoán bằng việc có thẻ hay không rồi chọn cách dựng cho đúng — dựng chữ
  /// thuần bằng HtmlWidget sẽ nuốt mất xuống dòng.
  static final _tagRe = RegExp(r'<[a-z][^>]*>', caseSensitive: false);

  Future<void> _open(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final when = event.allDay
        ? 'Cả ngày'
        : '${EventDetailScreen._time(event.start)} – ${EventDetailScreen._time(event.end)}';
    final desc = event.description;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(event.title, style: AppText.h3),
          const SizedBox(height: 8),
          _Line(icon: Icons.schedule, text: when),
          if (event.calendarName != null) _Line(icon: Icons.event_note_outlined, text: event.calendarName!),
          if (event.location != null) _Line(icon: Icons.place_outlined, text: event.location!),
          if (event.meetLink != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: OutlinedButton.icon(
                onPressed: () => openMeet(context, event),
                icon: const Icon(Icons.videocam_outlined, size: 16),
                label: const Text('Tham gia Google Meet'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryDark,
                  side: BorderSide(color: AppColors.primaryDark),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: const Size(0, 36),
                ),
              ),
            ),
          if (desc != null && desc.isNotEmpty) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: AppColors.line),
            const SizedBox(height: 12),
            if (_tagRe.hasMatch(desc))
              HtmlWidget(
                desc,
                textStyle: AppText.sans(size: 15, color: AppColors.inkSoft, height: 1.6),
                onTapUrl: (url) async {
                  await _open(url);
                  return true;
                },
              )
            else
              SelectableText(
                desc,
                style: AppText.sans(size: 15, color: AppColors.inkSoft, height: 1.6),
              ),
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.inkMuted),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: AppText.body)),
        ],
      ),
    );
  }
}
