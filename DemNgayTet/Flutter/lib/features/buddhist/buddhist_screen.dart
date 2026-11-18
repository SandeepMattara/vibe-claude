import 'package:flutter/material.dart';

import '../../core/calendar/source_calendar_view.dart';
import '../../core/calendar/sources/buddhist_source.dart';
import '../../core/lunar/lunar_core.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'logic/buddhist_engine.dart' as be;

class BuddhistScreen extends StatelessWidget {
  const BuddhistScreen({super.key});

  static const _accent = Color(0xFFF57F17);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch Phật Giáo'),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune_outlined),
            tooltip: 'Cài đặt ngày chay',
            onPressed: () => _openFastSettings(context),
          ),
        ],
      ),
      body: SourceCalendarView(
        source: const BuddhistSource(),
        headerExtension: const _BuddhistHeader(),
      ),
    );
  }

  static Future<void> _openFastSettings(BuildContext context) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _FastSettingsSheet(),
    );
  }
}

// ── Header ────────────────────────────────────────────────────────────────────

class _BuddhistHeader extends StatelessWidget {
  const _BuddhistHeader();

  @override
  Widget build(BuildContext context) {
    final now = LunarCore.nowVn();
    final buddYear = be.buddhistYear(now.year);
    final isAnCu = be.BuddhistEngine.instance.isAnCu(now);
    final quote = be.todayBuddhistQuote(now);
    final source = be.todayBuddhistQuoteSource(now);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.brightness_high, color: Color(0xFFF57F17), size: 20),
                const SizedBox(width: 8),
                Text('Phật lịch $buddYear', style: AppText.bodyStrong.copyWith(color: const Color(0xFFF57F17))),
                if (isAnCu) ...[
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF57F17).withValues(alpha: .15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('An cư Kiết hạ', style: AppText.sans(size: 11, color: const Color(0xFFF57F17), weight: FontWeight.w700)),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),
            Text('"$quote"', style: AppText.body.copyWith(fontStyle: FontStyle.italic, fontSize: 13)),
            const SizedBox(height: 4),
            Text('— $source', style: AppText.caption),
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
