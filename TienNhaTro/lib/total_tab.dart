import 'package:flutter/material.dart';

import 'collapsible.dart';
import 'models.dart';
import 'store.dart';

/// Tab tổng: mỗi tháng 1 bảng Tiền Nhà / Tiền Điện theo từng phòng + tổng.
/// "Tiền Nhà" = Tổng cộng của phòng (giống tab Khác trên sheet).
class TotalTab extends StatefulWidget {
  final Store store;
  const TotalTab({super.key, required this.store});

  @override
  State<TotalTab> createState() => _TotalTabState();
}

class _TotalTabState extends State<TotalTab> {
  final Set<String> _sel = {for (final r in rooms) r.id};

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final selRooms = rooms.where((r) => _sel.contains(r.id)).toList();

    // tháng -> phòng -> (tiền nhà, tiền điện)
    final data = <String, Map<String, (int, int)>>{};
    for (final r in rooms) {
      for (final b in store.rows[r.id]!) {
        final m = data.putIfAbsent(b.monthKey, () => {});
        final cur = m[r.id] ?? (0, 0);
        m[r.id] = (cur.$1 + b.total, cur.$2 + b.elec);
      }
    }
    final months = data.keys.toList()..sort((a, b) => b.compareTo(a));

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final r in rooms)
              FilterChip(
                label: Text(r.name),
                selected: _sel.contains(r.id),
                onSelected: (v) => setState(() {
                  v ? _sel.add(r.id) : _sel.remove(r.id);
                }),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (selRooms.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Chọn ít nhất 1 phòng')),
          ),
        if (selRooms.isNotEmpty)
          OlderSection(
            recent: [
              for (final m in months.take(3))
                _MonthCard(month: m, rooms: selRooms, data: data[m]!),
            ],
            older: [
              for (final m in months.skip(3))
                _MonthCard(month: m, rooms: selRooms, data: data[m]!),
            ],
          ),
      ],
    );
  }
}

class _MonthCard extends StatelessWidget {
  final String month;
  final List<RoomConfig> rooms;
  final Map<String, (int, int)> data;
  const _MonthCard({required this.month, required this.rooms, required this.data});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    int sum(int Function((int, int)) f) =>
        rooms.fold(0, (s, r) => s + (data[r.id] == null ? 0 : f(data[r.id]!)));
    final totalNha = sum((v) => v.$1);
    final totalDien = sum((v) => v.$2);
    final multi = rooms.length > 1;

    Widget c(String t, {bool bold = false, bool head = false, TextAlign? align}) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Text(t,
              textAlign: align ?? TextAlign.right,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: bold || head ? FontWeight.bold : FontWeight.normal)),
        );
    String v(RoomConfig r, int Function((int, int)) f) =>
        data[r.id] == null ? '—' : money(f(data[r.id]!));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(monthLabel(month),
                    style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                Text(money(totalNha),
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: cs.primary, fontSize: 16)),
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Table(
                defaultColumnWidth: const IntrinsicColumnWidth(),
                border: TableBorder.all(color: cs.outlineVariant),
                children: [
                  TableRow(
                    decoration: BoxDecoration(color: cs.surfaceContainerHighest),
                    children: [
                      c(''),
                      for (final r in rooms)
                        c('${r.floor} - ${r.name}', head: true, align: TextAlign.center),
                      if (multi) c('Tổng ${rooms.length} phòng', head: true, align: TextAlign.center),
                    ],
                  ),
                  TableRow(children: [
                    c('Tiền Nhà', bold: true, align: TextAlign.left),
                    for (final r in rooms) c(v(r, (x) => x.$1)),
                    if (multi) c(money(totalNha), bold: true),
                  ]),
                  TableRow(children: [
                    c('Tiền Điện', bold: true, align: TextAlign.left),
                    for (final r in rooms) c(v(r, (x) => x.$2)),
                    if (multi) c(money(totalDien), bold: true),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
