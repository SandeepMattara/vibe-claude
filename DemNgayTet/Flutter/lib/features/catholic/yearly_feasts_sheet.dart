import 'package:flutter/material.dart';

import '../../core/theme/app_text.dart';
import 'data/catholic_calendar_data.dart';
import 'logic/liturgical_engine.dart';
import 'loi_chua_reader.dart';

void showYearlyFeastsSheet(BuildContext context, int year) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    isDismissible: true,
    enableDrag: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _YearlyFeastsSheet(year: year),
  );
}

class _YearlyFeastsSheet extends StatefulWidget {
  const _YearlyFeastsSheet({required this.year});
  final int year;

  @override
  State<_YearlyFeastsSheet> createState() => _YearlyFeastsSheetState();
}

class _YearlyFeastsSheetState extends State<_YearlyFeastsSheet> {
  List<LiturgicalDay> _feasts = [];
  int _nextIndex = -1; // index in _feasts list (not listview items which include headers)
  bool _loaded = false;
  bool _scrolled = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await CatholicCalendarData.ensureLoaded();
    final feasts = <LiturgicalDay>[];
    for (var m = 1; m <= 12; m++) {
      feasts.addAll(LiturgicalEngine.instance.feastDaysInMonth(widget.year, m));
    }
    feasts.sort((a, b) => a.date.compareTo(b.date));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (!mounted) return;
    setState(() {
      _feasts = feasts;
      _nextIndex = feasts.indexWhere((d) => !d.date.isBefore(today) && d.rank != FeastRank.feria);
      _loaded = true;
    });
  }

  /// Build a flat list of items: either a month-header string or a LiturgicalDay.
  List<Object> _buildItems() {
    final items = <Object>[];
    int? lastMonth;
    for (final f in _feasts) {
      if (f.date.month != lastMonth) {
        items.add('Tháng ${f.date.month}');
        lastMonth = f.date.month;
      }
      items.add(f);
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final todayMidnight = DateTime(today.year, today.month, today.day);
    final nextFeast = _nextIndex >= 0 ? _feasts[_nextIndex] : null;
    final scheme = Theme.of(context).colorScheme;
    final accent = catholicAccent(context);
    final items = _buildItems();

    // Index in items list that corresponds to nextFeast
    final nextItemIndex = nextFeast == null
        ? -1
        : items.indexWhere((it) => it is LiturgicalDay && it.date == nextFeast.date);

    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollCtrl) {
        // Auto-scroll after the list is loaded
        if (_loaded && !_scrolled && nextItemIndex > 0) {
          _scrolled = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!scrollCtrl.hasClients) return;
            // Approx: header ~36px, tile ~64px
            double offset = 0;
            for (var i = 0; i < nextItemIndex; i++) {
              offset += items[i] is String ? 36.0 : 64.0;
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
                child: Text(
                  'Các ngày lễ năm ${widget.year}',
                  style: AppText.h2.copyWith(fontSize: 18),
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: !_loaded
                    ? Center(child: CircularProgressIndicator(color: accent))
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
                    final feast = item as LiturgicalDay;
                    final isNext = nextFeast != null && feast.date == nextFeast.date;
                    final isPast = feast.date.isBefore(todayMidnight);
                    return _FeastTile(
                      feast: feast,
                      isNext: isNext,
                      isPast: isPast,
                      accentColor: accent,
                    );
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

class _FeastTile extends StatelessWidget {
  const _FeastTile({
    required this.feast,
    required this.isNext,
    required this.isPast,
    required this.accentColor,
  });

  final LiturgicalDay feast;
  final bool isNext;
  final bool isPast;
  final Color accentColor;

  String _rankLabel(FeastRank r) => switch (r) {
    FeastRank.solemnity => 'Lễ trọng',
    FeastRank.feast => 'Lễ kính',
    FeastRank.memorial => 'Lễ nhớ',
    FeastRank.optionalMemorial => 'Lễ nhớ tùy ý',
    FeastRank.feria => '',
  };

  @override
  Widget build(BuildContext context) {
    final liturgColor = feast.color.toFlutterColor();
    final textColor = isPast ? Colors.grey : isNext ? accentColor : null;
    final rankLabel = _rankLabel(feast.rank);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      decoration: isNext
          ? BoxDecoration(
              color: accentColor.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accentColor.withValues(alpha: .3)),
            )
          : null,
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: isNext ? 10 : 8),
      child: Row(
        children: [
          Container(
            width: isNext ? 12 : 10,
            height: isNext ? 12 : 10,
            margin: const EdgeInsets.only(right: 10, top: 2),
            decoration: BoxDecoration(
              color: isPast ? Colors.grey.shade300 : liturgColor,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  feast.name ?? feast.season.nameVi,
                  style: TextStyle(
                    fontSize: isNext ? 16 : 14,
                    fontWeight: isNext ? FontWeight.w800 : FontWeight.w500,
                    color: textColor,
                  ),
                ),
                Row(
                  children: [
                    Text(
                      '${feast.date.day.toString().padLeft(2, '0')}/${feast.date.month.toString().padLeft(2, '0')}',
                      style: TextStyle(fontSize: isNext ? 13 : 12, color: Colors.grey.shade600),
                    ),
                    if (rankLabel.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: isPast
                              ? Colors.grey.shade200
                              : liturgColor.withValues(alpha: .15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          rankLabel,
                          style: TextStyle(
                            fontSize: 10,
                            color: isPast ? Colors.grey : liturgColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
