import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../lich.dart';

const _wdShort = ['CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'];

DateTime _d(DateTime x) => DateTime(x.year, x.month, x.day);

Color rankColor(LeRank r, ColorScheme s) => switch (r) {
  LeRank.trong => const Color(0xFFD32F2F),
  LeRank.kinh => const Color(0xFFEF6C00),
  LeRank.nho => const Color(0xFF2E7D32),
  LeRank.thuong => s.outline,
};

String rankLabel(LeRank r) => switch (r) {
  LeRank.trong => 'Lễ Trọng',
  LeRank.kinh => 'Lễ Kính',
  LeRank.nho => 'Lễ Nhớ',
  LeRank.thuong => '',
};

/// Lịch Công Giáo: dạng lịch tháng (chọn ngày -> xem lễ bên dưới) và dạng
/// danh sách như trên web. Dữ liệu tải mới mỗi lần mở.
class LichScreen extends StatefulWidget {
  const LichScreen({super.key});

  @override
  State<LichScreen> createState() => _LichScreenState();
}

class _LichScreenState extends State<LichScreen> {
  late Future<LichYear> _future = fetchLich();
  bool _listMode = false;
  DateTime _selected = _d(DateTime.now());
  late DateTime _month = DateTime(_selected.year, _selected.month);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch Công Giáo'),
        actions: [
          IconButton(
            tooltip: _listMode ? 'Xem dạng lịch' : 'Xem dạng danh sách',
            icon: Icon(_listMode ? Icons.calendar_month : Icons.view_list),
            onPressed: () => setState(() => _listMode = !_listMode),
          ),
        ],
      ),
      body: FutureBuilder<LichYear>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Không tải được lịch. Kiểm tra kết nối mạng.'),
                  TextButton(
                    onPressed: () => setState(() => _future = fetchLich()),
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final y = snap.data!;
          return _listMode ? _ListView(year: y) : _calendar(y);
        },
      ),
    );
  }

  Widget _calendar(LichYear y) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final first = DateTime(_month.year, _month.month);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = first.weekday % 7; // ô trống trước ngày 1 (CN đứng đầu)
    final today = _d(DateTime.now());
    final day = y.days[_selected];

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      children: [
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () => setState(
                () => _month = DateTime(_month.year, _month.month - 1),
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    'Tháng ${_month.month}/${_month.year}',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (y.monthTitles[_month.month] != null &&
                      _month.year == y.days.keys.first.year)
                    Text(
                      y.monthTitles[_month.month]!,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.primary,
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: () => setState(
                () => _month = DateTime(_month.year, _month.month + 1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: Text(
                    _wdShort[i],
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: i == 0 ? const Color(0xFFD32F2F) : null,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 0.9,
          children: [
            for (var i = 0; i < lead; i++) const SizedBox(),
            for (var n = 1; n <= daysInMonth; n++)
              _cell(y, DateTime(_month.year, _month.month, n), today),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          children: [
            for (final r in [LeRank.trong, LeRank.kinh, LeRank.nho])
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 4,
                    backgroundColor: rankColor(r, scheme),
                  ),
                  const SizedBox(width: 4),
                  Text(rankLabel(r), style: theme.textTheme.bodySmall),
                ],
              ),
          ],
        ),
        const SizedBox(height: 12),
        _DayCard(date: _selected, day: day),
      ],
    );
  }

  Widget _cell(LichYear y, DateTime date, DateTime today) {
    final scheme = Theme.of(context).colorScheme;
    final info = y.days[date];
    final selected = date == _selected;
    final isToday = date == today;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() => _selected = date),
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: selected ? scheme.primary : null,
          borderRadius: BorderRadius.circular(10),
          border: isToday && !selected
              ? Border.all(color: scheme.primary, width: 1.5)
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${date.day}',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: selected
                    ? scheme.onPrimary
                    : date.weekday == DateTime.sunday
                    ? const Color(0xFFD32F2F)
                    : null,
              ),
            ),
            const SizedBox(height: 3),
            CircleAvatar(
              radius: 3,
              backgroundColor: info == null || info.rank == LeRank.thuong
                  ? Colors.transparent
                  : selected
                  ? scheme.onPrimary
                  : rankColor(info.rank, scheme),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.date, required this.day});

  final DateTime date;
  final LichDay? day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final d = day;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${d?.weekday ?? _wdShort[date.weekday % 7]}, '
              '${date.day.toString().padLeft(2, '0')}/'
              '${date.month.toString().padLeft(2, '0')}/${date.year}',
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.outline,
              ),
            ),
            const SizedBox(height: 8),
            if (d == null)
              const Text('Chưa có thông tin cho ngày này.')
            else ...[
              Text(
                d.text,
                style: GoogleFonts.notoSerif(
                  fontSize: 18,
                  height: 1.5,
                  fontWeight: d.highlight ? FontWeight.bold : FontWeight.w500,
                  color: d.rank == LeRank.thuong
                      ? null
                      : rankColor(d.rank, scheme),
                ),
              ),
              if (d.rank != LeRank.thuong) ...[
                const SizedBox(height: 8),
                Chip(
                  label: Text(rankLabel(d.rank)),
                  visualDensity: VisualDensity.compact,
                  side: BorderSide(color: rankColor(d.rank, scheme)),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// Dạng danh sách như web, nhóm theo tháng, mở ra ở hôm nay.
class _ListView extends StatefulWidget {
  const _ListView({required this.year});

  final LichYear year;

  @override
  State<_ListView> createState() => _ListViewState();
}

class _ListViewState extends State<_ListView> {
  final _todayKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _todayKey.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final today = _d(DateTime.now());
    final days = widget.year.days.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final children = <Widget>[];
    int? month;
    for (final d in days) {
      if (d.date.month != month) {
        month = d.date.month;
        children.add(
          Container(
            width: double.infinity,
            color: scheme.primaryContainer,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Text(
              'Tháng $month/${d.date.year}'
              '${widget.year.monthTitles[month] != null ? ' – ${widget.year.monthTitles[month]}' : ''}',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
        );
      }
      final isToday = d.date == today;
      children.add(
        Container(
          key: isToday ? _todayKey : null,
          color: isToday ? scheme.secondaryContainer : null,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 64,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${d.date.day.toString().padLeft(2, '0')}/${d.date.month.toString().padLeft(2, '0')}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: d.date.weekday == DateTime.sunday
                            ? const Color(0xFFD32F2F)
                            : null,
                      ),
                    ),
                    Text(
                      isToday ? 'Hôm nay' : _wdShort[d.date.weekday % 7],
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Text(
                  d.text,
                  style: TextStyle(
                    height: 1.4,
                    fontWeight: d.highlight ? FontWeight.bold : null,
                    color: d.rank == LeRank.thuong
                        ? null
                        : rankColor(d.rank, scheme),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return SingleChildScrollView(child: Column(children: children));
  }
}
