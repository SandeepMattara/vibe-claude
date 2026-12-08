import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'models.dart';

/// Trả về khi người dùng bấm Xoá.
final deleteSentinel = BillRow(date: DateTime(2000), rent: 0, newE: 0, oldE: 0, price: 0);

/// Form nhập/sửa 1 tháng. Với dòng mới chỉ cần nhập "Điện số mới".
/// Trả về [row] đã cập nhật, [deleteSentinel], hoặc null nếu huỷ.
Future<BillRow?> showEditSheet(BuildContext context,
    {required RoomConfig room, required BillRow row, required bool isNew}) {
  return showModalBottomSheet<BillRow>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _EditForm(room: room, row: row, isNew: isNew),
  );
}

class _EditForm extends StatefulWidget {
  final RoomConfig room;
  final BillRow row;
  final bool isNew;
  const _EditForm({required this.room, required this.row, required this.isNew});

  @override
  State<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends State<_EditForm> {
  late DateTime _date = widget.row.date;
  late final _newE = TextEditingController(
      text: widget.isNew ? '' : '${widget.row.newE}');
  late final _oldE = TextEditingController(text: '${widget.row.oldE}');
  late final _rent = TextEditingController(text: num0(widget.row.rent));
  late final _water = TextEditingController(text: num0(widget.row.water));
  late final _xe = TextEditingController(text: num0(widget.row.xe));
  late final _price = TextEditingController(text: num0(widget.row.price));

  int _n(TextEditingController c) =>
      int.tryParse(c.text.replaceAll(RegExp(r'[^0-9-]'), '')) ?? 0;

  BillRow get _preview => BillRow(
        date: _date,
        rent: _n(_rent),
        newE: _n(_newE),
        oldE: _n(_oldE),
        price: _n(_price),
        water: _n(_water),
        xe: _n(_xe),
      );

  String? get _error {
    if (_newE.text.trim().isEmpty) return 'Nhập điện số mới';
    if (_n(_newE) < _n(_oldE)) return 'Điện số mới nhỏ hơn số cũ';
    return null;
  }

  void _save() {
    if (_error != null) return;
    final r = widget.row;
    final p = _preview;
    r
      ..date = p.date
      ..rent = p.rent
      ..newE = p.newE
      ..oldE = p.oldE
      ..price = p.price
      ..water = p.water
      ..xe = p.xe;
    Navigator.pop(context, r);
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _date = d);
  }

  Widget _field(String label, TextEditingController c,
      {bool money = false, bool autofocus = false, bool big = false}) {
    return TextField(
      controller: c,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        if (money) _ThousandsFormatter(),
      ],
      style: big ? const TextStyle(fontSize: 24, fontWeight: FontWeight.bold) : null,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        suffixText: money ? '₫' : null,
      ),
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _save(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _preview;
    final cs = Theme.of(context).colorScheme;
    final err = _error;
    const gap = SizedBox(height: 12, width: 12);

    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${widget.room.name} · ${widget.isNew ? 'Tháng mới' : 'Sửa'}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.event, size: 18),
                  label: Text(DateFormat('dd/MM/yyyy').format(_date)),
                  onPressed: _pickDate,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _field('Điện số cũ', _oldE)),
              gap,
              Expanded(
                  child: _field('Điện số mới', _newE,
                      autofocus: widget.isNew, big: true)),
            ]),
            gap,
            Row(children: [
              Expanded(child: _field('Tiền phòng', _rent, money: true)),
              gap,
              Expanded(child: _field('Đơn giá điện', _price, money: true)),
            ]),
            if (widget.room.hasWater || widget.room.hasXe) ...[
              gap,
              Row(children: [
                if (widget.room.hasWater)
                  Expanded(child: _field('Tiền nước', _water, money: true)),
                if (widget.room.hasWater && widget.room.hasXe) gap,
                if (widget.room.hasXe)
                  Expanded(child: _field('Tiền xe thêm', _xe, money: true)),
              ]),
            ],
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cs.secondaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      'Điện: ${p.used} kWh × ${num0(p.price)} = ${money(p.elec)}',
                      style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 4),
                  Text('Tổng cộng: ${money(p.total)}',
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            if (err != null && _newE.text.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(err, style: TextStyle(color: cs.error)),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                if (!widget.isNew)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: cs.error),
                    onPressed: () => _confirmDelete(context),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Xoá'),
                  ),
                const Spacer(),
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Huỷ')),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: err == null ? _save : null,
                  child: const Text('Lưu'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Xoá dòng này?'),
        content: Text(widget.row.sheetRow != null
            ? 'Xoá trên app và xoá nội dung dòng ${widget.row.sheetRow} trên sheet.'
            : 'Dòng này chưa có trên sheet.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Huỷ')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Xoá')),
        ],
      ),
    );
    if (ok == true && context.mounted) Navigator.pop(context, deleteSentinel);
  }
}

class _ThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue o, TextEditingValue n) {
    if (n.text.isEmpty) return n;
    final t = num0(int.parse(n.text));
    return TextEditingValue(
        text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}
