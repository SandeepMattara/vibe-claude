import 'package:flutter/material.dart';

import '../../core/theme/app_text.dart';
import 'logic/buddhist_engine.dart';

void showYearlyHolidaysSheet(BuildContext context, int year) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    isDismissible: true,
    enableDrag: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _YearlyHolidaysSheet(year: year),
  );
}

class _YearlyHolidaysSheet extends StatefulWidget {
  const _YearlyHolidaysSheet({required this.year});
  final int year;

  @override
  State<_YearlyHolidaysSheet> createState() => _YearlyHolidaysSheetState();
}

class _YearlyHolidaysSheetState extends State<_YearlyHolidaysSheet> {
  List<BuddhistEvent> _events = [];
  static const _accent = Color(0xFFF57F17);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await BuddhistEngine.instance.loadSettings();
    if (mounted) {
      setState(() {
        _events = BuddhistEngine.instance.eventsForYear(widget.year);
      });
    }
  }

  List<Object> _buildItems() {
    final items = <Object>[];
    int? lastMonth;
    for (final e in _events) {
      if (e.solar.month != lastMonth) {
        items.add('Tháng ${e.solar.month}');
        lastMonth = e.solar.month;
      }
      items.add(e);
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final todayMidnight = DateTime(today.year, today.month, today.day);
    final buddYear = widget.year + 544;
    final scheme = Theme.of(context).colorScheme;

    final nextEvent = _events.where((e) => !e.solar.isBefore(todayMidnight)).firstOrNull;

    final anCuStart = _events
        .where((e) => e.lunarDay == 15 && e.lunarMonth == 4)
        .firstOrNull
        ?.solar;
    final anCuEnd = _events
        .where((e) => e.lunarDay == 15 && e.lunarMonth == 7)
        .firstOrNull
        ?.solar;

    final items = _buildItems();

    final nextItemIndex = nextEvent == null
        ? -1
        : items.indexWhere((it) => it is BuddhistEvent && it.solar == nextEvent.solar);

    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollCtrl) {
        if (nextItemIndex > 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!scrollCtrl.hasClients) return;
            double offset = 0;
            for (var i = 0; i < nextItemIndex; i++) {
              offset += items[i] is String ? 36.0 : 68.0;
            }
            offset = (offset - 80).clamp(0.0, scrollCtrl.position.maxScrollExtent);
            scrollCtrl.animateTo(offset, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
          });
        }

        return Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.pop(ctx),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 10, 0, 14),
                  child: Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(
                      color: scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ngày lễ Phật giáo năm ${widget.year}',
                      style: AppText.h2.copyWith(fontSize: 18),
                    ),
                    Text(
                      'Phật lịch $buddYear',
                      style: AppText.caption.copyWith(color: _accent),
                    ),
                  ],
                ),
              ),
              if (anCuStart != null && anCuEnd != null) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: _accent.withValues(alpha: .10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.spa, size: 14, color: _accent),
                        const SizedBox(width: 6),
                        Text(
                          'An cư Kiết hạ: ${anCuStart.day}/${anCuStart.month} – ${anCuEnd.day}/${anCuEnd.month}',
                          style: const TextStyle(fontSize: 12, color: _accent, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Expanded(
                child: _events.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : ListView.builder(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                        itemCount: items.length,
                        itemBuilder: (ctx, i) {
                          final item = items[i];
                          if (item is String) {
                            return Padding(
                              padding: EdgeInsets.only(top: i == 0 ? 0 : 8, bottom: 4),
                              child: Text(
                                item,
                                style: AppText.caption.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            );
                          }
                          final event = item as BuddhistEvent;
                          final isNext = nextEvent != null && event.solar == nextEvent.solar;
                          final isPast = event.solar.isBefore(todayMidnight);
                          return _HolidayTile(event: event, isNext: isNext, isPast: isPast);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HolidayTile extends StatelessWidget {
  const _HolidayTile({required this.event, required this.isNext, required this.isPast});

  final BuddhistEvent event;
  final bool isNext;
  final bool isPast;

  static const _accent = Color(0xFFF57F17);

  @override
  Widget build(BuildContext context) {
    final dotColor = isPast ? Colors.grey.shade300 : event.color;
    final textColor = isPast ? Colors.grey : isNext ? _accent : null;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      decoration: isNext
          ? BoxDecoration(
              color: _accent.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _accent.withValues(alpha: .3)),
            )
          : null,
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: isNext ? 10 : 8),
      child: Row(
        children: [
          Container(
            width: isNext ? 12 : 10,
            height: isNext ? 12 : 10,
            margin: const EdgeInsets.only(right: 10, top: 2),
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        event.name,
                        style: TextStyle(
                          fontSize: isNext ? 16 : 14,
                          fontWeight: isNext ? FontWeight.w800 : FontWeight.w500,
                          color: textColor,
                        ),
                      ),
                    ),
                    if (event.isFastDay)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Ăn chay',
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.green.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                Text(
                  '${event.solar.day.toString().padLeft(2, '0')}/${event.solar.month.toString().padLeft(2, '0')} dương  ·  ${event.lunarDay}/${event.lunarMonth} âm',
                  style: TextStyle(fontSize: isNext ? 13 : 12, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
