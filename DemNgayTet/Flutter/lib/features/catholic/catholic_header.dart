import 'package:flutter/material.dart';

import '../../core/theme/app_text.dart';
import 'data/catholic_calendar_data.dart';
import 'logic/liturgical_engine.dart';
import 'loi_chua_reader.dart';
import 'yearly_feasts_sheet.dart';

/// Đầu lịch Công Giáo: Lời Chúa hôm nay + lễ hôm nay + lễ tiếp theo + danh sách lễ trong năm.
class CatholicHeader extends StatefulWidget {
  const CatholicHeader({super.key});

  @override
  State<CatholicHeader> createState() => _CatholicHeaderState();
}

class _CatholicHeaderState extends State<CatholicHeader> {
  @override
  void initState() {
    super.initState();
    CatholicCalendarData.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }

  LiturgicalDay? _nextFeast(DateTime today) {
    final engine = LiturgicalEngine.instance;
    for (var i = 0; i < 13; i++) {
      final m = DateTime(today.year, today.month + i);
      final next = engine.feastDaysInMonth(m.year, m.month).where((f) => f.date.isAfter(today) && f.rank != FeastRank.feria);
      if (next.isNotEmpty) return next.first;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final info = LiturgicalEngine.instance.dayInfo(today);
    final strip = info?.color.toFlutterColor() ?? const Color(0xFF7B1FA2);
    final accent = catholicAccent(context);
    final next = _nextFeast(today);
    final monthTitle = CatholicCalendarData.monthTitle(today.year, today.month);
    final todayTitle = info?.name ?? info?.text?.split('\n').first ?? info?.season.nameVi;
    final todaySub = [
      if (info?.text != null && info!.text!.contains('\n')) info.text!.split('\n').skip(1).join(' '),
      if (info != null) info.season.nameVi,
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const LoiChuaTodayCard(),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (monthTitle != null) ...[
                  Text(monthTitle, style: AppText.sans(size: 12, weight: FontWeight.w700, color: accent)),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Container(width: 4, height: 36, color: strip, margin: const EdgeInsets.only(right: 10)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (todayTitle != null) Text(todayTitle, style: AppText.bodyStrong.copyWith(fontSize: 14)),
                          if (todaySub.isNotEmpty) Text(todaySub, style: AppText.caption),
                        ],
                      ),
                    ),
                    if (info != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: strip.withValues(alpha: .15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          info.color.nameVi,
                          style: AppText.sans(
                            size: 12,
                            weight: FontWeight.w700,
                            color: info.color == LiturgicalColor.white ? accent : strip,
                          ),
                        ),
                      ),
                  ],
                ),
                if (next != null) ...[
                  const SizedBox(height: 8),
                  const Divider(height: 1),
                  const SizedBox(height: 8),
                  Text(
                    'Lễ tiếp theo: ${next.name ?? next.season.nameVi} · '
                    '${next.date.day.toString().padLeft(2, '0')}/${next.date.month.toString().padLeft(2, '0')}',
                    style: AppText.caption.copyWith(color: accent, fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                ],
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => showYearlyFeastsSheet(context, today.year),
                    icon: const Icon(Icons.list, size: 16),
                    label: const Text('Xem tất cả lễ trong năm'),
                    style: TextButton.styleFrom(
                      foregroundColor: accent,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      textStyle: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
