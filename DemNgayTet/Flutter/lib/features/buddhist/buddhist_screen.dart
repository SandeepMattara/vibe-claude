import 'package:flutter/material.dart';

import '../../core/calendar/event_source.dart';
import '../../core/lunar/lunar_core.dart';
import '../../core/theme/app_text.dart';
import 'logic/buddhist_engine.dart' as be;
import 'yearly_holidays_sheet.dart';

/// Mở cài đặt lịch ăn chay (nút trên app bar khi đang xem lịch Phật giáo).
Future<void> showFastSettings(BuildContext context) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  builder: (_) => const _FastSettingsSheet(),
);

// ── Header ────────────────────────────────────────────────────────────────────

/// Đầu lịch Phật giáo: Phật lịch, An cư, câu kinh hôm nay, lễ tiếp theo.
class BuddhistHeader extends StatelessWidget {
  const BuddhistHeader({super.key, required this.accentColor});

  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final now = LunarCore.nowVn();
    final today = DateTime.now();
    final buddYear = be.buddhistYear(now.year);
    final isAnCu = be.BuddhistEngine.instance.isAnCu(now);
    final quote = be.todayBuddhistQuote(now);
    final quoteSource = be.todayBuddhistQuoteSource(now);
    final nextEvent = be.BuddhistEngine.instance.eventsForYear(now.year).where((e) => e.solar.isAfter(today)).firstOrNull;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.brightness_high, color: accentColor, size: 20),
                const SizedBox(width: 8),
                Text('Phật lịch $buddYear', style: AppText.bodyStrong.copyWith(color: accentColor)),
                if (isAnCu) ...[
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: .15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('An cư Kiết hạ', style: AppText.sans(size: 11, color: accentColor, weight: FontWeight.w700)),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Text('"$quote"', style: AppText.body.copyWith(fontStyle: FontStyle.italic, fontSize: 13)),
            const SizedBox(height: 4),
            Text('— $quoteSource', style: AppText.caption),
            if (nextEvent != null) ...[
              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Text(
                'Lễ tiếp theo: ${nextEvent.name} · '
                '${nextEvent.solar.day.toString().padLeft(2, '0')}/${nextEvent.solar.month.toString().padLeft(2, '0')}',
                style: AppText.caption.copyWith(color: accentColor, fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => showYearlyHolidaysSheet(context, now.year),
                icon: const Icon(Icons.list, size: 16),
                label: const Text('Xem tất cả ngày lễ'),
                style: TextButton.styleFrom(
                  foregroundColor: accentColor,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  textStyle: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Fast schedule settings ─────────────────────────────────────────────────────

class _FastSettingsSheet extends StatefulWidget {
  const _FastSettingsSheet();

  @override
  State<_FastSettingsSheet> createState() => _FastSettingsSheetState();
}

class _FastSettingsSheetState extends State<_FastSettingsSheet> {
  be.FastSchedule _schedule = be.FastSchedule.two;
  final _customCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _schedule = be.BuddhistEngine.instance.currentSchedule;
    _customCtrl.text = be.BuddhistEngine.instance.customDays.join(', ');
  }

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    List<int>? custom;
    if (_schedule == be.FastSchedule.custom) {
      custom = _customCtrl.text
          .split(RegExp(r'[,\s]+'))
          .map(int.tryParse)
          .whereType<int>()
          .toList();
    }
    await be.BuddhistEngine.instance.saveSettings(_schedule, customDays: custom);
    CalendarData.notify();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 20, right: 20, top: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Lịch ngày chay', style: AppText.h2),
          const SizedBox(height: 12),
          ...be.FastSchedule.values.map((s) => RadioListTile<be.FastSchedule>(
            value: s,
            groupValue: _schedule,
            onChanged: (v) => setState(() => _schedule = v!),
            title: Text(s.nameVi),
            subtitle: s != be.FastSchedule.custom
                ? Text('Các ngày: ${s.defaultDays.join(', ')}')
                : null,
            dense: true,
          )),
          if (_schedule == be.FastSchedule.custom) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _customCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Ngày chay (cách nhau bằng dấu phẩy)',
                border: OutlineInputBorder(),
                hintText: 'Ví dụ: 1, 8, 14, 15, 23, 30',
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: _save, child: const Text('Lưu')),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
