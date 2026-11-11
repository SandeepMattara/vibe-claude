import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/app_widgets.dart';
import '../google/google_calendar.dart';

/// Danh sách lịch Google của ngày đang chọn.
class GoogleEventsCard extends StatelessWidget {
  const GoogleEventsCard({super.key, required this.date, required this.sync});

  final DateTime date;
  final GoogleCalendarSync sync;

  static String _hm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final events = sync.eventsOn(date);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Eyebrow('Lịch Google · ${date.day}/${date.month}/${date.year}'),
          const SizedBox(height: 10),
          if (events.isEmpty)
            Text('Không có lịch nào trong ngày này.', style: AppText.body)
          else
            for (final (i, e) in events.indexed) ...[
              if (i > 0) Divider(height: 20, color: AppColors.line),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 58,
                    child: Text(
                      e.allDay ? 'Cả ngày' : '${_hm(e.start)}\n${_hm(e.end)}',
                      style: AppText.sans(size: 13, weight: FontWeight.w700, color: AppColors.primaryDark, height: 1.3),
                    ),
                  ),
                  Container(width: 3, height: 40, color: AppColors.primary, margin: const EdgeInsets.only(right: 12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.title, style: AppText.sans(size: 15, weight: FontWeight.w700)),
                        if (e.location != null && e.location!.isNotEmpty)
                          Text(e.location!, style: AppText.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
                        if (e.meetLink != null)
                          InkWell(
                            onTap: () => launchUrl(Uri.parse(e.meetLink!), mode: LaunchMode.externalApplication),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.videocam_outlined, size: 18, color: AppColors.primaryDark),
                                  const SizedBox(width: 6),
                                  Text('Tham gia Google Meet',
                                      style: AppText.sans(size: 13.5, weight: FontWeight.w700, color: AppColors.primaryDark)),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
        ],
      ),
    );
  }
}
