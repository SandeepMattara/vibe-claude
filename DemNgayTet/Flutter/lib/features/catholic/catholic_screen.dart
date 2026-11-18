import 'package:flutter/material.dart';

import '../../core/calendar/source_calendar_view.dart';
import '../../core/calendar/sources/catholic_source.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../catholic/data/lectionary_cache.dart';
import '../catholic/logic/liturgical_engine.dart';

class CatholicScreen extends StatelessWidget {
  const CatholicScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Lịch Công Giáo')),
      body: SourceCalendarView(
        source: const CatholicSource(),
        headerExtension: const _CatholicHeader(),
      ),
    );
  }
}

class _CatholicHeader extends StatefulWidget {
  const _CatholicHeader();

  @override
  State<_CatholicHeader> createState() => _CatholicHeaderState();
}

class _CatholicHeaderState extends State<_CatholicHeader> {
  String? _ref;

  @override
  void initState() {
    super.initState();
    LectionaryCache.instance.getReferenceForDay(DateTime.now()).then((ref) {
      if (mounted) setState(() => _ref = ref);
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final info = LiturgicalEngine.instance.dayInfo(today);
    final colorStrip = info?.color.toFlutterColor() ?? const Color(0xFF7B1FA2);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(width: 4, height: 36, color: colorStrip, margin: const EdgeInsets.only(right: 10)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (info?.name != null) Text(info!.name!, style: AppText.bodyStrong.copyWith(fontSize: 14)),
                      if (info?.season != null) Text(info!.season.nameVi, style: AppText.caption),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: colorStrip.withValues(alpha: .15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    info?.color.nameVi ?? '',
                    style: AppText.sans(size: 12, weight: FontWeight.w700, color: colorStrip),
                  ),
                ),
              ],
            ),
            if (_ref != null) ...[
              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.menu_book_outlined, size: 16),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Lời Chúa hôm nay: $_ref', style: AppText.caption)),
                ],
              ),
            ],
            const SizedBox(height: 10),
            _LiturgicalLegend(),
          ],
        ),
      ),
    );
  }
}

class _LiturgicalLegend extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final items = [
      (LiturgicalColor.purple, 'Mùa Chay / Mùa Vọng'),
      (LiturgicalColor.white, 'Lễ Trọng'),
      (LiturgicalColor.red, 'Lễ Tử Đạo / Chúa Thánh Thần'),
      (LiturgicalColor.green, 'Mùa Thường Niên'),
      (LiturgicalColor.rose, 'CN Gaudete / Laetare'),
    ];
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: items.map((t) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: t.$1.toFlutterColor(), shape: BoxShape.circle)),
          const SizedBox(width: 4),
          Text(t.$2, style: AppText.sans(size: 11, color: AppColors.inkMuted)),
        ],
      )).toList(),
    );
  }
}
