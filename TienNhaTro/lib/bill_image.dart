import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'models.dart';

/// Xem trước & xuất ảnh bảng tiền nhà 3 tháng gần nhất để gửi khách.
Future<void> showBillImage(BuildContext context,
    {required RoomConfig room, required List<BillRow> rows}) {
  return showDialog(
    context: context,
    builder: (_) => _BillDialog(room: room, rows: rows),
  );
}

class _BillDialog extends StatefulWidget {
  final RoomConfig room;
  final List<BillRow> rows;
  const _BillDialog({required this.room, required this.rows});

  @override
  State<_BillDialog> createState() => _BillDialogState();
}

class _BillDialogState extends State<_BillDialog> {
  final _key = GlobalKey();
  final _shareKey = GlobalKey();

  Future<File> _render() async {
    final boundary =
        _key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    final last = widget.rows.last.date;
    final name =
        'TienNha_${widget.room.name}_${last.year}-${last.month.toString().padLeft(2, '0')}.png';
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/$name');
    await f.writeAsBytes(bytes!.buffer.asUint8List());
    return f;
  }

  Future<void> _share() async {
    final f = await _render();
    final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(ShareParams(
      files: [XFile(f.path, mimeType: 'image/png')],
      sharePositionOrigin:
          box == null ? null : box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  Future<void> _saveDownloads() async {
    final f = await _render();
    final dir = await getDownloadsDirectory();
    if (dir == null) return;
    final out = File('${dir.path}/${f.uri.pathSegments.last}');
    await f.copy(out.path);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã lưu vào Downloads: ${out.uri.pathSegments.last}')));
    try {
      await Process.run('open', ['-R', out.path]);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: RepaintBoundary(
                  key: _key,
                  child: BillTable(room: widget.room, rows: widget.rows),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Đóng')),
                if (Platform.isMacOS)
                  OutlinedButton.icon(
                    onPressed: _saveDownloads,
                    icon: const Icon(Icons.download),
                    label: const Text('Lưu vào Downloads'),
                  ),
                FilledButton.icon(
                  key: _shareKey,
                  onPressed: _share,
                  icon: const Icon(Icons.ios_share),
                  label: const Text('Gửi / Chia sẻ'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Bảng giống Google Sheet: header xanh, 3 tháng gần nhất, tháng mới nhất tô đậm.
class BillTable extends StatelessWidget {
  final RoomConfig room;
  final List<BillRow> rows;
  const BillTable({super.key, required this.room, required this.rows});

  @override
  Widget build(BuildContext context) {
    final showWater = room.hasWater && rows.any((r) => r.water != 0);
    final showXe = room.hasXe && rows.any((r) => r.xe != 0);
    final cols = <(String, String Function(BillRow))>[
      ('Ngày / Tháng', (r) => dmy(r.date)),
      ('Tiền Phòng', (r) => money(r.rent)),
      ('Điện Số Mới', (r) => '${r.newE}'),
      ('Điện Số Cũ', (r) => '${r.oldE}'),
      ('Điện Tiêu Thụ', (r) => '${r.used}'),
      ('Tiền Điện', (r) => money(r.elec)),
      if (showWater) ('Tiền Nước', (r) => money(r.water)),
      if (showXe) ('Tiền Xe Thêm', (r) => money(r.xe)),
      ('Tổng Cộng', (r) => money(r.total)),
    ];
    const header = Color(0xFF2E7D6B);
    const border = BorderSide(color: Color(0xFFCFD8DC));
    const base = TextStyle(
        fontSize: 15, color: Colors.black87, fontFamilyFallback: ['Arial']);

    Widget cell(String t, {bool bold = false, Color? color, bool right = true}) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Text(t,
              textAlign: right ? TextAlign.right : TextAlign.center,
              style: base.copyWith(
                  fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                  color: color)),
        );

    final prices = rows.map((r) => r.price).toSet();

    return Material(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('TIỀN NHÀ – ${room.name.toUpperCase()} (${room.floor})',
                style: base.copyWith(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(
                'Đơn giá điện: ${prices.map((p) => '${num0(p)} ₫').join(' / ')} /kWh',
                style: base.copyWith(fontSize: 14, color: Colors.black54)),
            const SizedBox(height: 12),
            Table(
              defaultColumnWidth: const IntrinsicColumnWidth(),
              border: const TableBorder(
                  horizontalInside: border,
                  verticalInside: border,
                  top: border,
                  bottom: border,
                  left: border,
                  right: border),
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: header),
                  children: [
                    for (final c in cols)
                      cell(c.$1, bold: true, color: Colors.white, right: false)
                  ],
                ),
                for (var i = 0; i < rows.length; i++)
                  TableRow(
                    decoration: BoxDecoration(
                        color: i == rows.length - 1
                            ? const Color(0xFFFFF4C2)
                            : Colors.white),
                    children: [
                      for (var j = 0; j < cols.length; j++)
                        cell(cols[j].$2(rows[i]),
                            right: j != 0,
                            bold: j == cols.length - 1 ||
                                i == rows.length - 1 && j == 0),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Tháng này: ${money(rows.last.total)}',
              style: base.copyWith(
                  fontSize: 20, fontWeight: FontWeight.bold, color: header),
            ),
          ],
        ),
      ),
    );
  }
}
