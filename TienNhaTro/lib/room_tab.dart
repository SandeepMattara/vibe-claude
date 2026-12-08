import 'package:flutter/material.dart';

import 'bill_image.dart';
import 'collapsible.dart';
import 'edit_sheet.dart';
import 'models.dart';
import 'store.dart';
import 'auto_sync.dart';

class RoomTab extends StatelessWidget {
  final Store store;
  final RoomConfig room;
  const RoomTab({super.key, required this.store, required this.room});

  Future<void> _add(BuildContext context) async {
    final draft = store.draftNext(room.id);
    final saved = await showEditSheet(context, room: room, row: draft, isNew: true);
    if (saved == null) return;
    await store.add(room.id, saved);
    await AutoSync.push(store, done: '${room.name}: đã thêm ${dmy(saved.date)} lên sheet ✓');
  }

  Future<void> _edit(BuildContext context, BillRow r) async {
    final res = await showEditSheet(context, room: room, row: r, isNew: false);
    if (res == null) return;
    if (identical(res, deleteSentinel)) {
      await store.remove(room.id, r);
      await AutoSync.push(store, done: '${room.name}: đã xoá ${dmy(r.date)} trên sheet ✓');
    } else {
      await store.updated(r);
      await AutoSync.push(store, done: '${room.name}: đã lưu ${dmy(r.date)} lên sheet ✓');
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = store.rows[room.id]!;
    final latest = list.reversed.toList();
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: room.id,
        onPressed: () => _add(context),
        icon: const Icon(Icons.add),
        label: const Text('Tháng mới'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
        children: [
          Card(
            color: cs.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('${room.name} · ${room.floor}',
                            style: Theme.of(context).textTheme.titleMedium),
                      ),
                      if (latest.isNotEmpty)
                        _PaidToggle(
                          paid: latest.first.paid,
                          onChanged: (v) => _setPaid(context, latest.first, v),
                        ),
                    ],
                  ),
                  if (latest.isNotEmpty)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(money(latest.first.total),
                          maxLines: 1,
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                    ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (latest.isNotEmpty)
                              Text('Kỳ ${dmy(latest.first.date)}',
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: cs.onPrimaryContainer)),
                            InkWell(
                              onTap: () => _editPrice(context),
                              child: Text(
                                'Điện ${num0(store.price[room.id]!)} ₫/kWh ✎',
                                style: TextStyle(
                                    fontSize: 13,
                                    color: cs.onPrimaryContainer),
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        onPressed: list.isEmpty
                            ? null
                            : () => showBillImage(context,
                                room: room,
                                rows: list.sublist(
                                    list.length > 3 ? list.length - 3 : 0)),
                        icon: const Icon(Icons.image_outlined, size: 18),
                        label: const Text('Lưu ảnh'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          OlderSection(
            recent: [
              for (final (i, r) in latest.take(3).indexed)
                _RowCard(
                    key: ObjectKey(r),
                    room: room,
                    row: r,
                    initiallyOpen: i == 0,
                    onEdit: () => _edit(context, r)),
            ],
            older: [
              for (final r in latest.skip(3))
                _RowCard(
                    key: ObjectKey(r),
                    room: room,
                    row: r,
                    onEdit: () => _edit(context, r)),
            ],
          ),
        ],
      ),
    );
  }

  /// Bật/tắt "Đã nhận": lưu trên máy rồi ghi ngay ô cột M trên sheet.
  Future<void> _setPaid(BuildContext context, BillRow r, bool v) async {
    await store.setPaid(r, v);
    await AutoSync.push(store,
        done: '${room.name}: ${v ? 'Đã nhận' : 'Chưa nhận'} · đã lưu lên sheet ✓');
  }

  Future<void> _editPrice(BuildContext context) async {
    final ctl = TextEditingController(text: '${store.price[room.id]}');
    final v = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Đơn giá điện – ${room.name}'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(suffixText: '₫/kWh'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(c, int.tryParse(ctl.text.trim())),
              child: const Text('Lưu')),
        ],
      ),
    );
    if (v != null && v > 0) await store.setPrice(room.id, v);
  }
}

class _RowCard extends StatefulWidget {
  final RoomConfig room;
  final BillRow row;
  final bool initiallyOpen;
  final VoidCallback onEdit;
  const _RowCard(
      {super.key,
      required this.room,
      required this.row,
      required this.onEdit,
      this.initiallyOpen = false});

  @override
  State<_RowCard> createState() => _RowCardState();
}

/// Thu gọn: chỉ ngày + tổng tiền. Bấm vào để xem chi tiết; nút ✎ để sửa.
class _RowCardState extends State<_RowCard> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final row = widget.row, room = widget.room;
    final cs = Theme.of(context).colorScheme;
    final small = TextStyle(fontSize: 13, color: cs.onSurfaceVariant);
    final extras = [
      if (room.hasWater && row.water != 0) 'Nước ${num0(row.water)}',
      if (room.hasXe && row.xe != 0) 'Xe ${num0(row.xe)}',
    ];
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _open = !_open),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, _open ? 12 : 8, 8, _open ? 12 : 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(_open ? Icons.expand_less : Icons.expand_more,
                      size: 20, color: cs.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Text(dmy(row.date),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (row.dirty) ...[
                    const SizedBox(width: 6),
                    Icon(Icons.cloud_off, size: 14, color: cs.tertiary),
                  ],
                  if (row.paid) ...[
                    const SizedBox(width: 6),
                    const Icon(Icons.check_circle, size: 16, color: Color(0xFF2E9D5B)),
                  ],
                  const Spacer(),
                  Text(money(row.total),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                  IconButton(
                    tooltip: 'Sửa',
                    visualDensity: VisualDensity.compact,
                    onPressed: widget.onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                  ),
                ],
              ),
              if (_open)
                Padding(
                  padding: const EdgeInsets.only(left: 26, top: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          'Điện ${row.oldE} → ${row.newE} = ${row.used} kWh × ${num0(row.price)} = ${num0(row.elec)}',
                          style: small),
                      Text(['Phòng ${num0(row.rent)}', ...extras].join(' · '),
                          style: small),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Công tắc "Đã nhận tiền" cho tháng mới nhất.
class _PaidToggle extends StatelessWidget {
  final bool paid;
  final ValueChanged<bool> onChanged;
  const _PaidToggle({required this.paid, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF2E9D5B);
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => onChanged(!paid),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 2, 2, 2),
        decoration: BoxDecoration(
          color: paid ? green.withValues(alpha: 0.15) : cs.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: paid ? green : cs.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(paid ? 'Đã nhận' : 'Chưa nhận',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: paid ? green : cs.onSurfaceVariant)),
            SizedBox(
              height: 28,
              child: FittedBox(
                child: Switch(
                  value: paid,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  activeThumbColor: Colors.white,
                  activeTrackColor: green,
                  onChanged: onChanged,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
